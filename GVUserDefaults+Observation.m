#import "GVUserDefaults+Helpers.h"
#import <objc/runtime.h>

static void *kGVDefaultsControllerKey = &kGVDefaultsControllerKey;
static void *kGVBindingCleanupKey = &kGVBindingCleanupKey;

#pragma mark - Observation Token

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

        [_defaults addObserver:self
                    forKeyPath:_keyPath
                       options:NSKeyValueObservingOptionNew
                       context:NULL];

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

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey,id> *)change
                       context:(void *)context {
    if ([keyPath isEqualToString:self.keyPath]) {
        [self evaluateChange];
    }
}

- (void)handleExternalDefaultsDidChange:(NSNotification *)notification {
    [self evaluateChange];
}

- (void)evaluateChange {
    @synchronized (self) {
        if (self.isInvalidated || !self.block) {
            return;
        }

        id currentValue = [self.defaults objectForKey:self.keyPath];
        id previousValue = self.lastKnownValue;

        BOOL bothNil = (currentValue == nil && previousValue == nil);
        BOOL areEqual = bothNil || (currentValue != nil && [currentValue isEqual:previousValue]);

        if (areEqual) {
            return;
        }

        self.lastKnownValue = currentValue;
        GVDefaultsObservationBlock callback = self.block;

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

#pragma mark - Automatic Binding Cleanup Helper

@interface GVBindingCleanupHelper : NSObject
@property (nonatomic, unsafe_unretained) NSControl *control;
@property (nonatomic, copy) NSBindingName binding;
@end

@implementation GVBindingCleanupHelper

- (instancetype)initWithControl:(NSControl *)control binding:(NSBindingName)binding {
    if ((self = [super init])) {
        _control = control;
        _binding = [binding copy];
    }
    return self;
}

- (void)dealloc {
    [_control unbind:_binding];
}

@end

#pragma mark - GVUserDefaults (Helpers)

@implementation GVUserDefaults (Helpers)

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

- (NSUserDefaultsController *)defaultsController {
    @synchronized (self) {
        NSUserDefaultsController *controller = objc_getAssociatedObject(self, kGVDefaultsControllerKey);
        if (!controller) {
            NSUserDefaults *ud = [self gv_resolvedUserDefaults];
            if (ud == [NSUserDefaults standardUserDefaults]) {
                controller = [NSUserDefaultsController sharedUserDefaultsController];
            } else {
                controller = [[NSUserDefaultsController alloc] initWithDefaults:ud initialValues:nil];
            }
            objc_setAssociatedObject(self, kGVDefaultsControllerKey, controller, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        return controller;
    }
}

#pragma mark - Observation

- (GVDefaultsObservationToken *)observeKey:(NSString *)propertyKey
                                     block:(GVDefaultsObservationBlock)block {
    return [self observeKey:propertyKey deliverInitial:NO block:block];
}

- (GVDefaultsObservationToken *)observeKey:(NSString *)propertyKey
                           deliverInitial:(BOOL)deliverInitial
                                     block:(GVDefaultsObservationBlock)block {
    NSUserDefaults *defaults = [self gv_resolvedUserDefaults];
    NSString *resolvedKey = [self gv_resolvedKeyForPropertyKey:propertyKey];
    return [[GVDefaultsObservationToken alloc] initWithDefaults:defaults
                                                        keyPath:resolvedKey
                                                 deliverInitial:deliverInitial
                                                          block:block];
}

#pragma mark - Bindings

- (void)bindControl:(NSControl *)control
      toPropertyKey:(NSString *)propertyKey {
    [self bindControl:control toPropertyKey:propertyKey options:nil];
}

- (void)bindControl:(NSControl *)control
      toPropertyKey:(NSString *)propertyKey
            options:(nullable NSDictionary<NSBindingOption, id> *)options {
    NSString *resolvedKey = [self gv_resolvedKeyForPropertyKey:propertyKey];
    NSString *keyPath = [NSString stringWithFormat:@"values.%@", resolvedKey];

    // Unbind any existing NSValueBinding first so re-binding is safe
    [control unbind:NSValueBinding];

    [control bind:NSValueBinding
         toObject:self.defaultsController
      withKeyPath:keyPath
          options:options];

    // Attach cleanup helper so [control unbind:NSValueBinding] runs automatically on dealloc
    NSMutableDictionary<NSBindingName, GVBindingCleanupHelper *> *cleanups =
        objc_getAssociatedObject(control, kGVBindingCleanupKey);
    if (!cleanups) {
        cleanups = [NSMutableDictionary dictionary];
        objc_setAssociatedObject(control, kGVBindingCleanupKey, cleanups, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    cleanups[NSValueBinding] = [[GVBindingCleanupHelper alloc] initWithControl:control
                                                                       binding:NSValueBinding];
}

@end
