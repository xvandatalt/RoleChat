#import "RPStorageManager.h"
#import "RPKeychainHelper.h"

NSNotificationName const RPConversationsDidChangeNotification = @"RPConversationsDidChangeNotification";
NSNotificationName const RPProvidersDidChangeNotification = @"RPProvidersDidChangeNotification";

@interface RPStorageManager ()
@property (nonatomic, copy) NSString *baseDirectory;
@property (nonatomic, copy) NSString *conversationsDirectory;
@property (nonatomic, copy) NSString *avatarsDirectory;
@property (nonatomic, strong) NSMutableArray<RPProvider *> *cachedProviders;
@property (nonatomic, copy) NSString *cachedDefaultProviderId;
@property (nonatomic, strong) RPGenerationParams *cachedGlobalParams;
@property (nonatomic, strong) NSMutableArray<RPConversation *> *cachedConversations;
@end

@implementation RPStorageManager

+ (instancetype)sharedManager {
    static RPStorageManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[RPStorageManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSArray<NSString *> *paths = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES);
        NSString *docs = paths.firstObject ?: NSTemporaryDirectory();
        _baseDirectory = [docs stringByAppendingPathComponent:@"RoleChatData"];
        _conversationsDirectory = [_baseDirectory stringByAppendingPathComponent:@"conversations"];
        _avatarsDirectory = [_baseDirectory stringByAppendingPathComponent:@"avatars"];

        NSFileManager *fm = [NSFileManager defaultManager];
        [fm createDirectoryAtPath:_baseDirectory withIntermediateDirectories:YES attributes:nil error:nil];
        [fm createDirectoryAtPath:_conversationsDirectory withIntermediateDirectories:YES attributes:nil error:nil];
        [fm createDirectoryAtPath:_avatarsDirectory withIntermediateDirectories:YES attributes:nil error:nil];

        [self loadState];
    }
    return self;
}

#pragma mark - File Paths & JSON Helpers

- (NSString *)settingsFilePath {
    return [self.baseDirectory stringByAppendingPathComponent:@"settings.json"];
}

- (NSString *)conversationsIndexPath {
    return [self.baseDirectory stringByAppendingPathComponent:@"conversations_index.json"];
}

- (NSString *)messagesFilePathForId:(NSString *)conversationId {
    return [self.conversationsDirectory stringByAppendingPathComponent:[NSString stringWithFormat:@"%@.json", conversationId]];
}

- (nullable id)readJSONAtPath:(NSString *)path {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return nil;
    return [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
}

- (BOOL)writeJSON:(id)obj toPath:(NSString *)path {
    if (![NSJSONSerialization isValidJSONObject:obj]) return NO;
    NSData *data = [NSJSONSerialization dataWithJSONObject:obj options:NSJSONWritingPrettyPrinted error:nil];
    if (!data) return NO;
    return [data writeToFile:path options:NSDataWritingAtomic error:nil];
}

#pragma mark - Load & Persist

- (void)loadState {
    // Load settings & providers
    NSDictionary *settings = [self readJSONAtPath:[self settingsFilePath]];
    self.cachedProviders = [NSMutableArray array];
    if ([settings isKindOfClass:[NSDictionary class]]) {
        NSArray *rawProviders = settings[@"providers"];
        if ([rawProviders isKindOfClass:[NSArray class]]) {
            for (NSDictionary *d in rawProviders) {
                if ([d isKindOfClass:[NSDictionary class]]) {
                    [self.cachedProviders addObject:[RPProvider fromDictionary:d]];
                }
            }
        }
        id defId = settings[@"defaultProviderId"];
        self.cachedDefaultProviderId = [defId isKindOfClass:[NSString class]] ? defId : @"";
        self.cachedGlobalParams = [RPGenerationParams fromDictionary:settings[@"globalParams"]];
    } else {
        self.cachedGlobalParams = [RPGenerationParams defaultParams];
        self.cachedDefaultProviderId = @"";
    }

    // Load conversations index
    self.cachedConversations = [NSMutableArray array];
    NSArray *rawConvs = [self readJSONAtPath:[self conversationsIndexPath]];
    if ([rawConvs isKindOfClass:[NSArray class]]) {
        for (NSDictionary *d in rawConvs) {
            if ([d isKindOfClass:[NSDictionary class]]) {
                [self.cachedConversations addObject:[RPConversation fromDictionary:d]];
            }
        }
    } else {
        // First launch: seed a sample roleplay character
        RPConversation *starter = [RPConversation newConversationWithTitle:@"Lyra — Thư viện Cổ"];
        starter.avatarEmoji = @"🌙";
        starter.avatarColorHex = @"#5856D6";
        starter.systemPrompt = @"Bạn nhập vai Lyra, người giữ sách bí ẩn tại một thư viện cổ giữa lòng thành phố về đêm. Hãy trả lời tự nhiên bằng tiếng Việt, kết hợp *hành động trong dấu sao* và lời thoại giàu cảm xúc, luôn giữ đúng tính cách nhân vật.";
        starter.firstMessage = @"*Ánh đèn dầu khẽ rung lên khi cánh cửa gỗ nặng nề hé mở. Lyra ngẩng đầu khỏi cuốn sổ da cũ, đôi mắt ánh lên nét tò mò.*\n\nChào người lữ hành. Đã khuya thế này rồi, bạn đang tìm cuốn sách nào hay mang theo một câu chuyện cần được lắng nghe?";
        starter.lastMessagePreview = starter.firstMessage;
        [self.cachedConversations addObject:starter];

        RPMessage *greeting = [RPMessage messageWithRole:RPMessageRoleAssistant content:starter.firstMessage];
        [self saveMessages:@[greeting] forConversationId:starter.conversationId];
        [self persistConversationsIndex];
    }
    [self sortConversations];
}

- (void)persistSettings {
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:self.cachedProviders.count];
    for (RPProvider *p in self.cachedProviders) {
        [arr addObject:[p toDictionary]];
    }
    NSDictionary *settings = @{
        @"providers": arr,
        @"defaultProviderId": self.cachedDefaultProviderId ?: @"",
        @"globalParams": [(self.cachedGlobalParams ?: [RPGenerationParams defaultParams]) toDictionary]
    };
    [self writeJSON:settings toPath:[self settingsFilePath]];
}

- (void)persistConversationsIndex {
    [self sortConversations];
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:self.cachedConversations.count];
    for (RPConversation *c in self.cachedConversations) {
        [arr addObject:[c toDictionary]];
    }
    [self writeJSON:arr toPath:[self conversationsIndexPath]];
}

- (void)sortConversations {
    [self.cachedConversations sortUsingComparator:^NSComparisonResult(RPConversation *a, RPConversation *b) {
        if (a.isPinned != b.isPinned) {
            return a.isPinned ? NSOrderedAscending : NSOrderedDescending;
        }
        return [b.updatedAt compare:a.updatedAt];
    }];
}

#pragma mark - Providers & Global Params

- (NSArray<RPProvider *> *)providers {
    return [self.cachedProviders copy];
}

- (nullable RPProvider *)providerWithId:(NSString *)providerId {
    if (providerId.length == 0) return nil;
    for (RPProvider *p in self.cachedProviders) {
        if ([p.providerId isEqualToString:providerId]) return p;
    }
    return nil;
}

- (nullable RPProvider *)defaultProvider {
    RPProvider *p = [self providerWithId:self.cachedDefaultProviderId];
    if (p) return p;
    return self.cachedProviders.firstObject;
}

- (NSString *)defaultProviderId {
    return self.cachedDefaultProviderId ?: @"";
}

- (void)setDefaultProviderId:(NSString *)providerId {
    self.cachedDefaultProviderId = providerId ?: @"";
    [self persistSettings];
    [[NSNotificationCenter defaultCenter] postNotificationName:RPProvidersDidChangeNotification object:nil];
}

- (void)saveProvider:(RPProvider *)provider {
    NSInteger existingIndex = NSNotFound;
    for (NSUInteger i = 0; i < self.cachedProviders.count; i++) {
        if ([self.cachedProviders[i].providerId isEqualToString:provider.providerId]) {
            existingIndex = (NSInteger)i;
            break;
        }
    }
    if (existingIndex != NSNotFound) {
        self.cachedProviders[existingIndex] = [provider copy];
    } else {
        [self.cachedProviders addObject:[provider copy]];
        if (self.cachedDefaultProviderId.length == 0) {
            self.cachedDefaultProviderId = provider.providerId;
        }
    }
    [self persistSettings];
    [[NSNotificationCenter defaultCenter] postNotificationName:RPProvidersDidChangeNotification object:nil];
}

- (void)deleteProviderWithId:(NSString *)providerId {
    for (NSUInteger i = 0; i < self.cachedProviders.count; i++) {
        if ([self.cachedProviders[i].providerId isEqualToString:providerId]) {
            [self.cachedProviders removeObjectAtIndex:i];
            break;
        }
    }
    [RPKeychainHelper deleteAPIKeyForProviderId:providerId];
    if ([self.cachedDefaultProviderId isEqualToString:providerId]) {
        self.cachedDefaultProviderId = self.cachedProviders.firstObject.providerId ?: @"";
    }
    [self persistSettings];
    [[NSNotificationCenter defaultCenter] postNotificationName:RPProvidersDidChangeNotification object:nil];
}

- (RPGenerationParams *)globalParams {
    return [self.cachedGlobalParams copy];
}

- (void)saveGlobalParams:(RPGenerationParams *)params {
    self.cachedGlobalParams = [params copy];
    [self persistSettings];
}

#pragma mark - Effective Resolution

- (nullable RPProvider *)effectiveProviderForConversation:(RPConversation *)conversation {
    if (conversation.overrideProviderId.length > 0) {
        RPProvider *override = [self providerWithId:conversation.overrideProviderId];
        if (override) return override;
    }
    return [self defaultProvider];
}

- (NSString *)effectiveModelForConversation:(RPConversation *)conversation {
    if (conversation.overrideModel.length > 0) {
        return conversation.overrideModel;
    }
    RPProvider *p = [self effectiveProviderForConversation:conversation];
    return p.defaultModel ?: @"";
}

- (RPGenerationParams *)effectiveParamsForConversation:(RPConversation *)conversation {
    if (conversation.useCustomParams && conversation.customParams) {
        return [conversation.customParams copy];
    }
    return [self globalParams];
}

#pragma mark - Conversations

- (NSArray<RPConversation *> *)conversations {
    return [self.cachedConversations copy];
}

- (nullable RPConversation *)conversationWithId:(NSString *)conversationId {
    for (RPConversation *c in self.cachedConversations) {
        if ([c.conversationId isEqualToString:conversationId]) return c;
    }
    return nil;
}

- (void)saveConversation:(RPConversation *)conversation {
    NSInteger existingIndex = NSNotFound;
    for (NSUInteger i = 0; i < self.cachedConversations.count; i++) {
        if ([self.cachedConversations[i].conversationId isEqualToString:conversation.conversationId]) {
            existingIndex = (NSInteger)i;
            break;
        }
    }
    if (existingIndex != NSNotFound) {
        self.cachedConversations[existingIndex] = [conversation copy];
    } else {
        [self.cachedConversations addObject:[conversation copy]];
    }
    [self persistConversationsIndex];
    [[NSNotificationCenter defaultCenter] postNotificationName:RPConversationsDidChangeNotification object:nil];
}

- (void)deleteConversationWithId:(NSString *)conversationId {
    RPConversation *target = [self conversationWithId:conversationId];
    if (target.avatarImageFilename.length > 0) {
        NSString *avatarPath = [self.avatarsDirectory stringByAppendingPathComponent:target.avatarImageFilename];
        [[NSFileManager defaultManager] removeItemAtPath:avatarPath error:nil];
    }
    [[NSFileManager defaultManager] removeItemAtPath:[self messagesFilePathForId:conversationId] error:nil];

    for (NSUInteger i = 0; i < self.cachedConversations.count; i++) {
        if ([self.cachedConversations[i].conversationId isEqualToString:conversationId]) {
            [self.cachedConversations removeObjectAtIndex:i];
            break;
        }
    }
    [self persistConversationsIndex];
    [[NSNotificationCenter defaultCenter] postNotificationName:RPConversationsDidChangeNotification object:nil];
}

- (RPConversation *)duplicateConversation:(RPConversation *)conversation includeMessages:(BOOL)includeMessages {
    RPConversation *copy = [conversation copy];
    copy.conversationId = [[NSUUID UUID] UUIDString];
    copy.title = [NSString stringWithFormat:@"%@ (Bản sao)", conversation.title];
    copy.createdAt = [NSDate date];
    copy.updatedAt = copy.createdAt;
    copy.isPinned = NO;
    copy.avatarImageFilename = nil;

    if (conversation.avatarImageFilename.length > 0) {
        UIImage *img = [self avatarImageForFilename:conversation.avatarImageFilename];
        if (img) {
            copy.avatarImageFilename = [self saveAvatarImage:img forConversationId:copy.conversationId];
        }
    }

    if (includeMessages) {
        NSArray<RPMessage *> *msgs = [self messagesForConversationId:conversation.conversationId];
        [self saveMessages:msgs forConversationId:copy.conversationId];
    } else if (copy.firstMessage.length > 0) {
        RPMessage *greeting = [RPMessage messageWithRole:RPMessageRoleAssistant content:copy.firstMessage];
        [self saveMessages:@[greeting] forConversationId:copy.conversationId];
        copy.lastMessagePreview = copy.firstMessage;
    } else {
        copy.lastMessagePreview = @"Chưa có tin nhắn";
    }

    [self saveConversation:copy];
    return copy;
}

- (NSArray<RPConversation *> *)searchConversationsWithQuery:(NSString *)query {
    NSString *trimmed = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmed.length == 0) return [self conversations];

    NSMutableArray<RPConversation *> *results = [NSMutableArray array];
    for (RPConversation *c in self.cachedConversations) {
        if ([c.title localizedCaseInsensitiveContainsString:trimmed] ||
            [c.systemPrompt localizedCaseInsensitiveContainsString:trimmed] ||
            [c.lastMessagePreview localizedCaseInsensitiveContainsString:trimmed]) {
            [results addObject:c];
            continue;
        }
        NSArray<RPMessage *> *msgs = [self messagesForConversationId:c.conversationId];
        for (RPMessage *m in msgs) {
            if ([m.content localizedCaseInsensitiveContainsString:trimmed]) {
                [results addObject:c];
                break;
            }
        }
    }
    return results;
}

#pragma mark - Messages

- (NSMutableArray<RPMessage *> *)messagesForConversationId:(NSString *)conversationId {
    NSMutableArray<RPMessage *> *result = [NSMutableArray array];
    NSArray *raw = [self readJSONAtPath:[self messagesFilePathForId:conversationId]];
    if ([raw isKindOfClass:[NSArray class]]) {
        for (NSDictionary *d in raw) {
            if ([d isKindOfClass:[NSDictionary class]]) {
                [result addObject:[RPMessage fromDictionary:d]];
            }
        }
    }
    return result;
}

- (void)saveMessages:(NSArray<RPMessage *> *)messages forConversationId:(NSString *)conversationId {
    NSMutableArray *arr = [NSMutableArray arrayWithCapacity:messages.count];
    for (RPMessage *m in messages) {
        [arr addObject:[m toDictionary]];
    }
    [self writeJSON:arr toPath:[self messagesFilePathForId:conversationId]];
}

#pragma mark - Avatars

- (nullable UIImage *)avatarImageForFilename:(nullable NSString *)filename {
    if (filename.length == 0) return nil;
    NSString *path = [self.avatarsDirectory stringByAppendingPathComponent:filename];
    return [UIImage imageWithContentsOfFile:path];
}

- (nullable NSString *)saveAvatarImage:(UIImage *)image forConversationId:(NSString *)conversationId {
    if (!image || conversationId.length == 0) return nil;
    // Resize down to 256x256 max to keep storage light
    CGFloat maxDim = 256.0;
    CGSize orig = image.size;
    CGFloat scale = MIN(maxDim / MAX(orig.width, 1.0), maxDim / MAX(orig.height, 1.0));
    UIImage *finalImg = image;
    if (scale < 1.0) {
        CGSize newSize = CGSizeMake(floor(orig.width * scale), floor(orig.height * scale));
        UIGraphicsBeginImageContextWithOptions(newSize, NO, 1.0);
        [image drawInRect:CGRectMake(0, 0, newSize.width, newSize.height)];
        finalImg = UIGraphicsGetImageFromCurrentImageContext() ?: image;
        UIGraphicsEndImageContext();
    }
    NSData *jpeg = UIImageJPEGRepresentation(finalImg, 0.82);
    if (!jpeg) return nil;
    NSString *filename = [NSString stringWithFormat:@"%@.jpg", conversationId];
    NSString *path = [self.avatarsDirectory stringByAppendingPathComponent:filename];
    if ([jpeg writeToFile:path options:NSDataWritingAtomic error:nil]) {
        return filename;
    }
    return nil;
}

#pragma mark - Backup & Export

- (nullable NSData *)exportFullBackupJSONData {
    NSMutableArray *providersArr = [NSMutableArray array];
    for (RPProvider *p in self.cachedProviders) {
        [providersArr addObject:[p toDictionary]];
    }
    NSMutableArray *convsArr = [NSMutableArray array];
    NSMutableDictionary *messagesMap = [NSMutableDictionary dictionary];
    for (RPConversation *c in self.cachedConversations) {
        [convsArr addObject:[c toDictionary]];
        NSArray<RPMessage *> *msgs = [self messagesForConversationId:c.conversationId];
        NSMutableArray *mArr = [NSMutableArray arrayWithCapacity:msgs.count];
        for (RPMessage *m in msgs) {
            [mArr addObject:[m toDictionary]];
        }
        messagesMap[c.conversationId] = mArr;
    }
    NSDictionary *payload = @{
        @"format": @"RoleChatBackup",
        @"version": @1,
        @"exportedAt": @([[NSDate date] timeIntervalSince1970]),
        @"defaultProviderId": self.cachedDefaultProviderId ?: @"",
        @"globalParams": [(self.cachedGlobalParams ?: [RPGenerationParams defaultParams]) toDictionary],
        @"providers": providersArr,
        @"conversations": convsArr,
        @"messages": messagesMap
    };
    return [NSJSONSerialization dataWithJSONObject:payload options:NSJSONWritingPrettyPrinted error:nil];
}

- (BOOL)importFullBackupJSONData:(NSData *)data error:(NSError **)error {
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (![obj isKindOfClass:[NSDictionary class]]) {
        if (error && !*error) {
            *error = [NSError errorWithDomain:@"RoleChatBackup" code:1 userInfo:@{NSLocalizedDescriptionKey: @"Tệp JSON không hợp lệ."}];
        }
        return NO;
    }
    NSDictionary *dict = (NSDictionary *)obj;
    if (![dict[@"format"] isEqualToString:@"RoleChatBackup"]) {
        if (error) {
            *error = [NSError errorWithDomain:@"RoleChatBackup" code:2 userInfo:@{NSLocalizedDescriptionKey: @"Không đúng định dạng bản sao lưu RoleChat."}];
        }
        return NO;
    }

    NSArray *rawProviders = dict[@"providers"];
    if ([rawProviders isKindOfClass:[NSArray class]]) {
        for (NSDictionary *pd in rawProviders) {
            if ([pd isKindOfClass:[NSDictionary class]]) {
                RPProvider *p = [RPProvider fromDictionary:pd];
                [self saveProvider:p];
            }
        }
    }
    if ([dict[@"globalParams"] isKindOfClass:[NSDictionary class]]) {
        [self saveGlobalParams:[RPGenerationParams fromDictionary:dict[@"globalParams"]]];
    }
    NSDictionary *messagesMap = [dict[@"messages"] isKindOfClass:[NSDictionary class]] ? dict[@"messages"] : @{};
    NSArray *rawConvs = dict[@"conversations"];
    if ([rawConvs isKindOfClass:[NSArray class]]) {
        for (NSDictionary *cd in rawConvs) {
            if (![cd isKindOfClass:[NSDictionary class]]) continue;
            RPConversation *c = [RPConversation fromDictionary:cd];
            NSArray *rawMsgs = messagesMap[c.conversationId];
            if ([rawMsgs isKindOfClass:[NSArray class]]) {
                NSMutableArray<RPMessage *> *msgs = [NSMutableArray array];
                for (NSDictionary *md in rawMsgs) {
                    if ([md isKindOfClass:[NSDictionary class]]) {
                        [msgs addObject:[RPMessage fromDictionary:md]];
                    }
                }
                [self saveMessages:msgs forConversationId:c.conversationId];
            }
            [self saveConversation:c];
        }
    }
    return YES;
}

- (NSString *)exportConversationAsMarkdown:(RPConversation *)conversation {
    NSMutableString *md = [NSMutableString string];
    [md appendFormat:@"# %@\n\n", conversation.title];
    if (conversation.systemPrompt.length > 0) {
        [md appendFormat:@"> **System Prompt:**\n> %@\n\n", [conversation.systemPrompt stringByReplacingOccurrencesOfString:@"\n" withString:@"\n> "]];
    }
    [md appendString:@"---\n\n"];
    NSArray<RPMessage *> *msgs = [self messagesForConversationId:conversation.conversationId];
    NSString *userName = conversation.userPersonaName.length ? conversation.userPersonaName : @"Bạn";
    for (RPMessage *m in msgs) {
        if (m.errorInfo) continue;
        NSString *speaker = (m.role == RPMessageRoleUser) ? userName : conversation.title;
        NSString *editedTag = m.isEdited ? @" *(đã chỉnh sửa)*" : @"";
        [md appendFormat:@"### %@%@\n\n%@\n\n", speaker, editedTag, m.content];
    }
    return md;
}

@end
