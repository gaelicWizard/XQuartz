#import "GVUserDefaults+Observation.h"

@interface GVDefaultsObservationToken ()
@property (nonatomic, strong) NSUserDefaults *defaults;
@property (nonatomic, copy) NSString *keyPath;
@property (nonatomic, copy) GVDefaultsObservationBlock block;
@property (nonatomic, strong, nullable) id lastKnownValue;
@property (nonatomic, assign) BOOL isInvalidated;
@end

@implementation GVDefaultsObservationToken

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults
                         keyPath:(NSString *)keyPath
                  deliverInitial:(BOOL)deliverInitial
                           block:(GVDefaultsObservationBlock)block {
    if ((self = [super init])) {
        _defaults = defaults;
        _keyPath = [keyPath copy];
        _block = [block copy];
        _lastKnownValue = [defaults objectForKey:keyPath];

        // 1. KVO: Fires immediately for in-process changes (via GVUserDefaults or NSUserDefaults)
        [_defaults addObserver:self
                    forKeyPath:_keyPath
                       options:NSKeyValueObservingOptionNew
                       context:NULL];

        // 2. Notification: Fires when external processes (Terminal, System Settings, Dock) write to the suite
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(handleExternalDefaultsDidChange:)
                                                     name:NSUserDefaultsDidChangeNotification
                                                   object:_defaults];

        if (deliverInitial && _block) {
            _block(_lastKnownValue, nil);
        }
    }
    return self;
}

#pragma mark - In-Process KVO

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey,id> *)change
                       context:(void *)context {
    if (![keyPath isEqualToString:self.keyPath]) {
        return;
    }
    [self evaluateChange];
}

#pragma mark - External Process Notification

- (void)handleExternalDefaultsDidChange:(NSNotification *)notification {
    [self evaluateChange];
}

#pragma mark - Deduplicated Change Evaluation

- (void)evaluateChange {
    @synchronized (self) {
        if (self.isInvalidated || !self.block) {
            return;
        }

        id currentValue = [self.defaults objectForKey:self.keyPath];
        id previousValue = self.lastKnownValue;

        // Deduplicate: prevents double-firing when KVO and NSUserDefaultsDidChangeNotification
        // both trigger for the same change, and ignores unrelated keys changing in the same domain.
        BOOL bothNil = (currentValue == nil && previousValue == nil);
        BOOL areEqual = bothNil || (currentValue != nil && [currentValue isEqual:previousValue]);

        if (areEqual) {
            return;
        }

        self.lastKnownValue = currentValue;
        GVDefaultsObservationBlock callback = self.block;

        // Deliver consistently on the main queue for UI safety
        if ([NSThread isMainThread]) {
            callback(currentValue, previousValue);
        } else {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!self.isInvalidated) {
                    callback(currentValue, previousValue);
                }
            });
        }
    }
}

#pragma mark - Cleanup

- (void)invalidate {
    @synchronized (self) {
        if (!self.isInvalidated) {
            self.isInvalidated = YES;
            [[NSNotificationCenter defaultCenter] removeObserver:self
                                                            name:NSUserDefaultsDidChangeNotification
                                                          object:self.defaults];
            [self.defaults removeObserver:self forKeyPath:self.keyPath];
            self.block = nil;
        }
    }
}

- (void)dealloc {
    [self invalidate];
}

@end

@implementation GVUserDefaults (Observation)

- (NSUserDefaults *)gv_resolvedUserDefaults {
    if ([self respondsToSelector:@selector(userDefaults)]) {
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        NSUserDefaults *ud = [self performSelector:@selector(userDefaults)];
        #pragma clang diagnostic pop
        if (ud) return ud;
    }
    NSString *suite = [self respondsToSelector:@selector(suiteName)] ? [self suiteName] : nil;
    return suite.length > 0 ? [[NSUserDefaults alloc] initWithSuiteName:suite]
                            : [NSUserDefaults standardUserDefaults];
}

- (NSString *)gv_resolvedKeyForPropertyKey:(NSString *)key {
    SEL transformSel = NSSelectorFromString(@"transformKey:");
    if ([self respondsToSelector:transformSel]) {
        #pragma clang diagnostic push
        #pragma clang diagnostic ignored "-Warc-performSelector-leaks"
        NSString *transformed = [self performSelector:transformSel withObject:key];
        #pragma clang diagnostic pop
        if (transformed.length > 0) {
            return transformed;
        }
    }
    return key;
}

- (GVDefaultsObservationToken *)observeKey:(NSString *)key
                                     block:(GVDefaultsObservationBlock)block {
    return [self observeKey:key deliverInitial:NO block:block];
}

- (GVDefaultsObservationToken *)observeKey:(NSString *)key
                           deliverInitial:(BOOL)deliverInitial
                                     block:(GVDefaultsObservationBlock)block {
    NSUserDefaults *defaults = [self gv_resolvedUserDefaults];
    NSString *resolvedKey = [self gv_resolvedKeyForPropertyKey:key];
    return [[GVDefaultsObservationToken alloc] initWithDefaults:defaults
                                                        keyPath:resolvedKey
                                                 deliverInitial:deliverInitial
                                                          block:block];
}

@end
