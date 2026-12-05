#import <CoreFoundation/CoreFoundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <sys/sysctl.h>

#include <string.h>

#include "../Core/DeviceEligibility.h"
#include "../Core/InteractionPolicy.h"

static char kForceDriverAssociation;
static char kOriginalDriversAssociation;
static char kOriginalAllDriversAssociation;
static char kOwnedDriversAssociation;
static char kPopStateAssociation;
static char kPresentationPopStateAssociation;
static char kKeyboardForceActiveAssociation;
static NSHashTable<UIContextMenuInteraction *> *D3TTrackedInteractions;
static NSHashTable *D3TForceClassifiers;
static id D3TApplicationActiveObserver;
static BOOL D3TLastEnabled;
static BOOL D3TLastFallback;
static BOOL D3THasPreviousSettings;
static BOOL D3TPopHookInstalled;
static BOOL D3TPopEnabled;
static BOOL D3TScaleForceEnabled;
static __thread BOOL D3TInstallingKeyboardForceOnly;
static __thread BOOL D3TReadingUnscaledDriverForce;
typedef struct {
    BOOL enabled;
    BOOL diagnosticEnabled;
    BOOL homeScreenEnabled;
    BOOL uiKitMenusEnabled;
    BOOL hapticTouchFallback;
    BOOL peekPopEnabled;
    BOOL nativeHapticsEnabled;
    BOOL keyboardTrackpadEnabled;
    BOOL controlCenterEnabled;
    BOOL notificationsEnabled;
    BOOL lockScreenEnabled;
    BOOL diagnosticLogging;
    D3TSensitivity sensitivity;
} D3TPreferenceSnapshot;
static D3TPreferenceSnapshot D3TSettings;
static NSArray<NSString *> *D3TExcludedApplications;
static NSString *D3TBundleIdentifier;
static void D3TRefreshInteraction(UIContextMenuInteraction *interaction);

static void D3TTraceToFile(NSString *filename, NSString *message) {
    if (!D3TSettings.diagnosticLogging) return;
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:filename];
    NSString *line = [NSString stringWithFormat:@"%@ %@ %@\n", NSDate.date,
                      NSBundle.mainBundle.bundleIdentifier, message];
    static dispatch_queue_t traceQueue;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        traceQueue = dispatch_queue_create("org.restore3dtouch.trace", DISPATCH_QUEUE_SERIAL);
    });
    dispatch_async(traceQueue, ^{
        NSDictionary *attributes = [[NSFileManager defaultManager] attributesOfItemAtPath:path
                                                                                     error:nil];
        if ([attributes fileSize] >= 256 * 1024)
            [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
        NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
        if (![[NSFileManager defaultManager] fileExistsAtPath:path])
            [[NSFileManager defaultManager] createFileAtPath:path contents:nil attributes:nil];
        NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:path];
        [handle seekToEndOfFile];
        [handle writeData:data];
        [handle closeFile];
    });
}

static void D3TKeyboardTrace(NSString *message) {
    D3TTraceToFile(@"restore3dtouch-keyboard.log", message);
}

static void D3TPopTrace(NSString *message) {
    D3TTraceToFile(@"restore3dtouch-pop.log", message);
}

@interface D3TPopState : NSObject
@property (nonatomic, weak) UIContextMenuInteraction *interaction;
@property (nonatomic) BOOL tracedHighForce;
@property (nonatomic) BOOL requestedPeek;
@property (nonatomic, strong) id historicalRecognizer;
@end

@implementation D3TPopState
@end

@interface D3TPresentationPopState : NSObject
@property (nonatomic) BOOL committed;
@property (nonatomic) BOOL enteredMenu;
@property (nonatomic) BOOL tracedHighForce;
@property (nonatomic) double armedAt;
@property (nonatomic, strong) id historicalRecognizer;
@property (nonatomic, strong) id popFeedback;
@end

@implementation D3TPresentationPopState
@end

static BOOL D3TReadSystemString(const char *key, char *buffer, size_t capacity) {
    size_t length = capacity;
    return sysctlbyname(key, buffer, &length, NULL, 0) == 0 && length > 0 &&
           length <= capacity;
}

static BOOL D3TSupportsCurrentDevice(void) {
    char model[64] = {0};
    NSInteger majorVersion = NSProcessInfo.processInfo.operatingSystemVersion.majorVersion;
    return D3TReadSystemString("hw.machine", model, sizeof(model)) &&
           D3TDeviceSupportsRestoration(model, (int)majorVersion);
}

static BOOL D3TReadPreference(CFStringRef key, BOOL defaultValue) {
    CFPropertyListRef value = CFPreferencesCopyAppValue(key, CFSTR("org.restore3dtouch.preferences"));
    if (!value) return defaultValue;
    BOOL result = CFGetTypeID(value) == CFBooleanGetTypeID()
        ? CFBooleanGetValue((CFBooleanRef)value) : defaultValue;
    CFRelease(value);
    return result;
}

static BOOL D3TReadMenusPreference(void) {
    CFPropertyListRef value = CFPreferencesCopyAppValue(
        CFSTR("MenusEnabled"), CFSTR("org.restore3dtouch.preferences"));
    if (value) {
        BOOL result = CFGetTypeID(value) == CFBooleanGetTypeID()
            ? CFBooleanGetValue((CFBooleanRef)value) : YES;
        CFRelease(value);
        return result;
    }
    return D3TReadPreference(CFSTR("UIKitMenusEnabled"), YES) &&
        D3TReadPreference(CFSTR("PeekPopEnabled"), YES);
}

static NSInteger D3TReadIntegerPreference(CFStringRef key, NSInteger defaultValue) {
    CFPropertyListRef value = CFPreferencesCopyAppValue(key, CFSTR("org.restore3dtouch.preferences"));
    if (!value) return defaultValue;
    NSInteger result = CFGetTypeID(value) == CFNumberGetTypeID()
        ? [(__bridge NSNumber *)value integerValue] : defaultValue;
    CFRelease(value);
    return result;
}

static void D3TReloadPreferences(void) {
    BOOL menusEnabled = D3TReadMenusPreference();
    D3TPreferenceSnapshot settings = {
        .enabled = D3TReadPreference(CFSTR("Enabled"), YES),
        .diagnosticEnabled = D3TReadPreference(CFSTR("DiagnosticEnabled"), NO),
        .homeScreenEnabled = D3TReadPreference(CFSTR("HomeScreenEnabled"), YES),
        .uiKitMenusEnabled = menusEnabled,
        .hapticTouchFallback = D3TReadPreference(CFSTR("HapticTouchFallback"), NO),
        .peekPopEnabled = menusEnabled,
        .nativeHapticsEnabled = D3TReadPreference(CFSTR("NativeHapticsEnabled"), YES),
        .keyboardTrackpadEnabled = D3TReadPreference(CFSTR("KeyboardTrackpadEnabled"), YES),
        .controlCenterEnabled = D3TReadPreference(CFSTR("ControlCenterEnabled"), YES),
        .notificationsEnabled = D3TReadPreference(CFSTR("NotificationsEnabled"), YES),
        .lockScreenEnabled = D3TReadPreference(CFSTR("LockScreenEnabled"), YES),
        .diagnosticLogging = D3TReadPreference(CFSTR("DiagnosticLogging"), NO),
        .sensitivity = (D3TSensitivity)D3TReadIntegerPreference(CFSTR("Sensitivity"),
                                                                D3TSensitivityMedium),
    };
    if (settings.sensitivity < D3TSensitivityLight ||
        settings.sensitivity > D3TSensitivityFirm)
        settings.sensitivity = D3TSensitivityMedium;
    id exclusions = CFBridgingRelease(CFPreferencesCopyAppValue(
        CFSTR("ExcludedApplications"), CFSTR("org.restore3dtouch.preferences")));
    D3TSettings = settings;
    D3TExcludedApplications = [exclusions isKindOfClass:NSArray.class]
        ? [(NSArray *)exclusions copy] : @[];
}

static BOOL D3TApplicationExcluded(NSString *bundleID) {
    return [D3TExcludedApplications containsObject:bundleID];
}

static BOOL D3TEnabledForCurrentProcess(void) {
    if (!D3TSettings.enabled) return NO;
    NSString *bundleID = D3TBundleIdentifier;
    if ([bundleID isEqualToString:@"com.apple.springboard"]) {
        return D3TSettings.homeScreenEnabled || D3TSettings.controlCenterEnabled ||
            D3TSettings.notificationsEnabled || D3TSettings.lockScreenEnabled;
    }
    if ([bundleID isEqualToString:@"org.restore3dtouch.pressurediagnostic"]) {
        return D3TSettings.diagnosticEnabled;
    }
    if (!bundleID || !D3TSettings.uiKitMenusEnabled) return NO;
    if (D3TApplicationExcluded(bundleID)) return NO;
    return YES;
}

static BOOL D3TSensitivityEnabledForCurrentProcess(void) {
    if (!D3TSettings.enabled) return NO;
    NSString *bundleID = D3TBundleIdentifier;
    if ([bundleID isEqualToString:@"com.apple.springboard"])
        return D3TSettings.homeScreenEnabled || D3TSettings.controlCenterEnabled ||
            D3TSettings.notificationsEnabled || D3TSettings.lockScreenEnabled;
    if ([bundleID isEqualToString:@"com.apple.InputUI"])
        return D3TSettings.keyboardTrackpadEnabled;
    if (!bundleID || D3TApplicationExcluded(bundleID)) return NO;
    return D3TSettings.uiKitMenusEnabled || D3TSettings.keyboardTrackpadEnabled;
}

static void D3TApplyNativeClassifierSensitivity(id classifier) {
    if (!classifier || !D3TSensitivityEnabledForCurrentProcess()) return;
    SEL setter = NSSelectorFromString(@"setCurrentTouchForceMultiplier:");
    if ([classifier respondsToSelector:setter]) {
        ((void (*)(id, SEL, double))objc_msgSend)(
            classifier, setter, D3TSensitivityMultiplier(D3TSettings.sensitivity));
    }
}

static void D3TTrackNativeClassifier(id classifier) {
    if (!classifier || !D3TForceClassifiers) return;
    @synchronized (D3TForceClassifiers) {
        [D3TForceClassifiers addObject:classifier];
    }
    D3TApplyNativeClassifierSensitivity(classifier);
}

static void D3TRefreshNativeClassifiers(void) {
    NSArray *classifiers = nil;
    @synchronized (D3TForceClassifiers) {
        classifiers = D3TForceClassifiers.allObjects;
    }
    SEL refresh = NSSelectorFromString(@"_accessibilityForceSensitivityChanged:");
    for (id classifier in classifiers) {
        if ([classifier respondsToSelector:refresh])
            ((void (*)(id, SEL, id))objc_msgSend)(classifier, refresh, nil);
    }
}

static BOOL D3TShouldApplyToView(UIView *view) {
    if (!view || !D3TEnabledForCurrentProcess()) return NO;
    if (view.traitCollection.forceTouchCapability != UIForceTouchCapabilityAvailable) return NO;
    if ([D3TBundleIdentifier isEqualToString:@"com.apple.springboard"]) {
        Class iconViewClass = NSClassFromString(@"SBIconView");
        if (iconViewClass && [view isKindOfClass:iconViewClass])
            return D3TSettings.homeScreenEnabled;
        Class controlTemplateClass = NSClassFromString(@"CCUIControlTemplateView");
        if (controlTemplateClass && [view isKindOfClass:controlTemplateClass])
            return D3TSettings.controlCenterEnabled;
        return NO;
    }
    return YES;
}

static BOOL D3TShouldEnablePop(void) {
    return D3TPopHookInstalled &&
           D3TEnabledForCurrentProcess() && D3TSettings.peekPopEnabled;
}

static UIView *D3TInteractionView(id interaction) {
    SEL viewSelector = @selector(view);
    if (![interaction respondsToSelector:viewSelector]) return nil;
    id view = ((id (*)(id, SEL))objc_msgSend)(interaction, viewSelector);
    return [view isKindOfClass:UIView.class] ? (UIView *)view : nil;
}

static BOOL D3TShouldUseSystemForce(BOOL featureEnabled, UIView *view) {
    return D3TSettings.enabled && featureEnabled && !D3TSettings.hapticTouchFallback &&
        view.traitCollection.forceTouchCapability == UIForceTouchCapabilityAvailable;
}

static BOOL D3TSystemActivationStyle(D3TSystemFeature feature, NSUInteger *styleOut) {
    unsigned long style = 0;
    int osMajor = (int)NSProcessInfo.processInfo.operatingSystemVersion.majorVersion;
    if (!D3TActivationStyleForSystemFeature(feature, osMajor, &style)) return NO;
    if (styleOut) *styleOut = (NSUInteger)style;
    return YES;
}

static void D3TPreferencesChangedCallback(CFNotificationCenterRef center,
                                          void *observer,
                                          CFStringRef name,
                                          const void *object,
                                          CFDictionaryRef userInfo) {
    (void)center; (void)observer; (void)name; (void)object; (void)userInfo;
    dispatch_async(dispatch_get_main_queue(), ^{
        CFPreferencesAppSynchronize(CFSTR("org.restore3dtouch.preferences"));
        D3TReloadPreferences();
        D3TScaleForceEnabled = D3TEnabledForCurrentProcess();
        D3TRefreshNativeClassifiers();
        D3TPopEnabled = D3TShouldEnablePop();
        for (UIContextMenuInteraction *interaction in D3TTrackedInteractions.allObjects)
            D3TRefreshInteraction(interaction);
    });
}

static BOOL D3TValidatePresentationForPop(UIContextMenuInteraction *interaction,
                                          id presentation, id *actionOut) {
    UIView *view = interaction.view;
    if (!interaction || !presentation || !D3TShouldApplyToView(view)) return NO;
    Class iconClass = NSClassFromString(@"SBIconView");
    if (iconClass && [view isKindOfClass:iconClass]) return NO;

    SEL uiControllerSelector = NSSelectorFromString(@"uiController");
    SEL presentedSelector = NSSelectorFromString(@"_isPresented");
    if (![presentation respondsToSelector:uiControllerSelector]) return NO;
    id controller = ((id (*)(id, SEL))objc_msgSend)(presentation, uiControllerSelector);
    if (![controller respondsToSelector:presentedSelector] ||
        !((BOOL (*)(id, SEL))objc_msgSend)(controller, presentedSelector)) return NO;

    SEL configurationSelector = NSSelectorFromString(@"menuConfiguration");
    SEL actionSelector = NSSelectorFromString(@"previewAction");
    SEL previewSelector = NSSelectorFromString(@"previewViewController");
    SEL performSelector = NSSelectorFromString(@"performWithSender:target:");
    if (![presentation respondsToSelector:configurationSelector]) return NO;
    id configuration = ((id (*)(id, SEL))objc_msgSend)(presentation, configurationSelector);
    if (![configuration respondsToSelector:actionSelector]) return NO;
    id action = ((id (*)(id, SEL))objc_msgSend)(configuration, actionSelector);
    if (action && ![action respondsToSelector:performSelector]) return NO;

    // UIKit creates previewAction only for a subset of otherwise committable
    // previews (notably single-item, preview-style menus).  The native tapped-
    // preview bridge also supports configurations whose delegate implements a
    // commit callback but whose fulfilled configuration has no UIAction.  Keep
    // targeted-platter previews on the action route; require a real preview
    // controller before using the bridge-only route.
    if (!action) {
        SEL tappedSelector = NSSelectorFromString(@"_contextMenuPresentationPreviewWasTapped:");
        SEL publicCommitSelector =
            @selector(contextMenuInteraction:willPerformPreviewActionForMenuWithConfiguration:animator:);
        SEL privateCommitSelector =
            NSSelectorFromString(@"contextMenuInteraction:willCommitWithAnimator:");
        id menuDelegate = interaction.delegate;
        id preview = [configuration respondsToSelector:previewSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(configuration, previewSelector) : nil;
        BOOL hasCommitDelegate = [menuDelegate respondsToSelector:publicCommitSelector] ||
            [menuDelegate respondsToSelector:privateCommitSelector];
        if (!preview || !hasCommitDelegate ||
            ![interaction respondsToSelector:tappedSelector]) return NO;
    }

    if (actionOut) *actionOut = action;
    return YES;
}

static BOOL D3TFindPresentedPreviewAction(UIContextMenuInteraction *interaction,
                                           id *actionOut, id *presentationOut) {
    SEL presentationsSelector = NSSelectorFromString(@"presentationsByIdentifier");
    id presentations = [interaction respondsToSelector:presentationsSelector]
        ? ((id (*)(id, SEL))objc_msgSend)(interaction, presentationsSelector) : nil;
    if (![presentations isKindOfClass:NSDictionary.class]) return NO;
    for (id presentation in [presentations allValues]) {
        id action = nil;
        if (D3TValidatePresentationForPop(interaction, presentation, &action)) {
            if (actionOut) *actionOut = action;
            if (presentationOut) *presentationOut = presentation;
            return YES;
        }
    }
    return NO;
}

static void D3TTracePopCandidates(UIContextMenuInteraction *interaction,
                                  NSString *source, double force) {
    if (!D3TSettings.diagnosticLogging) return;
    SEL presentationsSelector = NSSelectorFromString(@"presentationsByIdentifier");
    id presentations = [interaction respondsToSelector:presentationsSelector]
        ? ((id (*)(id, SEL))objc_msgSend)(interaction, presentationsSelector) : nil;
    NSArray *values = [presentations isKindOfClass:NSDictionary.class]
        ? [presentations allValues] : @[];
    if (values.count == 0) {
        D3TPopTrace([NSString stringWithFormat:
            @"candidate source=%@ force=%.3f view=%@ presentations=0 delegate=%@",
            source, force, NSStringFromClass(interaction.view.class),
            NSStringFromClass(interaction.delegate.class)]);
        return;
    }
    for (id presentation in values) {
        SEL uiControllerSelector = NSSelectorFromString(@"uiController");
        SEL presentedSelector = NSSelectorFromString(@"_isPresented");
        SEL configurationSelector = NSSelectorFromString(@"menuConfiguration");
        SEL actionSelector = NSSelectorFromString(@"previewAction");
        SEL previewSelector = NSSelectorFromString(@"previewViewController");
        id controller = [presentation respondsToSelector:uiControllerSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(presentation, uiControllerSelector) : nil;
        BOOL presented = [controller respondsToSelector:presentedSelector] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(controller, presentedSelector);
        id configuration = [presentation respondsToSelector:configurationSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(presentation, configurationSelector) : nil;
        id action = [configuration respondsToSelector:actionSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(configuration, actionSelector) : nil;
        id preview = [configuration respondsToSelector:previewSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(configuration, previewSelector) : nil;
        id menuDelegate = interaction.delegate;
        BOOL publicCommit = [menuDelegate respondsToSelector:
            @selector(contextMenuInteraction:willPerformPreviewActionForMenuWithConfiguration:animator:)];
        BOOL privateCommit = [menuDelegate respondsToSelector:
            NSSelectorFromString(@"contextMenuInteraction:willCommitWithAnimator:")];
        D3TPopTrace([NSString stringWithFormat:
            @"candidate source=%@ force=%.3f view=%@ presentation=%@ controller=%@ presented=%d config=%@ action=%@ preview=%@ delegate=%@ publicCommit=%d privateCommit=%d",
            source, force, NSStringFromClass(interaction.view.class),
            NSStringFromClass([presentation class]), NSStringFromClass([controller class]),
            presented, NSStringFromClass([configuration class]),
            NSStringFromClass([action class]), NSStringFromClass([preview class]),
            NSStringFromClass([menuDelegate class]), publicCommit, privateCommit]);
    }
}

static D3TPresentationPopState *D3TPresentationPopStateFor(id presentation,
                                                          UIView *feedbackView,
                                                          double timestamp) {
    D3TPresentationPopState *presState =
        objc_getAssociatedObject(presentation, &kPresentationPopStateAssociation);
    if (!presState) {
        presState = [[D3TPresentationPopState alloc] init];
        presState.armedAt = timestamp;
        objc_setAssociatedObject(presentation, &kPresentationPopStateAssociation, presState,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (!presState.popFeedback && feedbackView &&
        D3TSettings.nativeHapticsEnabled) {
        Class configurationClass = NSClassFromString(@"_UIStatesFeedbackGeneratorPreviewConfiguration");
        Class generatorClass = NSClassFromString(@"_UIStatesFeedbackGenerator");
        SEL configSelector = NSSelectorFromString(@"defaultConfiguration");
        SEL previewSelector = NSSelectorFromString(@"previewState");
        SEL initSelector = NSSelectorFromString(@"initWithConfiguration:view:");
        SEL feedbackStateSelector = NSSelectorFromString(@"setCurrentState:");
        if ([configurationClass respondsToSelector:configSelector] &&
            [configurationClass respondsToSelector:previewSelector] &&
            [generatorClass instancesRespondToSelector:initSelector] &&
            [generatorClass instancesRespondToSelector:feedbackStateSelector]) {
            id configuration = ((id (*)(id, SEL))objc_msgSend)(configurationClass, configSelector);
            id generator = ((id (*)(id, SEL, id, id))objc_msgSend)([generatorClass alloc],
                initSelector, configuration, feedbackView);
            id previewState = ((id (*)(id, SEL))objc_msgSend)(configurationClass, previewSelector);
            ((void (*)(id, SEL, id))objc_msgSend)(generator, feedbackStateSelector, previewState);
            if ([generator respondsToSelector:@selector(prepare)])
                ((void (*)(id, SEL))objc_msgSend)(generator, @selector(prepare));
            presState.popFeedback = generator;
        }
    }
    return presState;
}

static void D3TCommitPresentedPreview(UIContextMenuInteraction *interaction,
                                      id presentation, id action,
                                      D3TPresentationPopState *presState,
                                      double force, NSString *source) {
    if (!interaction || !presentation || !presState || presState.committed) return;
    presState.committed = YES;
    __weak D3TPresentationPopState *weakState = presState;
    __weak UIContextMenuInteraction *weakInteraction = interaction;
    __weak id weakPresentation = presentation;
    __weak id weakAction = action;
    dispatch_async(dispatch_get_main_queue(), ^{
        D3TPresentationPopState *strongState = weakState;
        UIContextMenuInteraction *strongInteraction = weakInteraction;
        id strongPresentation = weakPresentation;
        id strongAction = weakAction;
        if (!strongState || !strongInteraction || !strongPresentation || !D3TPopEnabled) {
            if (strongState) strongState.committed = NO;
            return;
        }
        id currentAction = nil;
        if (!D3TValidatePresentationForPop(strongInteraction, strongPresentation, &currentAction) ||
            currentAction != strongAction) {
            strongState.committed = NO;
            return;
        }
        id feedback = strongState.popFeedback;
        Class configurationClass = NSClassFromString(@"_UIStatesFeedbackGeneratorPreviewConfiguration");
        SEL commitStateSelector = NSSelectorFromString(@"commitState");
        SEL transitionSelector = NSSelectorFromString(@"transitionToState:ended:");
        if (feedback && [configurationClass respondsToSelector:commitStateSelector] &&
            [feedback respondsToSelector:transitionSelector]) {
            id commitState = ((id (*)(id, SEL))objc_msgSend)(configurationClass, commitStateSelector);
            ((void (*)(id, SEL, id, BOOL))objc_msgSend)(feedback, transitionSelector,
                                                        commitState, YES);
        }
        if (strongAction) {
            SEL performSelector = NSSelectorFromString(@"performWithSender:target:");
            ((void (*)(id, SEL, id, id))objc_msgSend)(strongAction, performSelector,
                                                      strongPresentation, nil);
        } else {
            SEL tappedSelector =
                NSSelectorFromString(@"_contextMenuPresentationPreviewWasTapped:");
            ((void (*)(id, SEL, id))objc_msgSend)(strongInteraction, tappedSelector,
                                                  strongPresentation);
        }
        if (D3TSettings.diagnosticLogging) {
            NSString *message = [NSString stringWithFormat:
                @"commit source=%@ route=%@ bundle=%@ view=%@ force=%.3f",
                source, strongAction ? @"action" : @"bridge",
                NSBundle.mainBundle.bundleIdentifier,
                NSStringFromClass(strongInteraction.view.class), force];
            NSLog(@"D3T_POP %@", message);
            D3TPopTrace(message);
        }
    });
}

static void D3TEvaluatePresentedPop(UIContextMenuInteraction *interaction,
                                    id presentation, id action,
                                    double force, double maximumPossibleForce,
                                    double timestamp,
                                    CGPoint location, id historicalOverride,
                                    NSString *source) {
    D3TPresentationPopState *presState =
        D3TPresentationPopStateFor(presentation, interaction.view, timestamp);
    if (presState.committed || presState.enteredMenu) return;

    id historical = historicalOverride;
    SEL evaluateSelector = NSSelectorFromString(@"evaluateWithTouchForce:atTimestamp:withCentroidAtLocation:");
    SEL stateSelector = NSSelectorFromString(@"currentState");
    if (!historical) {
        if (!presState.historicalRecognizer) {
            Class historicalClass = NSClassFromString(@"_UIPreviewInteractionStateRecognizer");
            if (historicalClass && class_getInstanceMethod(historicalClass, evaluateSelector) &&
                class_getInstanceMethod(historicalClass, stateSelector)) {
                presState.historicalRecognizer = [[historicalClass alloc] init];
            }
        }
        historical = presState.historicalRecognizer;
        if (historical && [historical respondsToSelector:evaluateSelector]) {
            ((void (*)(id, SEL, double, double, CGPoint))objc_msgSend)(historical,
                evaluateSelector, force, timestamp, location);
        }
    }
    NSInteger forceStage = (historical && [historical respondsToSelector:stateSelector])
        ? ((NSInteger (*)(id, SEL))objc_msgSend)(historical, stateSelector) : 0;
    double elapsed = timestamp - presState.armedAt;
    double normalizedForce = D3TNormalizedForce(force, maximumPossibleForce,
                                                D3TSettings.sensitivity);
    BOOL reachedPop = D3TShouldCommitPop((int)forceStage, force, maximumPossibleForce,
                                         elapsed, D3TSettings.sensitivity);
    if ((forceStage >= 3 || normalizedForce >= D3TPopFallbackThreshold()) &&
        !presState.tracedHighForce &&
        D3TSettings.diagnosticLogging) {
        presState.tracedHighForce = YES;
        NSString *message = [NSString stringWithFormat:
            @"threshold source=%@ bundle=%@ view=%@ force=%.3f normalized=%.3f stage=%ld elapsed=%.3f route=%@",
            source, NSBundle.mainBundle.bundleIdentifier,
            NSStringFromClass(interaction.view.class), force, normalizedForce,
            (long)forceStage, elapsed,
            action ? @"action" : @"bridge"];
        NSLog(@"D3T_POP %@", message);
        D3TPopTrace(message);
    }
    if (reachedPop) {
        D3TCommitPresentedPreview(interaction, presentation, action, presState, force, source);
    }
}

static void D3TUseNativeForceDriver(UIContextMenuInteraction *interaction) {
    SEL setDrivers = NSSelectorFromString(@"setDrivers:");
    SEL allDrivers = NSSelectorFromString(@"allDrivers");
    SEL overrideDrivers = NSSelectorFromString(@"overrideDrivers");
    Class forceClass = NSClassFromString(@"_UIForceClickInteractionDriver");
    Class longPressClass = NSClassFromString(@"_UILongPressTimeoutClickInteractionDriver");
    Ivar presentationIvar = class_getInstanceVariable([interaction class], "_presentationInteraction");
    id presentation = presentationIvar ? object_getIvar(interaction, presentationIvar) : nil;
    if (!forceClass || ![interaction respondsToSelector:setDrivers] ||
        ![presentation respondsToSelector:allDrivers] ||
        ![presentation respondsToSelector:overrideDrivers]) return;

    id currentDrivers = ((id (*)(id, SEL))objc_msgSend)(presentation, allDrivers);
    if (![currentDrivers isKindOfClass:[NSArray class]]) return;
    id currentOverride = ((id (*)(id, SEL))objc_msgSend)(presentation, overrideDrivers);
    if (currentOverride && ![currentOverride isKindOfClass:[NSArray class]]) return;
    id ownedDrivers = objc_getAssociatedObject(interaction, &kOwnedDriversAssociation);
    if (ownedDrivers && currentOverride != ownedDrivers) {
        // UIKit or the app replaced our override. Treat its new list as the baseline.
        objc_setAssociatedObject(interaction, &kOriginalDriversAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
        objc_setAssociatedObject(interaction, &kOriginalAllDriversAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
        objc_setAssociatedObject(interaction, &kOwnedDriversAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
        objc_setAssociatedObject(interaction, &kForceDriverAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
    }
    id originalDrivers = objc_getAssociatedObject(interaction, &kOriginalDriversAssociation);
    NSArray *baselineDrivers = objc_getAssociatedObject(interaction, &kOriginalAllDriversAssociation);
    if (!originalDrivers) {
        originalDrivers = currentOverride ? [currentOverride copy] : NSNull.null;
        baselineDrivers = [currentDrivers copy];
    }

    id forceDriver = objc_getAssociatedObject(interaction, &kForceDriverAssociation);
    for (id driver in baselineDrivers) {
        if ([driver isKindOfClass:forceClass]) {
            forceDriver = driver;
            break;
        }
    }
    if (!forceDriver) {
        forceDriver = [[forceClass alloc] init];
        if (!forceDriver) return;
    }
    objc_setAssociatedObject(interaction, &kForceDriverAssociation, forceDriver,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (D3TPopHookInstalled) {
        D3TPopState *state = objc_getAssociatedObject(forceDriver, &kPopStateAssociation);
        if (!state) state = [[D3TPopState alloc] init];
        state.interaction = interaction;
        state.tracedHighForce = NO;
        state.requestedPeek = NO;
        state.historicalRecognizer = nil;
        objc_setAssociatedObject(forceDriver, &kPopStateAssociation, state,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    NSMutableArray *drivers = [NSMutableArray arrayWithObject:forceDriver];
    BOOL fallback = D3TSettings.hapticTouchFallback;
    BOOL retainedLongPress = NO;
    for (id driver in baselineDrivers) {
        if (driver == forceDriver) continue;
        if (longPressClass && [driver isKindOfClass:longPressClass]) {
            if (!fallback) continue;
            retainedLongPress = YES;
        }
        [drivers addObject:driver];
    }
    if (fallback && !retainedLongPress && longPressClass) {
        id longPress = [[longPressClass alloc] init];
        if (longPress) [drivers addObject:longPress];
    }
    ((void (*)(id, SEL, id))objc_msgSend)(interaction, setDrivers, drivers);
    objc_setAssociatedObject(interaction, &kOriginalDriversAssociation, originalDrivers,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(interaction, &kOriginalAllDriversAssociation, baselineDrivers,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    id installedOverride = ((id (*)(id, SEL))objc_msgSend)(presentation, overrideDrivers);
    objc_setAssociatedObject(interaction, &kOwnedDriversAssociation, installedOverride,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (D3TSettings.diagnosticLogging) {
        NSMutableArray<NSString *> *names = [NSMutableArray arrayWithCapacity:drivers.count];
        for (id driver in drivers) [names addObject:NSStringFromClass([driver class])];
        NSLog(@"D3T_DRIVER attach bundle=%@ view=%@ fallback=%d drivers=%@",
              NSBundle.mainBundle.bundleIdentifier,
              NSStringFromClass([interaction.view class]), fallback, names);
    }
}

static void D3TRestoreOriginalDrivers(UIContextMenuInteraction *interaction) {
    id originalDrivers = objc_getAssociatedObject(interaction, &kOriginalDriversAssociation);
    if (!originalDrivers) return;
    id forceDriver = objc_getAssociatedObject(interaction, &kForceDriverAssociation);
    if (forceDriver) objc_setAssociatedObject(forceDriver, &kPopStateAssociation, nil,
                                               OBJC_ASSOCIATION_ASSIGN);
    SEL setDrivers = NSSelectorFromString(@"setDrivers:");
    if (![interaction respondsToSelector:setDrivers]) return;
    Ivar presentationIvar = class_getInstanceVariable([interaction class], "_presentationInteraction");
    id presentation = presentationIvar ? object_getIvar(interaction, presentationIvar) : nil;
    SEL overrideDrivers = NSSelectorFromString(@"overrideDrivers");
    id currentOverride = [presentation respondsToSelector:overrideDrivers]
        ? ((id (*)(id, SEL))objc_msgSend)(presentation, overrideDrivers) : nil;
    id ownedDrivers = objc_getAssociatedObject(interaction, &kOwnedDriversAssociation);
    if (ownedDrivers && currentOverride == ownedDrivers) {
        id restored = originalDrivers == NSNull.null ? nil : originalDrivers;
        ((void (*)(id, SEL, id))objc_msgSend)(interaction, setDrivers, restored);
        if (D3TSettings.diagnosticLogging) {
            NSLog(@"D3T_DRIVER restore bundle=%@ view=%@ originalOverride=%d",
                  NSBundle.mainBundle.bundleIdentifier,
                  NSStringFromClass([interaction.view class]), restored != nil);
        }
    }
    objc_setAssociatedObject(interaction, &kOriginalDriversAssociation, nil,
                             OBJC_ASSOCIATION_ASSIGN);
    objc_setAssociatedObject(interaction, &kOriginalAllDriversAssociation, nil,
                             OBJC_ASSOCIATION_ASSIGN);
    objc_setAssociatedObject(interaction, &kOwnedDriversAssociation, nil,
                             OBJC_ASSOCIATION_ASSIGN);
    objc_setAssociatedObject(interaction, &kForceDriverAssociation, nil,
                             OBJC_ASSOCIATION_ASSIGN);
}

%group NativeClassifierSensitivity

%hook _UIForceLevelClassifier

- (id)init {
    id classifier = %orig;
    D3TTrackNativeClassifier(classifier);
    return classifier;
}

- (void)_accessibilityForceSensitivityChanged:(id)notification {
    %orig(notification);
    D3TApplyNativeClassifierSensitivity(self);
}

%end

%end

%group NativePreviewSensitivity

%hook _UIPreviewInteractionStateRecognizer

- (double)_currentTouchForceMultiplier {
    if (!D3TSensitivityEnabledForCurrentProcess()) return %orig;
    return D3TSensitivityMultiplier(D3TSettings.sensitivity);
}

%end

%end

%group ExperimentalPop

%hook _UIForceClickInteractionDriver

- (double)touchForce {
    double force = %orig;
    if (!D3TScaleForceEnabled || D3TReadingUnscaledDriverForce) return force;
    return D3TScaleForce(force, D3TSettings.sensitivity);
}

- (void)_handleGestureRecognizer:(UIGestureRecognizer *)recognizer {
    %orig;
    if (!D3TPopEnabled) return;
    id forceDriver = self;
    D3TPopState *state = objc_getAssociatedObject(forceDriver, &kPopStateAssociation);
    if (!state) {
        SEL delegateSelector = @selector(delegate);
        Class clickInteractionClass = NSClassFromString(@"_UIClickPresentationInteraction");
        id driverDelegate = [forceDriver respondsToSelector:delegateSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(forceDriver, delegateSelector) : nil;
        if (clickInteractionClass && [driverDelegate isKindOfClass:clickInteractionClass] &&
            [driverDelegate respondsToSelector:delegateSelector]) {
            id owner = ((id (*)(id, SEL))objc_msgSend)(driverDelegate, delegateSelector);
            if ([owner isKindOfClass:UIContextMenuInteraction.class] &&
                D3TShouldApplyToView(((UIContextMenuInteraction *)owner).view)) {
                state = [[D3TPopState alloc] init];
                state.interaction = (UIContextMenuInteraction *)owner;
                objc_setAssociatedObject(forceDriver, &kPopStateAssociation, state,
                                         OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            }
        }
    }
    if (!state) return;
    UIGestureRecognizerState gestureState = recognizer.state;
    if (gestureState == UIGestureRecognizerStateEnded ||
        gestureState == UIGestureRecognizerStateCancelled ||
        gestureState == UIGestureRecognizerStateFailed) {
        state.tracedHighForce = NO;
        state.requestedPeek = NO;
        state.historicalRecognizer = nil;
        return;
    }
    SEL forceSelector = NSSelectorFromString(@"touchForce");
    if (![forceDriver respondsToSelector:forceSelector]) return;
    BOOL previousRawRead = D3TReadingUnscaledDriverForce;
    D3TReadingUnscaledDriverForce = YES;
    double force = ((double (*)(id, SEL))objc_msgSend)(forceDriver, forceSelector);
    D3TReadingUnscaledDriverForce = previousRawRead;
    if (!state.historicalRecognizer) {
        Class historicalClass = NSClassFromString(@"_UIPreviewInteractionStateRecognizer");
        SEL evaluateSelector = NSSelectorFromString(@"evaluateWithTouchForce:atTimestamp:withCentroidAtLocation:");
        SEL stateSelector = NSSelectorFromString(@"currentState");
        if (historicalClass && class_getInstanceMethod(historicalClass, evaluateSelector) &&
            class_getInstanceMethod(historicalClass, stateSelector)) {
            state.historicalRecognizer = [[historicalClass alloc] init];
        }
    }
    id historical = state.historicalRecognizer;
    SEL evaluateSelector = NSSelectorFromString(@"evaluateWithTouchForce:atTimestamp:withCentroidAtLocation:");
    SEL stateSelector = NSSelectorFromString(@"currentState");
    if (!historical || ![historical respondsToSelector:evaluateSelector] ||
        ![historical respondsToSelector:stateSelector]) return;
    CGPoint location = [recognizer locationInView:state.interaction.view];
    double timestamp = NSProcessInfo.processInfo.systemUptime;
    ((void (*)(id, SEL, double, double, CGPoint))objc_msgSend)(historical,
        evaluateSelector, force, timestamp, location);
    NSInteger forceStage = ((NSInteger (*)(id, SEL))objc_msgSend)(historical, stateSelector);

    id action = nil;
    id presentation = nil;
    BOOL hasPresented = D3TFindPresentedPreviewAction(state.interaction, &action, &presentation);
    if (hasPresented) {
        state.requestedPeek = YES;
        D3TEvaluatePresentedPop(state.interaction, presentation, action,
                                force, 0.0, timestamp, location,
                                state.historicalRecognizer, @"driver");
        return;
    }

    if (forceStage >= 2 && !state.requestedPeek) {
        UIContextMenuInteraction *peekInteraction = state.interaction;
        Ivar presentationIvar = class_getInstanceVariable([peekInteraction class], "_presentationInteraction");
        id clickPresentation = presentationIvar ? object_getIvar(peekInteraction, presentationIvar) : nil;
        SEL presentSelector = NSSelectorFromString(@"_performPreviewPresentation");
        if ([clickPresentation respondsToSelector:presentSelector]) {
            state.requestedPeek = YES;
            __weak UIContextMenuInteraction *weakPeekInteraction = peekInteraction;
            dispatch_async(dispatch_get_main_queue(), ^{
                UIContextMenuInteraction *liveInteraction = weakPeekInteraction;
                if (!liveInteraction || !D3TPopEnabled) return;
                Ivar liveIvar = class_getInstanceVariable([liveInteraction class], "_presentationInteraction");
                id livePresentation = liveIvar ? object_getIvar(liveInteraction, liveIvar) : nil;
                if ([livePresentation respondsToSelector:presentSelector])
                    ((void (*)(id, SEL))objc_msgSend)(livePresentation, presentSelector);
            });
        }
    }
    if (forceStage >= 3 && !state.tracedHighForce &&
        D3TSettings.diagnosticLogging) {
        state.tracedHighForce = YES;
        UIContextMenuInteraction *probe = state.interaction;
        SEL presentationsSelector = NSSelectorFromString(@"presentationsByIdentifier");
        id presentations = [probe respondsToSelector:presentationsSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(probe, presentationsSelector) : nil;
        NSLog(@"D3T_POP threshold_unpresented force=%.3f state=%ld interaction=%d appearance=%ld presentations=%lu",
              force, (long)gestureState, probe != nil, (long)probe.menuAppearance,
              (unsigned long)[presentations count]);
        D3TTracePopCandidates(probe, @"driver-unpresented", force);
    }
}

%end

%end

static BOOL D3TResolveHandoffContext(UIGestureRecognizer *recognizer,
                                     id *uiControllerOut,
                                     id *presentationOut,
                                     UIContextMenuInteraction **interactionOut) {
    SEL delegateSelector = @selector(delegate);
    if (![recognizer respondsToSelector:delegateSelector]) return NO;
    id uiController = ((id (*)(id, SEL))objc_msgSend)(recognizer, delegateSelector);
    Class uiControllerClass = NSClassFromString(@"_UIContextMenuUIController");
    if (!uiControllerClass || ![uiController isKindOfClass:uiControllerClass]) return NO;
    if (![uiController respondsToSelector:delegateSelector]) return NO;
    id presentation = ((id (*)(id, SEL))objc_msgSend)(uiController, delegateSelector);
    Class presentationClass = NSClassFromString(@"_UIContextMenuPresentation");
    if (!presentationClass || ![presentation isKindOfClass:presentationClass]) return NO;
    if (![presentation respondsToSelector:delegateSelector]) return NO;
    id interaction = ((id (*)(id, SEL))objc_msgSend)(presentation, delegateSelector);
    if (![interaction isKindOfClass:UIContextMenuInteraction.class]) return NO;
    if (uiControllerOut) *uiControllerOut = uiController;
    if (presentationOut) *presentationOut = presentation;
    if (interactionOut) *interactionOut = (UIContextMenuInteraction *)interaction;
    return YES;
}

static void D3THandleHandoffTouches(UIGestureRecognizer *recognizer, NSSet<UITouch *> *touches) {
    if (!D3TPopEnabled || touches.count != 1) return;
    id uiController = nil;
    id presentation = nil;
    UIContextMenuInteraction *interaction = nil;
    if (!D3TResolveHandoffContext(recognizer, &uiController, &presentation, &interaction)) return;
    id action = nil;
    if (!D3TValidatePresentationForPop(interaction, presentation, &action)) return;

    UITouch *touch = touches.anyObject;
    if (!touch || touch.maximumPossibleForce <= 0.0) return;
    double force = touch.force;
    if (force <= 0.0) return;

    double timestamp = NSProcessInfo.processInfo.systemUptime;
    D3TPresentationPopState *presState =
        D3TPresentationPopStateFor(presentation, interaction.view, timestamp);
    if (presState.committed || presState.enteredMenu) return;

    SEL menuViewSelector = NSSelectorFromString(@"menuView");
    id menuViewObj = [uiController respondsToSelector:menuViewSelector]
        ? ((id (*)(id, SEL))objc_msgSend)(uiController, menuViewSelector) : nil;
    if ([menuViewObj isKindOfClass:UIView.class]) {
        UIView *menuView = (UIView *)menuViewObj;
        BOOL scrubState = recognizer.state == UIGestureRecognizerStateBegan ||
            recognizer.state == UIGestureRecognizerStateChanged;
        if (scrubState && !menuView.hidden && menuView.window &&
            CGRectContainsPoint(menuView.bounds, [touch locationInView:menuView])) {
            presState.enteredMenu = YES;
            return;
        }
    }
    D3TEvaluatePresentedPop(interaction, presentation, action, force,
                            touch.maximumPossibleForce, timestamp,
                            [touch locationInView:interaction.view], nil, @"handoff");
}

%group ExperimentalPopHandoff

%hook _UIContextMenuActionScrubbingHandoffGestureRecognizer

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    D3THandleHandoffTouches((UIGestureRecognizer *)self, touches);
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    D3THandleHandoffTouches((UIGestureRecognizer *)self, touches);
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    id presentation = nil;
    if (!D3TResolveHandoffContext((UIGestureRecognizer *)self, nil, &presentation, nil)) return;
    D3TPresentationPopState *presState =
        objc_getAssociatedObject(presentation, &kPresentationPopStateAssociation);
    if (presState)
        objc_setAssociatedObject(presentation, &kPresentationPopStateAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    %orig;
    id presentation = nil;
    if (!D3TResolveHandoffContext((UIGestureRecognizer *)self, nil, &presentation, nil)) return;
    D3TPresentationPopState *presState =
        objc_getAssociatedObject(presentation, &kPresentationPopStateAssociation);
    if (presState)
        objc_setAssociatedObject(presentation, &kPresentationPopStateAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
}

%end

%end

static void D3TRefreshInteraction(UIContextMenuInteraction *interaction) {
    UIView *view = interaction.view;
    if (D3TShouldApplyToView(view)) D3TUseNativeForceDriver(interaction);
    else D3TRestoreOriginalDrivers(interaction);
}

%group NativeForceMenu

%hook UIContextMenuInteraction

- (void)didMoveToView:(UIView *)view {
    %orig;
    if (view) [D3TTrackedInteractions addObject:self];
    else [D3TTrackedInteractions removeObject:self];
    D3TRefreshInteraction(self);
}

%end

%end

%group NativeKeyboardForce

%hook _UIKeyboardTextSelectionGestureController

- (BOOL)shouldAddForceGesture {
    if (D3TSettings.diagnosticLogging) NSLog(@"D3T_KB shouldAddForceGesture");
    D3TKeyboardTrace(@"shouldAddForceGesture called");
    if (D3TSettings.enabled && D3TSettings.keyboardTrackpadEnabled) return YES;
    return %orig;
}

- (BOOL)_longPressAllowedForView:(UIView *)view {
    if (D3TInstallingKeyboardForceOnly) return NO;
    return %orig;
}

- (id)addLongPressTextSelectionInteractionsToView:(UIView *)view {
    if (D3TSettings.diagnosticLogging)
        NSLog(@"D3T_KB addLongPress view=%@", NSStringFromClass(view.class));
    D3TKeyboardTrace([NSString stringWithFormat:@"addLongPress view=%@", NSStringFromClass(view.class)]);
    if (!D3TSettings.enabled || !D3TSettings.keyboardTrackpadEnabled) return %orig;
    BOOL pressureOnly = !D3TSettings.hapticTouchFallback;
    if (!view) return pressureOnly ? nil : %orig;
    SEL supportsForce = NSSelectorFromString(@"shouldAddForceGesture");
    SEL addForce = NSSelectorFromString(@"addOneFingerTextSelectionInteractionsToView:");
    id controller = self;
    if (![controller respondsToSelector:supportsForce] ||
        !((BOOL (*)(id, SEL))objc_msgSend)(controller, supportsForce) ||
        ![controller respondsToSelector:addForce]) return pressureOnly ? nil : %orig;
    D3TInstallingKeyboardForceOnly = YES;
    id interaction = ((id (*)(id, SEL, id))objc_msgSend)(controller, addForce, view);
    D3TInstallingKeyboardForceOnly = NO;
    D3TKeyboardTrace([NSString stringWithFormat:@"forceInstall result=%@ interactions=%@ gestures=%@",
        NSStringFromClass([interaction class]), [view.interactions valueForKey:@"class"],
        [view.gestureRecognizers valueForKey:@"class"]]);
    return interaction ?: (pressureOnly ? nil : %orig);
}

%end

%hook UIKeyboardLayoutStar

- (void)setTrackpadMode:(BOOL)enabled animated:(BOOL)animated {
    if (D3TSettings.diagnosticLogging)
        NSLog(@"D3T_KB setTrackpadMode enabled=%d", enabled);
    D3TKeyboardTrace([NSString stringWithFormat:@"setTrackpadMode enabled=%d animated=%d", enabled, animated]);
    %orig;
}

%end

%hook _UIKeyboardTextSelectionInteraction

- (void)longPressGestureWithState:(NSInteger)gestureState
                 withTranslation:(CGPoint)translation touchCount:(NSUInteger)count {
    if (D3TSettings.enabled && D3TSettings.keyboardTrackpadEnabled &&
        !D3TSettings.hapticTouchFallback) {
        if (D3TSettings.diagnosticLogging &&
            gestureState == UIGestureRecognizerStateBegan)
            NSLog(@"D3T_KB suppressed remote duration activation bundle=%@",
                  NSBundle.mainBundle.bundleIdentifier);
        return;
    }
    %orig;
}

- (void)panningGesture:(UIGestureRecognizer *)recognizer {
    SEL longPressOnlySelector = NSSelectorFromString(@"longPressOnly");
    BOOL isDurationRecognizer =
        [recognizer respondsToSelector:longPressOnlySelector] &&
        ((BOOL (*)(id, SEL))objc_msgSend)(recognizer, longPressOnlySelector);
    if (isDurationRecognizer &&
        D3TSettings.enabled && D3TSettings.keyboardTrackpadEnabled &&
        !D3TSettings.hapticTouchFallback) {
        if (D3TSettings.diagnosticLogging &&
            recognizer.state == UIGestureRecognizerStateBegan)
            NSLog(@"D3T_KB suppressed 0.375s trackpad activation bundle=%@ recognizer=%@",
                  NSBundle.mainBundle.bundleIdentifier, NSStringFromClass(recognizer.class));
        return;
    }
    %orig;
}

- (void)oneFingerForcePress:(UIGestureRecognizer *)recognizer {
    objc_setAssociatedObject(self, &kKeyboardForceActiveAssociation, @YES,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (D3TSettings.diagnosticLogging &&
        recognizer.state == UIGestureRecognizerStateBegan)
        NSLog(@"D3T_KB force began bundle=%@ recognizer=%@",
              NSBundle.mainBundle.bundleIdentifier, NSStringFromClass(recognizer.class));
    %orig;
    UIGestureRecognizerState state = recognizer.state;
    if (state == UIGestureRecognizerStateEnded ||
        state == UIGestureRecognizerStateCancelled ||
        state == UIGestureRecognizerStateFailed) {
        objc_setAssociatedObject(self, &kKeyboardForceActiveAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
    }
}

- (void)oneFingerForcePan:(UIGestureRecognizer *)recognizer {
    BOOL pressureActivated =
        [objc_getAssociatedObject(self, &kKeyboardForceActiveAssociation) boolValue];
    BOOL pressureOnly = D3TSettings.enabled && D3TSettings.keyboardTrackpadEnabled &&
        !D3TSettings.hapticTouchFallback;
    UIGestureRecognizerState state = recognizer.state;
    if (pressureOnly && !pressureActivated) {
        if (D3TSettings.diagnosticLogging &&
            state == UIGestureRecognizerStateBegan)
            NSLog(@"D3T_KB suppressed pre-force pan bundle=%@",
                  NSBundle.mainBundle.bundleIdentifier);
        return;
    }
    %orig;
    if (state == UIGestureRecognizerStateEnded ||
        state == UIGestureRecognizerStateCancelled ||
        state == UIGestureRecognizerStateFailed) {
        objc_setAssociatedObject(self, &kKeyboardForceActiveAssociation, nil,
                                 OBJC_ASSOCIATION_ASSIGN);
    }
}

- (void)_configureLongPressRecognizer:(UIGestureRecognizer *)recognizer {
    %orig;
    if (D3TSettings.diagnosticLogging)
        NSLog(@"D3T_KB configured duration gesture=%@ bundle=%@",
              NSStringFromClass(recognizer.class), NSBundle.mainBundle.bundleIdentifier);
}

- (void)_configureOneFingerForcePressRecognizer:(UIGestureRecognizer *)recognizer {
    %orig;
    if (D3TSettings.diagnosticLogging)
        NSLog(@"D3T_KB configured force gesture=%@ bundle=%@",
              NSStringFromClass(recognizer.class), NSBundle.mainBundle.bundleIdentifier);
}

%end

%end

%group ControlCenterModuleForce

%hook CCUIContentModuleContainerViewController

- (NSUInteger)activationStyleForClickPresentationInteraction:(id)interaction {
    NSUInteger style = 0;
    if (D3TShouldUseSystemForce(D3TSettings.controlCenterEnabled,
                                D3TInteractionView(interaction)) &&
        D3TSystemActivationStyle(D3TSystemFeatureControlCenter, &style)) {
        if (D3TSettings.diagnosticLogging)
            NSLog(@"D3T_SYSTEM Control Center force activation view=%@",
                  NSStringFromClass([interaction view].class));
        return style;
    }
    return %orig;
}

%end

%end

%group ControlCenterDetailForce

%hook CCUIContentModuleDetailClickPresentationInteractionManager

- (NSUInteger)activationStyleForClickPresentationInteraction:(id)interaction {
    NSUInteger style = 0;
    if (D3TShouldUseSystemForce(D3TSettings.controlCenterEnabled,
                                D3TInteractionView(interaction)) &&
        D3TSystemActivationStyle(D3TSystemFeatureControlCenter, &style)) {
        if (D3TSettings.diagnosticLogging)
            NSLog(@"D3T_SYSTEM Control Center detail force activation view=%@",
                  NSStringFromClass([interaction view].class));
        return style;
    }
    return %orig;
}

%end

%end

%group NotificationForce

%hook PLClickPresentationInteractionManager

- (NSUInteger)activationStyleForClickPresentationInteraction:(id)interaction {
    NSUInteger style = 0;
    if (D3TShouldUseSystemForce(D3TSettings.notificationsEnabled,
                                D3TInteractionView(interaction)) &&
        D3TSystemActivationStyle(D3TSystemFeatureNotification, &style)) {
        if (D3TSettings.diagnosticLogging)
            NSLog(@"D3T_SYSTEM notification force activation view=%@",
                  NSStringFromClass([interaction view].class));
        return style;
    }
    return %orig;
}

%end

%end

%group LockScreenForce

%hook CSProminentButtonControl

- (NSUInteger)_clickInteractionDefaultDriverType:(id)interaction {
    UIView *control = [(id)self isKindOfClass:UIView.class] ? (UIView *)self : nil;
    NSUInteger style = 0;
    if (D3TShouldUseSystemForce(D3TSettings.lockScreenEnabled, control) &&
        D3TSystemActivationStyle(D3TSystemFeatureLockScreen, &style)) {
        if (D3TSettings.diagnosticLogging) {
            NSString *message = [NSString stringWithFormat:
                @"Lock Screen force driver control=%@ interaction=%@",
                NSStringFromClass([(id)self class]),
                NSStringFromClass([(id)interaction class])];
            NSLog(@"D3T_SYSTEM %@", message);
            D3TPopTrace(message);
        }
        return style;
    }
    return %orig;
}

%end

%end

%ctor {
    if (!D3TSupportsCurrentDevice()) return;
    D3TBundleIdentifier = [NSBundle.mainBundle.bundleIdentifier copy];
    CFPreferencesAppSynchronize(CFSTR("org.restore3dtouch.preferences"));
    D3TReloadPreferences();
    D3TScaleForceEnabled = D3TEnabledForCurrentProcess();
    D3TTrackedInteractions = [NSHashTable weakObjectsHashTable];
    D3TForceClassifiers = [NSHashTable weakObjectsHashTable];
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        D3TPreferencesChangedCallback,
        CFSTR("org.restore3dtouch.preferences/changed"),
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately);
    D3TApplicationActiveObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:UIApplicationDidBecomeActiveNotification
                  object:nil
                   queue:NSOperationQueue.mainQueue
              usingBlock:^(__unused NSNotification *notification) {
        // Preferences are changed in Settings while this app is inactive.
        // Refresh only on return, when no menu touch is in flight.
        CFPreferencesAppSynchronize(CFSTR("org.restore3dtouch.preferences"));
        D3TReloadPreferences();
        D3TScaleForceEnabled = D3TEnabledForCurrentProcess();
        D3TRefreshNativeClassifiers();
        BOOL enabled = D3TEnabledForCurrentProcess();
        BOOL fallback = D3TSettings.hapticTouchFallback;
        BOOL popEnabled = D3TShouldEnablePop();
        if (D3THasPreviousSettings && enabled == D3TLastEnabled &&
            fallback == D3TLastFallback && popEnabled == D3TPopEnabled) return;
        D3THasPreviousSettings = YES;
        D3TLastEnabled = enabled;
        D3TLastFallback = fallback;
        D3TPopEnabled = popEnabled;
        for (UIContextMenuInteraction *interaction in D3TTrackedInteractions.allObjects) {
            D3TRefreshInteraction(interaction);
        }
    }];
    Class interactionClass = NSClassFromString(@"UIContextMenuInteraction");
    Class forceDriverClass = NSClassFromString(@"_UIForceClickInteractionDriver");
    Class classifierClass = NSClassFromString(@"_UIForceLevelClassifier");
    if (class_getInstanceMethod(classifierClass, @selector(init)) &&
        class_getInstanceMethod(classifierClass,
            NSSelectorFromString(@"_accessibilityForceSensitivityChanged:")) &&
        class_getInstanceMethod(classifierClass,
            NSSelectorFromString(@"setCurrentTouchForceMultiplier:"))) {
        %init(NativeClassifierSensitivity);
    }
    Class previewRecognizerClass =
        NSClassFromString(@"_UIPreviewInteractionStateRecognizer");
    if (class_getInstanceMethod(previewRecognizerClass,
            NSSelectorFromString(@"_currentTouchForceMultiplier"))) {
        %init(NativePreviewSensitivity);
    }
    BOOL menuDriverAvailable = interactionClass && forceDriverClass &&
        class_getInstanceMethod(interactionClass, NSSelectorFromString(@"didMoveToView:")) &&
        class_getInstanceMethod(interactionClass, NSSelectorFromString(@"setDrivers:"));
    if (menuDriverAvailable) %init(NativeForceMenu);
    Class keyboardClass = NSClassFromString(@"_UIKeyboardTextSelectionGestureController");
    Class keyboardInteractionClass = NSClassFromString(@"_UIKeyboardTextSelectionInteraction");
    Class keyboardLayoutClass = NSClassFromString(@"UIKeyboardLayoutStar");
    if (class_getInstanceMethod(keyboardClass, NSSelectorFromString(@"shouldAddForceGesture")) &&
        class_getInstanceMethod(keyboardClass, NSSelectorFromString(@"_longPressAllowedForView:")) &&
        class_getInstanceMethod(keyboardClass,
            NSSelectorFromString(@"addLongPressTextSelectionInteractionsToView:")) &&
        class_getInstanceMethod(keyboardClass,
            NSSelectorFromString(@"addOneFingerTextSelectionInteractionsToView:")) &&
        class_getInstanceMethod(keyboardLayoutClass,
            NSSelectorFromString(@"setTrackpadMode:animated:")) &&
        class_getInstanceMethod(keyboardInteractionClass,
            NSSelectorFromString(@"longPressGestureWithState:withTranslation:touchCount:")) &&
        class_getInstanceMethod(keyboardInteractionClass, NSSelectorFromString(@"panningGesture:")) &&
        class_getInstanceMethod(keyboardInteractionClass,
            NSSelectorFromString(@"oneFingerForcePress:")) &&
        class_getInstanceMethod(keyboardInteractionClass,
            NSSelectorFromString(@"oneFingerForcePan:")) &&
        class_getInstanceMethod(keyboardInteractionClass,
            NSSelectorFromString(@"_configureLongPressRecognizer:")) &&
        class_getInstanceMethod(keyboardInteractionClass,
            NSSelectorFromString(@"_configureOneFingerForcePressRecognizer:"))) {
        %init(NativeKeyboardForce);
        if (D3TSettings.diagnosticLogging)
            NSLog(@"D3T_KB hook installed bundle=%@", NSBundle.mainBundle.bundleIdentifier);
    }
    if (menuDriverAvailable &&
        class_getInstanceMethod(forceDriverClass, NSSelectorFromString(@"touchForce")) &&
        class_getInstanceMethod(forceDriverClass, NSSelectorFromString(@"_handleGestureRecognizer:"))) {
        D3TPopHookInstalled = YES;
        D3TPopEnabled = D3TShouldEnablePop();
        %init(ExperimentalPop);
        Class handoffClass =
            NSClassFromString(@"_UIContextMenuActionScrubbingHandoffGestureRecognizer");
        if (class_getInstanceMethod(handoffClass, @selector(touchesBegan:withEvent:)) &&
            class_getInstanceMethod(handoffClass, @selector(touchesMoved:withEvent:)) &&
            class_getInstanceMethod(handoffClass, @selector(touchesEnded:withEvent:)) &&
            class_getInstanceMethod(handoffClass, @selector(touchesCancelled:withEvent:))) {
            %init(ExperimentalPopHandoff);
        }
    }
    Class controlCenterClass = NSClassFromString(@"CCUIContentModuleContainerViewController");
    if (class_getInstanceMethod(controlCenterClass,
            NSSelectorFromString(@"activationStyleForClickPresentationInteraction:"))) {
        %init(ControlCenterModuleForce);
    }
    Class controlCenterDetailClass =
        NSClassFromString(@"CCUIContentModuleDetailClickPresentationInteractionManager");
    if (class_getInstanceMethod(controlCenterDetailClass,
            NSSelectorFromString(@"activationStyleForClickPresentationInteraction:"))) {
        %init(ControlCenterDetailForce);
    }
    Class notificationClass = NSClassFromString(@"PLClickPresentationInteractionManager");
    if (class_getInstanceMethod(notificationClass,
            NSSelectorFromString(@"activationStyleForClickPresentationInteraction:"))) {
        %init(NotificationForce);
    }
    Class lockScreenControlClass = NSClassFromString(@"CSProminentButtonControl");
    if (class_getInstanceMethod(lockScreenControlClass,
            NSSelectorFromString(@"_clickInteractionDefaultDriverType:"))) {
        %init(LockScreenForce);
    }
}
