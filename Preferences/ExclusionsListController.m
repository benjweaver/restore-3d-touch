#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>

static CFStringRef const D3TPreferencesDomain = CFSTR("org.restore3dtouch.preferences");
static CFStringRef const D3TExcludedApplicationsKey = CFSTR("ExcludedApplications");
static NSString *const D3TApplicationIdentifierKey = @"D3TApplicationIdentifier";
static CFStringRef const D3TPreferencesChangedNotification =
    CFSTR("org.restore3dtouch.preferences/changed");

static BOOL D3TApplicationTagsContainHidden(id tags) {
    if (![tags conformsToProtocol:@protocol(NSFastEnumeration)]) return NO;
    for (id tag in tags) {
        if ([tag isKindOfClass:NSString.class] &&
            [(NSString *)tag rangeOfString:@"hidden"
                                   options:NSCaseInsensitiveSearch].location != NSNotFound)
            return YES;
    }
    return NO;
}

static BOOL D3TApplicationBoolean(id application, NSString *selectorName) {
    SEL selector = NSSelectorFromString(selectorName);
    return [application respondsToSelector:selector] &&
        ((BOOL (*)(id, SEL))objc_msgSend)(application, selector);
}

// The bundle's minimal Preferences link stub exports PSListController only.
// Resolve PSSpecifier from Settings at runtime without linking another private class.
static PSSpecifier *D3TGroupSpecifier(NSString *name) {
    Class specifierClass = NSClassFromString(@"PSSpecifier");
    SEL selector = NSSelectorFromString(@"groupSpecifierWithName:");
    return [specifierClass respondsToSelector:selector]
        ? ((id (*)(id, SEL, id))objc_msgSend)(specifierClass, selector, name) : nil;
}

static PSSpecifier *D3TSwitchSpecifier(NSString *name, id target) {
    Class specifierClass = NSClassFromString(@"PSSpecifier");
    SEL selector = NSSelectorFromString(@"preferenceSpecifierNamed:target:set:get:detail:cell:edit:");
    if (![specifierClass respondsToSelector:selector]) return nil;
    return ((id (*)(id, SEL, id, id, SEL, SEL, Class, PSCellType, Class))objc_msgSend)(
        specifierClass, selector, name, target, @selector(setExcluded:specifier:),
        @selector(isExcluded:), Nil, PSSwitchCell, Nil);
}

@interface D3TExclusionsListController : PSListController <UISearchResultsUpdating>
@end

@implementation D3TExclusionsListController {
    NSArray<NSDictionary<NSString *, NSString *> *> *_applications;
    NSMutableSet<NSString *> *_excludedIdentifiers;
    NSString *_searchText;
    UISearchController *_searchController;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Excluded Applications";
    _searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    _searchController.searchResultsUpdater = self;
    _searchController.obscuresBackgroundDuringPresentation = NO;
    self.navigationItem.searchController = _searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
}

- (void)loadExclusionsIfNeeded {
    if (_excludedIdentifiers) return;
    _excludedIdentifiers = [NSMutableSet set];
    CFPropertyListRef stored = CFPreferencesCopyAppValue(D3TExcludedApplicationsKey,
                                                         D3TPreferencesDomain);
    if (!stored) return;
    if (CFGetTypeID(stored) == CFArrayGetTypeID()) {
        for (id identifier in (__bridge NSArray *)stored) {
            if ([identifier isKindOfClass:[NSString class]] && [identifier length] > 0) {
                [_excludedIdentifiers addObject:identifier];
            }
        }
    }
    CFRelease(stored);
}

- (void)loadApplicationsIfNeeded {
    if (_applications) return;
    NSMutableDictionary<NSString *, NSDictionary<NSString *, NSString *> *> *byIdentifier =
        [NSMutableDictionary dictionary];
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    SEL defaultWorkspace = NSSelectorFromString(@"defaultWorkspace");
    if (![workspaceClass respondsToSelector:defaultWorkspace]) return;
    id workspace = ((id (*)(id, SEL))objc_msgSend)(workspaceClass, defaultWorkspace);
    if (!workspace) return;

    void (^recordApplication)(id) = ^(id application) {
        SEL identifierSelector = NSSelectorFromString(@"applicationIdentifier");
        if (![application respondsToSelector:identifierSelector]) return;
        id identifier = ((id (*)(id, SEL))objc_msgSend)(application, identifierSelector);
        if (![identifier isKindOfClass:[NSString class]] || [identifier length] == 0) return;
        if ([(NSString *)identifier rangeOfString:@"com.apple.webapp"
                                          options:NSCaseInsensitiveSearch].location != NSNotFound)
            return;

        SEL installedSelector = NSSelectorFromString(@"isInstalled");
        if ([application respondsToSelector:installedSelector] &&
            !((BOOL (*)(id, SEL))objc_msgSend)(application, installedSelector)) return;
        if (D3TApplicationBoolean(application, @"isLaunchProhibited") ||
            D3TApplicationBoolean(application, @"isPlaceholder") ||
            D3TApplicationBoolean(application, @"isRemovedSystemApp")) return;
        SEL tagsSelector = NSSelectorFromString(@"appTags");
        id tags = [application respondsToSelector:tagsSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(application, tagsSelector) : nil;
        SEL recordSelector = NSSelectorFromString(@"correspondingApplicationRecord");
        id record = [application respondsToSelector:recordSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(application, recordSelector) : nil;
        id recordTags = [record respondsToSelector:tagsSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(record, tagsSelector) : nil;
        if (D3TApplicationBoolean(record, @"launchProhibited") ||
            D3TApplicationTagsContainHidden(tags) ||
            D3TApplicationTagsContainHidden(recordTags)) return;
        SEL bundleURLSelector = NSSelectorFromString(@"bundleURL");
        id bundleURL = [application respondsToSelector:bundleURLSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(application, bundleURLSelector) : nil;
        NSBundle *bundle = [bundleURL isKindOfClass:NSURL.class]
            ? [NSBundle bundleWithURL:(NSURL *)bundleURL] : nil;
        if (D3TApplicationTagsContainHidden(
                [bundle objectForInfoDictionaryKey:@"SBAppTags"])) return;

        SEL nameSelector = NSSelectorFromString(@"localizedName");
        id name = [application respondsToSelector:nameSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(application, nameSelector) : nil;
        if (![name isKindOfClass:[NSString class]] || [name length] == 0) name = identifier;
        byIdentifier[identifier] = @{@"name": name, @"identifier": identifier};
    };

    SEL enumerateSelector = NSSelectorFromString(@"enumerateApplicationsOfType:block:");
    if ([workspace respondsToSelector:enumerateSelector]) {
        void (*enumerate)(id, SEL, NSUInteger, id) =
            (void (*)(id, SEL, NSUInteger, id))objc_msgSend;
        enumerate(workspace, enumerateSelector, 0, recordApplication);
        enumerate(workspace, enumerateSelector, 1, recordApplication);
    }
    if (byIdentifier.count == 0) {
        SEL allInstalledSelector = NSSelectorFromString(@"allInstalledApplications");
        if ([workspace respondsToSelector:allInstalledSelector]) {
            id applications = ((id (*)(id, SEL))objc_msgSend)(workspace, allInstalledSelector);
            if ([applications isKindOfClass:[NSArray class]]) {
                for (id application in applications) recordApplication(application);
            }
        }
    }
    if (byIdentifier.count == 0) return;
    _applications = [[byIdentifier allValues] sortedArrayUsingComparator:
        ^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
            NSComparisonResult result = [left[@"name"] localizedStandardCompare:right[@"name"]];
            return result == NSOrderedSame
                ? [left[@"identifier"] compare:right[@"identifier"]] : result;
        }];
}

- (NSArray *)specifiers {
    if (_specifiers) return _specifiers;
    [self loadApplicationsIfNeeded];
    [self loadExclusionsIfNeeded];

    NSMutableArray<PSSpecifier *> *items = [NSMutableArray array];
    PSSpecifier *group = D3TGroupSpecifier(@"Applications");
    if (!group) {
        _specifiers = items;
        return _specifiers;
    }
    [group setProperty:@"Turn on an app to leave its menus and previews unchanged. Changes take effect when the app returns to the foreground."
                forKey:@"footerText"];
    [items addObject:group];

    if (!_applications) {
        [group setProperty:@"The installed app list is unavailable. Saved exclusions are unchanged."
                   forKey:@"footerText"];
    } else {
        for (NSDictionary<NSString *, NSString *> *application in _applications) {
            NSString *name = application[@"name"];
            NSString *identifier = application[@"identifier"];
            if (_searchText.length > 0 &&
                ![name localizedCaseInsensitiveContainsString:_searchText] &&
                ![identifier localizedCaseInsensitiveContainsString:_searchText]) continue;
            PSSpecifier *specifier = D3TSwitchSpecifier(name, self);
            if (!specifier) continue;
            specifier.identifier = identifier;
            [specifier setProperty:identifier forKey:D3TApplicationIdentifierKey];
            [items addObject:specifier];
        }
    }
    _specifiers = items;
    return _specifiers;
}

- (id)isExcluded:(PSSpecifier *)specifier {
    [self loadExclusionsIfNeeded];
    NSString *identifier = [specifier propertyForKey:D3TApplicationIdentifierKey];
    return @([_excludedIdentifiers containsObject:identifier]);
}

- (void)setExcluded:(id)value specifier:(PSSpecifier *)specifier {
    NSString *identifier = [specifier propertyForKey:D3TApplicationIdentifierKey];
    if (![identifier isKindOfClass:[NSString class]] || identifier.length == 0) return;
    [self loadExclusionsIfNeeded];
    BOOL wasExcluded = [_excludedIdentifiers containsObject:identifier];
    if ([value boolValue]) [_excludedIdentifiers addObject:identifier];
    else [_excludedIdentifiers removeObject:identifier];

    NSArray<NSString *> *saved = [[_excludedIdentifiers allObjects] sortedArrayUsingSelector:@selector(compare:)];
    CFPreferencesSetAppValue(D3TExcludedApplicationsKey, (__bridge CFArrayRef)saved,
                             D3TPreferencesDomain);
    if (CFPreferencesAppSynchronize(D3TPreferencesDomain)) {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            D3TPreferencesChangedNotification, NULL, NULL, true);
        return;
    }

    if (wasExcluded) [_excludedIdentifiers addObject:identifier];
    else [_excludedIdentifiers removeObject:identifier];
    [self reloadSpecifier:specifier];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Could Not Save Exclusions"
                                                                   message:@"Try again after reopening Settings."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    _searchText = [searchController.searchBar.text copy];
    _specifiers = nil;
    [self reloadSpecifiers];
}

@end
