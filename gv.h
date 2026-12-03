#import "GVUserDefaults.h"

NS_ASSUME_NONNULL_BEGIN

typedef void (^GVDefaultsObservationBlock)(id _Nullable newValue, id _Nullable oldValue);

@interface GVDefaultsObservationToken : NSObject
- (void)invalidate;
@end

@interface GVUserDefaults (Observation)

/// Observes a specific key for both in-process and external-process changes.
/// Retain the returned token for as long as you want to receive updates.
- (GVDefaultsObservationToken *)observeKey:(NSString *)key
                                     block:(GVDefaultsObservationBlock)block;

/// Same as above, with an option to fire immediately with the current value.
- (GVDefaultsObservationToken *)observeKey:(NSString *)key
                           deliverInitial:(BOOL)deliverInitial
                                     block:(GVDefaultsObservationBlock)block;

@end

NS_ASSUME_NONNULL_END
