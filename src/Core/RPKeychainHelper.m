#import "RPKeychainHelper.h"
#import <Security/Security.h>

static NSString *const kRPKeychainService = @"com.rolechat.app.apikeys";

@implementation RPKeychainHelper

#pragma mark - Protected Local Fallback (for TrollStore / ad-hoc builds without Keychain entitlement)

+ (NSString *)fallbackSecretsPath {
    NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
    NSString *docs = paths.firstObject ?: NSTemporaryDirectory();
    NSString *dir = [docs stringByAppendingPathComponent:@"RoleChatData"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return [dir stringByAppendingPathComponent:@".secrets.json"];
}

+ (NSMutableDictionary<NSString *, NSString *> *)loadFallbackSecrets {
    NSData *data = [NSData dataWithContentsOfFile:[self fallbackSecretsPath]];
    if (!data) return [NSMutableDictionary dictionary];
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSDictionary class]]) {
        return [(NSDictionary *)obj mutableCopy];
    }
    return [NSMutableDictionary dictionary];
}

+ (BOOL)saveFallbackSecrets:(NSDictionary<NSString *, NSString *> *)dict {
    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:0 error:nil];
    if (!data) return NO;
    NSString *path = [self fallbackSecretsPath];
    NSDataWritingOptions opts = NSDataWritingAtomic | NSDataWritingFileProtectionCompleteUnlessOpen;
    BOOL ok = [data writeToFile:path options:opts error:nil];
    if (!ok) {
        // Retry with plain atomic write if file protection class isn't available on the volume
        ok = [data writeToFile:path options:NSDataWritingAtomic error:nil];
    }
    if (ok) {
        NSURL *url = [NSURL fileURLWithPath:path];
        [url setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
    }
    return ok;
}

#pragma mark - Public API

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
    if (status == errSecSuccess) {
        return YES;
    }

    // Fallback when Keychain entitlement is missing (e.g. errSecMissingEntitlement -34018 on TrollStore)
    NSMutableDictionary<NSString *, NSString *> *secrets = [self loadFallbackSecrets];
    secrets[providerId] = apiKey;
    return [self saveFallbackSecrets:secrets];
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
        NSString *key = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
        if (key.length > 0) return key;
    }

    // Check protected local fallback
    NSDictionary<NSString *, NSString *> *secrets = [self loadFallbackSecrets];
    id val = secrets[providerId];
    return ([val isKindOfClass:[NSString class]] && [(NSString *)val length] > 0) ? val : nil;
}

+ (void)deleteAPIKeyForProviderId:(NSString *)providerId {
    if (providerId.length == 0) return;
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: kRPKeychainService,
        (__bridge id)kSecAttrAccount: providerId
    };
    SecItemDelete((__bridge CFDictionaryRef)query);

    NSMutableDictionary<NSString *, NSString *> *secrets = [self loadFallbackSecrets];
    if (secrets[providerId]) {
        [secrets removeObjectForKey:providerId];
        [self saveFallbackSecrets:secrets];
    }
}

@end
