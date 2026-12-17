#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const RPConversationsDidChangeNotification;
extern NSNotificationName const RPProvidersDidChangeNotification;

@interface RPStorageManager : NSObject

+ (instancetype)sharedManager;

// Providers & Global Settings
- (NSArray<RPProvider *> *)providers;
- (nullable RPProvider *)providerWithId:(NSString *)providerId;
- (nullable RPProvider *)defaultProvider;
- (NSString *)defaultProviderId;
- (void)setDefaultProviderId:(NSString *)providerId;
- (void)saveProvider:(RPProvider *)provider;
- (void)deleteProviderWithId:(NSString *)providerId;

- (RPGenerationParams *)globalParams;
- (void)saveGlobalParams:(RPGenerationParams *)params;

// Effective resolution for a conversation
- (nullable RPProvider *)effectiveProviderForConversation:(RPConversation *)conversation;
- (NSString *)effectiveModelForConversation:(RPConversation *)conversation;
- (RPGenerationParams *)effectiveParamsForConversation:(RPConversation *)conversation;

// Conversations
- (NSArray<RPConversation *> *)conversations;
- (nullable RPConversation *)conversationWithId:(NSString *)conversationId;
- (void)saveConversation:(RPConversation *)conversation;
- (void)deleteConversationWithId:(NSString *)conversationId;
- (RPConversation *)duplicateConversation:(RPConversation *)conversation includeMessages:(BOOL)includeMessages;
- (NSArray<RPConversation *> *)searchConversationsWithQuery:(NSString *)query;

// Messages (stored per-conversation for fast offline access)
- (NSMutableArray<RPMessage *> *)messagesForConversationId:(NSString *)conversationId;
- (void)saveMessages:(NSArray<RPMessage *> *)messages forConversationId:(NSString *)conversationId;

// Avatar images
- (nullable UIImage *)avatarImageForFilename:(nullable NSString *)filename;
- (nullable NSString *)saveAvatarImage:(UIImage *)image forConversationId:(NSString *)conversationId;

// Backup & Export (Offline)
- (nullable NSData *)exportFullBackupJSONData;
- (BOOL)importFullBackupJSONData:(NSData *)data error:(NSError **)error;
- (NSString *)exportConversationAsMarkdown:(RPConversation *)conversation;

@end

NS_ASSUME_NONNULL_END
