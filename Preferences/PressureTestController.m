#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSViewController.h>
#import <UIKit/UIKit.h>
#import <objc/message.h>

#include "../Core/InteractionPolicy.h"
#include "../Core/Preferences.h"

@interface D3TPressurePad : UIView
@property (nonatomic, copy) void (^sampleHandler)(UITouch *touch, BOOL ended);
@end

@implementation D3TPressurePad

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.multipleTouchEnabled = NO;
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = @"Pressure test area";
        self.backgroundColor = UIColor.secondarySystemBackgroundColor;
        self.layer.cornerRadius = 18.0;
        self.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale;
        self.layer.borderColor = UIColor.separatorColor.CGColor;
    }
    return self;
}

- (void)reportTouches:(NSSet<UITouch *> *)touches ended:(BOOL)ended {
    UITouch *touch = touches.anyObject;
    if (!touch || !self.sampleHandler) return;
    self.sampleHandler(touch, ended);
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesBegan:touches withEvent:event];
    [self reportTouches:touches ended:NO];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesMoved:touches withEvent:event];
    [self reportTouches:touches ended:NO];
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesEnded:touches withEvent:event];
    [self reportTouches:touches ended:YES];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [super touchesCancelled:touches withEvent:event];
    [self reportTouches:touches ended:YES];
}

@end

// An original landscape for the Peek and Pop test: a sky, a soft sun, and
// layered hills. It is drawn here so no third-party artwork ships with the tweak.
static UIImage *D3TSampleImage(CGSize size) {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *rendererContext) {
        CGContextRef context = rendererContext.CGContext;
        CGFloat width = size.width, height = size.height;
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();

        NSArray *sky = @[(__bridge id)[UIColor colorWithRed:0.16 green:0.42 blue:0.85 alpha:1].CGColor,
                         (__bridge id)[UIColor colorWithRed:0.55 green:0.78 blue:0.98 alpha:1].CGColor,
                         (__bridge id)[UIColor colorWithRed:0.99 green:0.84 blue:0.62 alpha:1].CGColor];
        const CGFloat skyStops[] = {0.0, 0.62, 1.0};
        CGGradientRef skyGradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)sky, skyStops);
        CGContextDrawLinearGradient(context, skyGradient, CGPointZero, CGPointMake(0, height * 0.75), 0);
        CGGradientRelease(skyGradient);

        NSArray *sun = @[(__bridge id)[UIColor colorWithRed:1 green:0.95 blue:0.8 alpha:1].CGColor,
                         (__bridge id)[UIColor colorWithRed:1 green:0.95 blue:0.8 alpha:0].CGColor];
        CGGradientRef sunGradient = CGGradientCreateWithColors(space, (__bridge CFArrayRef)sun, NULL);
        CGPoint sunCenter = CGPointMake(width * 0.7, height * 0.42);
        CGContextDrawRadialGradient(context, sunGradient, sunCenter, width * 0.04, sunCenter,
                                    width * 0.32, kCGGradientDrawsBeforeStartLocation);
        CGGradientRelease(sunGradient);
        CGColorSpaceRelease(space);

        // Hills from back to front, each a smooth curve across the image.
        NSArray<UIColor *> *hillColors = @[
            [UIColor colorWithRed:0.42 green:0.62 blue:0.62 alpha:1],
            [UIColor colorWithRed:0.29 green:0.55 blue:0.42 alpha:1],
            [UIColor colorWithRed:0.95 green:0.55 blue:0.18 alpha:1],
            [UIColor colorWithRed:0.18 green:0.42 blue:0.30 alpha:1],
        ];
        const CGFloat crests[][3] = {{0.60, 0.52, 0.64}, {0.70, 0.62, 0.72},
                                     {0.80, 0.74, 0.82}, {0.86, 0.90, 0.84}};
        for (NSUInteger index = 0; index < hillColors.count; index++) {
            UIBezierPath *hill = [UIBezierPath bezierPath];
            [hill moveToPoint:CGPointMake(0, height * crests[index][0])];
            [hill addCurveToPoint:CGPointMake(width, height * crests[index][2])
                    controlPoint1:CGPointMake(width * 0.35, height * (crests[index][1] - 0.08))
                    controlPoint2:CGPointMake(width * 0.65, height * (crests[index][1] + 0.06))];
            [hill addLineToPoint:CGPointMake(width, height)];
            [hill addLineToPoint:CGPointMake(0, height)];
            [hill closePath];
            [hillColors[index] setFill];
            [hill fill];
        }
    }];
}

// The preview shown on Peek: the middle of the landscape.
@interface D3TSamplePreviewController : UIViewController
@end

@implementation D3TSamplePreviewController

- (void)loadView {
    UIImageView *imageView = [[UIImageView alloc] initWithImage:D3TSampleImage(CGSizeMake(600, 800))];
    imageView.contentMode = UIViewContentModeScaleAspectFill;
    imageView.clipsToBounds = YES;
    self.view = imageView;
    self.preferredContentSize = CGSizeMake(340, 260);
}

@end

// The full image shown on Pop, laid over the test page. Tap anywhere, or use
// Done, to return. It is an overlay rather than a presented controller:
// dismissing a modal presented from a Settings page makes iOS 18's Settings
// re-run its navigation and can jump to an unrelated page.
@interface D3TSamplePopView : UIView
@end

@implementation D3TSamplePopView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.backgroundColor = UIColor.blackColor;
    UIImageView *imageView = [[UIImageView alloc] initWithImage:D3TSampleImage(CGSizeMake(600, 1000))];
    imageView.contentMode = UIViewContentModeScaleAspectFill;
    imageView.clipsToBounds = YES;
    imageView.translatesAutoresizingMaskIntoConstraints = NO;
    imageView.isAccessibilityElement = YES;
    imageView.accessibilityLabel = @"Test image, opened with Pop";
    [self addSubview:imageView];

    UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
    configuration.title = @"Done";
    configuration.baseBackgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
    configuration.baseForegroundColor = UIColor.whiteColor;
    configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    __weak typeof(self) weakSelf = self;
    UIButton *done = [UIButton buttonWithConfiguration:configuration
                                         primaryAction:[UIAction actionWithHandler:^(__unused UIAction *action) {
        [weakSelf close];
    }]];
    done.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:done];
    [NSLayoutConstraint activateConstraints:@[
        [imageView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [imageView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [imageView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [imageView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [done.trailingAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.trailingAnchor constant:-20],
        [done.topAnchor constraintEqualToAnchor:self.safeAreaLayoutGuide.topAnchor constant:12],
    ]];
    [self addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self
                                                                       action:@selector(close)]];
    self.accessibilityViewIsModal = YES;
    return self;
}

- (void)showInView:(UIView *)container {
    self.frame = container.bounds;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.alpha = 0;
    [container addSubview:self];
    [UIView animateWithDuration:0.2 animations:^{ self.alpha = 1; }];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self);
}

- (void)close {
    [UIView animateWithDuration:0.2 animations:^{ self.alpha = 0; }
                     completion:^(__unused BOOL finished) {
        UIView *container = self.superview;
        [self removeFromSuperview];
        UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, container);
    }];
}

@end

// Scrolls the page for large text, but never takes a touch that began on the pad.
@interface D3TPressureScrollView : UIScrollView
@end

@implementation D3TPressureScrollView

- (BOOL)touchesShouldCancelInContentView:(UIView *)view {
    for (UIView *ancestor = view; ancestor && ancestor != self; ancestor = ancestor.superview) {
        if ([ancestor isKindOfClass:D3TPressurePad.class]) return NO;
    }
    return [super touchesShouldCancelInContentView:view];
}

@end

// A plain Settings page: it shows a custom pressure pad rather than a list.
@interface D3TPressureTestController : PSViewController
@end

@interface D3TPressureTestController () <UIContextMenuInteractionDelegate>
@end

@implementation D3TPressureTestController {
    UILabel *_readout;
    UILabel *_guidance;
    UIProgressView *_progress;
    UISegmentedControl *_sensitivityControl;
    D3TSensitivity _sensitivity;
}

static NSString *D3TSensitivityName(D3TSensitivity sensitivity) {
    return @[@"Light", @"Medium", @"Firm"][(NSUInteger)sensitivity];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Test 3D Touch";
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    CFPropertyListRef stored = CFPreferencesCopyAppValue(D3TKeySensitivity,
                                                         D3TPreferencesDomain);
    NSInteger value = D3TSensitivityMedium;
    if (stored && CFGetTypeID(stored) == CFNumberGetTypeID())
        value = [(__bridge NSNumber *)stored integerValue];
    if (stored) CFRelease(stored);
    if (value < D3TSensitivityLight || value > D3TSensitivityFirm)
        value = D3TSensitivityMedium;
    _sensitivity = (D3TSensitivity)value;

    // Sensitivity, changed here so its effect can be felt right away below.
    _sensitivityControl = [[UISegmentedControl alloc] initWithItems:@[@"Light", @"Medium", @"Firm"]];
    _sensitivityControl.selectedSegmentIndex = _sensitivity;
    _sensitivityControl.accessibilityLabel = @"3D Touch sensitivity";
    [_sensitivityControl addTarget:self action:@selector(sensitivityChanged:)
                  forControlEvents:UIControlEventValueChanged];

    // Peek and Pop test image, in the spirit of iOS 12's 3D Touch settings.
    UILabel *peekInstructions = [self footnoteLabel:
        @"Press the image lightly to Peek, and harder to Pop. Change the sensitivity above to compare."];
    UIImageView *sample = [[UIImageView alloc] initWithImage:D3TSampleImage(CGSizeMake(600, 800))];
    sample.contentMode = UIViewContentModeScaleAspectFill;
    sample.clipsToBounds = YES;
    sample.layer.cornerRadius = 18.0;
    sample.layer.cornerCurve = kCACornerCurveContinuous;
    sample.userInteractionEnabled = YES;
    sample.isAccessibilityElement = YES;
    sample.accessibilityLabel = @"Peek and Pop test image";
    sample.accessibilityHint = @"Press to Peek, press harder to Pop.";
    sample.accessibilityTraits = UIAccessibilityTraitImage | UIAccessibilityTraitButton;
    [sample addInteraction:[[UIContextMenuInteraction alloc] initWithDelegate:self]];
    [sample.heightAnchor constraintEqualToConstant:280.0].active = YES;

    UILabel *instructions = [self footnoteLabel:
        @"Keep one finger still and vary pressure. The bar uses actual hardware force and your selected sensitivity."];

    _readout = [[UILabel alloc] init];
    _readout.font = [UIFont monospacedDigitSystemFontOfSize:20 weight:UIFontWeightSemibold];
    _readout.textAlignment = NSTextAlignmentCenter;
    _readout.numberOfLines = 0;
    _readout.text = @"Force —\nMaximum —";

    _progress = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _progress.progressTintColor = UIColor.systemBlueColor;
    _progress.trackTintColor = UIColor.tertiarySystemFillColor;
    _progress.transform = CGAffineTransformMakeScale(1.0, 4.0);

    _guidance = [[UILabel alloc] init];
    _guidance.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    _guidance.textColor = UIColor.secondaryLabelColor;
    _guidance.textAlignment = NSTextAlignmentCenter;
    _guidance.numberOfLines = 0;
    _guidance.text = [NSString stringWithFormat:@"%@ sensitivity", D3TSensitivityName(_sensitivity)];

    D3TPressurePad *pad = [[D3TPressurePad alloc] initWithFrame:CGRectZero];
    UILabel *padLabel = [[UILabel alloc] init];
    padLabel.translatesAutoresizingMaskIntoConstraints = NO;
    padLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle2];
    padLabel.textColor = UIColor.secondaryLabelColor;
    padLabel.text = @"Press Here";
    [pad addSubview:padLabel];
    [NSLayoutConstraint activateConstraints:@[
        [padLabel.centerXAnchor constraintEqualToAnchor:pad.centerXAnchor],
        [padLabel.centerYAnchor constraintEqualToAnchor:pad.centerYAnchor],
        [pad.heightAnchor constraintEqualToConstant:160.0],
    ]];

    __weak typeof(self) weakSelf = self;
    __weak D3TPressurePad *weakPad = pad;
    pad.sampleHandler = ^(UITouch *touch, BOOL ended) {
        D3TPressurePad *strongPad = weakPad;
        if (strongPad) [weakSelf updateWithTouch:touch ended:ended pad:strongPad];
    };

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        _sensitivityControl, sample, peekInstructions, instructions, pad, _readout, _progress, _guidance,
    ]];
    [stack setCustomSpacing:12.0 afterView:sample];
    [stack setCustomSpacing:32.0 afterView:peekInstructions];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 20.0;

    // Scroll so large Dynamic Type sizes never push the pad or readout off screen.
    // Touches that begin on the pad stay with it instead of scrolling the page.
    D3TPressureScrollView *scrollView = [[D3TPressureScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.delaysContentTouches = NO;
    [scrollView addSubview:stack];
    [self.view addSubview:scrollView];
    UILayoutGuide *content = scrollView.contentLayoutGuide;
    UILayoutGuide *frame = scrollView.frameLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scrollView.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor],
        [scrollView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:20.0],
        [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-20.0],
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:24.0],
        [stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-24.0],
        [stack.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-40.0],
    ]];
}

- (UILabel *)footnoteLabel:(NSString *)text {
    UILabel *label = [[UILabel alloc] init];
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    label.adjustsFontForContentSizeCategory = YES;
    label.textColor = UIColor.secondaryLabelColor;
    label.numberOfLines = 0;
    label.text = text;
    return label;
}

- (void)sensitivityChanged:(UISegmentedControl *)control {
    NSInteger value = control.selectedSegmentIndex;
    if (value < D3TSensitivityLight || value > D3TSensitivityFirm) return;
    _sensitivity = (D3TSensitivity)value;
    CFPreferencesSetAppValue(D3TKeySensitivity, (__bridge CFNumberRef)@(value), D3TPreferencesDomain);
    CFPreferencesAppSynchronize(D3TPreferencesDomain);
    // The tweak in this Settings process applies the change at once, so the
    // next Peek uses the new sensitivity.
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         D3TPreferencesChangedNotification, NULL, NULL, true);
    _guidance.text = [NSString stringWithFormat:@"%@ sensitivity", D3TSensitivityName(_sensitivity)];
    // Keep the main page's Sensitivity control in step when returning to it.
    PSViewController *parent = self.parentController;
    SEL reload = NSSelectorFromString(@"reloadSpecifiers");
    if ([parent respondsToSelector:reload])
        ((void (*)(id, SEL))objc_msgSend)(parent, reload);
}

#pragma mark - Peek and Pop

- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction
                        configurationForMenuAtLocation:(CGPoint)location {
    (void)interaction; (void)location;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil
        previewProvider:^UIViewController *{ return [[D3TSamplePreviewController alloc] init]; }
        actionProvider:nil];
}

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction
    willPerformPreviewActionForMenuWithConfiguration:(UIContextMenuConfiguration *)configuration
                                            animator:(id<UIContextMenuInteractionCommitAnimating>)animator {
    (void)interaction; (void)configuration;
    animator.preferredCommitStyle = UIContextMenuInteractionCommitStylePop;
    __weak typeof(self) weakSelf = self;
    [animator addCompletion:^{
        UIView *container = weakSelf.view;
        if (container) [[[D3TSamplePopView alloc] initWithFrame:container.bounds] showInView:container];
    }];
}

- (void)updateWithTouch:(UITouch *)touch ended:(BOOL)ended pad:(D3TPressurePad *)pad {
    double maximum = touch.maximumPossibleForce;
    double normalized = D3TNormalizedForce(touch.force, maximum, _sensitivity);
    if (ended) {
        [_progress setProgress:0.0 animated:YES];
        pad.backgroundColor = UIColor.secondarySystemBackgroundColor;
        pad.accessibilityValue = @"Released";
        return;
    }
    float progress = normalized >= 0.0 ? (float)normalized : 0.0f;
    [_progress setProgress:progress animated:NO];
    _readout.text = [NSString stringWithFormat:@"Force %.3f\nMaximum %.3f", touch.force, maximum];
    _guidance.text = [NSString stringWithFormat:@"Adjusted pressure %.0f%%", progress * 100.0f];
    pad.backgroundColor = [UIColor.systemBlueColor colorWithAlphaComponent:0.08 + 0.22 * progress];
    pad.accessibilityValue = _guidance.text;
}

@end
