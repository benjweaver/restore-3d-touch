#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSListController.h>
#import <Preferences/PSSpecifier.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>

static CFStringRef const D3TPreferencesDomain = CFSTR("org.restore3dtouch.preferences");
static CFStringRef const D3TExcludedApplicationsKey = CFSTR("ExcludedApplications");
static NSString *const D3TApplicationIdentifierKey = @"D3TApplicationIdentifier";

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

        SEL installedSelector = NSSelectorFromString(@"isInstalled");
        if ([application respondsToSelector:installedSelector] &&
            !((BOOL (*)(id, SEL))objc_msgSend)(application, installedSelector)) return;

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
    [group setProperty:@"Turn on a switch to keep that app's stock context menus. Changes take effect when the app returns to the foreground."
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
    if (CFPreferencesAppSynchronize(D3TPreferencesDomain)) return;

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
