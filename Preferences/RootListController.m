#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

#include "../Core/Preferences.h"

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
    const CFStringRef keys[] = {
        D3TKeyEnabled, D3TKeySensitivity, D3TKeyMenusEnabled, D3TKeyHapticTouchFallback,
        D3TKeyHomeScreenEnabled, D3TKeyExcludedApplications, D3TKeyDiagnosticLogging,
        D3TKeyNativeHapticsEnabled, D3TKeyKeyboardTrackpadEnabled,
        D3TKeyControlCenterEnabled, D3TKeyNotificationsEnabled, D3TKeyLockScreenEnabled,
        D3TKeyDiagnosticEnabled, D3TLegacyKeyUIKitMenusEnabled, D3TLegacyKeyPeekPopEnabled,
        D3TLegacyKeySafariOnly,
    };
    for (size_t index = 0; index < sizeof(keys) / sizeof(keys[0]); index++)
        CFPreferencesSetAppValue(keys[index], NULL, D3TPreferencesDomain);
    CFPreferencesAppSynchronize(D3TPreferencesDomain);
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        D3TPreferencesChangedNotification, NULL, NULL, true);
    [self reloadSpecifiers];
}

@end
