#import <Cocoa/Cocoa.h>
#import "GVUserDefaults.h"

NS_ASSUME_NONNULL_BEGIN

typedef void (^GVDefaultsObservationBlock)(id _Nullable newValue, id _Nullable oldValue);

@interface GVDefaultsObservationToken : NSObject
- (void)invalidate;
@end

@interface GVUserDefaults (Helpers)

/// Returns a retained NSUserDefaultsController backed by this GVUserDefaults domain.
@property (nonatomic, strong, readonly) NSUserDefaultsController *defaultsController;

#pragma mark - Observation (In-Process + External Process)

/// Observes a specific property key for both in-process and external-process changes.
/// Retain the returned token for as long as you want to receive updates.
- (GVDefaultsObservationToken *)observeKey:(NSString *)propertyKey
                                     block:(GVDefaultsObservationBlock)block;

/// Same as above, with an option to fire immediately with the current value.
- (GVDefaultsObservationToken *)observeKey:(NSString *)propertyKey
                           deliverInitial:(BOOL)deliverInitial
                                     block:(GVDefaultsObservationBlock)block;

#pragma mark - AppKit Cocoa Bindings (Auto-Unbinding)

/// Binds an AppKit control's NSValueBinding (e.g., NSButton checkbox, NSTextField, NSSlider)
/// to a property name on this GVUserDefaults instance, automatically respecting transformKey:
/// and automatically unbinding when the control is deallocated.
- (void)bindControl:(NSControl *)control
      toPropertyKey:(NSString *)propertyKey
            options:(nullable NSDictionary<NSBindingOption, id> *)options;

/// Convenience overload with default binding options.
- (void)bindControl:(NSControl *)control
      toPropertyKey:(NSString *)propertyKey;

@end

NS_ASSUME_NONNULL_END
