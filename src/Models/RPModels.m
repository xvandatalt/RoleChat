#import "RPModels.h"

static NSString *RPStringOrDefault(NSDictionary *dict, NSString *key, NSString *fallback) {
    id val = dict[key];
    if ([val isKindOfClass:[NSString class]]) return val;
    if ([val isKindOfClass:[NSNumber class]]) return [(NSNumber *)val stringValue];
    return fallback;
}

static NSString * _Nullable RPStringOrNil(NSDictionary *dict, NSString *key) {
    id val = dict[key];
    if ([val isKindOfClass:[NSString class]] && [(NSString *)val length] > 0) return val;
    return nil;
}

static double RPDoubleOrDefault(NSDictionary *dict, NSString *key, double fallback) {
    id val = dict[key];
    if ([val isKindOfClass:[NSNumber class]]) return [(NSNumber *)val doubleValue];
    if ([val isKindOfClass:[NSString class]]) return [(NSString *)val doubleValue];
    return fallback;
}

static NSInteger RPIntOrDefault(NSDictionary *dict, NSString *key, NSInteger fallback) {
    id val = dict[key];
    if ([val isKindOfClass:[NSNumber class]]) return [(NSNumber *)val integerValue];
    if ([val isKindOfClass:[NSString class]]) return [(NSString *)val integerValue];
    return fallback;
}

static BOOL RPBoolOrDefault(NSDictionary *dict, NSString *key, BOOL fallback) {
    id val = dict[key];
    if ([val isKindOfClass:[NSNumber class]]) return [(NSNumber *)val boolValue];
    return fallback;
}

static NSDate *RPDateOrNow(NSDictionary *dict, NSString *key) {
    id val = dict[key];
    if ([val isKindOfClass:[NSNumber class]]) {
        return [NSDate dateWithTimeIntervalSince1970:[(NSNumber *)val doubleValue]];
    }
    return [NSDate date];
}

UIColor *RPColorFromHex(NSString *hexString) {
    NSString *clean = [[hexString stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];
    if ([clean hasPrefix:@"#"]) clean = [clean substringFromIndex:1];
    if (clean.length != 6) return [UIColor systemIndigoColor];
    unsigned int rgb = 0;
    [[NSScanner scannerWithString:clean] scanHexInt:&rgb];
    return [UIColor colorWithRed:((rgb & 0xFF0000) >> 16) / 255.0
                           green:((rgb & 0x00FF00) >> 8) / 255.0
                            blue:(rgb & 0x0000FF) / 255.0
                           alpha:1.0];
}

NSArray<NSString *> *RPAvatarColorPalette(void) {
    return @[
        @"#5856D6", @"#007AFF", @"#AF52DE", @"#FF2D55",
        @"#FF9500", @"#34C759", @"#00C7BE", @"#5AC8FA",
        @"#A2845E", @"#636366"
    ];
}

#pragma mark - RPGenerationParams

@implementation RPGenerationParams

+ (instancetype)defaultParams {
    RPGenerationParams *p = [[RPGenerationParams alloc] init];
    p.temperature = 0.85;
    p.topP = 0.95;
    p.maxTokens = 0;
    p.presencePenalty = 0.0;
    p.frequencyPenalty = 0.0;
    p.streamingEnabled = YES;
    p.contextMessageLimit = 0;
    p.stopSequences = @"";
    p.extraBodyJSON = @"";
    p.showReasoningContent = YES;
    return p;
}

- (id)copyWithZone:(NSZone *)zone {
    RPGenerationParams *c = [[RPGenerationParams allocWithZone:zone] init];
    c.temperature = self.temperature;
    c.topP = self.topP;
    c.maxTokens = self.maxTokens;
    c.presencePenalty = self.presencePenalty;
    c.frequencyPenalty = self.frequencyPenalty;
    c.streamingEnabled = self.streamingEnabled;
    c.contextMessageLimit = self.contextMessageLimit;
    c.stopSequences = [self.stopSequences copy];
    c.extraBodyJSON = [self.extraBodyJSON copy];
    c.showReasoningContent = self.showReasoningContent;
    return c;
}

- (NSDictionary *)toDictionary {
    return @{
        @"temperature": @(self.temperature),
        @"topP": @(self.topP),
        @"maxTokens": @(self.maxTokens),
        @"presencePenalty": @(self.presencePenalty),
        @"frequencyPenalty": @(self.frequencyPenalty),
        @"streamingEnabled": @(self.streamingEnabled),
        @"contextMessageLimit": @(self.contextMessageLimit),
        @"stopSequences": self.stopSequences ?: @"",
        @"extraBodyJSON": self.extraBodyJSON ?: @"",
        @"showReasoningContent": @(self.showReasoningContent)
    };
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    RPGenerationParams *p = [self defaultParams];
    if (![dict isKindOfClass:[NSDictionary class]]) return p;
    p.temperature = RPDoubleOrDefault(dict, @"temperature", 0.85);
    p.topP = RPDoubleOrDefault(dict, @"topP", 0.95);
    p.maxTokens = RPIntOrDefault(dict, @"maxTokens", 0);
    p.presencePenalty = RPDoubleOrDefault(dict, @"presencePenalty", 0.0);
    p.frequencyPenalty = RPDoubleOrDefault(dict, @"frequencyPenalty", 0.0);
    p.streamingEnabled = RPBoolOrDefault(dict, @"streamingEnabled", YES);
    p.contextMessageLimit = RPIntOrDefault(dict, @"contextMessageLimit", 0);
    p.stopSequences = RPStringOrDefault(dict, @"stopSequences", @"");
    p.extraBodyJSON = RPStringOrDefault(dict, @"extraBodyJSON", @"");
    p.showReasoningContent = RPBoolOrDefault(dict, @"showReasoningContent", YES);
    return p;
}

- (NSArray<NSString *> *)parsedStopSequences {
    if (self.stopSequences.length == 0) return @[];
    NSArray<NSString *> *lines = [self.stopSequences componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    NSMutableArray<NSString *> *result = [NSMutableArray array];
    for (NSString *line in lines) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (trimmed.length > 0) [result addObject:trimmed];
    }
    return result;
}

@end

#pragma mark - RPProvider

@implementation RPProvider

+ (instancetype)providerWithName:(NSString *)name
                         baseURL:(NSString *)baseURL
                    defaultModel:(NSString *)defaultModel
                  requiresAPIKey:(BOOL)requiresKey
                   customHeaders:(NSString *)headers {
    RPProvider *p = [[RPProvider alloc] init];
    p.providerId = [[NSUUID UUID] UUIDString];
    p.name = name;
    p.baseURL = baseURL;
    p.defaultModel = defaultModel;
    p.requiresAPIKey = requiresKey;
    p.customHeadersJSON = headers ?: @"";
    p.timeoutSeconds = 90.0;
    return p;
}

+ (NSArray<RPProvider *> *)presetProviders {
    return @[
        [self providerWithName:@"OpenRouter"
                       baseURL:@"https://openrouter.ai/api/v1"
                  defaultModel:@"deepseek/deepseek-chat-v3-0324"
                requiresAPIKey:YES
                 customHeaders:@"{\"HTTP-Referer\": \"https://rolechat.app\", \"X-Title\": \"RoleChat\"}"],
        [self providerWithName:@"OpenAI"
                       baseURL:@"https://api.openai.com/v1"
                  defaultModel:@"gpt-4o-mini"
                requiresAPIKey:YES
                 customHeaders:@""],
        [self providerWithName:@"DeepSeek"
                       baseURL:@"https://api.deepseek.com/v1"
                  defaultModel:@"deepseek-chat"
                requiresAPIKey:YES
                 customHeaders:@""],
        [self providerWithName:@"Groq"
                       baseURL:@"https://api.groq.com/openai/v1"
                  defaultModel:@"llama-3.3-70b-versatile"
                requiresAPIKey:YES
                 customHeaders:@""],
        [self providerWithName:@"NVIDIA NIM"
                       baseURL:@"https://integrate.api.nvidia.com/v1"
                  defaultModel:@"meta/llama-3.3-70b-instruct"
                requiresAPIKey:YES
                 customHeaders:@""],
        [self providerWithName:@"Ollama (LAN)"
                       baseURL:@"http://192.168.1.10:11434/v1"
                  defaultModel:@"llama3.1:8b"
                requiresAPIKey:NO
                 customHeaders:@""],
        [self providerWithName:@"LM Studio (LAN)"
                       baseURL:@"http://192.168.1.10:1234/v1"
                  defaultModel:@"local-model"
                requiresAPIKey:NO
                 customHeaders:@""],
        [self providerWithName:@"Custom OpenAI-Compatible"
                       baseURL:@"https://api.example.com/v1"
                  defaultModel:@""
                requiresAPIKey:YES
                 customHeaders:@""]
    ];
}

- (id)copyWithZone:(NSZone *)zone {
    RPProvider *c = [[RPProvider allocWithZone:zone] init];
    c.providerId = [self.providerId copy];
    c.name = [self.name copy];
    c.baseURL = [self.baseURL copy];
    c.defaultModel = [self.defaultModel copy];
    c.customHeadersJSON = [self.customHeadersJSON copy];
    c.timeoutSeconds = self.timeoutSeconds;
    c.requiresAPIKey = self.requiresAPIKey;
    return c;
}

- (NSDictionary *)toDictionary {
    return @{
        @"providerId": self.providerId ?: [[NSUUID UUID] UUIDString],
        @"name": self.name ?: @"Provider",
        @"baseURL": self.baseURL ?: @"",
        @"defaultModel": self.defaultModel ?: @"",
        @"customHeadersJSON": self.customHeadersJSON ?: @"",
        @"timeoutSeconds": @(self.timeoutSeconds > 0 ? self.timeoutSeconds : 90.0),
        @"requiresAPIKey": @(self.requiresAPIKey)
    };
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    RPProvider *p = [[RPProvider alloc] init];
    p.providerId = RPStringOrDefault(dict, @"providerId", [[NSUUID UUID] UUIDString]);
    p.name = RPStringOrDefault(dict, @"name", @"Provider");
    p.baseURL = RPStringOrDefault(dict, @"baseURL", @"");
    p.defaultModel = RPStringOrDefault(dict, @"defaultModel", @"");
    p.customHeadersJSON = RPStringOrDefault(dict, @"customHeadersJSON", @"");
    p.timeoutSeconds = RPDoubleOrDefault(dict, @"timeoutSeconds", 90.0);
    p.requiresAPIKey = RPBoolOrDefault(dict, @"requiresAPIKey", YES);
    return p;
}

- (NSString *)normalizedBaseURL {
    NSString *trimmed = [self.baseURL stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([trimmed hasSuffix:@"/"]) {
        trimmed = [trimmed substringToIndex:trimmed.length - 1];
    }
    return trimmed;
}

@end

#pragma mark - RPErrorInfo

@implementation RPErrorInfo

- (instancetype)init {
    self = [super init];
    if (self) {
        _timestamp = [NSDate date];
        _providerName = @"";
        _requestURL = @"";
        _modelName = @"";
        _errorDomain = @"";
        _summaryMessage = @"";
        _rawResponseBody = @"";
        _requestSummary = @"";
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    RPErrorInfo *c = [[RPErrorInfo allocWithZone:zone] init];
    c.timestamp = self.timestamp;
    c.providerName = [self.providerName copy];
    c.requestURL = [self.requestURL copy];
    c.modelName = [self.modelName copy];
    c.httpStatusCode = self.httpStatusCode;
    c.errorDomain = [self.errorDomain copy];
    c.errorCode = self.errorCode;
    c.summaryMessage = [self.summaryMessage copy];
    c.rawResponseBody = [self.rawResponseBody copy];
    c.requestSummary = [self.requestSummary copy];
    return c;
}

- (NSDictionary *)toDictionary {
    return @{
        @"timestamp": @([self.timestamp timeIntervalSince1970]),
        @"providerName": self.providerName ?: @"",
        @"requestURL": self.requestURL ?: @"",
        @"modelName": self.modelName ?: @"",
        @"httpStatusCode": @(self.httpStatusCode),
        @"errorDomain": self.errorDomain ?: @"",
        @"errorCode": @(self.errorCode),
        @"summaryMessage": self.summaryMessage ?: @"",
        @"rawResponseBody": self.rawResponseBody ?: @"",
        @"requestSummary": self.requestSummary ?: @""
    };
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    if (![dict isKindOfClass:[NSDictionary class]]) return nil;
    RPErrorInfo *e = [[RPErrorInfo alloc] init];
    e.timestamp = RPDateOrNow(dict, @"timestamp");
    e.providerName = RPStringOrDefault(dict, @"providerName", @"");
    e.requestURL = RPStringOrDefault(dict, @"requestURL", @"");
    e.modelName = RPStringOrDefault(dict, @"modelName", @"");
    e.httpStatusCode = RPIntOrDefault(dict, @"httpStatusCode", 0);
    e.errorDomain = RPStringOrDefault(dict, @"errorDomain", @"");
    e.errorCode = RPIntOrDefault(dict, @"errorCode", 0);
    e.summaryMessage = RPStringOrDefault(dict, @"summaryMessage", @"");
    e.rawResponseBody = RPStringOrDefault(dict, @"rawResponseBody", @"");
    e.requestSummary = RPStringOrDefault(dict, @"requestSummary", @"");
    return e;
}

- (NSString *)formattedReport {
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    df.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    NSMutableString *s = [NSMutableString string];
    [s appendFormat:@"Thời gian: %@\n", [df stringFromDate:self.timestamp ?: [NSDate date]]];
    [s appendFormat:@"Provider: %@\n", self.providerName.length ? self.providerName : @"(không rõ)"];
    [s appendFormat:@"Model: %@\n", self.modelName.length ? self.modelName : @"(không rõ)"];
    [s appendFormat:@"URL: %@\n", self.requestURL.length ? self.requestURL : @"(không rõ)"];
    if (self.httpStatusCode > 0) {
        [s appendFormat:@"HTTP Status: %ld\n", (long)self.httpStatusCode];
    }
    if (self.errorDomain.length > 0) {
        [s appendFormat:@"NSError: %@ (code %ld)\n", self.errorDomain, (long)self.errorCode];
    }
    [s appendFormat:@"\nTóm tắt lỗi:\n%@\n", self.summaryMessage.length ? self.summaryMessage : @"(không có)"];
    if (self.requestSummary.length > 0) {
        [s appendFormat:@"\nThông tin Request:\n%@\n", self.requestSummary];
    }
    if (self.rawResponseBody.length > 0) {
        [s appendFormat:@"\nRaw Response Body:\n%@\n", self.rawResponseBody];
    }
    return s;
}

@end

#pragma mark - RPMessage

@implementation RPMessage

+ (instancetype)messageWithRole:(RPMessageRole)role content:(NSString *)content {
    RPMessage *m = [[RPMessage alloc] init];
    m.messageId = [[NSUUID UUID] UUIDString];
    m.role = role;
    m.content = content ?: @"";
    m.reasoningContent = @"";
    m.createdAt = [NSDate date];
    m.updatedAt = m.createdAt;
    m.versions = [NSMutableArray array];
    m.reasoningVersions = [NSMutableArray array];
    if (role == RPMessageRoleAssistant) {
        [m.versions addObject:m.content];
        [m.reasoningVersions addObject:@""];
    }
    m.activeVersionIndex = 0;
    return m;
}

- (void)addNewVersion:(NSString *)content reasoning:(NSString *)reasoning {
    if (!self.versions) self.versions = [NSMutableArray array];
    if (!self.reasoningVersions) self.reasoningVersions = [NSMutableArray array];
    if (self.versions.count == 0 && self.content.length > 0) {
        [self.versions addObject:self.content];
        [self.reasoningVersions addObject:self.reasoningContent ?: @""];
    }
    [self.versions addObject:content ?: @""];
    [self.reasoningVersions addObject:reasoning ?: @""];
    self.activeVersionIndex = (NSInteger)self.versions.count - 1;
    self.content = content ?: @"";
    self.reasoningContent = reasoning ?: @"";
    self.updatedAt = [NSDate date];
}

- (void)selectVersionAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.versions.count) return;
    self.activeVersionIndex = index;
    self.content = self.versions[index];
    if (index < (NSInteger)self.reasoningVersions.count) {
        self.reasoningContent = self.reasoningVersions[index];
    } else {
        self.reasoningContent = @"";
    }
}

- (void)updateCurrentContent:(NSString *)newContent markEdited:(BOOL)edited {
    self.content = newContent ?: @"";
    if (self.role == RPMessageRoleAssistant) {
        if (!self.versions) self.versions = [NSMutableArray array];
        if (!self.reasoningVersions) self.reasoningVersions = [NSMutableArray array];
        if (self.versions.count == 0) {
            [self.versions addObject:self.content];
            [self.reasoningVersions addObject:self.reasoningContent ?: @""];
            self.activeVersionIndex = 0;
        } else if (self.activeVersionIndex >= 0 && self.activeVersionIndex < (NSInteger)self.versions.count) {
            self.versions[self.activeVersionIndex] = self.content;
            if (self.activeVersionIndex < (NSInteger)self.reasoningVersions.count) {
                self.reasoningVersions[self.activeVersionIndex] = self.reasoningContent ?: @"";
            }
        }
    }
    if (edited) self.isEdited = YES;
    self.updatedAt = [NSDate date];
}

- (NSString *)roleString {
    switch (self.role) {
        case RPMessageRoleUser: return @"user";
        case RPMessageRoleAssistant: return @"assistant";
        case RPMessageRoleSystem: return @"system";
    }
    return @"user";
}

- (id)copyWithZone:(NSZone *)zone {
    RPMessage *c = [[RPMessage allocWithZone:zone] init];
    c.messageId = [self.messageId copy];
    c.role = self.role;
    c.content = [self.content copy];
    c.reasoningContent = [self.reasoningContent copy];
    c.createdAt = self.createdAt;
    c.updatedAt = self.updatedAt;
    c.isEdited = self.isEdited;
    c.isStreaming = self.isStreaming;
    c.errorInfo = [self.errorInfo copy];
    c.versions = [self.versions mutableCopy];
    c.reasoningVersions = [self.reasoningVersions mutableCopy];
    c.activeVersionIndex = self.activeVersionIndex;
    return c;
}

- (NSDictionary *)toDictionary {
    NSMutableDictionary *d = [@{
        @"messageId": self.messageId ?: [[NSUUID UUID] UUIDString],
        @"role": @(self.role),
        @"content": self.content ?: @"",
        @"reasoningContent": self.reasoningContent ?: @"",
        @"createdAt": @([self.createdAt timeIntervalSince1970]),
        @"updatedAt": @([self.updatedAt timeIntervalSince1970]),
        @"isEdited": @(self.isEdited),
        @"versions": self.versions ?: @[],
        @"reasoningVersions": self.reasoningVersions ?: @[],
        @"activeVersionIndex": @(self.activeVersionIndex)
    } mutableCopy];
    if (self.errorInfo) {
        d[@"errorInfo"] = [self.errorInfo toDictionary];
    }
    return d;
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    RPMessage *m = [[RPMessage alloc] init];
    m.messageId = RPStringOrDefault(dict, @"messageId", [[NSUUID UUID] UUIDString]);
    m.role = (RPMessageRole)RPIntOrDefault(dict, @"role", RPMessageRoleUser);
    m.content = RPStringOrDefault(dict, @"content", @"");
    m.reasoningContent = RPStringOrDefault(dict, @"reasoningContent", @"");
    m.createdAt = RPDateOrNow(dict, @"createdAt");
    m.updatedAt = RPDateOrNow(dict, @"updatedAt");
    m.isEdited = RPBoolOrDefault(dict, @"isEdited", NO);
    m.isStreaming = NO;
    m.errorInfo = [RPErrorInfo fromDictionary:dict[@"errorInfo"]];

    id rawVersions = dict[@"versions"];
    if ([rawVersions isKindOfClass:[NSArray class]]) {
        m.versions = [NSMutableArray arrayWithArray:rawVersions];
    } else {
        m.versions = [NSMutableArray array];
    }
    id rawRVersions = dict[@"reasoningVersions"];
    if ([rawRVersions isKindOfClass:[NSArray class]]) {
        m.reasoningVersions = [NSMutableArray arrayWithArray:rawRVersions];
    } else {
        m.reasoningVersions = [NSMutableArray array];
    }
    while (m.reasoningVersions.count < m.versions.count) {
        [m.reasoningVersions addObject:@""];
    }
    m.activeVersionIndex = RPIntOrDefault(dict, @"activeVersionIndex", 0);
    if (m.role == RPMessageRoleAssistant && m.versions.count == 0 && !m.errorInfo) {
        [m.versions addObject:m.content];
        [m.reasoningVersions addObject:m.reasoningContent];
        m.activeVersionIndex = 0;
    }
    return m;
}

@end

#pragma mark - RPConversation

@implementation RPConversation

+ (instancetype)newConversationWithTitle:(NSString *)title {
    RPConversation *c = [[RPConversation alloc] init];
    c.conversationId = [[NSUUID UUID] UUIDString];
    c.title = title.length ? title : @"Nhân vật mới";
    c.avatarEmoji = @"✨";
    NSArray<NSString *> *palette = RPAvatarColorPalette();
    c.avatarColorHex = palette[arc4random_uniform((uint32_t)palette.count)];
    c.systemPrompt = @"";
    c.firstMessage = @"";
    c.userPersonaName = @"Bạn";
    c.userPersonaDescription = @"";
    c.overrideProviderId = @"";
    c.overrideModel = @"";
    c.useCustomParams = NO;
    c.customParams = [RPGenerationParams defaultParams];
    c.isPinned = NO;
    c.createdAt = [NSDate date];
    c.updatedAt = c.createdAt;
    c.lastMessagePreview = @"Chưa có tin nhắn";
    return c;
}

- (UIColor *)avatarColor {
    return RPColorFromHex(self.avatarColorHex ?: @"#5856D6");
}

- (id)copyWithZone:(NSZone *)zone {
    RPConversation *c = [[RPConversation allocWithZone:zone] init];
    c.conversationId = [self.conversationId copy];
    c.title = [self.title copy];
    c.avatarEmoji = [self.avatarEmoji copy];
    c.avatarColorHex = [self.avatarColorHex copy];
    c.avatarImageFilename = [self.avatarImageFilename copy];
    c.systemPrompt = [self.systemPrompt copy];
    c.firstMessage = [self.firstMessage copy];
    c.userPersonaName = [self.userPersonaName copy];
    c.userPersonaDescription = [self.userPersonaDescription copy];
    c.overrideProviderId = [self.overrideProviderId copy];
    c.overrideModel = [self.overrideModel copy];
    c.useCustomParams = self.useCustomParams;
    c.customParams = [self.customParams copy];
    c.isPinned = self.isPinned;
    c.createdAt = self.createdAt;
    c.updatedAt = self.updatedAt;
    c.lastMessagePreview = [self.lastMessagePreview copy];
    return c;
}

- (NSDictionary *)toDictionary {
    NSMutableDictionary *d = [@{
        @"conversationId": self.conversationId ?: [[NSUUID UUID] UUIDString],
        @"title": self.title ?: @"Nhân vật mới",
        @"avatarEmoji": self.avatarEmoji ?: @"✨",
        @"avatarColorHex": self.avatarColorHex ?: @"#5856D6",
        @"systemPrompt": self.systemPrompt ?: @"",
        @"firstMessage": self.firstMessage ?: @"",
        @"userPersonaName": self.userPersonaName ?: @"Bạn",
        @"userPersonaDescription": self.userPersonaDescription ?: @"",
        @"overrideProviderId": self.overrideProviderId ?: @"",
        @"overrideModel": self.overrideModel ?: @"",
        @"useCustomParams": @(self.useCustomParams),
        @"customParams": [(self.customParams ?: [RPGenerationParams defaultParams]) toDictionary],
        @"isPinned": @(self.isPinned),
        @"createdAt": @([self.createdAt timeIntervalSince1970]),
        @"updatedAt": @([self.updatedAt timeIntervalSince1970]),
        @"lastMessagePreview": self.lastMessagePreview ?: @""
    } mutableCopy];
    if (self.avatarImageFilename.length > 0) {
        d[@"avatarImageFilename"] = self.avatarImageFilename;
    }
    return d;
}

+ (instancetype)fromDictionary:(NSDictionary *)dict {
    RPConversation *c = [[RPConversation alloc] init];
    c.conversationId = RPStringOrDefault(dict, @"conversationId", [[NSUUID UUID] UUIDString]);
    c.title = RPStringOrDefault(dict, @"title", @"Nhân vật mới");
    c.avatarEmoji = RPStringOrDefault(dict, @"avatarEmoji", @"✨");
    c.avatarColorHex = RPStringOrDefault(dict, @"avatarColorHex", @"#5856D6");
    c.avatarImageFilename = RPStringOrNil(dict, @"avatarImageFilename");
    c.systemPrompt = RPStringOrDefault(dict, @"systemPrompt", @"");
    c.firstMessage = RPStringOrDefault(dict, @"firstMessage", @"");
    c.userPersonaName = RPStringOrDefault(dict, @"userPersonaName", @"Bạn");
    c.userPersonaDescription = RPStringOrDefault(dict, @"userPersonaDescription", @"");
    c.overrideProviderId = RPStringOrDefault(dict, @"overrideProviderId", @"");
    c.overrideModel = RPStringOrDefault(dict, @"overrideModel", @"");
    c.useCustomParams = RPBoolOrDefault(dict, @"useCustomParams", NO);
    c.customParams = [RPGenerationParams fromDictionary:dict[@"customParams"]];
    c.isPinned = RPBoolOrDefault(dict, @"isPinned", NO);
    c.createdAt = RPDateOrNow(dict, @"createdAt");
    c.updatedAt = RPDateOrNow(dict, @"updatedAt");
    c.lastMessagePreview = RPStringOrDefault(dict, @"lastMessagePreview", @"");
    return c;
}

@end
