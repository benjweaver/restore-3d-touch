#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <math.h>

// Samples are kept only in memory and discarded when the app exits.
typedef struct {
    NSTimeInterval time;
    CGFloat force;
    CGFloat maximum;
} PressureSample;

@interface PressureGraphView : UIView
- (void)reset;
@property (nonatomic, copy) void (^updateReadout)(PressureSample sample, double samplesPerSecond);
@property (nonatomic, copy) void (^updateLifecycle)(NSString *eventName, NSUInteger eventCount);
@property (nonatomic, copy) void (^sessionFinished)(NSDictionary<NSString *, id> *summary);
@property (nonatomic, readonly) NSTimeInterval touchStartTime;
@property (nonatomic, readonly) CGFloat lastForce;
@property (nonatomic, readonly) CGFloat lastMaximumForce;
@end

@implementation PressureGraphView {
    PressureSample _samples[1024];
    NSUInteger _sampleCount;
    NSUInteger _nextSample;
    __weak UITouch *_trackedTouch;
    NSTimeInterval _touchStartTime;
    NSUInteger _eventCount;
    CGFloat _sessionMinForce;
    CGFloat _sessionMaxForce;
    CGFloat _sessionMaxPossibleForce;
    CGFloat _sessionPeakNormalized;
    CGFloat _sessionMaxDistance;
    NSUInteger _sessionSamples;
    CGPoint _touchStartLocation;
}

- (NSTimeInterval)touchStartTime { return _touchStartTime; }
- (CGFloat)lastForce { return _sampleCount ? _samples[(_nextSample + 1023) % 1024].force : 0; }
- (CGFloat)lastMaximumForce { return _sampleCount ? _samples[(_nextSample + 1023) % 1024].maximum : 0; }

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = UIColor.secondarySystemBackgroundColor;
        self.layer.cornerRadius = 16;
        self.layer.masksToBounds = YES;
        self.multipleTouchEnabled = NO;
        self.accessibilityLabel = @"Live physical touch force graph";
    }
    return self;
}

- (void)reset {
    _sampleCount = 0;
    _nextSample = 0;
    _trackedTouch = nil;
    _touchStartTime = 0;
    _eventCount = 0;
    _sessionSamples = 0;
    [self setNeedsDisplay];
}

- (void)recordTouch:(UITouch *)touch {
    PressureSample sample = {touch.timestamp, touch.force, touch.maximumPossibleForce};
    if (_sampleCount > 0) {
        PressureSample previous = _samples[(_nextSample + 1023) % 1024];
        if (sample.time <= previous.time) return;
    }
    _samples[_nextSample] = sample;
    _nextSample = (_nextSample + 1) % 1024;
    _sampleCount = MIN(_sampleCount + 1, 1024);
    _sessionMinForce = MIN(_sessionMinForce, sample.force);
    _sessionMaxForce = MAX(_sessionMaxForce, sample.force);
    _sessionMaxPossibleForce = MAX(_sessionMaxPossibleForce, sample.maximum);
    if (sample.maximum > 0) {
        _sessionPeakNormalized = MAX(_sessionPeakNormalized, sample.force / sample.maximum);
    }
    CGPoint location = [touch locationInView:self];
    _sessionMaxDistance = MAX(_sessionMaxDistance,
                              hypot(location.x - _touchStartLocation.x,
                                    location.y - _touchStartLocation.y));
    _sessionSamples++;

}

- (void)publishLatestSample {
    if (_sampleCount == 0 || !self.updateReadout) return;
    PressureSample sample = _samples[(_nextSample + 1023) % 1024];
    NSUInteger recent = 0;
    NSTimeInterval oldest = sample.time;
    for (NSUInteger i = 0; i < _sampleCount; i++) {
        PressureSample item = _samples[(_nextSample + 1024 - 1 - i) % 1024];
        if (sample.time - item.time > 1.0) break;
        oldest = item.time;
        recent++;
    }
    double seconds = sample.time - oldest;
    double rate = recent >= 2 && seconds > 0 ? (double)(recent - 1) / seconds : -1;
    self.updateReadout(sample, rate);
    [self setNeedsDisplay];
}

- (void)recordEvent:(UIEvent *)event touch:(UITouch *)touch {
    NSArray<UITouch *> *coalesced = [event coalescedTouchesForTouch:touch];
    if (coalesced.count == 0) {
        [self recordTouch:touch];
    } else {
        for (UITouch *item in coalesced) [self recordTouch:item];
    }
    [self publishLatestSample];
}

- (void)reportLifecycle:(NSString *)eventName {
    _eventCount++;
    if (self.updateLifecycle) self.updateLifecycle(eventName, _eventCount);
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *touch = touches.anyObject;
    if (!touch || _trackedTouch) return;
    _trackedTouch = touch;
    _touchStartTime = touch.timestamp;
    _touchStartLocation = [touch locationInView:self];
    _sessionMinForce = CGFLOAT_MAX;
    _sessionMaxForce = 0;
    _sessionMaxPossibleForce = 0;
    _sessionPeakNormalized = 0;
    _sessionMaxDistance = 0;
    _sessionSamples = 0;
    [self recordEvent:event touch:touch];
    [self reportLifecycle:@"began"];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *touch = _trackedTouch;
    if (touch && [touches containsObject:touch]) {
        [self recordEvent:event touch:touch];
        [self reportLifecycle:@"moved"];
    }
}

- (void)finishTouches:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event
           eventName:(NSString *)eventName {
    UITouch *touch = _trackedTouch;
    if (touch && [touches containsObject:touch]) {
        [self recordEvent:event touch:touch];
        [self reportLifecycle:eventName];
        if (self.sessionFinished && _sessionSamples > 0) {
            PressureSample last = _samples[(_nextSample + 1023) % 1024];
            self.sessionFinished(@{
                @"minForce": @(_sessionMinForce),
                @"maxForce": @(_sessionMaxForce),
                @"maximumPossibleForce": @(_sessionMaxPossibleForce),
                @"peakNormalizedForce": @(_sessionPeakNormalized),
                @"durationSeconds": @(MAX(0, last.time - _touchStartTime)),
                @"sampleCount": @(_sessionSamples),
                @"maxMovementPoints": @(_sessionMaxDistance),
                @"cancelled": @([eventName isEqualToString:@"cancelled"])
            });
        }
        _trackedTouch = nil;
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self finishTouches:touches withEvent:event eventName:@"ended"];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self finishTouches:touches withEvent:event eventName:@"cancelled"];
}

- (void)drawRect:(CGRect)rect {
    (void)rect;
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (!context) return;
    CGFloat width = CGRectGetWidth(self.bounds);
    CGFloat height = CGRectGetHeight(self.bounds);
    CGContextSetStrokeColorWithColor(context, UIColor.tertiaryLabelColor.CGColor);
    CGContextSetLineWidth(context, 0.5);
    for (NSUInteger line = 1; line < 4; line++) {
        CGFloat y = height * (CGFloat)line / 4.0;
        CGContextMoveToPoint(context, 0, y);
        CGContextAddLineToPoint(context, width, y);
    }
    CGContextStrokePath(context);
    if (_sampleCount == 0) return;

    PressureSample latest = _samples[(_nextSample + 1023) % 1024];
    BOOL started = NO;
    CGContextSetStrokeColorWithColor(context, UIColor.systemBlueColor.CGColor);
    CGContextSetLineWidth(context, 3.0);
    for (NSUInteger i = 0; i < _sampleCount; i++) {
        PressureSample item = _samples[(_nextSample + 1024 - _sampleCount + i) % 1024];
        NSTimeInterval age = latest.time - item.time;
        if (age > 5.0) continue;
        CGFloat normalized = item.maximum > 0 ? MIN(1.0, MAX(0.0, item.force / item.maximum)) : 0;
        CGFloat x = width * (1.0 - age / 5.0);
        CGFloat y = height * (1.0 - normalized);
        if (started) CGContextAddLineToPoint(context, x, y);
        else CGContextMoveToPoint(context, x, y);
        started = YES;
    }
    if (started) CGContextStrokePath(context);
}

@end

@interface D3TPressureProbeView : UIView
@property (nonatomic, readonly) CGFloat currentForce;
@property (nonatomic, readonly) CGFloat maximumPossibleForce;
@property (nonatomic, readonly) CGFloat peakForce;
@property (nonatomic, readonly) NSTimeInterval touchStartTime;
@end

@implementation D3TPressureProbeView {
    __weak UITouch *_trackedTouch;
    CGFloat _currentForce;
    CGFloat _maximumPossibleForce;
    CGFloat _peakForce;
    NSTimeInterval _touchStartTime;
}

- (CGFloat)currentForce { return _currentForce; }
- (CGFloat)maximumPossibleForce { return _maximumPossibleForce; }
- (CGFloat)peakForce { return _peakForce; }
- (NSTimeInterval)touchStartTime { return _touchStartTime; }

- (void)updateWithTouch:(UITouch *)touch event:(UIEvent *)event {
    NSArray<UITouch *> *samples = [event coalescedTouchesForTouch:touch];
    if (samples.count == 0) samples = @[touch];
    for (UITouch *sample in samples) {
        _currentForce = sample.force;
        _maximumPossibleForce = sample.maximumPossibleForce;
        _peakForce = MAX(_peakForce, sample.force);
    }
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    UITouch *touch = touches.anyObject;
    if (!touch || _trackedTouch) return;
    _trackedTouch = touch;
    _touchStartTime = touch.timestamp;
    _peakForce = 0;
    [self updateWithTouch:touch event:event];
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_trackedTouch && [touches containsObject:_trackedTouch])
        [self updateWithTouch:_trackedTouch event:event];
}

- (void)finishTouches:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_trackedTouch && [touches containsObject:_trackedTouch]) {
        [self updateWithTouch:_trackedTouch event:event];
        _trackedTouch = nil;
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self finishTouches:touches withEvent:event];
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self finishTouches:touches withEvent:event];
}

@end

// Diagnostic-only observation of the surviving classic preview implementation.
// Both replacements call UIKit's original IMP on every path.
static __weak id D3TObservedLegacyImplementation;
static __weak D3TPressureProbeView *D3TObservedLegacyProbe;
static void (*D3TOriginalStartPreview)(id, SEL, CGPoint, id);
static void (*D3TOriginalPresentPreview)(id, SEL);
static __weak id D3TObservedModernForceDriver;
static void (*D3TOriginalForceDriverHandle)(id, SEL, id);
static NSInteger D3TModernLastForceBand = -1;
static BOOL D3TModernMenuVisible;

static NSInteger D3TModernForceBand(double force) {
    if (force < 1.0) return 0;
    if (force < 2.2) return 1;
    if (force < 2.6) return 2;
    if (force < 3.0) return 3;
    if (force < 4.0) return 4;
    if (force < 5.0) return 5;
    return 6;
}

static void D3TTraceForceDriverHandle(id driver, SEL selector, id recognizer) {
    D3TOriginalForceDriverHandle(driver, selector, recognizer);
    if (driver != D3TObservedModernForceDriver) return;
    SEL forceSelector = NSSelectorFromString(@"touchForce");
    if (![driver respondsToSelector:forceSelector]) return;
    double force = ((double (*)(id, SEL))objc_msgSend)(driver, forceSelector);
    NSInteger band = D3TModernForceBand(force);
    if (band == D3TModernLastForceBand) return;
    D3TModernLastForceBand = band;
    // driverForce is the driver's touchForce. With the tweak loaded in this app,
    // that value already has the chosen sensitivity applied; the readout above
    // shows the unscaled UITouch.force.
    NSLog(@"D3T_MODERN_FORCE driverForce=%.3f band=%ld recognizerState=%ld menuVisible=%d",
          force, (long)band, (long)[(UIGestureRecognizer *)recognizer state],
          D3TModernMenuVisible);
}

static void D3TInstallModernForceTrace(void) {
    Class forceClass = NSClassFromString(@"_UIForceClickInteractionDriver");
    Method handler = class_getInstanceMethod(forceClass,
        NSSelectorFromString(@"_handleGestureRecognizer:"));
    if (handler && !D3TOriginalForceDriverHandle &&
        method_getNumberOfArguments(handler) == 3 &&
        method_getTypeEncoding(handler)[0] == 'v') {
        D3TOriginalForceDriverHandle = (void (*)(id, SEL, id))
            method_setImplementation(handler, (IMP)D3TTraceForceDriverHandle);
    }
    NSLog(@"D3T_MODERN_FORCE_TRACE installed=%d", D3TOriginalForceDriverHandle != NULL);
}

static void D3TLogLegacyTransition(id implementation, NSString *eventName) {
    if (implementation != D3TObservedLegacyImplementation) return;
    Ivar providerIvar = class_getInstanceVariable([implementation class], "_touchForceProvider");
    id provider = providerIvar ? object_getIvar(implementation, providerIvar) : nil;
    SEL forceSelector = NSSelectorFromString(@"touchForce");
    double providerForce = [provider respondsToSelector:forceSelector]
        ? ((double (*)(id, SEL))objc_msgSend)(provider, forceSelector) : -1;
    Ivar touchIvar = class_getInstanceVariable([provider class], "_currentTouch");
    UITouch *activeTouch = touchIvar ? object_getIvar(provider, touchIvar) : nil;
    SEL rawForceSelector = NSSelectorFromString(@"_unclampedForce");
    double rawForce = [activeTouch respondsToSelector:rawForceSelector]
        ? ((double (*)(id, SEL))objc_msgSend)(activeTouch, rawForceSelector) : -1;
    D3TPressureProbeView *probe = D3TObservedLegacyProbe;
    NSTimeInterval elapsed = probe.touchStartTime > 0
        ? NSProcessInfo.processInfo.systemUptime - probe.touchStartTime : -1;
    NSLog(@"D3T_LEGACY_TRANSITION event=%@ provider=%@ providerForce=%.3f touchForce=%.3f rawForce=%.3f touchTime=%.3f touchPhase=%ld probeForce=%.3f probePeak=%.3f elapsed=%.3f",
          eventName, NSStringFromClass([provider class]), providerForce,
          activeTouch.force, rawForce, activeTouch.timestamp, (long)activeTouch.phase,
          probe.currentForce, probe.peakForce, elapsed);
}

static void D3TTraceStartPreview(id implementation, SEL selector, CGPoint location, id space) {
    D3TLogLegacyTransition(implementation, @"synthetic-start");
    D3TOriginalStartPreview(implementation, selector, location, space);
    D3TLogLegacyTransition(implementation, @"synthetic-start-after");
}

static void D3TTracePresentPreview(id implementation, SEL selector) {
    D3TLogLegacyTransition(implementation, @"present-attempt");
    D3TOriginalPresentPreview(implementation, selector);
}

static void D3TInstallLegacyTransitionTrace(id implementation, D3TPressureProbeView *probe) {
    Class classicClass = NSClassFromString(@"_UIPreviewInteractionClassicImpl");
    if (!classicClass || [implementation class] != classicClass) return;
    D3TObservedLegacyImplementation = implementation;
    D3TObservedLegacyProbe = probe;
    Method start = class_getInstanceMethod(classicClass,
        NSSelectorFromString(@"_startPreviewAtLocation:inCoordinateSpace:"));
    Method present = class_getInstanceMethod(classicClass,
        NSSelectorFromString(@"_presentPreviewViewControllerIfNeeded"));
    if (start && !D3TOriginalStartPreview && method_getNumberOfArguments(start) == 4 &&
        method_getTypeEncoding(start)[0] == 'v') {
        D3TOriginalStartPreview = (void (*)(id, SEL, CGPoint, id))
            method_setImplementation(start, (IMP)D3TTraceStartPreview);
    }
    if (present && !D3TOriginalPresentPreview && method_getNumberOfArguments(present) == 2 &&
        method_getTypeEncoding(present)[0] == 'v') {
        D3TOriginalPresentPreview = (void (*)(id, SEL))
            method_setImplementation(present, (IMP)D3TTracePresentPreview);
    }
    NSLog(@"D3T_LEGACY_TRACE start=%d present=%d", D3TOriginalStartPreview != NULL,
          D3TOriginalPresentPreview != NULL);
}

@interface PressureViewController : UIViewController <UIContextMenuInteractionDelegate,
                                                        UIViewControllerPreviewingDelegate>
@end

@implementation PressureViewController {
    UILabel *_readout;
    UILabel *_capability;
    UILabel *_menuStatus;
    UILabel *_lifecycle;
    UILabel *_driverStatus;
    UILabel *_saveStatus;
    UILabel *_legacyStatus;
    PressureGraphView *_graph;
    D3TPressureProbeView *_legacyProbe;
    UITextView *_keyboardProbe;
    UIContextMenuInteraction *_menuInteraction;
    UIViewController *_modernPreview;
    id<UIViewControllerPreviewing> _legacyContext;
    id _legacyController;
    id _legacyImplementation;
    id _legacyPreviewClick;
    id _legacyCommitClick;
    UISegmentedControl *_driverControl;
    id _forceDriver;
    NSTimeInterval _lastMenuElapsed;
    CGFloat _lastMenuNormalizedForce;
    NSMutableDictionary<NSString *, id> *_lastRecord;
    NSMutableArray<NSDictionary<NSString *, id> *> *_records;
    dispatch_queue_t _recordQueue;
    BOOL _ranLaunchKeyboardProbe;
}

- (UILabel *)labelWithFont:(UIFont *)font {
    UILabel *label = [[UILabel alloc] init];
    label.font = font;
    label.textColor = UIColor.labelColor;
    label.numberOfLines = 0;
    label.translatesAutoresizingMaskIntoConstraints = NO;
    return label;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _recordQueue = dispatch_queue_create("dev.benjweaver.native3dtouch.pressure-record", DISPATCH_QUEUE_SERIAL);
    _records = [NSMutableArray array];
    self.view.backgroundColor = UIColor.systemBackgroundColor;

    UILabel *title = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleLargeTitle]];
    title.text = @"Pressure Diagnostic";
    _capability = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]];
    _readout = [self labelWithFont:[UIFont monospacedDigitSystemFontOfSize:20 weight:UIFontWeightMedium]];
    _readout.text = @"Touch the graph to measure force.\nForce: —    Maximum: —\nNormalized: —    Samples/s: —";
    _menuStatus = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]];
    _menuStatus.text = @"Native context menu: not shown yet";
    _driverStatus = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]];
    _driverStatus.text = @"Reading native click drivers…";
    _saveStatus = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]];
    _saveStatus.text = @"Aggregate record: no touch ended yet";
    _driverControl = [[UISegmentedControl alloc] initWithItems:@[@"Stock", @"Force"]];
    _driverControl.selectedSegmentIndex = 0;
    [_driverControl addTarget:self action:@selector(changeDriverMode:) forControlEvents:UIControlEventValueChanged];
    _driverControl.translatesAutoresizingMaskIntoConstraints = NO;
    _lifecycle = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]];
    _lifecycle.text = @"Touch event: none";
    _graph = [[PressureGraphView alloc] initWithFrame:CGRectZero];
    _graph.translatesAutoresizingMaskIntoConstraints = NO;
    _menuInteraction = [[UIContextMenuInteraction alloc] initWithDelegate:self];
    [_graph addInteraction:_menuInteraction];
    D3TInstallModernForceTrace();

    _legacyStatus = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]];
    _legacyStatus.text = @"Legacy Peek and Pop: registration pending";
    _legacyProbe = [[D3TPressureProbeView alloc] initWithFrame:CGRectZero];
    _legacyProbe.backgroundColor = UIColor.tertiarySystemBackgroundColor;
    _legacyProbe.layer.cornerRadius = 16;
    _legacyProbe.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *probeLabel = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline]];
    probeLabel.text = @"Legacy Peek and Pop probe\nPress here to test Apple's original preview path";
    probeLabel.textAlignment = NSTextAlignmentCenter;
    [_legacyProbe addSubview:probeLabel];
    [NSLayoutConstraint activateConstraints:@[
        [probeLabel.leadingAnchor constraintEqualToAnchor:_legacyProbe.leadingAnchor constant:16],
        [probeLabel.trailingAnchor constraintEqualToAnchor:_legacyProbe.trailingAnchor constant:-16],
        [probeLabel.centerYAnchor constraintEqualToAnchor:_legacyProbe.centerYAnchor]
    ]];
    if ([self respondsToSelector:@selector(registerForPreviewingWithDelegate:sourceView:)]) {
        // The deprecated API is intentional here: this view probes UIKit's
        // surviving original Peek and Pop path on the physical test device.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        _legacyContext = [self registerForPreviewingWithDelegate:self sourceView:_legacyProbe];
        UIGestureRecognizer *legacyGesture = _legacyContext.previewingGestureRecognizerForFailureRelationship;
#pragma clang diagnostic pop
        id previewInteraction = nil;
        SEL controllerSelector = NSSelectorFromString(@"previewInteractionController");
        SEL interactionSelector = NSSelectorFromString(@"previewInteraction");
        if ([_legacyContext respondsToSelector:controllerSelector])
            _legacyController = ((id (*)(id, SEL))objc_msgSend)(_legacyContext, controllerSelector);
        if ([_legacyController respondsToSelector:interactionSelector])
            previewInteraction = ((id (*)(id, SEL))objc_msgSend)(_legacyController, interactionSelector);
        Ivar implementationIvar = class_getInstanceVariable([previewInteraction class], "_interactionImpl");
        if (implementationIvar) _legacyImplementation = object_getIvar(previewInteraction, implementationIvar);
        D3TInstallLegacyTransitionTrace(_legacyImplementation, _legacyProbe);
        Ivar systemProviderIvar = class_getInstanceVariable([_legacyImplementation class], "_systemTouchForceProvider");
        Ivar customProviderIvar = class_getInstanceVariable([_legacyImplementation class], "_touchForceProvider");
        Ivar delegateIvar = class_getInstanceVariable([_legacyImplementation class], "_delegate");
        id systemProvider = systemProviderIvar ? object_getIvar(_legacyImplementation, systemProviderIvar) : nil;
        id customProvider = customProviderIvar ? object_getIvar(_legacyImplementation, customProviderIvar) : nil;
        id legacyDelegate = delegateIvar ? object_getIvar(_legacyImplementation, delegateIvar) : nil;
        BOOL syntheticDelayDelegate = [legacyDelegate respondsToSelector:
            NSSelectorFromString(@"_previewInteractionShouldAutomaticallyTransitionToPreviewAfterDelay:")];
        BOOL highlighterDelegate = [legacyDelegate respondsToSelector:
            NSSelectorFromString(@"_previewInteractionHighlighterForPreviewTransition:")];
        SEL previewClickSelector = NSSelectorFromString(@"previewClickInteraction");
        SEL commitClickSelector = NSSelectorFromString(@"commitClickInteraction");
        if ([_legacyImplementation respondsToSelector:previewClickSelector])
            _legacyPreviewClick = ((id (*)(id, SEL))objc_msgSend)(_legacyImplementation, previewClickSelector);
        if ([_legacyImplementation respondsToSelector:commitClickSelector])
            _legacyCommitClick = ((id (*)(id, SEL))objc_msgSend)(_legacyImplementation, commitClickSelector);
        _legacyStatus.text = _legacyContext
            ? [NSString stringWithFormat:@"Legacy: %@, %@; implementation %@; Peek click %@; Pop click %@",
                                         NSStringFromClass([_legacyContext class]),
                                         NSStringFromClass([legacyGesture class]),
                                         NSStringFromClass([_legacyImplementation class]),
                                         NSStringFromClass([_legacyPreviewClick class]),
                                         NSStringFromClass([_legacyCommitClick class])]
            : @"Legacy preview registration returned no context";
        if (_legacyContext) NSLog(@"D3T_LEGACY_SETUP context=%@ gesture=%@ impl=%@ previewClick=%@ commitClick=%@ systemProvider=%@ customProvider=%@ delegate=%@ syntheticDelayDelegate=%d highlighterDelegate=%d",
                                 NSStringFromClass([_legacyContext class]),
                                 NSStringFromClass([legacyGesture class]),
                                 NSStringFromClass([_legacyImplementation class]),
                                 NSStringFromClass([_legacyPreviewClick class]),
                                 NSStringFromClass([_legacyCommitClick class]),
                                 NSStringFromClass([systemProvider class]),
                                 NSStringFromClass([customProvider class]),
                                 NSStringFromClass([legacyDelegate class]),
                                 syntheticDelayDelegate, highlighterDelegate);
    } else {
        _legacyStatus.text = @"Legacy preview registration unavailable";
    }

    UILabel *instructions = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleBody]];
    instructions.text = @"Hold a finger still and vary pressure. Compare a quick firm press with a long light hold. A native context menu is attached to this graph. Its presentation time can be compared with the force trace.";

    UILabel *keyboardLabel = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleHeadline]];
    keyboardLabel.text = @"Keyboard force probe\nInspect the native keyboard gestures without recording typed text.";
    _keyboardProbe = [[UITextView alloc] initWithFrame:CGRectZero];
    _keyboardProbe.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _keyboardProbe.textColor = UIColor.labelColor;
    _keyboardProbe.backgroundColor = UIColor.secondarySystemBackgroundColor;
    _keyboardProbe.layer.cornerRadius = 12;
    _keyboardProbe.accessibilityLabel = @"Keyboard pressure testing text field";
    _keyboardProbe.translatesAutoresizingMaskIntoConstraints = NO;
    UIButton *inspectKeyboard = [UIButton buttonWithType:UIButtonTypeSystem];
    [inspectKeyboard setTitle:@"Show keyboard and inspect gestures" forState:UIControlStateNormal];
    [inspectKeyboard addTarget:self action:@selector(inspectKeyboardGestures:)
             forControlEvents:UIControlEventTouchUpInside];

    SEL capabilitySelector = NSSelectorFromString(@"forceTouchCapability");
    if ([self.traitCollection respondsToSelector:capabilitySelector]) {
        NSInteger capability = ((NSInteger (*)(id, SEL))objc_msgSend)(self.traitCollection, capabilitySelector);
        _capability.text = [NSString stringWithFormat:@"UIKit force capability: %@ (%ld). Raw HID pressure: not available in this app.", capability == 2 ? @"available" : capability == 1 ? @"unavailable" : @"unknown", (long)capability];
    } else {
        _capability.text = @"UIKit force capability: unavailable. Raw HID pressure: not available in this app.";
    }

    __weak typeof(self) weakSelf = self;
    _graph.updateReadout = ^(PressureSample sample, double samplesPerSecond) {
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        CGFloat normalized = sample.maximum > 0 ? sample.force / sample.maximum : 0;
        NSString *rate = samplesPerSecond >= 0
            ? [NSString stringWithFormat:@"%.1f", samplesPerSecond] : @"—";
        strongSelf->_readout.text = [NSString stringWithFormat:@"Force: %.3f    Maximum: %.3f\nNormalized: %.3f    Samples/s: %@", sample.force, sample.maximum, normalized, rate];
    };
    _graph.updateLifecycle = ^(NSString *eventName, NSUInteger eventCount) {
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        if ([eventName isEqualToString:@"began"]) {
            strongSelf->_lastMenuElapsed = -1;
            strongSelf->_lastMenuNormalizedForce = -1;
            strongSelf->_lastRecord = nil;
            strongSelf->_menuStatus.text = @"Native menu: not presented for this touch";
        }
        strongSelf->_lifecycle.text = [NSString stringWithFormat:@"Touch event: %@ (#%lu)", eventName, (unsigned long)eventCount];
    };
    _graph.sessionFinished = ^(NSDictionary<NSString *, id> *summary) {
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_lastRecord = [summary mutableCopy];
        strongSelf->_lastRecord[@"driverMode"] = strongSelf->_driverControl.selectedSegmentIndex == 1 ? @"force" : @"stock";
        strongSelf->_lastRecord[@"activeDrivers"] = [strongSelf activeDriverNames];
        strongSelf->_lastRecord[@"menuPresentationElapsedSeconds"] = @(strongSelf->_lastMenuElapsed);
        strongSelf->_lastRecord[@"menuNormalizedForce"] = @(strongSelf->_lastMenuNormalizedForce);
        [strongSelf->_records addObject:[strongSelf->_lastRecord copy]];
        if (strongSelf->_records.count > 16) [strongSelf->_records removeObjectAtIndex:0];
        [strongSelf persistRecords];
    };

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[title, _capability, _driverControl, _driverStatus, _readout, _lifecycle, _menuStatus, _saveStatus, _graph, _legacyStatus, _legacyProbe, keyboardLabel, _keyboardProbe, inspectKeyboard, instructions]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 20;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [scroll addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-20],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-40],
        [_graph.heightAnchor constraintGreaterThanOrEqualToConstant:240],
        [_legacyProbe.heightAnchor constraintEqualToConstant:150],
        [_keyboardProbe.heightAnchor constraintEqualToConstant:100],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-20]
    ]];
}

- (void)inspectKeyboardView:(UIView *)view remaining:(NSUInteger *)remaining {
    if (*remaining == 0) return;
    NSString *viewName = NSStringFromClass([view class]);
    if ([viewName containsString:@"Keyboard"] || [viewName containsString:@"InputSet"]) {
        NSLog(@"D3T_KEYBOARD_VIEW class=%@", viewName);
        (*remaining)--;
    }
    for (id<UIInteraction> interaction in view.interactions) {
        NSString *name = NSStringFromClass([interaction class]);
        if ([name containsString:@"KeyboardTextSelection"] && *remaining > 0) {
            NSLog(@"D3T_KEYBOARD_INTERACTION view=%@ class=%@", viewName, name);
            (*remaining)--;
        }
    }
    for (UIGestureRecognizer *gesture in view.gestureRecognizers) {
        NSString *name = NSStringFromClass([gesture class]);
        if (([name containsString:@"Force"] || [name containsString:@"TextSelection"]) &&
            *remaining > 0) {
            NSLog(@"D3T_KEYBOARD_GESTURE view=%@ class=%@ state=%ld",
                  viewName, name, (long)gesture.state);
            (*remaining)--;
        }
    }
    for (UIView *child in view.subviews) [self inspectKeyboardView:child remaining:remaining];
}

- (void)inspectKeyboardGestures:(UIButton *)sender {
    (void)sender;
    [_keyboardProbe becomeFirstResponder];
    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        SEL capabilitySelector = NSSelectorFromString(@"_supportsForceTouch");
        UIDevice *device = UIDevice.currentDevice;
        BOOL capability = [device respondsToSelector:capabilitySelector] &&
            ((BOOL (*)(id, SEL))objc_msgSend)(device, capabilitySelector);
        NSUInteger remaining = 40;
        NSUInteger windowCount = 0;
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (![scene isKindOfClass:UIWindowScene.class]) continue;
            for (UIWindow *window in ((UIWindowScene *)scene).windows) {
                windowCount++;
                [strongSelf inspectKeyboardView:window remaining:&remaining];
            }
        }
        NSLog(@"D3T_KEYBOARD_INVENTORY capability=%d windows=%lu matches=%lu",
              capability, (unsigned long)windowCount, (unsigned long)(40 - remaining));
    });
}

- (void)persistRecords {
    // Keep up to 16 aggregate records locally and store no touch positions.
    NSArray<NSDictionary<NSString *, id> *> *records = [_records copy];
    if (records.count == 0) return;
    __weak typeof(self) weakSelf = self;
    dispatch_async(_recordQueue, ^{
        NSURL *documents = [NSURL fileURLWithPath:[NSHomeDirectory() stringByAppendingPathComponent:@"Documents"]
                                        isDirectory:YES];
        NSURL *destination = [documents URLByAppendingPathComponent:@"pressure-sessions.json"];
        NSError *error = nil;
        BOOL directoryReady = [NSFileManager.defaultManager createDirectoryAtURL:documents
                                                      withIntermediateDirectories:YES
                                                                       attributes:nil
                                                                            error:&error];
        NSData *data = directoryReady
            ? [NSJSONSerialization dataWithJSONObject:records options:NSJSONWritingPrettyPrinted error:&error]
            : nil;
        NSData *latest = [NSJSONSerialization dataWithJSONObject:records.lastObject
                                                       options:0
                                                         error:nil];
        if (latest) {
            NSLog(@"D3T_PRESSURE_RECORD %@", [[NSString alloc] initWithData:latest
                                                                      encoding:NSUTF8StringEncoding]);
        }
        BOOL saved = data && [data writeToURL:destination options:NSDataWritingAtomic error:&error];
        dispatch_async(dispatch_get_main_queue(), ^{
            typeof(self) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->_saveStatus.text = saved
                ? [NSString stringWithFormat:@"Aggregate record saved: %@", destination.path]
                : [NSString stringWithFormat:@"Aggregate record error at %@: %@",
                                             destination.path, error.localizedDescription];
        });
    });
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self refreshDriverStatus];
    [self observeModernForceDriver];
    // Local keyboard integration probe: open the native keyboard once after
    // launch, not again each time a preview is dismissed. The button reruns it.
    if (_ranLaunchKeyboardProbe) return;
    _ranLaunchKeyboardProbe = YES;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self inspectKeyboardGestures:nil];
    });
}

- (void)observeModernForceDriver {
    Ivar presentationIvar = class_getInstanceVariable(UIContextMenuInteraction.class,
                                                       "_presentationInteraction");
    id presentation = presentationIvar ? object_getIvar(_menuInteraction, presentationIvar) : nil;
    SEL allDrivers = NSSelectorFromString(@"allDrivers");
    id drivers = [presentation respondsToSelector:allDrivers]
        ? ((id (*)(id, SEL))objc_msgSend)(presentation, allDrivers) : nil;
    Class forceClass = NSClassFromString(@"_UIForceClickInteractionDriver");
    D3TObservedModernForceDriver = nil;
    if ([drivers isKindOfClass:NSArray.class]) {
        for (id driver in drivers) {
            if ([driver isKindOfClass:forceClass]) {
                D3TObservedModernForceDriver = driver;
                break;
            }
        }
    }
    D3TModernLastForceBand = -1;
    NSLog(@"D3T_MODERN_FORCE_DRIVER class=%@", NSStringFromClass([D3TObservedModernForceDriver class]));
}

- (NSArray<NSString *> *)activeDriverNames {
    Ivar presentationIvar = class_getInstanceVariable(UIContextMenuInteraction.class,
                                                       "_presentationInteraction");
    if (!presentationIvar) return @[@"presentation ivar unavailable"];
    id presentation = object_getIvar(_menuInteraction, presentationIvar);
    SEL allDrivers = NSSelectorFromString(@"allDrivers");
    if (![presentation respondsToSelector:allDrivers]) return @[@"driver list unavailable"];
    id drivers = ((id (*)(id, SEL))objc_msgSend)(presentation, allDrivers);
    if (![drivers isKindOfClass:NSArray.class]) return @[@"driver list unavailable"];
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (id driver in drivers) [names addObject:NSStringFromClass([driver class])];
    return names;
}

- (void)refreshDriverStatus {
    _driverStatus.text = [NSString stringWithFormat:@"Active UIKit drivers: %@",
                          [[self activeDriverNames] componentsJoinedByString:@", "]];
}

- (void)changeDriverMode:(UISegmentedControl *)control {
    SEL setDrivers = NSSelectorFromString(@"setDrivers:");
    Class forceClass = NSClassFromString(@"_UIForceClickInteractionDriver");
    if (![_menuInteraction respondsToSelector:setDrivers] || !forceClass) {
        control.selectedSegmentIndex = 0;
        _driverStatus.text = @"Native force driver unavailable on this build";
        return;
    }
    if (control.selectedSegmentIndex == 1) {
        if (!_forceDriver) _forceDriver = [[forceClass alloc] init];
        NSMutableArray *drivers = [NSMutableArray arrayWithObject:_forceDriver];
        for (NSString *className in @[@"_UIPressClickInteractionDriver", @"_UISecondaryClickClickInteractionDriver"]) {
            Class driverClass = NSClassFromString(className);
            if (driverClass) [drivers addObject:[[driverClass alloc] init]];
        }
        ((void (*)(id, SEL, id))objc_msgSend)(_menuInteraction, setDrivers, drivers);
    } else {
        ((void (*)(id, SEL, id))objc_msgSend)(_menuInteraction, setDrivers, nil);
    }
    _menuStatus.text = @"Native context menu: not shown in this mode yet";
    [self refreshDriverStatus];
    [self observeModernForceDriver];
}

- (UIContextMenuConfiguration *)contextMenuInteraction:(UIContextMenuInteraction *)interaction
                      configurationForMenuAtLocation:(CGPoint)location {
    (void)interaction;
    (void)location;
    __weak typeof(self) weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:nil
                                                   previewProvider:^UIViewController *{
        typeof(self) strongSelf = weakSelf;
        UIViewController *preview = [[UIViewController alloc] init];
        preview.view.backgroundColor = UIColor.systemIndigoColor;
        preview.preferredContentSize = CGSizeMake(300, 420);
        UILabel *label = [[UILabel alloc] init];
        label.text = @"Modern native preview";
        label.textColor = UIColor.whiteColor;
        label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle1];
        label.translatesAutoresizingMaskIntoConstraints = NO;
        [preview.view addSubview:label];
        UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
        [close setTitle:@"Close preview" forState:UIControlStateNormal];
        [close setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
        [close addTarget:strongSelf action:@selector(dismissLegacyPreview:)
      forControlEvents:UIControlEventTouchUpInside];
        close.translatesAutoresizingMaskIntoConstraints = NO;
        [preview.view addSubview:close];
        [NSLayoutConstraint activateConstraints:@[
            [label.centerXAnchor constraintEqualToAnchor:preview.view.centerXAnchor],
            [label.centerYAnchor constraintEqualToAnchor:preview.view.centerYAnchor],
            [close.centerXAnchor constraintEqualToAnchor:preview.view.centerXAnchor],
            [close.bottomAnchor constraintEqualToAnchor:preview.view.safeAreaLayoutGuide.bottomAnchor constant:-24]
        ]];
        if (strongSelf) strongSelf->_modernPreview = preview;
        NSLog(@"D3T_MODERN_PREVIEW_PROVIDER class=%@", NSStringFromClass([preview class]));
        return preview;
    }
                                                    actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggestedActions) {
        (void)suggestedActions;
        UIAction *action = [UIAction actionWithTitle:@"Native menu received the press"
                                              image:nil
                                         identifier:nil
                                            handler:^(__kindof UIAction *selectedAction) {
            (void)selectedAction;
        }];
        return [UIMenu menuWithTitle:@"Pressure diagnostic" children:@[action]];
    }];
}

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction
willPerformPreviewActionForMenuWithConfiguration:(UIContextMenuConfiguration *)configuration
                      animator:(id<UIContextMenuInteractionCommitAnimating>)animator {
    (void)interaction;
    (void)configuration;
    UIViewController *preview = animator.previewViewController ?: _modernPreview;
    NSLog(@"D3T_MODERN_COMMIT preview=%@", NSStringFromClass([preview class]));
    if (!preview) return;
    animator.preferredCommitStyle = UIContextMenuInteractionCommitStylePop;
    __weak typeof(self) weakSelf = self;
    [animator addCompletion:^{
        typeof(self) strongSelf = weakSelf;
        if (strongSelf) [strongSelf showViewController:preview sender:strongSelf];
    }];
}

- (void)logModernPreviewActionForInteraction:(UIContextMenuInteraction *)interaction {
    SEL presentationsSelector = NSSelectorFromString(@"presentationsByIdentifier");
    id presentations = [interaction respondsToSelector:presentationsSelector]
        ? ((id (*)(id, SEL))objc_msgSend)(interaction, presentationsSelector) : nil;
    if (![presentations isKindOfClass:NSDictionary.class]) {
        NSLog(@"D3T_MODERN_PREVIEW_ACTION presentations=unavailable");
        return;
    }
    for (id presentation in [presentations allValues]) {
        SEL configurationSelector = NSSelectorFromString(@"menuConfiguration");
        id menuConfiguration = [presentation respondsToSelector:configurationSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(presentation, configurationSelector) : nil;
        SEL actionSelector = NSSelectorFromString(@"previewAction");
        id action = [menuConfiguration respondsToSelector:actionSelector]
            ? ((id (*)(id, SEL))objc_msgSend)(menuConfiguration, actionSelector) : nil;
        NSLog(@"D3T_MODERN_PREVIEW_ACTION presentation=%@ configuration=%@ action=%d",
              NSStringFromClass([presentation class]),
              NSStringFromClass([menuConfiguration class]), action != nil);
    }
    if ([presentations count] == 0) NSLog(@"D3T_MODERN_PREVIEW_ACTION presentations=empty");
}

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction
willDisplayMenuForConfiguration:(UIContextMenuConfiguration *)configuration
                      animator:(id<UIContextMenuInteractionAnimating>)animator {
    (void)configuration;
    D3TModernMenuVisible = NO;
    if (animator) {
        __weak typeof(self) weakSelf = self;
        [animator addCompletion:^{
            D3TModernMenuVisible = YES;
            typeof(self) strongSelf = weakSelf;
            if (strongSelf) [strongSelf logModernPreviewActionForInteraction:interaction];
            NSLog(@"D3T_MODERN_MENU_VISIBLE");
        }];
    }
    NSTimeInterval elapsed = _graph.touchStartTime > 0
        ? NSProcessInfo.processInfo.systemUptime - _graph.touchStartTime : 0;
    CGFloat normalized = _graph.lastMaximumForce > 0
        ? _graph.lastForce / _graph.lastMaximumForce : 0;
    _lastMenuElapsed = elapsed;
    _lastMenuNormalizedForce = normalized;
    if (_lastRecord) {
        _lastRecord[@"menuPresentationElapsedSeconds"] = @(elapsed);
        _lastRecord[@"menuNormalizedForce"] = @(normalized);
        if (_records.count > 0) {
            [_records replaceObjectAtIndex:_records.count - 1 withObject:[_lastRecord copy]];
            [self persistRecords];
        }
    }
    _menuStatus.text = [NSString stringWithFormat:@"Native menu presentation started after %.3f s; last normalized force %.3f", elapsed, normalized];
}

- (void)contextMenuInteraction:(UIContextMenuInteraction *)interaction
       willEndForConfiguration:(UIContextMenuConfiguration *)configuration
                      animator:(id<UIContextMenuInteractionAnimating>)animator {
    (void)interaction;
    (void)configuration;
    (void)animator;
    D3TModernMenuVisible = NO;
    D3TModernLastForceBand = -1;
    NSLog(@"D3T_MODERN_MENU_END");
}

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
#pragma clang diagnostic ignored "-Wdeprecated-implementations"

- (void)logLegacyForceProviderAtEvent:(NSString *)eventName {
    D3TLogLegacyTransition(_legacyImplementation, eventName);
}

- (UIViewController *)previewingContext:(id<UIViewControllerPreviewing>)previewingContext
             viewControllerForLocation:(CGPoint)location {
    (void)previewingContext;
    (void)location;
    double normalized = _legacyProbe.maximumPossibleForce > 0
        ? _legacyProbe.currentForce / _legacyProbe.maximumPossibleForce : 0;
    NSTimeInterval elapsed = _legacyProbe.touchStartTime > 0
        ? NSProcessInfo.processInfo.systemUptime - _legacyProbe.touchStartTime : -1;
    _legacyStatus.text = [NSString stringWithFormat:@"Legacy preview requested: force %.3f / %.3f, %.3f s",
                          _legacyProbe.currentForce, _legacyProbe.maximumPossibleForce, elapsed];
    NSLog(@"D3T_LEGACY_PREVIEW_REQUEST force=%.3f normalized=%.3f peak=%.3f elapsed=%.3f",
          _legacyProbe.currentForce, normalized, _legacyProbe.peakForce, elapsed);
    [self logLegacyForceProviderAtEvent:@"preview-request"];
    UIViewController *preview = [[UIViewController alloc] init];
    preview.view.backgroundColor = UIColor.systemIndigoColor;
    preview.preferredContentSize = CGSizeMake(300, 420);
    UILabel *label = [self labelWithFont:[UIFont preferredFontForTextStyle:UIFontTextStyleTitle1]];
    label.text = @"Native legacy preview";
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = UIColor.whiteColor;
    [preview.view addSubview:label];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    [close setTitle:@"Close preview" forState:UIControlStateNormal];
    [close setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    [close addTarget:self action:@selector(dismissLegacyPreview:)
    forControlEvents:UIControlEventTouchUpInside];
    close.translatesAutoresizingMaskIntoConstraints = NO;
    [preview.view addSubview:close];
    [NSLayoutConstraint activateConstraints:@[
        [label.centerXAnchor constraintEqualToAnchor:preview.view.centerXAnchor],
        [label.centerYAnchor constraintEqualToAnchor:preview.view.centerYAnchor],
        [close.centerXAnchor constraintEqualToAnchor:preview.view.centerXAnchor],
        [close.bottomAnchor constraintEqualToAnchor:preview.view.safeAreaLayoutGuide.bottomAnchor constant:-24]
    ]];
    return preview;
}

- (void)previewingContext:(id<UIViewControllerPreviewing>)previewingContext
      commitViewController:(UIViewController *)viewControllerToCommit {
    (void)previewingContext;
    double normalized = _legacyProbe.maximumPossibleForce > 0
        ? _legacyProbe.currentForce / _legacyProbe.maximumPossibleForce : 0;
    NSTimeInterval elapsed = _legacyProbe.touchStartTime > 0
        ? NSProcessInfo.processInfo.systemUptime - _legacyProbe.touchStartTime : -1;
    _legacyStatus.text = [NSString stringWithFormat:@"Legacy Pop commit: force %.3f / %.3f, %.3f s",
                          _legacyProbe.currentForce, _legacyProbe.maximumPossibleForce, elapsed];
    NSLog(@"D3T_LEGACY_POP force=%.3f normalized=%.3f peak=%.3f elapsed=%.3f",
          _legacyProbe.currentForce, normalized, _legacyProbe.peakForce, elapsed);
    [self logLegacyForceProviderAtEvent:@"pop"];
    [self showViewController:viewControllerToCommit sender:self];
}

- (void)dismissLegacyPreview:(UIButton *)sender {
    (void)sender;
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma clang diagnostic pop

@end
