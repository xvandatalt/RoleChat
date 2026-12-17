#import "RPAppLockManager.h"
#import <LocalAuthentication/LocalAuthentication.h>
#import "../UI/RPLockScreenViewController.h"

NSNotificationName const RPAppLockStateDidChangeNotification = @"RPAppLockStateDidChangeNotification";

static NSString *const kRPLockEnabledKey = @"RoleChat.AppLockEnabled";
static NSString *const kRPAutoLockTimeoutKey = @"RoleChat.AutoLockTimeout";
static NSString *const kRPHideInSwitcherKey = @"RoleChat.HideInSwitcher";

@interface RPAppLockManager ()
@property (nonatomic, assign, readwrite) BOOL isLockEnabled;
@property (nonatomic, assign, readwrite) BOOL isLocked;
@property (nonatomic, assign) BOOL isAuthenticating;
@property (nonatomic, strong, nullable) NSDate *backgroundEnteredAt;
@property (nonatomic, strong, nullable) UIWindow *lockWindow;
@property (nonatomic, strong, nullable) UIVisualEffectView *privacyBlurView;
@end

@implementation RPAppLockManager

+ (instancetype)sharedManager {
    static RPAppLockManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[RPAppLockManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        _isLockEnabled = [ud boolForKey:kRPLockEnabledKey];
        if ([ud objectForKey:kRPAutoLockTimeoutKey] != nil) {
            _autoLockTimeoutSeconds = [ud doubleForKey:kRPAutoLockTimeoutKey];
        } else {
            _autoLockTimeoutSeconds = 0.0; // Immediately by default
        }
        if ([ud objectForKey:kRPHideInSwitcherKey] != nil) {
            _hideContentInSwitcher = [ud boolForKey:kRPHideInSwitcherKey];
        } else {
            _hideContentInSwitcher = YES;
        }
    }
    return self;
}

- (void)setAutoLockTimeoutSeconds:(NSTimeInterval)autoLockTimeoutSeconds {
    _autoLockTimeoutSeconds = autoLockTimeoutSeconds;
    [[NSUserDefaults standardUserDefaults] setDouble:autoLockTimeoutSeconds forKey:kRPAutoLockTimeoutKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (void)setHideContentInSwitcher:(BOOL)hideContentInSwitcher {
    _hideContentInSwitcher = hideContentInSwitcher;
    [[NSUserDefaults standardUserDefaults] setBool:hideContentInSwitcher forKey:kRPHideInSwitcherKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}

- (BOOL)canUseDeviceAuthentication {
    LAContext *ctx = [[LAContext alloc] init];
    NSError *err = nil;
    return [ctx canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&err];
}

- (NSString *)biometryDisplayName {
    LAContext *ctx = [[LAContext alloc] init];
    NSError *err = nil;
    [ctx canEvaluatePolicy:LAPolicyDeviceOwnerAuthenticationWithBiometrics error:&err];
    switch (ctx.biometryType) {
        case LABiometryTypeFaceID:
            return @"Face ID / Mật mã";
        case LABiometryTypeTouchID:
            return @"Touch ID / Mật mã";
        default:
            return @"Mật mã iPhone";
    }
}

- (NSString *)autoLockTimeoutDisplayName {
    NSInteger secs = (NSInteger)self.autoLockTimeoutSeconds;
    if (secs <= 0) return @"Ngay lập tức";
    if (secs == 60) return @"Sau 1 phút";
    if (secs == 300) return @"Sau 5 phút";
    if (secs == 900) return @"Sau 15 phút";
    return [NSString stringWithFormat:@"Sau %ld giây", (long)secs];
}

- (void)setLockEnabled:(BOOL)enabled completion:(void (^)(BOOL, NSString * _Nullable))completion {
    if (enabled && ![self canUseDeviceAuthentication]) {
        if (completion) {
            completion(NO, @"Thiết bị chưa bật Face ID, Touch ID hoặc Mật mã iPhone. Vui lòng thiết lập mật mã trong Cài đặt iOS trước.");
        }
        return;
    }
    NSString *reason = enabled
        ? @"Xác thực để bật khoá ứng dụng RoleChat"
        : @"Xác thực để tắt khoá ứng dụng RoleChat";
    [self authenticateWithReason:reason completion:^(BOOL success, NSString * _Nullable errorMessage) {
        if (success) {
            self.isLockEnabled = enabled;
            [[NSUserDefaults standardUserDefaults] setBool:enabled forKey:kRPLockEnabledKey];
            [[NSUserDefaults standardUserDefaults] synchronize];
            if (!enabled) {
                [self dismissLockWindow];
            }
            [[NSNotificationCenter defaultCenter] postNotificationName:RPAppLockStateDidChangeNotification object:nil];
        }
        if (completion) completion(success, errorMessage);
    }];
}

- (void)authenticateWithReason:(NSString *)reason completion:(void (^)(BOOL, NSString * _Nullable))completion {
    if (self.isAuthenticating) {
        if (completion) completion(NO, nil);
        return;
    }
    LAContext *ctx = [[LAContext alloc] init];
    ctx.localizedFallbackTitle = @"Nhập mật mã";
    NSError *evalError = nil;
    if (![ctx canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&evalError]) {
        if (completion) {
            completion(NO, evalError.localizedDescription ?: @"Không thể sử dụng xác thực thiết bị.");
        }
        return;
    }

    self.isAuthenticating = YES;
    [ctx evaluatePolicy:LAPolicyDeviceOwnerAuthentication
        localizedReason:reason
                  reply:^(BOOL success, NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            self.isAuthenticating = NO;
            if (success) {
                self.isLocked = NO;
                [self dismissLockWindow];
                [[NSNotificationCenter defaultCenter] postNotificationName:RPAppLockStateDidChangeNotification object:nil];
                if (completion) completion(YES, nil);
            } else {
                NSString *msg = nil;
                if (error && error.code != LAErrorUserCancel && error.code != LAErrorSystemCancel && error.code != LAErrorAppCancel) {
                    msg = error.localizedDescription;
                }
                if (completion) completion(NO, msg);
            }
        });
    }];
}

#pragma mark - Lock Overlay & Privacy Blur

- (void)installLockOverlayIfNeededOnLaunch {
    if (self.isLockEnabled) {
        [self lockNow];
    }
}

- (void)lockNow {
    if (!self.isLockEnabled) return;
    self.isLocked = YES;
    [self presentLockWindowAndPrompt:YES];
}

- (void)presentLockWindowAndPrompt:(BOOL)shouldPrompt {
    if (!self.lockWindow) {
        UIWindow *w = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        w.windowLevel = UIWindowLevelAlert + 1.0;
        RPLockScreenViewController *vc = [[RPLockScreenViewController alloc] init];
        w.rootViewController = vc;
        w.hidden = NO;
        [w makeKeyAndVisible];
        self.lockWindow = w;
    } else {
        self.lockWindow.hidden = NO;
        [self.lockWindow makeKeyAndVisible];
    }
    if (shouldPrompt) {
        RPLockScreenViewController *vc = (RPLockScreenViewController *)self.lockWindow.rootViewController;
        [vc triggerUnlockPrompt];
    }
}

- (void)dismissLockWindow {
    if (self.lockWindow) {
        self.lockWindow.hidden = YES;
        self.lockWindow.rootViewController = nil;
        self.lockWindow = nil;
    }
    [self removePrivacyBlur];
}

- (void)showPrivacyBlurOnWindow:(nullable UIWindow *)window {
    if (!self.hideContentInSwitcher || !self.isLockEnabled || !window) return;
    if (self.privacyBlurView) return;
    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial];
    UIVisualEffectView *blurView = [[UIVisualEffectView alloc] initWithEffect:blur];
    blurView.frame = window.bounds;
    blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:44 weight:UIImageSymbolWeightMedium];
    UIImageView *lockIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.shield.fill" withConfiguration:cfg]];
    lockIcon.tintColor = [UIColor systemIndigoColor];
    lockIcon.translatesAutoresizingMaskIntoConstraints = NO;
    [blurView.contentView addSubview:lockIcon];
    [NSLayoutConstraint activateConstraints:@[
        [lockIcon.centerXAnchor constraintEqualToAnchor:blurView.contentView.centerXAnchor],
        [lockIcon.centerYAnchor constraintEqualToAnchor:blurView.contentView.centerYAnchor]
    ]];

    [window addSubview:blurView];
    self.privacyBlurView = blurView;
}

- (void)removePrivacyBlur {
    if (self.privacyBlurView) {
        [self.privacyBlurView removeFromSuperview];
        self.privacyBlurView = nil;
    }
}

- (void)handleWillResignActive:(nullable UIWindow *)mainWindow {
    if (self.isLockEnabled && !self.isAuthenticating) {
        [self showPrivacyBlurOnWindow:mainWindow];
    }
}

- (void)handleDidEnterBackground {
    if (self.isLockEnabled) {
        self.backgroundEnteredAt = [NSDate date];
    }
}

- (void)handleWillEnterForeground {
    if (!self.isLockEnabled) return;
    if (self.isLocked) {
        [self presentLockWindowAndPrompt:YES];
        return;
    }
    if (self.backgroundEnteredAt) {
        NSTimeInterval elapsed = [[NSDate date] timeIntervalSinceDate:self.backgroundEnteredAt];
        if (elapsed >= self.autoLockTimeoutSeconds) {
            [self lockNow];
        }
    }
}

- (void)handleDidBecomeActive {
    if (!self.isLocked) {
        [self removePrivacyBlur];
    }
}

@end
