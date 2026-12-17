#import "RPLockScreenViewController.h"
#import "../Core/RPAppLockManager.h"

@interface RPLockScreenViewController ()
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *unlockButton;
@end

@implementation RPLockScreenViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 16.0;
    [self.view addSubview:stack];

    UIImageSymbolConfiguration *cfg = [UIImageSymbolConfiguration configurationWithPointSize:56.0 weight:UIFontWeightMedium];
    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.shield.fill" withConfiguration:cfg]];
    icon.tintColor = [UIColor systemIndigoColor];
    [stack addArrangedSubview:icon];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"RoleChat đang được khoá";
    title.font = [UIFont systemFontOfSize:22.0 weight:UIFontWeightBold];
    title.textColor = [UIColor labelColor];
    [stack addArrangedSubview:title];

    UILabel *desc = [[UILabel alloc] init];
    desc.text = @"Xác thực để truy cập các cuộc trò chuyện riêng tư của bạn.";
    desc.font = [UIFont systemFontOfSize:14.5];
    desc.textColor = [UIColor secondaryLabelColor];
    desc.textAlignment = NSTextAlignmentCenter;
    desc.numberOfLines = 0;
    [stack addArrangedSubview:desc];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.font = [UIFont systemFontOfSize:13.5];
    self.statusLabel.textColor = [UIColor systemRedColor];
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.hidden = YES;
    [stack addArrangedSubview:self.statusLabel];

    self.unlockButton = [UIButton buttonWithType:UIButtonTypeSystem];
    NSString *btnTitle = [NSString stringWithFormat:@"Mở khoá bằng %@", [[RPAppLockManager sharedManager] biometryDisplayName]];
    [self.unlockButton setTitle:btnTitle forState:UIControlStateNormal];
    self.unlockButton.titleLabel.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
    self.unlockButton.backgroundColor = [UIColor systemIndigoColor];
    [self.unlockButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.unlockButton.layer.cornerRadius = 14.0;
    self.unlockButton.contentEdgeInsets = UIEdgeInsetsMake(14, 24, 14, 24);
    [self.unlockButton addTarget:self action:@selector(unlockTapped) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:self.unlockButton];

    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:28.0],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-28.0]
    ]];
}

- (void)unlockTapped {
    [self triggerUnlockPrompt];
}

- (void)triggerUnlockPrompt {
    self.statusLabel.hidden = YES;
    [[RPAppLockManager sharedManager] authenticateWithReason:@"Mở khoá RoleChat để xem các đoạn chat của bạn"
                                                  completion:^(BOOL success, NSString * _Nullable errorMessage) {
        if (!success && errorMessage.length > 0) {
            self.statusLabel.text = errorMessage;
            self.statusLabel.hidden = NO;
        }
    }];
}

@end
