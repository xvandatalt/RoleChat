#import "RPAPIClient.h"

@interface RPActiveStreamTask : NSObject
@property (nonatomic, strong) NSURLSessionDataTask *dataTask;
@property (nonatomic, strong) RPProvider *provider;
@property (nonatomic, copy) NSString *modelName;
@property (nonatomic, copy) NSString *requestURL;
@property (nonatomic, copy) NSString *requestSummary;
@property (nonatomic, assign) BOOL streaming;
@property (nonatomic, assign) BOOL cancelled;
@property (nonatomic, assign) NSInteger httpStatusCode;
@property (nonatomic, strong) NSMutableData *sseLineBuffer;
@property (nonatomic, strong) NSMutableData *fullRawData;
@property (nonatomic, strong) NSMutableString *accumulatedContent;
@property (nonatomic, strong) NSMutableString *accumulatedReasoning;
@property (nonatomic, copy, nullable) void (^onChunk)(NSString *contentDelta, NSString *reasoningDelta);
@property (nonatomic, copy, nullable) void (^onComplete)(NSString *fullContent, NSString *fullReasoning, RPErrorInfo * _Nullable errorInfo, BOOL wasCancelled);
@property (nonatomic, assign) BOOL completed;
@end

@implementation RPActiveStreamTask
@end

@interface RPAPIRequestHandle ()
@property (nonatomic, weak) RPActiveStreamTask *streamTask;
@property (nonatomic, assign, readwrite) BOOL isCancelled;
@end

@implementation RPAPIRequestHandle
- (void)cancel {
    self.isCancelled = YES;
    RPActiveStreamTask *t = self.streamTask;
    if (t && !t.cancelled) {
        t.cancelled = YES;
        [t.dataTask cancel];
    }
}
@end

@interface RPAPIClient () <NSURLSessionDataDelegate>
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, RPActiveStreamTask *> *activeTasks;
@property (nonatomic, strong) dispatch_queue_t syncQueue;
@end

@implementation RPAPIClient

+ (instancetype)sharedClient {
    static RPAPIClient *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[RPAPIClient alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.timeoutIntervalForRequest = 120.0;
        cfg.timeoutIntervalForResource = 600.0;
        cfg.requestCachePolicy = NSURLRequestReloadIgnoringLocalCacheData;
        _session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:nil];
        _activeTasks = [NSMutableDictionary dictionary];
        _syncQueue = dispatch_queue_create("com.rolechat.apiclient.sync", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

#pragma mark - Helpers

+ (NSString *)friendlyNetworkErrorMessage:(NSError *)error {
    if (!error) return @"Lỗi không xác định.";
    if ([error.domain isEqualToString:NSURLErrorDomain]) {
        switch (error.code) {
            case NSURLErrorNotConnectedToInternet:
                return @"Không có kết nối mạng (Thiết bị đang ở chế độ Offline).";
            case NSURLErrorTimedOut:
                return @"Quá thời gian chờ phản hồi từ máy chủ (Timeout).";
            case NSURLErrorCannotFindHost:
                return @"Không tìm thấy tên miền máy chủ (DNS error). Hãy kiểm tra lại Base URL.";
            case NSURLErrorCannotConnectToHost:
                return @"Không thể kết nối tới máy chủ. Nếu dùng Ollama/LM Studio qua LAN, hãy kiểm tra IP, port và quyền Mạng cục bộ.";
            case NSURLErrorNetworkConnectionLost:
                return @"Kết nối mạng bị ngắt đột ngột trong lúc truyền dữ liệu.";
            case NSURLErrorSecureConnectionFailed:
            case NSURLErrorServerCertificateUntrusted:
                return @"Lỗi kết nối bảo mật SSL/TLS tới máy chủ.";
            default:
                break;
        }
    }
    return error.localizedDescription ?: @"Lỗi kết nối mạng.";
}

+ (NSString *)extractAPIErrorSummaryFromRawBody:(NSString *)rawBody statusCode:(NSInteger)statusCode {
    if (rawBody.length > 0) {
        NSData *data = [rawBody dataUsingEncoding:NSUTF8StringEncoding];
        id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if ([json isKindOfClass:[NSDictionary class]]) {
            id errObj = json[@"error"];
            if ([errObj isKindOfClass:[NSDictionary class]]) {
                NSString *msg = [errObj[@"message"] isKindOfClass:[NSString class]] ? errObj[@"message"] : nil;
                NSString *type = [errObj[@"type"] isKindOfClass:[NSString class]] ? errObj[@"type"] : nil;
                NSString *code = [errObj[@"code"] isKindOfClass:[NSString class]] ? errObj[@"code"] :
                                 ([errObj[@"code"] isKindOfClass:[NSNumber class]] ? [errObj[@"code"] stringValue] : nil);
                if (msg.length > 0) {
                    if (type.length > 0 || code.length > 0) {
                        return [NSString stringWithFormat:@"HTTP %ld (%@): %@",
                                (long)statusCode, code.length ? code : type, msg];
                    }
                    return [NSString stringWithFormat:@"HTTP %ld: %@", (long)statusCode, msg];
                }
            } else if ([errObj isKindOfClass:[NSString class]] && [(NSString *)errObj length] > 0) {
                return [NSString stringWithFormat:@"HTTP %ld: %@", (long)statusCode, errObj];
            }
            if ([json[@"message"] isKindOfClass:[NSString class]]) {
                return [NSString stringWithFormat:@"HTTP %ld: %@", (long)statusCode, json[@"message"]];
            }
            if ([json[@"detail"] isKindOfClass:[NSString class]]) {
                return [NSString stringWithFormat:@"HTTP %ld: %@", (long)statusCode, json[@"detail"]];
            }
        }
    }
    switch (statusCode) {
        case 400: return @"HTTP 400 (Bad Request) — Tham số hoặc định dạng yêu cầu không hợp lệ.";
        case 401: return @"HTTP 401 (Unauthorized) — API Key không đúng hoặc đã hết hạn.";
        case 402: return @"HTTP 402 (Payment Required) — Tài khoản hết tín dụng / quota.";
        case 403: return @"HTTP 403 (Forbidden) — Không có quyền truy cập model này.";
        case 404: return @"HTTP 404 (Not Found) — Sai đường dẫn Base URL hoặc tên Model không tồn tại.";
        case 429: return @"HTTP 429 (Rate Limit) — Gửi quá nhiều yêu cầu hoặc vượt giới hạn quota.";
        case 500: return @"HTTP 500 (Internal Server Error) — Máy chủ AI gặp lỗi nội bộ.";
        case 502:
        case 503:
        case 504: return [NSString stringWithFormat:@"HTTP %ld — Máy chủ AI đang quá tải hoặc tạm ngưng.", (long)statusCode];
        default:  return [NSString stringWithFormat:@"Máy chủ trả về lỗi HTTP %ld.", (long)statusCode];
    }
}

- (void)applyCustomHeadersFromProvider:(RPProvider *)provider toRequest:(NSMutableURLRequest *)request {
    if (provider.customHeadersJSON.length == 0) return;
    NSData *data = [provider.customHeadersJSON dataUsingEncoding:NSUTF8StringEncoding];
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSDictionary class]]) {
        [(NSDictionary *)obj enumerateKeysAndObjectsUsingBlock:^(id key, id val, BOOL *stop) {
            if ([key isKindOfClass:[NSString class]] && [val isKindOfClass:[NSString class]]) {
                [request setValue:val forHTTPHeaderField:key];
            }
        }];
    }
}

#pragma mark - Chat Completions

- (RPAPIRequestHandle *)sendChatCompletionWithProvider:(RPProvider *)provider
                                                apiKey:(nullable NSString *)apiKey
                                                 model:(NSString *)model
                                              messages:(NSArray<RPMessage *> *)messages
                                          systemPrompt:(nullable NSString *)systemPrompt
                                       userPersonaName:(nullable NSString *)userPersonaName
                                userPersonaDescription:(nullable NSString *)userPersonaDescription
                                                params:(RPGenerationParams *)params
                                               onChunk:(void (^)(NSString *contentDelta, NSString *reasoningDelta))onChunk
                                            onComplete:(void (^)(NSString *fullContent, NSString *fullReasoning, RPErrorInfo * _Nullable errorInfo, BOOL wasCancelled))onComplete {
    RPAPIRequestHandle *handle = [[RPAPIRequestHandle alloc] init];

    NSString *base = [provider normalizedBaseURL];
    NSString *urlString = [base hasSuffix:@"/chat/completions"] ? base : [base stringByAppendingString:@"/chat/completions"];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url || base.length == 0) {
        RPErrorInfo *err = [[RPErrorInfo alloc] init];
        err.providerName = provider.name;
        err.modelName = model;
        err.requestURL = urlString ?: @"";
        err.summaryMessage = @"Base URL của Provider không hợp lệ. Vui lòng kiểm tra lại trong Cài đặt.";
        dispatch_async(dispatch_get_main_queue(), ^{
            if (onComplete) onComplete(@"", @"", err, NO);
        });
        return handle;
    }

    if (provider.requiresAPIKey && apiKey.length == 0) {
        RPErrorInfo *err = [[RPErrorInfo alloc] init];
        err.providerName = provider.name;
        err.modelName = model;
        err.requestURL = urlString;
        err.summaryMessage = [NSString stringWithFormat:@"Provider \"%@\" chưa có API Key. Hãy nhập API Key trong Cài đặt > Quản lý Provider.", provider.name];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (onComplete) onComplete(@"", @"", err, NO);
        });
        return handle;
    }

    // Build messages array
    NSMutableArray<NSDictionary *> *apiMessages = [NSMutableArray array];
    NSMutableString *combinedSystem = [NSMutableString string];
    if (systemPrompt.length > 0) {
        [combinedSystem appendString:systemPrompt];
    }
    if (userPersonaDescription.length > 0 || (userPersonaName.length > 0 && ![userPersonaName isEqualToString:@"Bạn"])) {
        if (combinedSystem.length > 0) [combinedSystem appendString:@"\n\n"];
        [combinedSystem appendFormat:@"[Thông tin người dùng: Tên = %@", userPersonaName.length ? userPersonaName : @"Người dùng"];
        if (userPersonaDescription.length > 0) {
            [combinedSystem appendFormat:@"; Mô tả = %@", userPersonaDescription];
        }
        [combinedSystem appendString:@"]"];
    }
    if (combinedSystem.length > 0) {
        [apiMessages addObject:@{@"role": @"system", @"content": combinedSystem}];
    }

    // Filter valid history messages
    NSMutableArray<RPMessage *> *validHistory = [NSMutableArray array];
    for (RPMessage *m in messages) {
        if (m.errorInfo != nil) continue;
        if (m.content.length == 0 && m.role == RPMessageRoleAssistant) continue;
        [validHistory addObject:m];
    }
    NSUInteger startIdx = 0;
    if (params.contextMessageLimit > 0 && validHistory.count > (NSUInteger)params.contextMessageLimit) {
        startIdx = validHistory.count - (NSUInteger)params.contextMessageLimit;
    }
    for (NSUInteger i = startIdx; i < validHistory.count; i++) {
        RPMessage *m = validHistory[i];
        [apiMessages addObject:@{
            @"role": [m roleString],
            @"content": m.content ?: @""
        }];
    }

    // Build request JSON body
    NSMutableDictionary *body = [NSMutableDictionary dictionary];
    body[@"model"] = model.length ? model : (provider.defaultModel ?: @"");
    body[@"messages"] = apiMessages;
    body[@"stream"] = @(params.streamingEnabled);
    body[@"temperature"] = @(params.temperature);
    body[@"top_p"] = @(params.topP);
    if (params.maxTokens > 0) {
        body[@"max_tokens"] = @(params.maxTokens);
    }
    if (fabs(params.presencePenalty) > 0.0001) {
        body[@"presence_penalty"] = @(params.presencePenalty);
    }
    if (fabs(params.frequencyPenalty) > 0.0001) {
        body[@"frequency_penalty"] = @(params.frequencyPenalty);
    }
    NSArray<NSString *> *stops = [params parsedStopSequences];
    if (stops.count > 0) {
        body[@"stop"] = stops;
    }
    // Optional extra body JSON (e.g. top_k, min_p, repetition_penalty)
    if (params.extraBodyJSON.length > 0) {
        NSData *extraData = [params.extraBodyJSON dataUsingEncoding:NSUTF8StringEncoding];
        NSError *extraErr = nil;
        id extraObj = [NSJSONSerialization JSONObjectWithData:extraData options:0 error:&extraErr];
        if ([extraObj isKindOfClass:[NSDictionary class]]) {
            [(NSDictionary *)extraObj enumerateKeysAndObjectsUsingBlock:^(id key, id val, BOOL *stop) {
                body[key] = val;
            }];
        } else {
            RPErrorInfo *err = [[RPErrorInfo alloc] init];
            err.providerName = provider.name;
            err.modelName = body[@"model"];
            err.requestURL = urlString;
            err.summaryMessage = [NSString stringWithFormat:@"Extra Body JSON không hợp lệ: %@", extraErr.localizedDescription ?: @"Lỗi cú pháp JSON"];
            dispatch_async(dispatch_get_main_queue(), ^{
                if (onComplete) onComplete(@"", @"", err, NO);
            });
            return handle;
        }
    }

    NSError *jsonErr = nil;
    NSData *bodyData = [NSJSONSerialization dataWithJSONObject:body options:0 error:&jsonErr];
    if (!bodyData) {
        RPErrorInfo *err = [[RPErrorInfo alloc] init];
        err.providerName = provider.name;
        err.modelName = body[@"model"];
        err.requestURL = urlString;
        err.summaryMessage = [NSString stringWithFormat:@"Không thể tạo JSON request: %@", jsonErr.localizedDescription];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (onComplete) onComplete(@"", @"", err, NO);
        });
        return handle;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"POST";
    req.timeoutInterval = provider.timeoutSeconds > 0 ? provider.timeoutSeconds : 90.0;
    req.HTTPBody = bodyData;
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    if (params.streamingEnabled) {
        [req setValue:@"text/event-stream" forHTTPHeaderField:@"Accept"];
    } else {
        [req setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    }
    if (apiKey.length > 0) {
        [req setValue:[NSString stringWithFormat:@"Bearer %@", apiKey] forHTTPHeaderField:@"Authorization"];
    }
    [self applyCustomHeadersFromProvider:provider toRequest:req];

    RPActiveStreamTask *streamTask = [[RPActiveStreamTask alloc] init];
    streamTask.provider = [provider copy];
    streamTask.modelName = body[@"model"];
    streamTask.requestURL = urlString;
    streamTask.streaming = params.streamingEnabled;
    streamTask.sseLineBuffer = [NSMutableData data];
    streamTask.fullRawData = [NSMutableData data];
    streamTask.accumulatedContent = [NSMutableString string];
    streamTask.accumulatedReasoning = [NSMutableString string];
    streamTask.onChunk = onChunk;
    streamTask.onComplete = onComplete;
    streamTask.requestSummary = [NSString stringWithFormat:@"stream=%@, temp=%.2f, top_p=%.2f, max_tokens=%ld, messages=%lu",
                                 params.streamingEnabled ? @"true" : @"false",
                                 params.temperature, params.topP, (long)params.maxTokens,
                                 (unsigned long)apiMessages.count];

    NSURLSessionDataTask *dataTask = [self.session dataTaskWithRequest:req];
    streamTask.dataTask = dataTask;
    handle.streamTask = streamTask;

    dispatch_sync(self.syncQueue, ^{
        self.activeTasks[@(dataTask.taskIdentifier)] = streamTask;
    });

    [dataTask resume];
    return handle;
}

#pragma mark - NSURLSessionDataDelegate

- (void)URLSession:(NSURLSession *)session
          dataTask:(NSURLSessionDataTask *)dataTask
didReceiveResponse:(NSURLResponse *)response
 completionHandler:(void (^)(NSURLSessionResponseDisposition))completionHandler {
    NSInteger statusCode = 0;
    if ([response isKindOfClass:[NSHTTPURLResponse class]]) {
        statusCode = [(NSHTTPURLResponse *)response statusCode];
    }
    dispatch_sync(self.syncQueue, ^{
        RPActiveStreamTask *t = self.activeTasks[@(dataTask.taskIdentifier)];
        if (t) t.httpStatusCode = statusCode;
    });
    completionHandler(NSURLSessionResponseAllow);
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data {
    __block RPActiveStreamTask *t = nil;
    dispatch_sync(self.syncQueue, ^{
        t = self.activeTasks[@(dataTask.taskIdentifier)];
    });
    if (!t || t.cancelled || t.completed) return;

    [t.fullRawData appendData:data];

    // If HTTP status indicates error, wait until didCompleteWithError to report the complete raw body
    if (t.httpStatusCode >= 400 || !t.streaming) {
        return;
    }

    // Incremental byte-level line splitting for UTF-8 safety
    [t.sseLineBuffer appendData:data];
    const uint8_t *bytes = (const uint8_t *)t.sseLineBuffer.bytes;
    NSUInteger length = t.sseLineBuffer.length;
    NSUInteger lineStart = 0;

    for (NSUInteger i = 0; i < length; i++) {
        if (bytes[i] == '\n') {
            NSUInteger lineLen = i - lineStart;
            if (lineLen > 0 && bytes[i - 1] == '\r') {
                lineLen--;
            }
            if (lineLen > 0) {
                NSData *lineData = [NSData dataWithBytes:(bytes + lineStart) length:lineLen];
                NSString *line = [[NSString alloc] initWithData:lineData encoding:NSUTF8StringEncoding];
                if (line) {
                    [self processSSELine:line forTask:t];
                }
            }
            lineStart = i + 1;
        }
    }
    if (lineStart > 0) {
        [t.sseLineBuffer replaceBytesInRange:NSMakeRange(0, lineStart) withBytes:NULL length:0];
    }
}

- (void)processSSELine:(NSString *)line forTask:(RPActiveStreamTask *)t {
    NSString *trimmed = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if (trimmed.length == 0 || [trimmed hasPrefix:@":"]) return;
    if (![trimmed hasPrefix:@"data:"]) return;

    NSString *payload = [[trimmed substringFromIndex:5] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    if ([payload isEqualToString:@"[DONE]"] || payload.length == 0) return;

    NSData *jsonData = [payload dataUsingEncoding:NSUTF8StringEncoding];
    if (!jsonData) return;
    id obj = [NSJSONSerialization JSONObjectWithData:jsonData options:0 error:nil];
    if (![obj isKindOfClass:[NSDictionary class]]) return;

    NSArray *choices = obj[@"choices"];
    if (![choices isKindOfClass:[NSArray class]] || choices.count == 0) return;
    NSDictionary *choice = choices.firstObject;
    if (![choice isKindOfClass:[NSDictionary class]]) return;

    NSDictionary *delta = choice[@"delta"];
    if (![delta isKindOfClass:[NSDictionary class]]) return;

    NSString *contentDelta = [delta[@"content"] isKindOfClass:[NSString class]] ? delta[@"content"] : @"";
    NSString *reasoningDelta = @"";
    if ([delta[@"reasoning_content"] isKindOfClass:[NSString class]]) {
        reasoningDelta = delta[@"reasoning_content"];
    } else if ([delta[@"reasoning"] isKindOfClass:[NSString class]]) {
        reasoningDelta = delta[@"reasoning"];
    }

    if (contentDelta.length == 0 && reasoningDelta.length == 0) return;

    [t.accumulatedContent appendString:contentDelta];
    [t.accumulatedReasoning appendString:reasoningDelta];

    if (t.onChunk) {
        NSString *cCopy = [contentDelta copy];
        NSString *rCopy = [reasoningDelta copy];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!t.cancelled && t.onChunk) {
                t.onChunk(cCopy, rCopy);
            }
        });
    }
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(nullable NSError *)error {
    __block RPActiveStreamTask *t = nil;
    dispatch_sync(self.syncQueue, ^{
        t = self.activeTasks[@(task.taskIdentifier)];
        [self.activeTasks removeObjectForKey:@(task.taskIdentifier)];
    });
    if (!t || t.completed) return;
    t.completed = YES;

    if (t.cancelled || (error && error.code == NSURLErrorCancelled)) {
        NSString *finalC = [t.accumulatedContent copy];
        NSString *finalR = [t.accumulatedReasoning copy];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (t.onComplete) t.onComplete(finalC, finalR, nil, YES);
        });
        return;
    }

    NSString *rawBody = [[NSString alloc] initWithData:t.fullRawData encoding:NSUTF8StringEncoding] ?: @"";

    // Network-level error
    if (error) {
        RPErrorInfo *errInfo = [[RPErrorInfo alloc] init];
        errInfo.providerName = t.provider.name;
        errInfo.modelName = t.modelName;
        errInfo.requestURL = t.requestURL;
        errInfo.httpStatusCode = t.httpStatusCode;
        errInfo.errorDomain = error.domain ?: @"";
        errInfo.errorCode = error.code;
        errInfo.summaryMessage = [RPAPIClient friendlyNetworkErrorMessage:error];
        errInfo.rawResponseBody = rawBody;
        errInfo.requestSummary = t.requestSummary;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (t.onComplete) t.onComplete([t.accumulatedContent copy], [t.accumulatedReasoning copy], errInfo, NO);
        });
        return;
    }

    // HTTP error status
    if (t.httpStatusCode >= 400) {
        RPErrorInfo *errInfo = [[RPErrorInfo alloc] init];
        errInfo.providerName = t.provider.name;
        errInfo.modelName = t.modelName;
        errInfo.requestURL = t.requestURL;
        errInfo.httpStatusCode = t.httpStatusCode;
        errInfo.summaryMessage = [RPAPIClient extractAPIErrorSummaryFromRawBody:rawBody statusCode:t.httpStatusCode];
        errInfo.rawResponseBody = rawBody;
        errInfo.requestSummary = t.requestSummary;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (t.onComplete) t.onComplete(@"", @"", errInfo, NO);
        });
        return;
    }

    // Flush any remaining buffered SSE line
    if (t.streaming && t.sseLineBuffer.length > 0) {
        NSString *rem = [[NSString alloc] initWithData:t.sseLineBuffer encoding:NSUTF8StringEncoding];
        if (rem.length > 0) [self processSSELine:rem forTask:t];
    }

    // Non-streaming JSON response (or server ignored stream=true and returned normal JSON)
    if (!t.streaming || (t.accumulatedContent.length == 0 && t.accumulatedReasoning.length == 0 && rawBody.length > 0)) {
        NSError *parseErr = nil;
        id json = [NSJSONSerialization JSONObjectWithData:t.fullRawData options:0 error:&parseErr];
        if ([json isKindOfClass:[NSDictionary class]]) {
            if (json[@"error"]) {
                RPErrorInfo *errInfo = [[RPErrorInfo alloc] init];
                errInfo.providerName = t.provider.name;
                errInfo.modelName = t.modelName;
                errInfo.requestURL = t.requestURL;
                errInfo.httpStatusCode = t.httpStatusCode;
                errInfo.summaryMessage = [RPAPIClient extractAPIErrorSummaryFromRawBody:rawBody statusCode:t.httpStatusCode ?: 200];
                errInfo.rawResponseBody = rawBody;
                errInfo.requestSummary = t.requestSummary;
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (t.onComplete) t.onComplete(@"", @"", errInfo, NO);
                });
                return;
            }
            NSArray *choices = json[@"choices"];
            if ([choices isKindOfClass:[NSArray class]] && choices.count > 0) {
                NSDictionary *choice = choices.firstObject;
                NSDictionary *msg = [choice isKindOfClass:[NSDictionary class]] ? choice[@"message"] : nil;
                if ([msg isKindOfClass:[NSDictionary class]]) {
                    if ([msg[@"content"] isKindOfClass:[NSString class]]) {
                        [t.accumulatedContent setString:msg[@"content"]];
                    }
                    if ([msg[@"reasoning_content"] isKindOfClass:[NSString class]]) {
                        [t.accumulatedReasoning setString:msg[@"reasoning_content"]];
                    } else if ([msg[@"reasoning"] isKindOfClass:[NSString class]]) {
                        [t.accumulatedReasoning setString:msg[@"reasoning"]];
                    }
                }
            }
        } else if (!t.streaming) {
            RPErrorInfo *errInfo = [[RPErrorInfo alloc] init];
            errInfo.providerName = t.provider.name;
            errInfo.modelName = t.modelName;
            errInfo.requestURL = t.requestURL;
            errInfo.httpStatusCode = t.httpStatusCode;
            errInfo.summaryMessage = [NSString stringWithFormat:@"Không thể đọc JSON từ máy chủ: %@", parseErr.localizedDescription ?: @"Phản hồi không phải JSON"];
            errInfo.rawResponseBody = rawBody;
            errInfo.requestSummary = t.requestSummary;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (t.onComplete) t.onComplete(@"", @"", errInfo, NO);
            });
            return;
        }
    }

    if (t.accumulatedContent.length == 0 && t.accumulatedReasoning.length == 0) {
        RPErrorInfo *errInfo = [[RPErrorInfo alloc] init];
        errInfo.providerName = t.provider.name;
        errInfo.modelName = t.modelName;
        errInfo.requestURL = t.requestURL;
        errInfo.httpStatusCode = t.httpStatusCode;
        errInfo.summaryMessage = @"Máy chủ trả về phản hồi rỗng (không có nội dung sinh ra).";
        errInfo.rawResponseBody = rawBody;
        errInfo.requestSummary = t.requestSummary;
        dispatch_async(dispatch_get_main_queue(), ^{
            if (t.onComplete) t.onComplete(@"", @"", errInfo, NO);
        });
        return;
    }

    NSString *finalC = [t.accumulatedContent copy];
    NSString *finalR = [t.accumulatedReasoning copy];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (t.onComplete) t.onComplete(finalC, finalR, nil, NO);
    });
}

#pragma mark - Fetch Models

- (void)fetchModelsForProvider:(RPProvider *)provider
                        apiKey:(nullable NSString *)apiKey
                    completion:(void (^)(NSArray<NSString *> * _Nullable models, RPErrorInfo * _Nullable errorInfo))completion {
    NSString *base = [provider normalizedBaseURL];
    NSString *urlString = [base hasSuffix:@"/models"] ? base : [base stringByAppendingString:@"/models"];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url || base.length == 0) {
        RPErrorInfo *err = [[RPErrorInfo alloc] init];
        err.providerName = provider.name;
        err.requestURL = urlString ?: @"";
        err.summaryMessage = @"Base URL không hợp lệ.";
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(nil, err);
        });
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"GET";
    req.timeoutInterval = 30.0;
    [req setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    if (apiKey.length > 0) {
        [req setValue:[NSString stringWithFormat:@"Bearer %@", apiKey] forHTTPHeaderField:@"Authorization"];
    }
    [self applyCustomHeadersFromProvider:provider toRequest:req];

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:req
                                                                 completionHandler:^(NSData * _Nullable data, NSURLResponse * _Nullable response, NSError * _Nullable error) {
        NSInteger statusCode = [response isKindOfClass:[NSHTTPURLResponse class]] ? [(NSHTTPURLResponse *)response statusCode] : 0;
        NSString *rawBody = data ? ([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"") : @"";

        if (error || statusCode >= 400) {
            RPErrorInfo *errInfo = [[RPErrorInfo alloc] init];
            errInfo.providerName = provider.name;
            errInfo.requestURL = urlString;
            errInfo.httpStatusCode = statusCode;
            errInfo.errorDomain = error.domain ?: @"";
            errInfo.errorCode = error.code;
            errInfo.summaryMessage = error ? [RPAPIClient friendlyNetworkErrorMessage:error]
                                           : [RPAPIClient extractAPIErrorSummaryFromRawBody:rawBody statusCode:statusCode];
            errInfo.rawResponseBody = rawBody;
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil, errInfo);
            });
            return;
        }

        id json = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        NSMutableArray<NSString *> *models = [NSMutableArray array];
        NSArray *list = nil;
        if ([json isKindOfClass:[NSDictionary class]]) {
            if ([json[@"data"] isKindOfClass:[NSArray class]]) list = json[@"data"];
            else if ([json[@"models"] isKindOfClass:[NSArray class]]) list = json[@"models"];
        } else if ([json isKindOfClass:[NSArray class]]) {
            list = json;
        }
        for (id item in list) {
            if ([item isKindOfClass:[NSDictionary class]]) {
                NSString *mid = [item[@"id"] isKindOfClass:[NSString class]] ? item[@"id"] :
                                ([item[@"name"] isKindOfClass:[NSString class]] ? item[@"name"] : nil);
                if (mid.length > 0) [models addObject:mid];
            } else if ([item isKindOfClass:[NSString class]]) {
                [models addObject:item];
            }
        }
        [models sortUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) completion(models, nil);
        });
    }];
    [task resume];
}

@end
