#import <CoreFoundation/CoreFoundation.h>
#import <dlfcn.h>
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

// The Excluded Apps page is AltList's app picker. AltList ships only a
// framework, so load it here; Root.plist names its controller by class.
static BOOL D3TLoadAltList(void) {
    if (NSClassFromString(@"ATLApplicationListMultiSelectionController")) return YES;
    static const char *const paths[] = {
        "/var/jb/Library/Frameworks/AltList.framework/AltList",
        "/Library/Frameworks/AltList.framework/AltList",
    };
    for (size_t index = 0; index < sizeof(paths) / sizeof(paths[0]); index++) {
        if (dlopen(paths[index], RTLD_NOW)) break;
    }
    return NSClassFromString(@"ATLApplicationListMultiSelectionController") != nil;
}

- (NSArray *)specifiers {
    if (!_specifiers) {
        // Load AltList first: Settings resolves each row's detail class while
        // building specifiers, so a class loaded afterwards opens a blank page.
        BOOL altListLoaded = D3TLoadAltList();
        NSArray *loaded = [self loadSpecifiersFromPlistName:@"Root" target:self];
        if (!altListLoaded) {
            // Without AltList the link would open nothing; hide it rather than
            // show a broken row. Saved exclusions still apply.
            loaded = [loaded filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:
                ^BOOL(PSSpecifier *specifier, __unused NSDictionary *bindings) {
                    return ![specifier.identifier isEqualToString:@"ExcludedApplications"];
                }]];
        }
        _specifiers = [loaded mutableCopy];
    }
    return _specifiers;
}

// AltList's picker reads and writes through these, so exclusions are saved,
// flushed, and announced exactly as the tweak expects.
- (id)excludedApplications:(PSSpecifier *)specifier {
    (void)specifier;
    id stored = CFBridgingRelease(CFPreferencesCopyAppValue(D3TKeyExcludedApplications,
                                                            D3TPreferencesDomain));
    return [stored isKindOfClass:NSArray.class] ? stored : @[];
}

- (void)setExcludedApplications:(id)value specifier:(PSSpecifier *)specifier {
    (void)specifier;
    NSMutableArray<NSString *> *identifiers = [NSMutableArray array];
    if ([value conformsToProtocol:@protocol(NSFastEnumeration)]) {
        for (id identifier in value) {
            if ([identifier isKindOfClass:NSString.class] && [identifier length] > 0)
                [identifiers addObject:identifier];
        }
    }
    [identifiers sortUsingSelector:@selector(compare:)];
    CFPreferencesSetAppValue(D3TKeyExcludedApplications, (__bridge CFArrayRef)identifiers,
                             D3TPreferencesDomain);
    CFPreferencesAppSynchronize(D3TPreferencesDomain);
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         D3TPreferencesChangedNotification, NULL, NULL, true);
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
