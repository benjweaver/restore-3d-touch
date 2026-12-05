#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

@interface D3TRootListController : PSListController
@end

@interface D3TFeaturesListController : PSListController
@end

@interface D3TAdvancedListController : PSListController
@end

@implementation D3TRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

@end

@implementation D3TFeaturesListController

- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Features" target:self];
    return _specifiers;
}

@end

@implementation D3TAdvancedListController

- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Advanced" target:self];
    return _specifiers;
}

- (void)resetDefaults:(PSSpecifier *)specifier {
    (void)specifier;
    CFStringRef domain = CFSTR("org.restore3dtouch.preferences");
    for (NSString *key in @[@"Enabled", @"Sensitivity", @"MenusEnabled",
                           @"HapticTouchFallback", @"HomeScreenEnabled",
                           @"ExcludedApplications", @"DiagnosticLogging",
                           @"NativeHapticsEnabled", @"KeyboardTrackpadEnabled",
                           @"ControlCenterEnabled", @"NotificationsEnabled",
                           @"LockScreenEnabled", @"DiagnosticEnabled",
                           @"UIKitMenusEnabled", @"SafariOnly", @"PeekPopEnabled"]) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, domain);
    }
    CFPreferencesAppSynchronize(domain);
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        CFSTR("org.restore3dtouch.preferences/changed"), NULL, NULL, true);
    [self reloadSpecifiers];
}

@end
