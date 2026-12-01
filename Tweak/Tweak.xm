#import <CoreFoundation/CoreFoundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <sys/sysctl.h>

#include <string.h>

static char kForceDriverAssociation;
static char kOriginalDriversAssociation;
static char kOriginalAllDriversAssociation;
static char kOwnedDriversAssociation;
static NSHashTable<UIContextMenuInteraction *> *D3TTrackedInteractions;
static id D3TApplicationActiveObserver;
static BOOL D3TLastEnabled;
static BOOL D3TLastFallback;
static BOOL D3THasPreviousSettings;

static BOOL D3TReadSystemString(const char *key, char *buffer, size_t capacity) {
    size_t length = capacity;
    return sysctlbyname(key, buffer, &length, NULL, 0) == 0 && length > 0 &&
           length <= capacity;
}

static BOOL D3TSupportsCurrentBuild(void) {
    char model[64] = {0};
    char build[64] = {0};
    return D3TReadSystemString("hw.machine", model, sizeof(model)) &&
           D3TReadSystemString("kern.osversion", build, sizeof(build)) &&
           strcmp(model, "iPhone11,6") == 0 && strcmp(build, "22H20") == 0;
}

static BOOL D3TPreference(CFStringRef key, BOOL defaultValue) {
    CFPropertyListRef value = CFPreferencesCopyAppValue(key, CFSTR("org.restore3dtouch.preferences"));
    if (!value) return defaultValue;
    BOOL result = CFGetTypeID(value) == CFBooleanGetTypeID()
        ? CFBooleanGetValue((CFBooleanRef)value) : defaultValue;
    CFRelease(value);
    return result;
}

static BOOL D3TEnabledForCurrentProcess(void) {
    if (!D3TPreference(CFSTR("Enabled"), NO)) return NO;
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier;
    if ([bundleID isEqualToString:@"com.apple.springboard"]) {
        return D3TPreference(CFSTR("HomeScreenEnabled"), NO);
    }
    if ([bundleID isEqualToString:@"org.restore3dtouch.pressurediagnostic"]) {
        return D3TPreference(CFSTR("DiagnosticEnabled"), NO);
    }
    if (!bundleID || !D3TPreference(CFSTR("UIKitMenusEnabled"), NO)) return NO;
    if (D3TPreference(CFSTR("SafariOnly"), YES) &&
        ![bundleID isEqualToString:@"com.apple.mobilesafari"]) return NO;
    return YES;
}

static BOOL D3TShouldApplyToView(UIView *view) {
    if (!view || !D3TEnabledForCurrentProcess()) return NO;
    if ([NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.springboard"]) {
        Class iconViewClass = NSClassFromString(@"SBIconView");
        return iconViewClass && [view isKindOfClass:iconViewClass];
    }
    return YES;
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

    NSMutableArray *drivers = [NSMutableArray arrayWithObject:forceDriver];
    BOOL fallback = D3TPreference(CFSTR("HapticTouchFallback"), NO);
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
}

static void D3TRestoreOriginalDrivers(UIContextMenuInteraction *interaction) {
    id originalDrivers = objc_getAssociatedObject(interaction, &kOriginalDriversAssociation);
    if (!originalDrivers) return;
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

%ctor {
    if (!D3TSupportsCurrentBuild()) return;
    Class interactionClass = NSClassFromString(@"UIContextMenuInteraction");
    if (!interactionClass ||
        !class_getInstanceMethod(interactionClass, NSSelectorFromString(@"didMoveToView:")) ||
        !class_getInstanceMethod(interactionClass, NSSelectorFromString(@"setDrivers:")) ||
        !NSClassFromString(@"_UIForceClickInteractionDriver")) return;
    D3TTrackedInteractions = [NSHashTable weakObjectsHashTable];
    D3TApplicationActiveObserver = [NSNotificationCenter.defaultCenter
        addObserverForName:UIApplicationDidBecomeActiveNotification
                  object:nil
                   queue:NSOperationQueue.mainQueue
              usingBlock:^(__unused NSNotification *notification) {
        // Preferences are changed in Settings while this app is inactive.
        // Refresh only on return, when no menu touch is in flight.
        CFPreferencesAppSynchronize(CFSTR("org.restore3dtouch.preferences"));
        BOOL enabled = D3TEnabledForCurrentProcess();
        BOOL fallback = D3TPreference(CFSTR("HapticTouchFallback"), NO);
        if (D3THasPreviousSettings && enabled == D3TLastEnabled &&
            fallback == D3TLastFallback) return;
        D3THasPreviousSettings = YES;
        D3TLastEnabled = enabled;
        D3TLastFallback = fallback;
        for (UIContextMenuInteraction *interaction in D3TTrackedInteractions.allObjects) {
            D3TRefreshInteraction(interaction);
        }
    }];
    %init(NativeForceMenu);
}
