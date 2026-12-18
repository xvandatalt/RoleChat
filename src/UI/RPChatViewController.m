#import "RPChatViewController.h"
#import <QuartzCore/QuartzCore.h>
#import "RPMessageCell.h"
#import "RPMarkdownFormatter.h"
#import "RPMessageEditorViewController.h"
#import "RPErrorDetailViewController.h"
#import "RPChatSettingsViewController.h"
#import "../Core/RPStorageManager.h"
#import "../Core/RPKeychainHelper.h"
#import "../Network/RPAPIClient.h"

@interface RPChatViewController () <UITableViewDataSource, UITableViewDelegate, UITextViewDelegate, RPMessageCellDelegate>
@property (nonatomic, strong) RPConversation *conversation;
@property (nonatomic, strong) NSMutableArray<RPMessage *> *messages;
@property (nonatomic, strong) UITableView *tableView;

// Navigation header
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIImageView *headerAvatarImageView;
@property (nonatomic, strong) UILabel *headerAvatarEmojiLabel;

// Input bar
@property (nonatomic, strong) UIView *inputContainer;
@property (nonatomic, strong) UITextView *inputTextView;
@property (nonatomic, strong) UILabel *placeholderLabel;
@property (nonatomic, strong) UIButton *sendButton;
@property (nonatomic, strong) NSLayoutConstraint *inputContainerBottomConstraint;
@property (nonatomic, strong) NSLayoutConstraint *inputTextHeightConstraint;

// Streaming state
@property (nonatomic, strong, nullable) RPAPIRequestHandle *activeRequestHandle;
@property (nonatomic, assign) BOOL isGenerating;
@property (nonatomic, assign) CFTimeInterval lastStreamReloadTime;
@end

@implementation RPChatViewController

- (instancetype)initWithConversation:(RPConversation *)conversation {
    self = [super init];
    if (self) {
        _conversation = [conversation copy];
        _messages = [[RPStorageManager sharedManager] messagesForConversationId:conversation.conversationId];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    [self setupNavigationHeader];
    [self setupTableView];
    [self setupInputBar];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardWillChangeFrame:) name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(providersChanged) name:RPProvidersDidChangeNotification object:nil];

    [self updateHeaderInfo];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.messages.count > 0) {
        [self scrollToBottomAnimated:NO];
    }
}

- (void)dealloc {
    [self.activeRequestHandle cancel];
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

#pragma mark - UI Setup

- (void)setupNavigationHeader {
    UIButton *headerBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    [headerBtn addTarget:self action:@selector(openChatSettings) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *hStack = [[UIStackView alloc] init];
    hStack.axis = UILayoutConstraintAxisHorizontal;
    hStack.alignment = UIStackViewAlignmentCenter;
    hStack.spacing = 8.0;
    hStack.userInteractionEnabled = NO;
    hStack.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *avatarBox = [[UIView alloc] init];
    avatarBox.translatesAutoresizingMaskIntoConstraints = NO;
    avatarBox.layer.cornerRadius = 16.0;
    avatarBox.layer.masksToBounds = YES;
    [NSLayoutConstraint activateConstraints:@[
        [avatarBox.widthAnchor constraintEqualToConstant:32.0],
        [avatarBox.heightAnchor constraintEqualToConstant:32.0]
    ]];

    self.headerAvatarImageView = [[UIImageView alloc] init];
    self.headerAvatarImageView.translatesAutoresizingMaskIntoConstraints = NO;
    self.headerAvatarImageView.contentMode = UIViewContentModeScaleAspectFill;
    [avatarBox addSubview:self.headerAvatarImageView];

    self.headerAvatarEmojiLabel = [[UILabel alloc] init];
    self.headerAvatarEmojiLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.headerAvatarEmojiLabel.textAlignment = NSTextAlignmentCenter;
    self.headerAvatarEmojiLabel.font = [UIFont systemFontOfSize:17.0];
    [avatarBox addSubview:self.headerAvatarEmojiLabel];

    [NSLayoutConstraint activateConstraints:@[
        [self.headerAvatarImageView.topAnchor constraintEqualToAnchor:avatarBox.topAnchor],
        [self.headerAvatarImageView.bottomAnchor constraintEqualToAnchor:avatarBox.bottomAnchor],
        [self.headerAvatarImageView.leadingAnchor constraintEqualToAnchor:avatarBox.leadingAnchor],
        [self.headerAvatarImageView.trailingAnchor constraintEqualToAnchor:avatarBox.trailingAnchor],
        [self.headerAvatarEmojiLabel.topAnchor constraintEqualToAnchor:avatarBox.topAnchor],
        [self.headerAvatarEmojiLabel.bottomAnchor constraintEqualToAnchor:avatarBox.bottomAnchor],
        [self.headerAvatarEmojiLabel.leadingAnchor constraintEqualToAnchor:avatarBox.leadingAnchor],
        [self.headerAvatarEmojiLabel.trailingAnchor constraintEqualToAnchor:avatarBox.trailingAnchor]
    ]];

    UIStackView *vStack = [[UIStackView alloc] init];
    vStack.axis = UILayoutConstraintAxisVertical;
    vStack.alignment = UIStackViewAlignmentLeading;
    vStack.spacing = 1.0;

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
    self.titleLabel.textColor = [UIColor labelColor];
    self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;

    self.subtitleLabel = [[UILabel alloc] init];
    self.subtitleLabel.font = [UIFont systemFontOfSize:11.5];
    self.subtitleLabel.textColor = [UIColor secondaryLabelColor];
    self.subtitleLabel.lineBreakMode = NSLineBreakByTruncatingTail;

    [vStack addArrangedSubview:self.titleLabel];
    [vStack addArrangedSubview:self.subtitleLabel];

    [hStack addArrangedSubview:avatarBox];
    [hStack addArrangedSubview:vStack];
    [headerBtn addSubview:hStack];

    [NSLayoutConstraint activateConstraints:@[
        [hStack.topAnchor constraintEqualToAnchor:headerBtn.topAnchor],
        [hStack.bottomAnchor constraintEqualToAnchor:headerBtn.bottomAnchor],
        [hStack.leadingAnchor constraintEqualToAnchor:headerBtn.leadingAnchor],
        [hStack.trailingAnchor constraintEqualToAnchor:headerBtn.trailingAnchor],
        [headerBtn.widthAnchor constraintLessThanOrEqualToConstant:220.0]
    ]];

    self.navigationItem.titleView = headerBtn;

    UIBarButtonItem *settingsItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"slider.horizontal.3"]
                                                                     style:UIBarButtonItemStylePlain
                                                                    target:self
                                                                    action:@selector(openChatSettings)];
    UIBarButtonItem *moreItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"]
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(showChatMenu)];
    self.navigationItem.rightBarButtonItems = @[moreItem, settingsItem];
}

- (void)setupTableView {
    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    self.tableView.estimatedRowHeight = 80.0;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.contentInset = UIEdgeInsetsMake(8, 0, 12, 0);
    [self.tableView registerClass:[RPMessageCell class] forCellReuseIdentifier:@"RPMessageCell"];
    [self.view addSubview:self.tableView];
}

- (void)setupInputBar {
    self.inputContainer = [[UIView alloc] init];
    self.inputContainer.translatesAutoresizingMaskIntoConstraints = NO;
    self.inputContainer.backgroundColor = [UIColor secondarySystemBackgroundColor];
    [self.view addSubview:self.inputContainer];

    UIView *topBorder = [[UIView alloc] init];
    topBorder.translatesAutoresizingMaskIntoConstraints = NO;
    topBorder.backgroundColor = [UIColor separatorColor];
    [self.inputContainer addSubview:topBorder];

    self.inputTextView = [[UITextView alloc] init];
    self.inputTextView.translatesAutoresizingMaskIntoConstraints = NO;
    self.inputTextView.font = [UIFont systemFontOfSize:16.0];
    self.inputTextView.textColor = [UIColor labelColor];
    self.inputTextView.backgroundColor = [UIColor systemBackgroundColor];
    self.inputTextView.layer.cornerRadius = 18.0;
    self.inputTextView.layer.borderWidth = 0.5;
    self.inputTextView.layer.borderColor = [UIColor separatorColor].CGColor;
    self.inputTextView.textContainerInset = UIEdgeInsetsMake(8, 10, 8, 10);
    self.inputTextView.scrollEnabled = NO;
    self.inputTextView.delegate = self;
    self.inputTextView.inputAccessoryView = [self makeInputToolbar];
    [self.inputContainer addSubview:self.inputTextView];

    self.placeholderLabel = [[UILabel alloc] init];
    self.placeholderLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.placeholderLabel.text = @"Nhắn tin...";
    self.placeholderLabel.font = [UIFont systemFontOfSize:16.0];
    self.placeholderLabel.textColor = [UIColor placeholderTextColor];
    [self.inputContainer addSubview:self.placeholderLabel];

    self.sendButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.sendButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.sendButton.layer.cornerRadius = 18.0;
    self.sendButton.backgroundColor = [UIColor systemBlueColor];
    self.sendButton.tintColor = [UIColor whiteColor];
    [self.sendButton setImage:[UIImage systemImageNamed:@"arrow.up"] forState:UIControlStateNormal];
    [self.sendButton addTarget:self action:@selector(sendOrStopTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.inputContainer addSubview:self.sendButton];

    self.inputContainerBottomConstraint = [self.inputContainer.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor];
    self.inputTextHeightConstraint = [self.inputTextView.heightAnchor constraintEqualToConstant:36.0];

    [NSLayoutConstraint activateConstraints:@[
        [self.tableView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.inputContainer.topAnchor],

        [self.inputContainer.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.inputContainer.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        self.inputContainerBottomConstraint,

        [topBorder.topAnchor constraintEqualToAnchor:self.inputContainer.topAnchor],
        [topBorder.leadingAnchor constraintEqualToAnchor:self.inputContainer.leadingAnchor],
        [topBorder.trailingAnchor constraintEqualToAnchor:self.inputContainer.trailingAnchor],
        [topBorder.heightAnchor constraintEqualToConstant:0.5],

        [self.inputTextView.topAnchor constraintEqualToAnchor:self.inputContainer.topAnchor constant:8.0],
        [self.inputTextView.bottomAnchor constraintEqualToAnchor:self.inputContainer.bottomAnchor constant:-8.0],
        [self.inputTextView.leadingAnchor constraintEqualToAnchor:self.inputContainer.leadingAnchor constant:12.0],
        [self.inputTextView.trailingAnchor constraintEqualToAnchor:self.sendButton.leadingAnchor constant:-8.0],
        self.inputTextHeightConstraint,

        [self.placeholderLabel.leadingAnchor constraintEqualToAnchor:self.inputTextView.leadingAnchor constant:15.0],
        [self.placeholderLabel.centerYAnchor constraintEqualToAnchor:self.inputTextView.centerYAnchor],

        [self.sendButton.trailingAnchor constraintEqualToAnchor:self.inputContainer.trailingAnchor constant:-12.0],
        [self.sendButton.bottomAnchor constraintEqualToAnchor:self.inputTextView.bottomAnchor],
        [self.sendButton.widthAnchor constraintEqualToConstant:36.0],
        [self.sendButton.heightAnchor constraintEqualToConstant:36.0]
    ]];
}

- (void)updateHeaderInfo {
    self.titleLabel.text = self.conversation.title;
    UIImage *avatarImg = [[RPStorageManager sharedManager] avatarImageForFilename:self.conversation.avatarImageFilename];
    if (avatarImg) {
        self.headerAvatarImageView.image = avatarImg;
        self.headerAvatarImageView.hidden = NO;
        self.headerAvatarEmojiLabel.hidden = YES;
        self.headerAvatarEmojiLabel.superview.backgroundColor = [UIColor clearColor];
    } else {
        self.headerAvatarImageView.hidden = YES;
        self.headerAvatarEmojiLabel.hidden = NO;
        self.headerAvatarEmojiLabel.text = self.conversation.avatarEmoji.length ? self.conversation.avatarEmoji : @"✨";
        self.headerAvatarEmojiLabel.superview.backgroundColor = [self.conversation avatarColor];
    }

    if (self.isGenerating) {
        self.subtitleLabel.text = @"Đang nhập...";
        self.subtitleLabel.textColor = [UIColor systemBlueColor];
    } else {
        RPProvider *provider = [[RPStorageManager sharedManager] effectiveProviderForConversation:self.conversation];
        NSString *model = [[RPStorageManager sharedManager] effectiveModelForConversation:self.conversation];
        if (!provider) {
            self.subtitleLabel.text = @"Chưa cấu hình Provider • Nhấn để cài đặt";
            self.subtitleLabel.textColor = [UIColor systemOrangeColor];
        } else {
            self.subtitleLabel.text = [NSString stringWithFormat:@"%@ • %@", provider.name, model.length ? model : @"(chưa chọn model)"];
            self.subtitleLabel.textColor = [UIColor secondaryLabelColor];
        }
    }
}

- (void)updateSendButtonAppearance {
    if (self.isGenerating) {
        self.sendButton.backgroundColor = [UIColor systemRedColor];
        [self.sendButton setImage:[UIImage systemImageNamed:@"stop.fill"] forState:UIControlStateNormal];
    } else {
        self.sendButton.backgroundColor = [UIColor systemBlueColor];
        [self.sendButton setImage:[UIImage systemImageNamed:@"arrow.up"] forState:UIControlStateNormal];
    }
}

- (void)providersChanged {
    [self updateHeaderInfo];
}

#pragma mark - Keyboard & TextView

- (void)keyboardWillChangeFrame:(NSNotification *)note {
    CGRect endFrame = [note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    NSTimeInterval duration = [note.userInfo[UIKeyboardAnimationDurationUserInfoKey] doubleValue];
    UIViewAnimationCurve curve = (UIViewAnimationCurve)[note.userInfo[UIKeyboardAnimationCurveUserInfoKey] integerValue];

    CGRect localFrame = [self.view convertRect:endFrame fromView:nil];
    CGFloat overlap = MAX(0, CGRectGetHeight(self.view.bounds) - localFrame.origin.y - self.view.safeAreaInsets.bottom);

    self.inputContainerBottomConstraint.constant = -overlap;
    [UIView animateWithDuration:duration delay:0 options:(UIViewAnimationOptions)(curve << 16) animations:^{
        [self.view layoutIfNeeded];
    } completion:^(BOOL finished) {
        if (overlap > 0 && self.messages.count > 0) {
            [self scrollToBottomAnimated:YES];
        }
    }];
}

- (UIToolbar *)makeInputToolbar {
    UIToolbar *bar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, [UIScreen mainScreen].bounds.size.width, 40.0)];
    UIBarButtonItem *italicItem = [[UIBarButtonItem alloc] initWithTitle:@"*Hành động*"
                                                                   style:UIBarButtonItemStylePlain
                                                                  target:self
                                                                  action:@selector(insertActionItalic)];
    UIBarButtonItem *boldItem = [[UIBarButtonItem alloc] initWithTitle:@"**Nhấn mạnh**"
                                                                 style:UIBarButtonItemStylePlain
                                                                target:self
                                                                action:@selector(insertActionBold)];
    UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *doneItem = [[UIBarButtonItem alloc] initWithTitle:@"Ẩn phím"
                                                                 style:UIBarButtonItemStyleDone
                                                                target:self
                                                                action:@selector(dismissInputKeyboard)];
    bar.items = @[italicItem, boldItem, flex, doneItem];
    return bar;
}

- (void)insertActionItalic {
    [RPMarkdownFormatter wrapSelectionInTextView:self.inputTextView withDelimiter:@"*"];
}

- (void)insertActionBold {
    [RPMarkdownFormatter wrapSelectionInTextView:self.inputTextView withDelimiter:@"**"];
}

- (void)dismissInputKeyboard {
    [self.inputTextView resignFirstResponder];
}

- (void)textViewDidChange:(UITextView *)textView {
    self.placeholderLabel.hidden = (textView.text.length > 0);
    if (textView.markedTextRange == nil) {
        [RPMarkdownFormatter applyLiveMarkdownStylingToTextStorage:textView.textStorage
                                                         baseColor:[UIColor labelColor]
                                                          fontSize:16.0];
    }
    CGFloat maxHeight = 110.0;
    CGSize fitting = [textView sizeThatFits:CGSizeMake(textView.bounds.size.width, CGFLOAT_MAX)];
    CGFloat newHeight = MAX(36.0, MIN(maxHeight, ceil(fitting.height)));
    textView.scrollEnabled = (fitting.height > maxHeight);
    if (fabs(self.inputTextHeightConstraint.constant - newHeight) > 0.5) {
        self.inputTextHeightConstraint.constant = newHeight;
        [self.view layoutIfNeeded];
    }
}

#pragma mark - Persistence & Scrolling

- (void)persistMessagesAndUpdateConversation {
    [[RPStorageManager sharedManager] saveMessages:self.messages forConversationId:self.conversation.conversationId];
    self.conversation.updatedAt = [NSDate date];
    RPMessage *lastValid = nil;
    for (NSInteger i = (NSInteger)self.messages.count - 1; i >= 0; i--) {
        if (!self.messages[i].errorInfo) {
            lastValid = self.messages[i];
            break;
        }
    }
    if (lastValid) {
        self.conversation.lastMessagePreview = lastValid.content.length ? lastValid.content : @"...";
    } else if (self.messages.lastObject.errorInfo) {
        self.conversation.lastMessagePreview = [NSString stringWithFormat:@"⚠️ %@", self.messages.lastObject.errorInfo.summaryMessage];
    } else {
        self.conversation.lastMessagePreview = @"Chưa có tin nhắn";
    }
    [[RPStorageManager sharedManager] saveConversation:self.conversation];
}

- (BOOL)isNearBottom {
    CGFloat offsetY = self.tableView.contentOffset.y;
    CGFloat contentH = self.tableView.contentSize.height;
    CGFloat visibleH = self.tableView.bounds.size.height - self.tableView.contentInset.bottom;
    return (contentH - offsetY - visibleH) < 120.0;
}

- (void)scrollToBottomAnimated:(BOOL)animated {
    if (self.messages.count == 0) return;
    NSIndexPath *last = [NSIndexPath indexPathForRow:(NSInteger)self.messages.count - 1 inSection:0];
    [self.tableView scrollToRowAtIndexPath:last atScrollPosition:UITableViewScrollPositionBottom animated:animated];
}

#pragma mark - Sending, Streaming & Regeneration

- (void)sendOrStopTapped {
    if (self.isGenerating) {
        [self.activeRequestHandle cancel];
        return;
    }

    NSString *text = [self.inputTextView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0) {
        // Empty input: offer quick "Continue" generation if conversation already has messages
        if (self.messages.count > 0) {
            [self triggerGenerationForExistingHistoryAtAssistantIndex:NSNotFound];
        }
        return;
    }

    RPMessage *userMsg = [RPMessage messageWithRole:RPMessageRoleUser content:text];
    [self.messages addObject:userMsg];

    self.inputTextView.text = @"";
    [self textViewDidChange:self.inputTextView];

    [self.tableView reloadData];
    [self scrollToBottomAnimated:YES];
    [self persistMessagesAndUpdateConversation];

    [self triggerGenerationForExistingHistoryAtAssistantIndex:NSNotFound];
}

- (void)triggerGenerationForExistingHistoryAtAssistantIndex:(NSInteger)replaceIndex {
    RPStorageManager *store = [RPStorageManager sharedManager];
    RPProvider *provider = [store effectiveProviderForConversation:self.conversation];
    NSString *model = [store effectiveModelForConversation:self.conversation];
    RPGenerationParams *params = [store effectiveParamsForConversation:self.conversation];

    // Prepare history up to target index
    NSArray<RPMessage *> *history = nil;
    RPMessage *targetAssistantMsg = nil;
    BOOL isRegeneratingExisting = (replaceIndex != NSNotFound && replaceIndex >= 0 && replaceIndex < (NSInteger)self.messages.count);

    if (isRegeneratingExisting) {
        history = [self.messages subarrayWithRange:NSMakeRange(0, (NSUInteger)replaceIndex)];
        targetAssistantMsg = self.messages[replaceIndex];
        targetAssistantMsg.errorInfo = nil;
    } else {
        history = [self.messages copy];
        targetAssistantMsg = [RPMessage messageWithRole:RPMessageRoleAssistant content:@""];
        [self.messages addObject:targetAssistantMsg];
        replaceIndex = (NSInteger)self.messages.count - 1;
    }

    if (!provider) {
        RPErrorInfo *err = [[RPErrorInfo alloc] init];
        err.providerName = @"(Chưa cấu hình)";
        err.summaryMessage = @"Bạn chưa thêm AI Provider nào. Hãy vào Cài đặt (biểu tượng bánh răng ở màn hình chính) > Quản lý Provider để thêm OpenRouter, OpenAI, DeepSeek, Ollama hoặc LM Studio.";
        targetAssistantMsg.errorInfo = err;
        targetAssistantMsg.isStreaming = NO;
        [self.tableView reloadData];
        [self scrollToBottomAnimated:YES];
        [self persistMessagesAndUpdateConversation];
        return;
    }

    NSString *apiKey = [RPKeychainHelper apiKeyForProviderId:provider.providerId];

    // Set streaming placeholder
    targetAssistantMsg.isStreaming = YES;
    if (isRegeneratingExisting) {
        [targetAssistantMsg addNewVersion:@"" reasoning:@""];
    } else {
        targetAssistantMsg.content = @"";
        targetAssistantMsg.reasoningContent = @"";
    }

    self.isGenerating = YES;
    [self updateHeaderInfo];
    [self updateSendButtonAppearance];
    [self.tableView reloadData];
    [self scrollToBottomAnimated:YES];

    __weak typeof(self) weakSelf = self;
    NSString *targetId = targetAssistantMsg.messageId;

    self.activeRequestHandle = [[RPAPIClient sharedClient] sendChatCompletionWithProvider:provider
                                                                                   apiKey:apiKey
                                                                                    model:model
                                                                                 messages:history
                                                                             systemPrompt:self.conversation.systemPrompt
                                                                          userPersonaName:self.conversation.userPersonaName
                                                                   userPersonaDescription:self.conversation.userPersonaDescription
                                                                                   params:params
                                                                                  onChunk:^(NSString *contentDelta, NSString *reasoningDelta) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;
        NSInteger idx = [strongSelf indexOfMessageWithId:targetId];
        if (idx == NSNotFound) return;

        RPMessage *msg = strongSelf.messages[idx];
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

        CFTimeInterval now = CACurrentMediaTime();
        if (now - strongSelf.lastStreamReloadTime >= 0.065) {
            strongSelf.lastStreamReloadTime = now;
            BOOL stickToBottom = [strongSelf isNearBottom];
            [UIView performWithoutAnimation:^{
                [strongSelf.tableView beginUpdates];
                [strongSelf.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:idx inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
                [strongSelf.tableView endUpdates];
            }];
            if (stickToBottom) {
                [strongSelf scrollToBottomAnimated:NO];
            }
        }
    } onComplete:^(NSString *fullContent, NSString *fullReasoning, RPErrorInfo * _Nullable errorInfo, BOOL wasCancelled) {
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        strongSelf.isGenerating = NO;
        strongSelf.activeRequestHandle = nil;
        [strongSelf updateHeaderInfo];
        [strongSelf updateSendButtonAppearance];

        NSInteger idx = [strongSelf indexOfMessageWithId:targetId];
        if (idx != NSNotFound) {
            RPMessage *msg = strongSelf.messages[idx];
            msg.isStreaming = NO;
            msg.updatedAt = [NSDate date];

            if (wasCancelled) {
                if (fullContent.length == 0 && fullReasoning.length == 0) {
                    if (msg.versions.count > 1) {
                        [msg.versions removeLastObject];
                        if (msg.reasoningVersions.count > msg.versions.count) [msg.reasoningVersions removeLastObject];
                        [msg selectVersionAtIndex:(NSInteger)msg.versions.count - 1];
                    } else {
                        [strongSelf.messages removeObjectAtIndex:idx];
                    }
                } else {
                    msg.content = fullContent;
                    msg.reasoningContent = fullReasoning;
                    [msg updateCurrentContent:fullContent markEdited:NO];
                }
            } else if (errorInfo) {
                if (msg.versions.count > 1) {
                    // Revert empty version slot on failed regenerate, show error cleanly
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

        [strongSelf.tableView reloadData];
        [strongSelf scrollToBottomAnimated:YES];
        [strongSelf persistMessagesAndUpdateConversation];
    }];
}

- (NSInteger)indexOfMessageWithId:(NSString *)messageId {
    for (NSUInteger i = 0; i < self.messages.count; i++) {
        if ([self.messages[i].messageId isEqualToString:messageId]) return (NSInteger)i;
    }
    return NSNotFound;
}

#pragma mark - Navigation Actions

- (void)openChatSettings {
    RPChatSettingsViewController *vc = [[RPChatSettingsViewController alloc] initWithConversation:self.conversation onSave:^(RPConversation *updated) {
        self.conversation = [updated copy];
        [[RPStorageManager sharedManager] saveConversation:self.conversation];
        [self updateHeaderInfo];
        [self.tableView reloadData];
    }];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)showChatMenu {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:self.conversation.title
                                                                   message:nil
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cài đặt System Prompt & Model" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self openChatSettings];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"AI tiếp tục viết (Continue)" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        if (!self.isGenerating) {
            [self triggerGenerationForExistingHistoryAtAssistantIndex:NSNotFound];
        }
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Xuất đoạn chat (Markdown)" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *md = [[RPStorageManager sharedManager] exportConversationAsMarkdown:self.conversation];
        UIActivityViewController *act = [[UIActivityViewController alloc] initWithActivityItems:@[md] applicationActivities:nil];
        act.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItems.firstObject;
        [self presentViewController:act animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Xoá toàn bộ tin nhắn" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        UIAlertController *confirm = [UIAlertController alertControllerWithTitle:@"Xoá lịch sử chat?"
                                                                       message:@"Tất cả tin nhắn trong đoạn chat này sẽ bị xoá (System Prompt vẫn được giữ lại)."
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [confirm addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
        [confirm addAction:[UIAlertAction actionWithTitle:@"Xoá" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            [self.activeRequestHandle cancel];
            [self.messages removeAllObjects];
            if (self.conversation.firstMessage.length > 0) {
                [self.messages addObject:[RPMessage messageWithRole:RPMessageRoleAssistant content:self.conversation.firstMessage]];
            }
            [self.tableView reloadData];
            [self persistMessagesAndUpdateConversation];
        }]];
        [self presentViewController:confirm animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItems.firstObject;
    [self presentViewController:sheet animated:YES completion:nil];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.messages.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RPMessageCell *cell = [tableView dequeueReusableCellWithIdentifier:@"RPMessageCell" forIndexPath:indexPath];
    cell.delegate = self;
    RPGenerationParams *params = [[RPStorageManager sharedManager] effectiveParamsForConversation:self.conversation];
    [cell configureWithMessage:self.messages[indexPath.row] showReasoningContent:params.showReasoningContent];
    return cell;
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView
contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath
                                    point:(CGPoint)point {
    RPMessage *msg = self.messages[indexPath.row];
    if (msg.isStreaming) return nil;

    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggestedActions) {
        NSMutableArray<UIAction *> *actions = [NSMutableArray array];

        if (msg.errorInfo) {
            [actions addObject:[UIAction actionWithTitle:@"Xem chi tiết lỗi" image:[UIImage systemImageNamed:@"exclamationmark.triangle"] identifier:nil handler:^(UIAction *action) {
                [self presentErrorDetailsForMessage:msg];
            }]];
            [actions addObject:[UIAction actionWithTitle:@"Thử lại" image:[UIImage systemImageNamed:@"arrow.clockwise"] identifier:nil handler:^(UIAction *action) {
                if (!self.isGenerating) {
                    [self triggerGenerationForExistingHistoryAtAssistantIndex:indexPath.row];
                }
            }]];
        } else {
            [actions addObject:[UIAction actionWithTitle:@"Chỉnh sửa nội dung" image:[UIImage systemImageNamed:@"pencil"] identifier:nil handler:^(UIAction *action) {
                [self openEditorForIndexPath:indexPath];
            }]];
            if (msg.role == RPMessageRoleAssistant) {
                [actions addObject:[UIAction actionWithTitle:@"Tạo lại phản hồi (Regenerate)" image:[UIImage systemImageNamed:@"arrow.clockwise"] identifier:nil handler:^(UIAction *action) {
                    if (!self.isGenerating) {
                        [self triggerGenerationForExistingHistoryAtAssistantIndex:indexPath.row];
                    }
                }]];
            }
            [actions addObject:[UIAction actionWithTitle:@"Sao chép" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction *action) {
                [UIPasteboard generalPasteboard].string = msg.content ?: @"";
            }]];
        }

        UIAction *deleteOne = [UIAction actionWithTitle:@"Xoá tin nhắn này" image:[UIImage systemImageNamed:@"trash"] identifier:nil handler:^(UIAction *action) {
            [self.messages removeObjectAtIndex:indexPath.row];
            [self.tableView reloadData];
            [self persistMessagesAndUpdateConversation];
        }];
        deleteOne.attributes = UIMenuElementAttributesDestructive;
        [actions addObject:deleteOne];

        if (indexPath.row < (NSInteger)self.messages.count - 1) {
            UIAction *deleteFromHere = [UIAction actionWithTitle:@"Xoá từ đây trở đi" image:[UIImage systemImageNamed:@"scissors"] identifier:nil handler:^(UIAction *action) {
                NSRange range = NSMakeRange((NSUInteger)indexPath.row, self.messages.count - (NSUInteger)indexPath.row);
                [self.messages removeObjectsInRange:range];
                [self.tableView reloadData];
                [self persistMessagesAndUpdateConversation];
            }];
            deleteFromHere.attributes = UIMenuElementAttributesDestructive;
            [actions addObject:deleteFromHere];
        }

        return [UIMenu menuWithTitle:@"" children:actions];
    }];
}

#pragma mark - RPMessageCellDelegate

- (void)messageCellDidTapErrorDetails:(RPMessageCell *)cell {
    NSIndexPath *idx = [self.tableView indexPathForCell:cell];
    if (!idx) return;
    [self presentErrorDetailsForMessage:self.messages[idx.row]];
}

- (void)messageCellDidTapRetry:(RPMessageCell *)cell {
    if (self.isGenerating) return;
    NSIndexPath *idx = [self.tableView indexPathForCell:cell];
    if (!idx) return;
    [self triggerGenerationForExistingHistoryAtAssistantIndex:idx.row];
}

- (void)messageCellDidTapPrevVersion:(RPMessageCell *)cell {
    NSIndexPath *idx = [self.tableView indexPathForCell:cell];
    if (!idx) return;
    RPMessage *msg = self.messages[idx.row];
    [msg selectVersionAtIndex:msg.activeVersionIndex - 1];
    [self.tableView reloadRowsAtIndexPaths:@[idx] withRowAnimation:UITableViewRowAnimationNone];
    [self persistMessagesAndUpdateConversation];
}

- (void)messageCellDidTapNextVersion:(RPMessageCell *)cell {
    NSIndexPath *idx = [self.tableView indexPathForCell:cell];
    if (!idx) return;
    RPMessage *msg = self.messages[idx.row];
    [msg selectVersionAtIndex:msg.activeVersionIndex + 1];
    [self.tableView reloadRowsAtIndexPaths:@[idx] withRowAnimation:UITableViewRowAnimationNone];
    [self persistMessagesAndUpdateConversation];
}

- (void)messageCellDidTapEdit:(RPMessageCell *)cell {
    NSIndexPath *idx = [self.tableView indexPathForCell:cell];
    if (!idx) return;
    [self openEditorForIndexPath:idx];
}

- (void)openEditorForIndexPath:(NSIndexPath *)indexPath {
    RPMessage *msg = self.messages[indexPath.row];
    NSString *title = (msg.role == RPMessageRoleAssistant) ? @"Chỉnh sửa output AI" : @"Chỉnh sửa tin nhắn";
    RPMessageEditorViewController *editor = [[RPMessageEditorViewController alloc] initWithInitialText:msg.content title:title onSave:^(NSString *editedText) {
        [msg updateCurrentContent:editedText markEdited:YES];
        [self.tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        [self persistMessagesAndUpdateConversation];
    }];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:editor];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)presentErrorDetailsForMessage:(RPMessage *)msg {
    if (!msg.errorInfo) return;
    RPErrorDetailViewController *vc = [[RPErrorDetailViewController alloc] initWithErrorInfo:msg.errorInfo];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

@end
