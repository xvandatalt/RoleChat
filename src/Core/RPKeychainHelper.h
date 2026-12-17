#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface RPKeychainHelper : NSObject
+ (BOOL)saveAPIKey:(NSString *)apiKey forProviderId:(NSString *)providerId;
+ (nullable NSString *)apiKeyForProviderId:(NSString *)providerId;
+ (void)deleteAPIKeyForProviderId:(NSString *)providerId;
@end

NS_ASSUME_NONNULL_END
