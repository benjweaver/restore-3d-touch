#import <CoreFoundation/CoreFoundation.h>
#import <Preferences/PSViewController.h>
#import <UIKit/UIKit.h>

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

@implementation D3TPressureTestController {
    UILabel *_readout;
    UILabel *_guidance;
    UIProgressView *_progress;
    D3TSensitivity _sensitivity;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Test Pressure";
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

    UILabel *instructions = [[UILabel alloc] init];
    instructions.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    instructions.textColor = UIColor.secondaryLabelColor;
    instructions.numberOfLines = 0;
    instructions.text = @"Keep one finger still and vary pressure. The bar uses actual hardware force and your selected sensitivity.";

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
    NSArray<NSString *> *names = @[@"Light", @"Medium", @"Firm"];
    _guidance.text = [NSString stringWithFormat:@"%@ sensitivity", names[(NSUInteger)_sensitivity]];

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
        [pad.heightAnchor constraintEqualToConstant:220.0],
    ]];

    __weak typeof(self) weakSelf = self;
    __weak D3TPressurePad *weakPad = pad;
    pad.sampleHandler = ^(UITouch *touch, BOOL ended) {
        D3TPressurePad *strongPad = weakPad;
        if (strongPad) [weakSelf updateWithTouch:touch ended:ended pad:strongPad];
    };

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        instructions, pad, _readout, _progress, _guidance,
    ]];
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
