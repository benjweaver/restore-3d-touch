#import <CoreFoundation/CoreFoundation.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <sys/sysctl.h>

#include <string.h>

static char kForceDriverAssociation;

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
    Class forceClass = NSClassFromString(@"_UIForceClickInteractionDriver");
    Class longPressClass = NSClassFromString(@"_UILongPressTimeoutClickInteractionDriver");
    Ivar presentationIvar = class_getInstanceVariable([interaction class], "_presentationInteraction");
    id presentation = presentationIvar ? object_getIvar(interaction, presentationIvar) : nil;
    if (!forceClass || ![interaction respondsToSelector:setDrivers] ||
        ![presentation respondsToSelector:allDrivers]) return;

    id currentDrivers = ((id (*)(id, SEL))objc_msgSend)(presentation, allDrivers);
    if (![currentDrivers isKindOfClass:[NSArray class]]) return;

    id forceDriver = objc_getAssociatedObject(interaction, &kForceDriverAssociation);
    for (id driver in currentDrivers) {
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
    for (id driver in currentDrivers) {
        if (driver == forceDriver) continue;
        if (longPressClass && [driver isMemberOfClass:longPressClass]) {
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
}

%group NativeForceMenu

%hook UIContextMenuInteraction

- (void)didMoveToView:(UIView *)view {
    %orig;
    if (D3TShouldApplyToView(view)) D3TUseNativeForceDriver(self);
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
    %init(NativeForceMenu);
}
