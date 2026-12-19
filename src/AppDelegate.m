#import "AppDelegate.h"
#import "UI/RPChatListViewController.h"
#import "Core/RPAppLockManager.h"
#import "Core/RPGenerationManager.h"

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.tintColor = [UIColor systemIndigoColor];

    RPChatListViewController *rootVC = [[RPChatListViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:rootVC];
    self.window.rootViewController = nav;
    [self.window makeKeyAndVisible];

    [[RPAppLockManager sharedManager] installLockOverlayIfNeededOnLaunch];
    return YES;
}

- (void)applicationWillResignActive:(UIApplication *)application {
    [[RPAppLockManager sharedManager] handleWillResignActive:self.window];
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    [[RPGenerationManager sharedManager] handleDidEnterBackground];
    [[RPAppLockManager sharedManager] handleDidEnterBackground];
}

- (void)applicationWillEnterForeground:(UIApplication *)application {
    [[RPGenerationManager sharedManager] handleWillEnterForeground];
    [[RPAppLockManager sharedManager] handleWillEnterForeground];
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    [[RPAppLockManager sharedManager] handleDidBecomeActive];
}

@end
