#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>

@interface D3TRootListController : PSListController
@end

@implementation D3TRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)resetDefaults:(PSSpecifier *)specifier {
    (void)specifier;
    CFStringRef domain = CFSTR("org.restore3dtouch.preferences");
    for (NSString *key in @[@"Enabled", @"DiagnosticEnabled", @"HomeScreenEnabled",
                           @"UIKitMenusEnabled", @"SafariOnly", @"HapticTouchFallback"]) {
        CFPreferencesSetAppValue((__bridge CFStringRef)key, NULL, domain);
    }
    CFPreferencesAppSynchronize(domain);
    [self reloadSpecifiers];
}

@end
