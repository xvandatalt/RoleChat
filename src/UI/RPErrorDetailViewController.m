#import "RPErrorDetailViewController.h"

@interface RPErrorDetailViewController ()
@property (nonatomic, strong) RPErrorInfo *errorInfo;
@property (nonatomic, strong) UITextView *textView;
@end

@implementation RPErrorDetailViewController

- (instancetype)initWithErrorInfo:(RPErrorInfo *)errorInfo {
    self = [super init];
    if (self) {
        _errorInfo = errorInfo;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Chi tiết lỗi";
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Đóng"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(closeTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Sao chép"
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(copyTapped)];

    self.textView = [[UITextView alloc] init];
    self.textView.translatesAutoresizingMaskIntoConstraints = NO;
    self.textView.editable = NO;
    self.textView.selectable = YES;
    self.textView.font = [UIFont monospacedSystemFontOfSize:13.0 weight:UIFontWeightRegular];
    self.textView.textColor = [UIColor labelColor];
    self.textView.backgroundColor = [UIColor secondarySystemBackgroundColor];
    self.textView.layer.cornerRadius = 12.0;
    self.textView.textContainerInset = UIEdgeInsetsMake(14, 12, 14, 12);
    self.textView.text = [self.errorInfo formattedReport];
    [self.view addSubview:self.textView];

    [NSLayoutConstraint activateConstraints:@[
        [self.textView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:12],
        [self.textView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:14],
        [self.textView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-14],
        [self.textView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-14]
    ]];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)copyTapped {
    [UIPasteboard generalPasteboard].string = self.textView.text ?: @"";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Đã sao chép"
                                                                   message:@"Toàn bộ báo cáo lỗi đã được sao chép vào bộ nhớ tạm."
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
