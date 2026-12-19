#import "RPGenerationManager.h"
#import "RPStorageManager.h"
#import "RPKeychainHelper.h"
#import "../Network/RPAPIClient.h"
#import <UIKit/UIKit.h>
#import <AVFoundation/AVFoundation.h>
#import <UserNotifications/UserNotifications.h>
#import <QuartzCore/QuartzCore.h>

NSNotificationName const RPGenerationDidUpdateNotification = @"RPGenerationDidUpdateNotification";
NSNotificationName const RPGenerationDidFinishNotification = @"RPGenerationDidFinishNotification";

static NSString *const kRPBgGenEnabledKey = @"RoleChat.BackgroundGenEnabled";
static NSString *const kRPBgNotifyEnabledKey = @"RoleChat.BackgroundNotifyEnabled";

@interface RPActiveGenerationJob : NSObject
@property (nonatomic, strong) RPConversation *conversation;
@property (nonatomic, strong) NSMutableArray<RPMessage *> *messages;
@property (nonatomic, copy) NSString *targetMessageId;
@property (nonatomic, strong, nullable) RPAPIRequestHandle *requestHandle;
@property (nonatomic, assign) CFTimeInterval lastPersistTime;
@end

@implementation RPActiveGenerationJob
@end

@interface RPGenerationManager ()
@property (nonatomic, strong) NSMutableDictionary<NSString *, RPActiveGenerationJob *> *jobs;
@property (nonatomic, assign) UIBackgroundTaskIdentifier bgTaskId;
@property (nonatomic, strong, nullable) AVAudioPlayer *silentPlayer;
@property (nonatomic, assign) BOOL isInBackground;
@end

@implementation RPGenerationManager

+ (instancetype)sharedManager {
    static RPGenerationManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[RPGenerationManager alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _jobs = [NSMutableDictionary dictionary];
        _bgTaskId = UIBackgroundTaskInvalid;
        NSUserDefaults *ud = [NSUserDefaults standardUserDefaults];
        if ([ud objectForKey:kRPBgGenEnabledKey] != nil) {
            _backgroundGenerationEnabled = [ud boolForKey:kRPBgGenEnabledKey];
        } else {
            _backgroundGenerationEnabled = YES;
        }
        if ([ud objectForKey:kRPBgNotifyEnabledKey] != nil) {
            _notifyOnBackgroundComplete = [ud boolForKey:kRPBgNotifyEnabledKey];
        } else {
            _notifyOnBackgroundComplete = YES;
        }
    }
    return self;
}

- (void)setBackgroundGenerationEnabled:(BOOL)backgroundGenerationEnabled {
    _backgroundGenerationEnabled = backgroundGenerationEnabled;
    [[NSUserDefaults standardUserDefaults] setBool:backgroundGenerationEnabled forKey:kRPBgGenEnabledKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    if (!backgroundGenerationEnabled) {
        [self stopSilentAudioKeepAlive];
    }
}

- (void)setNotifyOnBackgroundComplete:(BOOL)notifyOnBackgroundComplete {
    _notifyOnBackgroundComplete = notifyOnBackgroundComplete;
    [[NSUserDefaults standardUserDefaults] setBool:notifyOnBackgroundComplete forKey:kRPBgNotifyEnabledKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    if (notifyOnBackgroundComplete) {
        [self requestNotificationPermissionIfNeeded];
    }
}

- (void)requestNotificationPermissionIfNeeded {
    if (!self.notifyOnBackgroundComplete) return;
    UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
    [center requestAuthorizationWithOptions:(UNAuthorizationOptionAlert | UNAuthorizationOptionSound | UNAuthorizationOptionBadge)
                          completionHandler:^(BOOL granted, NSError * _Nullable error) {
        // Handled silently
    }];
}

#pragma mark - Background Keep-Alive (iOS + TrollStore)

- (NSData *)createSilentWAVData {
    // 1 second of 8000 Hz, 8-bit mono unsigned PCM silence (0x80)
    uint32_t sampleRate = 8000;
    uint32_t dataSize = sampleRate;
    uint32_t fileSize = 36 + dataSize;
    NSMutableData *wav = [NSMutableData dataWithCapacity:44 + dataSize];

    [wav appendBytes:"RIFF" length:4];
    [wav appendBytes:&fileSize length:4];
    [wav appendBytes:"WAVE" length:4];
    [wav appendBytes:"fmt " length:4];
    uint32_t fmtSize = 16;
    uint16_t audioFormat = 1; // PCM
    uint16_t numChannels = 1;
    uint32_t byteRate = sampleRate;
    uint16_t blockAlign = 1;
    uint16_t bitsPerSample = 8;
    [wav appendBytes:&fmtSize length:4];
    [wav appendBytes:&audioFormat length:2];
    [wav appendBytes:&numChannels length:2];
    [wav appendBytes:&sampleRate length:4];
    [wav appendBytes:&byteRate length:4];
    [wav appendBytes:&blockAlign length:2];
    [wav appendBytes:&bitsPerSample length:2];
    [wav appendBytes:"data" length:4];
    [wav appendBytes:&dataSize length:4];

    NSMutableData *silence = [NSMutableData dataWithLength:dataSize];
    memset(silence.mutableBytes, 0x80, dataSize);
    [wav appendData:silence];
    return wav;
}

- (void)beginBackgroundProtectionIfNeeded {
    if (!self.backgroundGenerationEnabled || self.jobs.count == 0) return;

    if (self.bgTaskId == UIBackgroundTaskInvalid) {
        __weak typeof(self) weakSelf = self;
        self.bgTaskId = [[UIApplication sharedApplication] beginBackgroundTaskWithName:@"RoleChat.AIGeneration" expirationHandler:^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            [strongSelf endBackgroundTaskIfNeeded];
        }];
    }

    if (self.isInBackground) {
        [self startSilentAudioKeepAlive];
    }
}

- (void)endBackgroundTaskIfNeeded {
    if (self.bgTaskId != UIBackgroundTaskInvalid) {
        UIBackgroundTaskIdentifier tid = self.bgTaskId;
        self.bgTaskId = UIBackgroundTaskInvalid;
        [[UIApplication sharedApplication] endBackgroundTask:tid];
    }
}

- (void)startSilentAudioKeepAlive {
    if (!self.backgroundGenerationEnabled || self.jobs.count == 0) return;
    if (self.silentPlayer && self.silentPlayer.isPlaying) return;

    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    [session setCategory:AVAudioSessionCategoryPlayback
             withOptions:AVAudioSessionCategoryOptionMixWithOthers
                   error:&err];
    [session setActive:YES error:&err];

    if (!self.silentPlayer) {
        NSData *wav = [self createSilentWAVData];
        self.silentPlayer = [[AVAudioPlayer alloc] initWithData:wav error:&err];
        self.silentPlayer.numberOfLoops = -1;
        self.silentPlayer.volume = 0.0;
        [self.silentPlayer prepareToPlay];
    }
    [self.silentPlayer play];
}

- (void)stopSilentAudioKeepAlive {
    if (self.silentPlayer) {
        [self.silentPlayer stop];
        self.silentPlayer = nil;
    }
    [[AVAudioSession sharedInstance] setActive:NO
                                   withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation
                                         error:nil];
}

- (void)updateKeepAliveState {
    if (self.jobs.count == 0) {
        [self stopSilentAudioKeepAlive];
        [self endBackgroundTaskIfNeeded];
    } else if (self.isInBackground && self.backgroundGenerationEnabled) {
        [self beginBackgroundProtectionIfNeeded];
        [self startSilentAudioKeepAlive];
    }
}

- (void)handleDidEnterBackground {
    self.isInBackground = YES;
    if (self.jobs.count > 0 && self.backgroundGenerationEnabled) {
        [self beginBackgroundProtectionIfNeeded];
        [self startSilentAudioKeepAlive];
    }
}

- (void)handleWillEnterForeground {
    self.isInBackground = NO;
    [self stopSilentAudioKeepAlive];
    if (self.jobs.count == 0) {
        [self endBackgroundTaskIfNeeded];
    }
}

#pragma mark - Local Notification on Background Completion

- (void)postCompletionNotificationForConversation:(RPConversation *)conv preview:(NSString *)preview isError:(BOOL)isError {
    if (!self.notifyOnBackgroundComplete || !self.isInBackground) return;
    UNMutableNotificationContent *content = [[UNMutableNotificationContent alloc] init];
    content.title = conv.title.length ? conv.title : @"RoleChat";
    if (isError) {
        content.body = [NSString stringWithFormat:@"⚠️ Lỗi tạo phản hồi: %@", preview.length ? preview : @"Vui lòng kiểm tra chi tiết."];
    } else {
        NSString *clean = [preview stringByReplacingOccurrencesOfString:@"*" withString:@""];
        if (clean.length > 140) {
            clean = [[clean substringToIndex:140] stringByAppendingString:@"…"];
        }
        content.body = clean.length ? clean : @"Đã trả lời xong.";
    }
    content.sound = [UNNotificationSound defaultSound];

    UNNotificationRequest *req = [UNNotificationRequest requestWithIdentifier:[[NSUUID UUID] UUIDString]
                                                                      content:content
                                                                      trigger:nil];
    [[UNUserNotificationCenter currentNotificationCenter] addNotificationRequest:req withCompletionHandler:nil];
}

#pragma mark - Generation Management

- (BOOL)isGeneratingForConversationId:(NSString *)conversationId {
    return self.jobs[conversationId] != nil;
}

- (nullable NSMutableArray<RPMessage *> *)liveMessagesForConversationId:(NSString *)conversationId {
    return self.jobs[conversationId].messages;
}

- (void)cancelGenerationForConversationId:(NSString *)conversationId {
    RPActiveGenerationJob *job = self.jobs[conversationId];
    if (job) {
        [job.requestHandle cancel];
    }
}

- (void)persistJob:(RPActiveGenerationJob *)job {
    RPStorageManager *store = [RPStorageManager sharedManager];
    [store saveMessages:job.messages forConversationId:job.conversation.conversationId];

    RPConversation *conv = [store conversationWithId:job.conversation.conversationId] ?: job.conversation;
    RPConversation *updated = [conv copy];
    updated.updatedAt = [NSDate date];

    RPMessage *lastValid = nil;
    for (NSInteger i = (NSInteger)job.messages.count - 1; i >= 0; i--) {
        if (!job.messages[i].errorInfo) {
            lastValid = job.messages[i];
            break;
        }
    }
    if (lastValid) {
        updated.lastMessagePreview = lastValid.content.length ? lastValid.content : @"...";
    } else if (job.messages.lastObject.errorInfo) {
        updated.lastMessagePreview = [NSString stringWithFormat:@"⚠️ %@", job.messages.lastObject.errorInfo.summaryMessage];
    } else {
        updated.lastMessagePreview = @"Chưa có tin nhắn";
    }
    job.conversation = updated;
    [store saveConversation:updated];
}

- (NSInteger)indexOfMessageId:(NSString *)mid inMessages:(NSArray<RPMessage *> *)msgs {
    for (NSUInteger i = 0; i < msgs.count; i++) {
        if ([msgs[i].messageId isEqualToString:mid]) return (NSInteger)i;
    }
    return NSNotFound;
}

- (void)startGenerationForConversation:(RPConversation *)conversation
                              messages:(NSMutableArray<RPMessage *> *)messages
                 replaceAssistantIndex:(NSInteger)replaceIndex {
    NSString *convId = conversation.conversationId;
    if (self.jobs[convId]) {
        return; // Already generating for this chat
    }

    RPStorageManager *store = [RPStorageManager sharedManager];
    RPProvider *provider = [store effectiveProviderForConversation:conversation];
    NSString *model = [store effectiveModelForConversation:conversation];
    RPGenerationParams *params = [store effectiveParamsForConversation:conversation];

    NSArray<RPMessage *> *history = nil;
    RPMessage *targetAssistantMsg = nil;
    BOOL isRegeneratingExisting = (replaceIndex != NSNotFound && replaceIndex >= 0 && replaceIndex < (NSInteger)messages.count);

    if (isRegeneratingExisting) {
        history = [messages subarrayWithRange:NSMakeRange(0, (NSUInteger)replaceIndex)];
        targetAssistantMsg = messages[replaceIndex];
        targetAssistantMsg.errorInfo = nil;
    } else {
        history = [messages copy];
        targetAssistantMsg = [RPMessage messageWithRole:RPMessageRoleAssistant content:@""];
        [messages addObject:targetAssistantMsg];
        replaceIndex = (NSInteger)messages.count - 1;
    }

    if (!provider) {
        RPErrorInfo *err = [[RPErrorInfo alloc] init];
        err.providerName = @"(Chưa cấu hình)";
        err.summaryMessage = @"Bạn chưa thêm AI Provider nào. Hãy vào Cài đặt > Quản lý Provider để thêm OpenRouter, OpenAI, DeepSeek, NVIDIA NIM, Ollama hoặc LM Studio.";
        targetAssistantMsg.errorInfo = err;
        targetAssistantMsg.isStreaming = NO;

        RPActiveGenerationJob *tmpJob = [[RPActiveGenerationJob alloc] init];
        tmpJob.conversation = [conversation copy];
        tmpJob.messages = messages;
        [self persistJob:tmpJob];
        [[NSNotificationCenter defaultCenter] postNotificationName:RPGenerationDidFinishNotification
                                                            object:nil
                                                          userInfo:@{@"conversationId": convId}];
        return;
    }

    NSString *apiKey = [RPKeychainHelper apiKeyForProviderId:provider.providerId];

    targetAssistantMsg.isStreaming = YES;
    if (isRegeneratingExisting) {
        [targetAssistantMsg addNewVersion:@"" reasoning:@""];
    } else {
        targetAssistantMsg.content = @"";
        targetAssistantMsg.reasoningContent = @"";
    }

    RPActiveGenerationJob *job = [[RPActiveGenerationJob alloc] init];
    job.conversation = [conversation copy];
    job.messages = messages;
    job.targetMessageId = targetAssistantMsg.messageId;
    job.lastPersistTime = CACurrentMediaTime();
    self.jobs[convId] = job;

    [self requestNotificationPermissionIfNeeded];
    [self beginBackgroundProtectionIfNeeded];

    [[NSNotificationCenter defaultCenter] postNotificationName:RPGenerationDidUpdateNotification
                                                        object:nil
                                                      userInfo:@{@"conversationId": convId, @"messageIndex": @(replaceIndex)}];

    __weak typeof(self) weakSelf = self;
    NSString *targetId = targetAssistantMsg.messageId;

    job.requestHandle = [[RPAPIClient sharedClient] sendChatCompletionWithProvider:provider
                                                                            apiKey:apiKey
                                                                             model:model
                                                                          messages:history
                                                                      systemPrompt:conversation.systemPrompt
                                                                   userPersonaName:conversation.userPersonaName
                                                            userPersonaDescription:conversation.userPersonaDescription
                                                                            params:params
                                                                           onChunk:^(NSString *contentDelta, NSString *reasoningDelta) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        RPActiveGenerationJob *activeJob = strongSelf.jobs[convId];
        if (!activeJob) return;

        NSInteger idx = [strongSelf indexOfMessageId:targetId inMessages:activeJob.messages];
        if (idx == NSNotFound) return;

        RPMessage *msg = activeJob.messages[idx];
        if (contentDelta.length > 0) {
            msg.content = [msg.content stringByAppendingString:contentDelta];
        }
        if (reasoningDelta.length > 0) {
            msg.reasoningContent = [msg.reasoningContent stringByAppendingString:reasoningDelta];
        }
        if (msg.activeVersionIndex >= 0 && msg.activeVersionIndex < (NSInteger)msg.versions.count) {
            msg.versions[msg.activeVersionIndex] = msg.content;
            if (msg.activeVersionIndex < (NSInteger)msg.reasoningVersions.count) {
                msg.reasoningVersions[msg.activeVersionIndex] = msg.reasoningContent;
            }
        }

        // Periodically persist partial streamed text while generating in background
        CFTimeInterval now = CACurrentMediaTime();
        if (now - activeJob.lastPersistTime >= 2.0) {
            activeJob.lastPersistTime = now;
            [strongSelf persistJob:activeJob];
        }

        [[NSNotificationCenter defaultCenter] postNotificationName:RPGenerationDidUpdateNotification
                                                            object:nil
                                                          userInfo:@{@"conversationId": convId, @"messageIndex": @(idx)}];
    } onComplete:^(NSString *fullContent, NSString *fullReasoning, RPErrorInfo * _Nullable errorInfo, BOOL wasCancelled) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        RPActiveGenerationJob *activeJob = strongSelf.jobs[convId];
        if (!activeJob) return;

        NSInteger idx = [strongSelf indexOfMessageId:targetId inMessages:activeJob.messages];
        if (idx != NSNotFound) {
            RPMessage *msg = activeJob.messages[idx];
            msg.isStreaming = NO;
            msg.updatedAt = [NSDate date];

            if (wasCancelled) {
                if (fullContent.length == 0 && fullReasoning.length == 0) {
                    if (msg.versions.count > 1) {
                        [msg.versions removeLastObject];
                        if (msg.reasoningVersions.count > msg.versions.count) [msg.reasoningVersions removeLastObject];
                        [msg selectVersionAtIndex:(NSInteger)msg.versions.count - 1];
                    } else {
                        [activeJob.messages removeObjectAtIndex:idx];
                    }
                } else {
                    msg.content = fullContent;
                    msg.reasoningContent = fullReasoning;
                    [msg updateCurrentContent:fullContent markEdited:NO];
                }
            } else if (errorInfo) {
                if (msg.versions.count > 1) {
                    [msg.versions removeLastObject];
                    if (msg.reasoningVersions.count > msg.versions.count) [msg.reasoningVersions removeLastObject];
                    [msg selectVersionAtIndex:(NSInteger)msg.versions.count - 1];
                }
                msg.errorInfo = errorInfo;
            } else {
                msg.errorInfo = nil;
                msg.content = fullContent;
                msg.reasoningContent = fullReasoning;
                [msg updateCurrentContent:fullContent markEdited:NO];
            }
        }

        [strongSelf persistJob:activeJob];
        [strongSelf.jobs removeObjectForKey:convId];
        [strongSelf updateKeepAliveState];

        if (!wasCancelled) {
            if (errorInfo) {
                [strongSelf postCompletionNotificationForConversation:activeJob.conversation preview:errorInfo.summaryMessage isError:YES];
            } else {
                [strongSelf postCompletionNotificationForConversation:activeJob.conversation preview:fullContent isError:NO];
            }
        }

        [[NSNotificationCenter defaultCenter] postNotificationName:RPGenerationDidFinishNotification
                                                            object:nil
                                                          userInfo:@{@"conversationId": convId}];
    }];
}

@end
