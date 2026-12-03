@interface PreferencesMonitor ()
@property (nonatomic, strong) NSMutableArray<GVDefaultsObservationToken *> *tokens;
@end

@implementation PreferencesMonitor

- (void)startObserving {
    self.tokens = [NSMutableArray array];

    // 1. Regular App Domain
    [self.tokens addObject:[[GVUserDefaults standardUserDefaults]
        observeKey:NSStringFromSelector(@selector(hasSeenTutorial))
             block:^(id newValue, id oldValue) {
        NSLog(@"App tutorial flag changed: %@", newValue);
    }]];

    // 2. NSGlobalDomain (e.g., macOS Dark Mode toggle in System Settings)
    [self.tokens addObject:[[GlobalDefaults sharedDefaults]
        observeKey:NSStringFromSelector(@selector(AppleInterfaceStyle))
             block:^(id newValue, id oldValue) {
        NSLog(@"Global interface style changed to: %@", newValue ?: @"Light");
    }]];

    // 3. Dock Domain (com.apple.dock)
    [self.tokens addObject:[[DockDefaults sharedDefaults]
        observeKey:NSStringFromSelector(@selector(autohide))
             block:^(id newValue, id oldValue) {
        NSLog(@"Dock autohide is now: %@", [newValue boolValue] ? @"ON" : @"OFF");
    }]];
}

@end
