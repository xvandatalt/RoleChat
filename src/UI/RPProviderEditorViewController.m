#import "RPProviderEditorViewController.h"
#import "RPErrorDetailViewController.h"
#import "../Core/RPKeychainHelper.h"
#import "../Network/RPAPIClient.h"

@interface RPProviderEditorViewController ()
@property (nonatomic, strong) RPProvider *provider;
@property (nonatomic, copy) void (^onSave)(RPProvider *provider);

@property (nonatomic, strong) UITextField *nameField;
@property (nonatomic, strong) UITextField *baseURLField;
@property (nonatomic, strong) UITextField *apiKeyField;
@property (nonatomic, strong) UISwitch *requiresKeySwitch;
@property (nonatomic, strong) UITextField *modelField;
@property (nonatomic, strong) UITextField *timeoutField;
@property (nonatomic, strong) UITextView *headersTextView;
@end

@implementation RPProviderEditorViewController

- (instancetype)initWithProvider:(RPProvider *)provider onSave:(void (^)(RPProvider *))onSave {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _provider = [provider copy];
        _onSave = [onSave copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Cấu hình Provider";
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Huỷ" style:UIBarButtonItemStylePlain target:self action:@selector(cancelTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Lưu" style:UIBarButtonItemStyleDone target:self action:@selector(saveTapped)];

    self.nameField = [self makeTextFieldWithPlaceholder:@"VD: OpenRouter, DeepSeek, Ollama LAN" text:self.provider.name];
    self.baseURLField = [self makeTextFieldWithPlaceholder:@"https://api.openai.com/v1" text:self.provider.baseURL];
    self.baseURLField.keyboardType = UIKeyboardTypeURL;
    self.baseURLField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.baseURLField.autocorrectionType = UITextAutocorrectionTypeNo;

    NSString *existingKey = [RPKeychainHelper apiKeyForProviderId:self.provider.providerId] ?: @"";
    self.apiKeyField = [self makeTextFieldWithPlaceholder:@"sk-... (lưu an toàn trong Keychain)" text:existingKey];
    self.apiKeyField.secureTextEntry = YES;
    self.apiKeyField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.apiKeyField.autocorrectionType = UITextAutocorrectionTypeNo;

    self.requiresKeySwitch = [[UISwitch alloc] init];
    self.requiresKeySwitch.on = self.provider.requiresAPIKey;

    self.modelField = [self makeTextFieldWithPlaceholder:@"VD: gpt-4o-mini, deepseek-chat" text:self.provider.defaultModel];
    self.modelField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.modelField.autocorrectionType = UITextAutocorrectionTypeNo;

    self.timeoutField = [self makeTextFieldWithPlaceholder:@"90" text:[NSString stringWithFormat:@"%.0f", self.provider.timeoutSeconds > 0 ? self.provider.timeoutSeconds : 90.0]];
    self.timeoutField.keyboardType = UIKeyboardTypeNumberPad;

    self.headersTextView = [[UITextView alloc] init];
    self.headersTextView.font = [UIFont monospacedSystemFontOfSize:13.0 weight:UIFontWeightRegular];
    self.headersTextView.backgroundColor = [UIColor clearColor];
    self.headersTextView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.headersTextView.autocorrectionType = UITextAutocorrectionTypeNo;
    self.headersTextView.text = self.provider.customHeadersJSON ?: @"";
}

- (UITextField *)makeTextFieldWithPlaceholder:(NSString *)placeholder text:(NSString *)text {
    UITextField *tf = [[UITextField alloc] init];
    tf.placeholder = placeholder;
    tf.text = text ?: @"";
    tf.font = [UIFont systemFontOfSize:15.5];
    tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    tf.translatesAutoresizingMaskIntoConstraints = NO;
    return tf;
}

- (RPProvider *)buildCurrentProvider {
    RPProvider *p = [self.provider copy];
    p.name = [self.nameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (p.name.length == 0) p.name = @"Custom Provider";
    p.baseURL = [self.baseURLField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    p.requiresAPIKey = self.requiresKeySwitch.on;
    p.defaultModel = [self.modelField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    double timeout = [self.timeoutField.text doubleValue];
    p.timeoutSeconds = timeout >= 5 ? timeout : 90.0;
    p.customHeadersJSON = [self.headersTextView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return p;
}

- (void)cancelTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)saveTapped {
    [self.view endEditing:YES];
    RPProvider *p = [self buildCurrentProvider];
    NSString *key = [self.apiKeyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    BOOL savedKey = [RPKeychainHelper saveAPIKey:key forProviderId:p.providerId];
    if (!savedKey && key.length > 0) {
        UIAlertController *err = [UIAlertController alertControllerWithTitle:@"Không thể lưu API Key"
                                                                     message:@"Không thể ghi API Key vào Keychain hoặc bộ nhớ bảo vệ cục bộ."
                                                              preferredStyle:UIAlertControllerStyleAlert];
        [err addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:err animated:YES completion:nil];
        return;
    }
    if (self.onSave) self.onSave(p);
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table DataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 4; // Name, Base URL, API Key, Requires Key
        case 1: return 2; // Default Model, Fetch Models
        case 2: return 2; // Timeout, Custom Headers
        case 3: return 1; // Test Connection
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"Thông tin kết nối (OpenAI-compatible)";
        case 1: return @"Model mặc định";
        case 2: return @"Nâng cao";
        case 3: return @"Kiểm tra";
        default: return nil;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"Với Ollama hoặc LM Studio chạy trên máy tính cùng Wi-Fi, hãy tắt \"Bắt buộc API Key\" và nhập IP LAN (ví dụ http://192.168.1.10:11434/v1).";
    if (section == 2) return @"Custom Headers dạng JSON (tuỳ chọn), ví dụ {\"HTTP-Referer\": \"https://rolechat.app\"}.";
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 2 && indexPath.row == 1) return 92.0;
    return 48.0;
}

- (UITableViewCell *)cellWithLabel:(NSString *)label field:(UITextField *)field {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UILabel *lbl = [[UILabel alloc] init];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.text = label;
    lbl.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    lbl.textColor = [UIColor secondaryLabelColor];
    [cell.contentView addSubview:lbl];
    [cell.contentView addSubview:field];
    [NSLayoutConstraint activateConstraints:@[
        [lbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [lbl.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [lbl.widthAnchor constraintEqualToConstant:92],
        [field.leadingAnchor constraintEqualToAnchor:lbl.trailingAnchor constant:8],
        [field.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-14],
        [field.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [field.heightAnchor constraintEqualToConstant:36]
    ]];
    return cell;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        if (indexPath.row == 0) return [self cellWithLabel:@"Tên" field:self.nameField];
        if (indexPath.row == 1) return [self cellWithLabel:@"Base URL" field:self.baseURLField];
        if (indexPath.row == 2) return [self cellWithLabel:@"API Key" field:self.apiKeyField];
        UITableViewCell *swCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        swCell.selectionStyle = UITableViewCellSelectionStyleNone;
        swCell.textLabel.text = @"Bắt buộc API Key";
        swCell.accessoryView = self.requiresKeySwitch;
        return swCell;
    }
    if (indexPath.section == 1) {
        if (indexPath.row == 0) return [self cellWithLabel:@"Model ID" field:self.modelField];
        UITableViewCell *btn = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        btn.textLabel.text = @"Tải danh sách model từ máy chủ (/models)";
        btn.textLabel.textColor = [UIColor systemBlueColor];
        return btn;
    }
    if (indexPath.section == 2) {
        if (indexPath.row == 0) return [self cellWithLabel:@"Timeout (s)" field:self.timeoutField];
        UITableViewCell *tvCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        tvCell.selectionStyle = UITableViewCellSelectionStyleNone;
        self.headersTextView.translatesAutoresizingMaskIntoConstraints = NO;
        [tvCell.contentView addSubview:self.headersTextView];
        [NSLayoutConstraint activateConstraints:@[
            [self.headersTextView.topAnchor constraintEqualToAnchor:tvCell.contentView.topAnchor constant:6],
            [self.headersTextView.bottomAnchor constraintEqualToAnchor:tvCell.contentView.bottomAnchor constant:-6],
            [self.headersTextView.leadingAnchor constraintEqualToAnchor:tvCell.contentView.leadingAnchor constant:12],
            [self.headersTextView.trailingAnchor constraintEqualToAnchor:tvCell.contentView.trailingAnchor constant:-12]
        ]];
        return tvCell;
    }
    UITableViewCell *testCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    testCell.textLabel.text = @"Kiểm tra kết nối";
    testCell.textLabel.textAlignment = NSTextAlignmentCenter;
    testCell.textLabel.textColor = [UIColor systemIndigoColor];
    testCell.textLabel.font = [UIFont systemFontOfSize:16.0 weight:UIFontWeightSemibold];
    return testCell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1 && indexPath.row == 1) {
        [self fetchModelsAndPick:YES];
    } else if (indexPath.section == 3 && indexPath.row == 0) {
        [self fetchModelsAndPick:NO];
    }
}

- (void)fetchModelsAndPick:(BOOL)openPicker {
    RPProvider *p = [self buildCurrentProvider];
    NSString *key = [self.apiKeyField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    UIAlertController *loading = [UIAlertController alertControllerWithTitle:@"Đang kết nối..."
                                                                     message:[NSString stringWithFormat:@"%@/models", [p normalizedBaseURL]]
                                                              preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:loading animated:YES completion:nil];

    [[RPAPIClient sharedClient] fetchModelsForProvider:p apiKey:key completion:^(NSArray<NSString *> * _Nullable models, RPErrorInfo * _Nullable errorInfo) {
        [loading dismissViewControllerAnimated:YES completion:^{
            if (errorInfo) {
                UIAlertController *errAlert = [UIAlertController alertControllerWithTitle:@"Kết nối thất bại"
                                                                                  message:errorInfo.summaryMessage
                                                                           preferredStyle:UIAlertControllerStyleAlert];
                [errAlert addAction:[UIAlertAction actionWithTitle:@"Xem chi tiết lỗi" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    RPErrorDetailViewController *vc = [[RPErrorDetailViewController alloc] initWithErrorInfo:errorInfo];
                    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:vc] animated:YES completion:nil];
                }]];
                [errAlert addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleCancel handler:nil]];
                [self presentViewController:errAlert animated:YES completion:nil];
                return;
            }
            if (!openPicker) {
                UIAlertController *ok = [UIAlertController alertControllerWithTitle:@"Kết nối thành công ✅"
                                                                            message:[NSString stringWithFormat:@"Tìm thấy %lu models từ %@.", (unsigned long)models.count, p.name]
                                                                     preferredStyle:UIAlertControllerStyleAlert];
                [ok addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [self presentViewController:ok animated:YES completion:nil];
                return;
            }
            if (models.count == 0) {
                UIAlertController *empty = [UIAlertController alertControllerWithTitle:@"Không có model nào"
                                                                               message:@"Máy chủ không trả về danh sách model. Bạn có thể tự nhập tên Model ID thủ công."
                                                                        preferredStyle:UIAlertControllerStyleAlert];
                [empty addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [self presentViewController:empty animated:YES completion:nil];
                return;
            }
            UIAlertController *picker = [UIAlertController alertControllerWithTitle:@"Chọn Model"
                                                                            message:[NSString stringWithFormat:@"Tìm thấy %lu models (hiển thị tối đa 40)", (unsigned long)models.count]
                                                                     preferredStyle:UIAlertControllerStyleActionSheet];
            NSUInteger limit = MIN(models.count, 40);
            for (NSUInteger i = 0; i < limit; i++) {
                NSString *mid = models[i];
                [picker addAction:[UIAlertAction actionWithTitle:mid style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    self.modelField.text = mid;
                }]];
            }
            [picker addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
            picker.popoverPresentationController.sourceView = self.view;
            [self presentViewController:picker animated:YES completion:nil];
        }];
    }];
}

@end
