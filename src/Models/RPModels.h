#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, RPMessageRole) {
    RPMessageRoleUser = 0,
    RPMessageRoleAssistant = 1,
    RPMessageRoleSystem = 2
};

@interface RPGenerationParams : NSObject <NSCopying>
@property (nonatomic, assign) double temperature;           // 0.0 - 2.0 (default 0.85)
@property (nonatomic, assign) double topP;                  // 0.0 - 1.0 (default 0.95)
@property (nonatomic, assign) NSInteger maxTokens;          // 0 = server default
@property (nonatomic, assign) double presencePenalty;       // -2.0 - 2.0 (default 0.0)
@property (nonatomic, assign) double frequencyPenalty;      // -2.0 - 2.0 (default 0.0)
@property (nonatomic, assign) BOOL streamingEnabled;        // default YES
@property (nonatomic, assign) NSInteger contextMessageLimit;// 0 = unlimited
@property (nonatomic, copy) NSString *stopSequences;        // newline-separated
@property (nonatomic, copy) NSString *extraBodyJSON;        // optional JSON object merged into request
@property (nonatomic, assign) BOOL showReasoningContent;    // default YES

+ (instancetype)defaultParams;
- (NSDictionary *)toDictionary;
+ (instancetype)fromDictionary:(nullable NSDictionary *)dict;
- (NSArray<NSString *> *)parsedStopSequences;
@end

@interface RPProvider : NSObject <NSCopying>
@property (nonatomic, copy) NSString *providerId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *baseURL;              // e.g. https://api.openai.com/v1
@property (nonatomic, copy) NSString *defaultModel;         // e.g. gpt-4o-mini
@property (nonatomic, copy) NSString *customHeadersJSON;    // optional JSON object of extra headers
@property (nonatomic, assign) NSTimeInterval timeoutSeconds;// default 90
@property (nonatomic, assign) BOOL requiresAPIKey;          // NO for Ollama / LM Studio

+ (NSArray<RPProvider *> *)presetProviders;
- (NSDictionary *)toDictionary;
+ (instancetype)fromDictionary:(NSDictionary *)dict;
- (NSString *)normalizedBaseURL;
@end

@interface RPErrorInfo : NSObject <NSCopying>
@property (nonatomic, strong) NSDate *timestamp;
@property (nonatomic, copy) NSString *providerName;
@property (nonatomic, copy) NSString *requestURL;
@property (nonatomic, copy) NSString *modelName;
@property (nonatomic, assign) NSInteger httpStatusCode;     // 0 if network/transport error
@property (nonatomic, copy) NSString *errorDomain;
@property (nonatomic, assign) NSInteger errorCode;
@property (nonatomic, copy) NSString *summaryMessage;
@property (nonatomic, copy) NSString *rawResponseBody;
@property (nonatomic, copy) NSString *requestSummary;

- (NSDictionary *)toDictionary;
+ (nullable instancetype)fromDictionary:(nullable NSDictionary *)dict;
- (NSString *)formattedReport;
@end

@interface RPMessage : NSObject <NSCopying>
@property (nonatomic, copy) NSString *messageId;
@property (nonatomic, assign) RPMessageRole role;
@property (nonatomic, copy) NSString *content;
@property (nonatomic, copy) NSString *reasoningContent;
@property (nonatomic, strong) NSDate *createdAt;
@property (nonatomic, strong) NSDate *updatedAt;
@property (nonatomic, assign) BOOL isEdited;
@property (nonatomic, assign) BOOL isStreaming;
@property (nonatomic, strong, nullable) RPErrorInfo *errorInfo;

// Alternative generated responses for assistant swiping (◀ 1/3 ▶)
@property (nonatomic, strong) NSMutableArray<NSString *> *versions;
@property (nonatomic, strong) NSMutableArray<NSString *> *reasoningVersions;
@property (nonatomic, assign) NSInteger activeVersionIndex;

+ (instancetype)messageWithRole:(RPMessageRole)role content:(NSString *)content;
- (void)addNewVersion:(NSString *)content reasoning:(NSString *)reasoning;
- (void)selectVersionAtIndex:(NSInteger)index;
- (void)updateCurrentContent:(NSString *)newContent markEdited:(BOOL)edited;
- (NSString *)roleString;
- (NSDictionary *)toDictionary;
+ (instancetype)fromDictionary:(NSDictionary *)dict;
@end

@interface RPConversation : NSObject <NSCopying>
@property (nonatomic, copy) NSString *conversationId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *avatarEmoji;
@property (nonatomic, copy) NSString *avatarColorHex;
@property (nonatomic, copy, nullable) NSString *avatarImageFilename;
@property (nonatomic, copy) NSString *systemPrompt;
@property (nonatomic, copy) NSString *firstMessage;
@property (nonatomic, copy) NSString *userPersonaName;
@property (nonatomic, copy) NSString *userPersonaDescription;

// Optional per-chat overrides (empty = use global default)
@property (nonatomic, copy) NSString *overrideProviderId;
@property (nonatomic, copy) NSString *overrideModel;
@property (nonatomic, assign) BOOL useCustomParams;
@property (nonatomic, strong) RPGenerationParams *customParams;

@property (nonatomic, assign) BOOL isPinned;
@property (nonatomic, strong) NSDate *createdAt;
@property (nonatomic, strong) NSDate *updatedAt;
@property (nonatomic, copy) NSString *lastMessagePreview;

+ (instancetype)newConversationWithTitle:(NSString *)title;
- (UIColor *)avatarColor;
- (NSDictionary *)toDictionary;
+ (instancetype)fromDictionary:(NSDictionary *)dict;
@end

// Shared color helper
UIColor *RPColorFromHex(NSString *hexString);
NSArray<NSString *> *RPAvatarColorPalette(void);

NS_ASSUME_NONNULL_END
