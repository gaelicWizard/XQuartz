#import "WorkerThread.h"

// Forward declaration of your C function
void dix_main(id _Nullable context);

@implementation X11Thread

static X11Thread *_dixThread = nil;
static dispatch_once_t dixOnce;
static dispatch_once_t initOnce;

NSRunLoop *_runLoop = nil;

+ (instancetype)dixThread {
    dispatch_once(&dixOnce, ^{
        _dixThread = [[self alloc] init];
        _disThread.name = @"org.xquartz.X11.dix_main";
    })
    return _dixThread;
}

- (instancetype)init {
    dispatch_once(&initOnce, ^{
        self = _dixThread = [super init];        
    });

    // Schedule the selector on the target thread's runloop BEFORE starting the thread.
    // performSelector:onThread:... registers a transient runloop source/timer on the target thread.
    [thread performSelector:@selector(executeXYZ:)
                   onThread:thread
                 withObject:context
              waitUntilDone:NO];

    return [self dixThread];
}

- (void)main {
    @autoreleasepool {
        _runLoop = [NSRunLoop currentRunLoop];
        
        // runMode:beforeDate: runs the loop once, processing all active input sources
        // and timers. If no sources/timers remain scheduled, it returns NO immediately
        // and the thread exits cleanly without needing dummy ports.
        while (!self.isCancelled && [runLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate date]]) {
            // Re-enter the loop as long as sources/timers remain active
        }
    }



    // should cancel stop the runloop?
    CFRunLoopStop(CFRunLoopGetCurrent());
    

}

- (void)processArguments:(nullable id)context {
    CFRunLoopPerformBlock
}

+ (void)drainCurrentRunLoop {
    NSRunLoop *currentLoop = [NSRunLoop currentRunLoop];
    
    // Process all immediately due timers and input sources without blocking.
    // Using [NSDate date] ensures it drains pending events and returns immediately
    // if nothing is ready to fire right now.
    while ([currentLoop runMode:NSDefaultRunLoopMode beforeDate:[NSDate date]]) {
        // Keep draining while events are immediately processed
    }
}

@end
