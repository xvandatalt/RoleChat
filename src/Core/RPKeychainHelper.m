#import "RPKeychainHelper.h"
#import <Security/Security.h>

static NSString *const kRPKeychainService = @"com.rolechat.app.apikeys";

@implementation RPKeychainHelper

+ (BOOL)saveAPIKey:(NSString *)apiKey forProviderId:(NSString *)providerId {
    if (providerId.length == 0) return NO;
    [self deleteAPIKeyForProviderId:providerId];
    if (apiKey.length == 0) return YES;

    NSData *data = [apiKey dataUsingEncoding:NSUTF8StringEncoding];
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kRPKeychainService,
        (__bridge id)kSecAttrAccount: providerId,
        (__bridge id)kSecValueData: data,
        (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    };
    OSStatus status = SecItemAdd((__bridge CFDictionaryRef)query, NULL);
    return status == errSecSuccess;
}

+ (nullable NSString *)apiKeyForProviderId:(NSString *)providerId {
    if (providerId.length == 0) return nil;
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kRPKeychainService,
        (__bridge id)kSecAttrAccount: providerId,
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne
    };
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status == errSecSuccess && result != NULL) {
        NSData *data = (__bridge_transfer NSData *)result;
        return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    }
    return nil;
}

+ (void)deleteAPIKeyForProviderId:(NSString *)providerId {
    if (providerId.length == 0) return;
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kRPKeychainService,
        (__bridge id)kSecAttrAccount: providerId
    };
    SecItemDelete((__bridge CFDictionaryRef)query);
}

@end
