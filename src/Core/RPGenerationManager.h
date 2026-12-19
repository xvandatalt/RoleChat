#import <Foundation/Foundation.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const RPGenerationDidUpdateNotification;
extern NSNotificationName const RPGenerationDidFinishNotification;

@interface RPGenerationManager : NSObject

+ (instancetype)sharedManager;

@property (nonatomic, assign) BOOL backgroundGenerationEnabled;
@property (nonatomic, assign) BOOL notifyOnBackgroundComplete;

- (BOOL)isGeneratingForConversationId:(NSString *)conversationId;
- (nullable NSMutableArray<RPMessage *> *)liveMessagesForConversationId:(NSString *)conversationId;

- (void)startGenerationForConversation:(RPConversation *)conversation
                              messages:(NSMutableArray<RPMessage *> *)messages
                 replaceAssistantIndex:(NSInteger)replaceIndex;

- (void)cancelGenerationForConversationId:(NSString *)conversationId;

// Called from AppDelegate
- (void)requestNotificationPermissionIfNeeded;
- (void)handleDidEnterBackground;
- (void)handleWillEnterForeground;

@end

NS_ASSUME_NONNULL_END
