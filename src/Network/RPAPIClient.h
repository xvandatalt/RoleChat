#import <Foundation/Foundation.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface RPAPIRequestHandle : NSObject
- (void)cancel;
@property (nonatomic, assign, readonly) BOOL isCancelled;
@end

@interface RPAPIClient : NSObject

+ (instancetype)sharedClient;

- (RPAPIRequestHandle *)sendChatCompletionWithProvider:(RPProvider *)provider
                                                apiKey:(nullable NSString *)apiKey
                                                 model:(NSString *)model
                                              messages:(NSArray<RPMessage *> *)messages
                                          systemPrompt:(nullable NSString *)systemPrompt
                                       userPersonaName:(nullable NSString *)userPersonaName
                                userPersonaDescription:(nullable NSString *)userPersonaDescription
                                                params:(RPGenerationParams *)params
                                               onChunk:(void (^)(NSString *contentDelta, NSString *reasoningDelta))onChunk
                                            onComplete:(void (^)(NSString *fullContent, NSString *fullReasoning, RPErrorInfo * _Nullable errorInfo, BOOL wasCancelled))onComplete;

- (void)fetchModelsForProvider:(RPProvider *)provider
                        apiKey:(nullable NSString *)apiKey
                    completion:(void (^)(NSArray<NSString *> * _Nullable models, RPErrorInfo * _Nullable errorInfo))completion;

@end

NS_ASSUME_NONNULL_END
