#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const RPAppLockStateDidChangeNotification;

@interface RPAppLockManager : NSObject

+ (instancetype)sharedManager;

@property (nonatomic, assign, readonly) BOOL isLockEnabled;
@property (nonatomic, assign, readonly) BOOL isLocked;
@property (nonatomic, assign) NSTimeInterval autoLockTimeoutSeconds; // 0, 60, 300, 900
@property (nonatomic, assign) BOOL hideContentInSwitcher;

- (BOOL)canUseDeviceAuthentication;
- (NSString *)biometryDisplayName;
- (NSString *)autoLockTimeoutDisplayName;

- (void)setLockEnabled:(BOOL)enabled completion:(void (^)(BOOL success, NSString * _Nullable errorMessage))completion;
- (void)authenticateWithReason:(NSString *)reason completion:(void (^)(BOOL success, NSString * _Nullable errorMessage))completion;

// Lifecycle hooks called from AppDelegate
- (void)installLockOverlayIfNeededOnLaunch;
- (void)handleWillResignActive:(nullable UIWindow *)mainWindow;
- (void)handleDidEnterBackground;
- (void)handleWillEnterForeground;
- (void)handleDidBecomeActive;
- (void)lockNow;

@end

NS_ASSUME_NONNULL_END
