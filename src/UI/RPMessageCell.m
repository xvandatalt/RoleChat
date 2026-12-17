#import "RPMessageCell.h"

@interface RPMessageCell ()
@property (nonatomic, strong) UIView *bubbleView;
@property (nonatomic, strong) UIStackView *contentStack;
@property (nonatomic, strong) UILabel *reasoningLabel;
@property (nonatomic, strong) UILabel *messageLabel;
@property (nonatomic, strong) UIStackView *errorButtonsStack;
@property (nonatomic, strong) UIButton *errorDetailButton;
@property (nonatomic, strong) UIButton *retryButton;
@property (nonatomic, strong) UIStackView *footerStack;
@property (nonatomic, strong) UILabel *metaLabel;
@property (nonatomic, strong) UIButton *prevVersionButton;
@property (nonatomic, strong) UILabel *versionLabel;
@property (nonatomic, strong) UIButton *nextVersionButton;
@property (nonatomic, strong) UIButton *quickEditButton;

@property (nonatomic, strong) NSLayoutConstraint *bubbleLeading;
@property (nonatomic, strong) NSLayoutConstraint *bubbleTrailing;
@property (nonatomic, strong) NSLayoutConstraint *bubbleMinLeading;
@property (nonatomic, strong) NSLayoutConstraint *bubbleMinTrailing;
@property (nonatomic, strong) NSLayoutConstraint *footerLeading;
@property (nonatomic, strong) NSLayoutConstraint *footerTrailing;
@end

@implementation RPMessageCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = [UIColor clearColor];
        self.contentView.backgroundColor = [UIColor clearColor];
        [self setupViews];
    }
    return self;
}

- (void)setupViews {
    self.bubbleView = [[UIView alloc] init];
    self.bubbleView.translatesAutoresizingMaskIntoConstraints = NO;
    self.bubbleView.layer.cornerRadius = 18.0;
    self.bubbleView.layer.masksToBounds = YES;
    [self.contentView addSubview:self.bubbleView];

    self.contentStack = [[UIStackView alloc] init];
    self.contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.contentStack.axis = UILayoutConstraintAxisVertical;
    self.contentStack.spacing = 6.0;
    [self.bubbleView addSubview:self.contentStack];

    self.reasoningLabel = [[UILabel alloc] init];
    self.reasoningLabel.numberOfLines = 0;
    self.reasoningLabel.font = [UIFont italicSystemFontOfSize:13.0];
    self.reasoningLabel.textColor = [UIColor secondaryLabelColor];
    [self.contentStack addArrangedSubview:self.reasoningLabel];

    self.messageLabel = [[UILabel alloc] init];
    self.messageLabel.numberOfLines = 0;
    self.messageLabel.font = [UIFont systemFontOfSize:16.0];
    [self.contentStack addArrangedSubview:self.messageLabel];

    // Error action buttons inside error bubble
    self.errorButtonsStack = [[UIStackView alloc] init];
    self.errorButtonsStack.axis = UILayoutConstraintAxisHorizontal;
    self.errorButtonsStack.spacing = 8.0;
    self.errorButtonsStack.distribution = UIStackViewDistributionFillEqually;

    self.errorDetailButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.errorDetailButton setTitle:@"Xem chi tiết" forState:UIControlStateNormal];
    self.errorDetailButton.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    self.errorDetailButton.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.15];
    [self.errorDetailButton setTitleColor:[UIColor systemRedColor] forState:UIControlStateNormal];
    self.errorDetailButton.layer.cornerRadius = 8.0;
    self.errorDetailButton.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
    [self.errorDetailButton addTarget:self action:@selector(errorDetailTapped) forControlEvents:UIControlEventTouchUpInside];

    self.retryButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.retryButton setTitle:@"Thử lại" forState:UIControlStateNormal];
    self.retryButton.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    self.retryButton.backgroundColor = [UIColor systemRedColor];
    [self.retryButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.retryButton.layer.cornerRadius = 8.0;
    self.retryButton.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
    [self.retryButton addTarget:self action:@selector(retryTapped) forControlEvents:UIControlEventTouchUpInside];

    [self.errorButtonsStack addArrangedSubview:self.errorDetailButton];
    [self.errorButtonsStack addArrangedSubview:self.retryButton];
    [self.contentStack addArrangedSubview:self.errorButtonsStack];

    // Footer row under bubble (timestamp, edited badge, swipe controls, quick edit)
    self.footerStack = [[UIStackView alloc] init];
    self.footerStack.translatesAutoresizingMaskIntoConstraints = NO;
    self.footerStack.axis = UILayoutConstraintAxisHorizontal;
    self.footerStack.alignment = UIStackViewAlignmentCenter;
    self.footerStack.spacing = 6.0;
    [self.contentView addSubview:self.footerStack];

    self.metaLabel = [[UILabel alloc] init];
    self.metaLabel.font = [UIFont systemFontOfSize:11.0];
    self.metaLabel.textColor = [UIColor tertiaryLabelColor];
    [self.footerStack addArrangedSubview:self.metaLabel];

    self.prevVersionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.prevVersionButton setTitle:@"◀" forState:UIControlStateNormal];
    self.prevVersionButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightBold];
    self.prevVersionButton.contentEdgeInsets = UIEdgeInsetsMake(2, 4, 2, 4);
    [self.prevVersionButton addTarget:self action:@selector(prevVersionTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.footerStack addArrangedSubview:self.prevVersionButton];

    self.versionLabel = [[UILabel alloc] init];
    self.versionLabel.font = [UIFont monospacedDigitSystemFontOfSize:11.5 weight:UIFontWeightMedium];
    self.versionLabel.textColor = [UIColor secondaryLabelColor];
    [self.footerStack addArrangedSubview:self.versionLabel];

    self.nextVersionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.nextVersionButton setTitle:@"▶" forState:UIControlStateNormal];
    self.nextVersionButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightBold];
    self.nextVersionButton.contentEdgeInsets = UIEdgeInsetsMake(2, 4, 2, 4);
    [self.nextVersionButton addTarget:self action:@selector(nextVersionTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.footerStack addArrangedSubview:self.nextVersionButton];

    self.quickEditButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.quickEditButton setTitle:@"Sửa" forState:UIControlStateNormal];
    self.quickEditButton.titleLabel.font = [UIFont systemFontOfSize:11.5 weight:UIFontWeightMedium];
    [self.quickEditButton setTitleColor:[UIColor secondaryLabelColor] forState:UIControlStateNormal];
    self.quickEditButton.contentEdgeInsets = UIEdgeInsetsMake(2, 4, 2, 4);
    [self.quickEditButton addTarget:self action:@selector(editTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.footerStack addArrangedSubview:self.quickEditButton];

    // Layout constraints
    self.bubbleLeading = [self.bubbleView.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:12.0];
    self.bubbleTrailing = [self.bubbleView.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-12.0];
    self.bubbleMinLeading = [self.bubbleView.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.contentView.leadingAnchor constant:56.0];
    self.bubbleMinTrailing = [self.bubbleView.trailingAnchor constraintLessThanOrEqualToAnchor:self.contentView.trailingAnchor constant:-56.0];
    self.footerLeading = [self.footerStack.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16.0];
    self.footerTrailing = [self.footerStack.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16.0];

    [NSLayoutConstraint activateConstraints:@[
        [self.bubbleView.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:4.0],
        [self.contentStack.topAnchor constraintEqualToAnchor:self.bubbleView.topAnchor constant:10.0],
        [self.contentStack.bottomAnchor constraintEqualToAnchor:self.bubbleView.bottomAnchor constant:-10.0],
        [self.contentStack.leadingAnchor constraintEqualToAnchor:self.bubbleView.leadingAnchor constant:13.0],
        [self.contentStack.trailingAnchor constraintEqualToAnchor:self.bubbleView.trailingAnchor constant:-13.0],

        [self.footerStack.topAnchor constraintEqualToAnchor:self.bubbleView.bottomAnchor constant:3.0],
        [self.footerStack.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4.0]
    ]];
}

#pragma mark - Roleplay Markdown Formatter

+ (NSAttributedString *)formattedRoleplayText:(NSString *)text baseColor:(UIColor *)baseColor {
    NSString *safeText = text ?: @"";
    UIFont *regularFont = [UIFont systemFontOfSize:16.0];
    UIFont *boldFont = [UIFont boldSystemFontOfSize:16.0];
    UIFont *italicFont = [UIFont italicSystemFontOfSize:16.0];
    UIFont *codeFont = [UIFont monospacedSystemFontOfSize:14.5 weight:UIFontWeightRegular];

    NSMutableAttributedString *result = [[NSMutableAttributedString alloc] init];
    NSDictionary *baseAttrs = @{NSFontAttributeName: regularFont, NSForegroundColorAttributeName: baseColor};

    // Simple linear scanner for **bold**, *italic*, and `code`
    NSUInteger i = 0;
    NSUInteger len = safeText.length;
    NSMutableString *buffer = [NSMutableString string];

    void (^flushBuffer)(void) = ^{
        if (buffer.length > 0) {
            [result appendAttributedString:[[NSAttributedString alloc] initWithString:buffer attributes:baseAttrs]];
            [buffer setString:@""];
        }
    };

    while (i < len) {
        unichar ch = [safeText characterAtIndex:i];
        // **bold**
        if (ch == '*' && i + 1 < len && [safeText characterAtIndex:i + 1] == '*') {
            NSRange closeRange = [safeText rangeOfString:@"**" options:0 range:NSMakeRange(i + 2, len - (i + 2))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 2) {
                flushBuffer();
                NSString *inner = [safeText substringWithRange:NSMakeRange(i + 2, closeRange.location - (i + 2))];
                [result appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:@{
                    NSFontAttributeName: boldFont,
                    NSForegroundColorAttributeName: baseColor
                }]];
                i = closeRange.location + 2;
                continue;
            }
        }
        // *italic* (classic roleplay narration/action)
        if (ch == '*') {
            NSRange closeRange = [safeText rangeOfString:@"*" options:0 range:NSMakeRange(i + 1, len - (i + 1))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 1) {
                NSString *inner = [safeText substringWithRange:NSMakeRange(i + 1, closeRange.location - (i + 1))];
                if ([inner rangeOfString:@"\n\n"].location == NSNotFound) {
                    flushBuffer();
                    UIColor *italicColor = [baseColor colorWithAlphaComponent:0.84];
                    [result appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:@{
                        NSFontAttributeName: italicFont,
                        NSForegroundColorAttributeName: italicColor
                    }]];
                    i = closeRange.location + 1;
                    continue;
                }
            }
        }
        // `code`
        if (ch == '`') {
            NSRange closeRange = [safeText rangeOfString:@"`" options:0 range:NSMakeRange(i + 1, len - (i + 1))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 1) {
                flushBuffer();
                NSString *inner = [safeText substringWithRange:NSMakeRange(i + 1, closeRange.location - (i + 1))];
                [result appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:@{
                    NSFontAttributeName: codeFont,
                    NSForegroundColorAttributeName: baseColor
                }]];
                i = closeRange.location + 1;
                continue;
            }
        }
        [buffer appendFormat:@"%C", ch];
        i++;
    }
    flushBuffer();
    return result;
}

#pragma mark - Configure

- (void)configureWithMessage:(RPMessage *)message showReasoningContent:(BOOL)showReasoning {
    BOOL isUser = (message.role == RPMessageRoleUser);
    BOOL isError = (message.errorInfo != nil);

    // Alignment
    self.bubbleLeading.active = !isUser;
    self.bubbleMinTrailing.active = !isUser;
    self.bubbleTrailing.active = isUser;
    self.bubbleMinLeading.active = isUser;
    self.footerLeading.active = !isUser;
    self.footerTrailing.active = isUser;

    // Styling
    if (isError) {
        self.bubbleView.backgroundColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.12];
        self.bubbleView.layer.borderColor = [[UIColor systemRedColor] colorWithAlphaComponent:0.45].CGColor;
        self.bubbleView.layer.borderWidth = 1.0;
        self.reasoningLabel.hidden = YES;
        self.errorButtonsStack.hidden = NO;

        NSString *titlePrefix = @"⚠️ Lỗi tạo phản hồi\n";
        NSString *body = message.errorInfo.summaryMessage.length ? message.errorInfo.summaryMessage : @"Đã xảy ra lỗi khi gọi AI.";
        NSMutableAttributedString *errStr = [[NSMutableAttributedString alloc] initWithString:titlePrefix attributes:@{
            NSFontAttributeName: [UIFont boldSystemFontOfSize:14.5],
            NSForegroundColorAttributeName: [UIColor systemRedColor]
        }];
        [errStr appendAttributedString:[[NSAttributedString alloc] initWithString:body attributes:@{
            NSFontAttributeName: [UIFont systemFontOfSize:14.5],
            NSForegroundColorAttributeName: [UIColor labelColor]
        }]];
        self.messageLabel.attributedText = errStr;
    } else if (isUser) {
        self.bubbleView.backgroundColor = [UIColor systemBlueColor];
        self.bubbleView.layer.borderWidth = 0.0;
        self.reasoningLabel.hidden = YES;
        self.errorButtonsStack.hidden = YES;
        self.messageLabel.attributedText = [RPMessageCell formattedRoleplayText:message.content baseColor:[UIColor whiteColor]];
    } else {
        self.bubbleView.backgroundColor = [UIColor secondarySystemBackgroundColor];
        self.bubbleView.layer.borderWidth = 0.0;
        self.errorButtonsStack.hidden = YES;

        if (showReasoning && message.reasoningContent.length > 0) {
            self.reasoningLabel.hidden = NO;
            self.reasoningLabel.text = [NSString stringWithFormat:@"💭 Suy nghĩ:\n%@", message.reasoningContent];
        } else {
            self.reasoningLabel.hidden = YES;
        }

        NSString *display = message.content;
        if (message.isStreaming && display.length == 0) {
            display = message.reasoningContent.length > 0 ? @"Đang trả lời..." : @"● ● ●";
        }
        self.messageLabel.attributedText = [RPMessageCell formattedRoleplayText:display baseColor:[UIColor labelColor]];
    }

    // Footer metadata
    static NSDateFormatter *timeFmt = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        timeFmt = [[NSDateFormatter alloc] init];
        timeFmt.dateFormat = @"HH:mm";
    });
    NSMutableString *meta = [NSMutableString stringWithString:[timeFmt stringFromDate:message.updatedAt ?: [NSDate date]]];
    if (message.isStreaming) {
        [meta appendString:@" • Đang tạo..."];
    } else if (message.isEdited) {
        [meta appendString:@" • Đã sửa"];
    }
    self.metaLabel.text = meta;

    BOOL showVersions = (!isUser && !isError && !message.isStreaming && message.versions.count > 1);
    self.prevVersionButton.hidden = !showVersions;
    self.versionLabel.hidden = !showVersions;
    self.nextVersionButton.hidden = !showVersions;
    if (showVersions) {
        self.versionLabel.text = [NSString stringWithFormat:@"%ld/%lu", (long)(message.activeVersionIndex + 1), (unsigned long)message.versions.count];
        self.prevVersionButton.enabled = (message.activeVersionIndex > 0);
        self.nextVersionButton.enabled = (message.activeVersionIndex + 1 < (NSInteger)message.versions.count);
    }

    // Quick Edit button for assistant messages after generation
    self.quickEditButton.hidden = (isUser || isError || message.isStreaming);
}

#pragma mark - Actions

- (void)errorDetailTapped { [self.delegate messageCellDidTapErrorDetails:self]; }
- (void)retryTapped { [self.delegate messageCellDidTapRetry:self]; }
- (void)prevVersionTapped { [self.delegate messageCellDidTapPrevVersion:self]; }
- (void)nextVersionTapped { [self.delegate messageCellDidTapNextVersion:self]; }
- (void)editTapped { [self.delegate messageCellDidTapEdit:self]; }

@end
