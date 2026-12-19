#import "RPSettingsViewController.h"
#import "RPProvidersViewController.h"
#import "../Core/RPStorageManager.h"
#import "../Core/RPAppLockManager.h"
#import "../Core/RPGenerationManager.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface RPSettingsViewController () <UIDocumentPickerDelegate>
@property (nonatomic, strong) RPGenerationParams *params;

@property (nonatomic, strong) UISlider *tempSlider;
@property (nonatomic, strong) UILabel *tempLabel;
@property (nonatomic, strong) UISlider *topPSlider;
@property (nonatomic, strong) UILabel *topPLabel;
@property (nonatomic, strong) UITextField *maxTokensField;
@property (nonatomic, strong) UISlider *presenceSlider;
@property (nonatomic, strong) UILabel *presenceLabel;
@property (nonatomic, strong) UISlider *frequencySlider;
@property (nonatomic, strong) UILabel *frequencyLabel;
@property (nonatomic, strong) UITextField *contextLimitField;
@property (nonatomic, strong) UISwitch *streamingSwitch;
@property (nonatomic, strong) UISwitch *reasoningSwitch;
@property (nonatomic, strong) UITextView *extraBodyView;

@property (nonatomic, strong) UISwitch *appLockSwitch;
@property (nonatomic, strong) UISwitch *privacyBlurSwitch;
@property (nonatomic, strong) UISwitch *bgGenSwitch;
@property (nonatomic, strong) UISwitch *bgNotifySwitch;
@end

@implementation RPSettingsViewController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Cài đặt";
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Xong" style:UIBarButtonItemStyleDone target:self action:@selector(doneTapped)];

    self.params = [[RPStorageManager sharedManager] globalParams];
    [self setupControls];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.appLockSwitch.on = [RPAppLockManager sharedManager].isLockEnabled;
    self.privacyBlurSwitch.on = [RPAppLockManager sharedManager].hideContentInSwitcher;
    self.bgGenSwitch.on = [RPGenerationManager sharedManager].backgroundGenerationEnabled;
    self.bgNotifySwitch.on = [RPGenerationManager sharedManager].notifyOnBackgroundComplete;
    [self.tableView reloadData];
}

- (void)setupControls {
    self.tempSlider = [self makeSliderMin:0.0 max:2.0 val:(float)self.params.temperature];
    self.tempLabel = [self makeValLabel];
    self.topPSlider = [self makeSliderMin:0.0 max:1.0 val:(float)self.params.topP];
    self.topPLabel = [self makeValLabel];
    self.maxTokensField = [self makeNumField:[NSString stringWithFormat:@"%ld", (long)self.params.maxTokens] placeholder:@"0 = mặc định"];
    self.presenceSlider = [self makeSliderMin:-2.0 max:2.0 val:(float)self.params.presencePenalty];
    self.presenceLabel = [self makeValLabel];
    self.frequencySlider = [self makeSliderMin:-2.0 max:2.0 val:(float)self.params.frequencyPenalty];
    self.frequencyLabel = [self makeValLabel];
    self.contextLimitField = [self makeNumField:[NSString stringWithFormat:@"%ld", (long)self.params.contextMessageLimit] placeholder:@"0 = không giới hạn"];

    self.streamingSwitch = [[UISwitch alloc] init];
    self.streamingSwitch.on = self.params.streamingEnabled;

    self.reasoningSwitch = [[UISwitch alloc] init];
    self.reasoningSwitch.on = self.params.showReasoningContent;

    self.extraBodyView = [[UITextView alloc] init];
    self.extraBodyView.translatesAutoresizingMaskIntoConstraints = NO;
    self.extraBodyView.font = [UIFont monospacedSystemFontOfSize:13.0 weight:UIFontWeightRegular];
    self.extraBodyView.backgroundColor = [UIColor clearColor];
    self.extraBodyView.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.extraBodyView.autocorrectionType = UITextAutocorrectionTypeNo;
    self.extraBodyView.text = self.params.extraBodyJSON ?: @"";

    self.appLockSwitch = [[UISwitch alloc] init];
    self.appLockSwitch.on = [RPAppLockManager sharedManager].isLockEnabled;
    [self.appLockSwitch addTarget:self action:@selector(appLockToggled:) forControlEvents:UIControlEventValueChanged];

    self.privacyBlurSwitch = [[UISwitch alloc] init];
    self.privacyBlurSwitch.on = [RPAppLockManager sharedManager].hideContentInSwitcher;
    [self.privacyBlurSwitch addTarget:self action:@selector(privacyBlurToggled:) forControlEvents:UIControlEventValueChanged];

    self.bgGenSwitch = [[UISwitch alloc] init];
    self.bgGenSwitch.on = [RPGenerationManager sharedManager].backgroundGenerationEnabled;
    [self.bgGenSwitch addTarget:self action:@selector(bgGenToggled:) forControlEvents:UIControlEventValueChanged];

    self.bgNotifySwitch = [[UISwitch alloc] init];
    self.bgNotifySwitch.on = [RPGenerationManager sharedManager].notifyOnBackgroundComplete;
    [self.bgNotifySwitch addTarget:self action:@selector(bgNotifyToggled:) forControlEvents:UIControlEventValueChanged];

    [self slidersChanged];
}

- (UISlider *)makeSliderMin:(float)min max:(float)max val:(float)val {
    UISlider *s = [[UISlider alloc] init];
    s.minimumValue = min;
    s.maximumValue = max;
    s.value = val;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    [s addTarget:self action:@selector(slidersChanged) forControlEvents:UIControlEventValueChanged];
    return s;
}

- (UILabel *)makeValLabel {
    UILabel *l = [[UILabel alloc] init];
    l.font = [UIFont monospacedDigitSystemFontOfSize:14.0 weight:UIFontWeightSemibold];
    l.textColor = [UIColor systemIndigoColor];
    l.textAlignment = NSTextAlignmentRight;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

- (UITextField *)makeNumField:(NSString *)text placeholder:(NSString *)placeholder {
    UITextField *tf = [[UITextField alloc] init];
    tf.text = text;
    tf.placeholder = placeholder;
    tf.keyboardType = UIKeyboardTypeNumberPad;
    tf.textAlignment = NSTextAlignmentRight;
    tf.font = [UIFont systemFontOfSize:15.5];
    tf.translatesAutoresizingMaskIntoConstraints = NO;
    return tf;
}

- (void)slidersChanged {
    self.tempLabel.text = [NSString stringWithFormat:@"%.2f", self.tempSlider.value];
    self.topPLabel.text = [NSString stringWithFormat:@"%.2f", self.topPSlider.value];
    self.presenceLabel.text = [NSString stringWithFormat:@"%.2f", self.presenceSlider.value];
    self.frequencyLabel.text = [NSString stringWithFormat:@"%.2f", self.frequencySlider.value];
}

- (void)persistGlobalParams {
    self.params.temperature = round(self.tempSlider.value * 100.0) / 100.0;
    self.params.topP = round(self.topPSlider.value * 100.0) / 100.0;
    self.params.maxTokens = MAX(0, [self.maxTokensField.text integerValue]);
    self.params.presencePenalty = round(self.presenceSlider.value * 100.0) / 100.0;
    self.params.frequencyPenalty = round(self.frequencySlider.value * 100.0) / 100.0;
    self.params.contextMessageLimit = MAX(0, [self.contextLimitField.text integerValue]);
    self.params.streamingEnabled = self.streamingSwitch.on;
    self.params.showReasoningContent = self.reasoningSwitch.on;
    self.params.extraBodyJSON = [self.extraBodyView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    [[RPStorageManager sharedManager] saveGlobalParams:self.params];
}

- (void)doneTapped {
    [self persistGlobalParams];
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - App Lock Actions

- (void)appLockToggled:(UISwitch *)sw {
    BOOL targetState = sw.on;
    [[RPAppLockManager sharedManager] setLockEnabled:targetState completion:^(BOOL success, NSString * _Nullable errorMessage) {
        if (!success) {
            sw.on = !targetState;
            if (errorMessage.length > 0) {
                UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Không thể thay đổi khoá ứng dụng" message:errorMessage preferredStyle:UIAlertControllerStyleAlert];
                [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [self presentViewController:a animated:YES completion:nil];
            }
        }
        [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:3] withRowAnimation:UITableViewRowAnimationAutomatic];
    }];
}

- (void)privacyBlurToggled:(UISwitch *)sw {
    [RPAppLockManager sharedManager].hideContentInSwitcher = sw.on;
}

- (void)bgGenToggled:(UISwitch *)sw {
    [RPGenerationManager sharedManager].backgroundGenerationEnabled = sw.on;
}

- (void)bgNotifyToggled:(UISwitch *)sw {
    [RPGenerationManager sharedManager].notifyOnBackgroundComplete = sw.on;
}

- (void)pickAutoLockTimeout {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Thời gian tự động khoá" message:@"Khoá lại ứng dụng sau khi thoát ra nền" preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray<NSNumber *> *secs = @[@0, @60, @300, @900];
    NSArray<NSString *> *labels = @[@"Ngay lập tức", @"Sau 1 phút", @"Sau 5 phút", @"Sau 15 phút"];
    for (NSUInteger i = 0; i < secs.count; i++) {
        [sheet addAction:[UIAlertAction actionWithTitle:labels[i] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [RPAppLockManager sharedManager].autoLockTimeoutSeconds = [secs[i] doubleValue];
            [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:3] withRowAnimation:UITableViewRowAnimationNone];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    [self presentViewController:sheet animated:YES completion:nil];
}

#pragma mark - Table DataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 5;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 1; // Providers
        case 1: return 9; // Global params
        case 2: return 2; // Background generation (TrollStore / iOS)
        case 3: return [RPAppLockManager sharedManager].isLockEnabled ? 4 : 1; // Security
        case 4: return 2; // Export / Import backup
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"AI Providers";
        case 1: return @"Tham số mặc định toàn cục";
        case 2: return @"Chạy nền (TrollStore / Thoát app)";
        case 3: return @"Bảo mật & Khoá ứng dụng";
        case 4: return @"Dữ liệu Offline & Sao lưu";
        default: return nil;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 1) return @"Các tham số này áp dụng cho mọi đoạn chat không bật \"Tuỳ chỉnh tham số riêng\". Extra Body JSON hỗ trợ các trường mở rộng (top_k, min_p...).";
    if (section == 2) return @"Giữ kết nối AI tiếp tục generate kể cả khi bạn thoát ra màn hình chính hoặc chuyển sang app khác (không làm ngắt nhạc đang nghe, tự tắt ngay khi AI trả lời xong).";
    if (section == 3) return @"Hỗ trợ Face ID, Touch ID và tự động cho phép nhập Mật mã iPhone. API Key được bảo vệ trên thiết bị.";
    if (section == 4) return @"Bản sao lưu JSON chứa toàn bộ lịch sử chat, nhân vật, System Prompt và danh sách Provider (không kèm API Key vì lý do bảo mật).";
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1) {
        if (indexPath.row == 0 || indexPath.row == 1 || indexPath.row == 3 || indexPath.row == 4) return 70.0;
        if (indexPath.row == 8) return 82.0;
    }
    return 48.0;
}

- (UITableViewCell *)sliderCell:(NSString *)title slider:(UISlider *)slider val:(UILabel *)val {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UILabel *lbl = [[UILabel alloc] init];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.text = title;
    lbl.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    [cell.contentView addSubview:lbl];
    [cell.contentView addSubview:val];
    [cell.contentView addSubview:slider];
    [NSLayoutConstraint activateConstraints:@[
        [lbl.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:8],
        [lbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [val.centerYAnchor constraintEqualToAnchor:lbl.centerYAnchor],
        [val.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
        [val.widthAnchor constraintEqualToConstant:60],
        [slider.topAnchor constraintEqualToAnchor:lbl.bottomAnchor constant:4],
        [slider.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [slider.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16]
    ]];
    return cell;
}

- (UITableViewCell *)fieldCell:(NSString *)title field:(UITextField *)field {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UILabel *lbl = [[UILabel alloc] init];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.text = title;
    lbl.font = [UIFont systemFontOfSize:15.0];
    [cell.contentView addSubview:lbl];
    [cell.contentView addSubview:field];
    [NSLayoutConstraint activateConstraints:@[
        [lbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [lbl.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [field.leadingAnchor constraintEqualToAnchor:lbl.trailingAnchor constant:8],
        [field.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
        [field.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [field.widthAnchor constraintGreaterThanOrEqualToConstant:110]
    ]];
    return cell;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
        c.textLabel.text = @"Quản lý Providers";
        RPProvider *def = [[RPStorageManager sharedManager] defaultProvider];
        c.detailTextLabel.text = def ? def.name : @"Chưa cấu hình";
        c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return c;
    }
    if (indexPath.section == 1) {
        switch (indexPath.row) {
            case 0: return [self sliderCell:@"Temperature" slider:self.tempSlider val:self.tempLabel];
            case 1: return [self sliderCell:@"Top-P" slider:self.topPSlider val:self.topPLabel];
            case 2: return [self fieldCell:@"Max Tokens (0 = mặc định)" field:self.maxTokensField];
            case 3: return [self sliderCell:@"Presence Penalty" slider:self.presenceSlider val:self.presenceLabel];
            case 4: return [self sliderCell:@"Frequency Penalty" slider:self.frequencySlider val:self.frequencyLabel];
            case 5: return [self fieldCell:@"Giới hạn tin nhắn gửi" field:self.contextLimitField];
            case 6: {
                UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
                c.selectionStyle = UITableViewCellSelectionStyleNone;
                c.textLabel.text = @"Streaming (SSE)";
                c.accessoryView = self.streamingSwitch;
                return c;
            }
            case 7: {
                UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
                c.selectionStyle = UITableViewCellSelectionStyleNone;
                c.textLabel.text = @"Hiện khối suy nghĩ (Reasoning)";
                c.accessoryView = self.reasoningSwitch;
                return c;
            }
            case 8: {
                UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
                c.selectionStyle = UITableViewCellSelectionStyleNone;
                [c.contentView addSubview:self.extraBodyView];
                [NSLayoutConstraint activateConstraints:@[
                    [self.extraBodyView.topAnchor constraintEqualToAnchor:c.contentView.topAnchor constant:6],
                    [self.extraBodyView.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor constant:-6],
                    [self.extraBodyView.leadingAnchor constraintEqualToAnchor:c.contentView.leadingAnchor constant:12],
                    [self.extraBodyView.trailingAnchor constraintEqualToAnchor:c.contentView.trailingAnchor constant:-12]
                ]];
                return c;
            }
            default: break;
        }
    }
    if (indexPath.section == 2) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        if (indexPath.row == 0) {
            c.textLabel.text = @"Tiếp tục tạo tin nhắn khi thoát app";
            c.accessoryView = self.bgGenSwitch;
        } else {
            c.textLabel.text = @"Thông báo khi AI trả lời xong";
            c.accessoryView = self.bgNotifySwitch;
        }
        return c;
    }
    if (indexPath.section == 3) {
        RPAppLockManager *lock = [RPAppLockManager sharedManager];
        if (indexPath.row == 0) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
            c.textLabel.text = [NSString stringWithFormat:@"Khoá bằng %@", [lock biometryDisplayName]];
            c.accessoryView = self.appLockSwitch;
            return c;
        }
        if (indexPath.row == 1) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
            c.textLabel.text = @"Tự động khoá";
            c.detailTextLabel.text = [lock autoLockTimeoutDisplayName];
            c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            return c;
        }
        if (indexPath.row == 2) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
            c.textLabel.text = @"Làm mờ khi chuyển ứng dụng";
            c.accessoryView = self.privacyBlurSwitch;
            return c;
        }
        UITableViewCell *lockNow = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        lockNow.textLabel.text = @"Khoá ứng dụng ngay bây giờ";
        lockNow.textLabel.textColor = [UIColor systemIndigoColor];
        return lockNow;
    }
    // Section 4: Backup
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (indexPath.row == 0) {
        c.textLabel.text = @"Xuất bản sao lưu toàn bộ (.json)";
        c.textLabel.textColor = [UIColor systemBlueColor];
    } else {
        c.textLabel.text = @"Nhập bản sao lưu (.json)";
        c.textLabel.textColor = [UIColor systemBlueColor];
    }
    return c;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row == 0) {
        [self persistGlobalParams];
        RPProvidersViewController *vc = [[RPProvidersViewController alloc] init];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (indexPath.section == 3 && indexPath.row == 1) {
        [self pickAutoLockTimeout];
    } else if (indexPath.section == 3 && indexPath.row == 3) {
        [[RPAppLockManager sharedManager] lockNow];
    } else if (indexPath.section == 4 && indexPath.row == 0) {
        [self exportBackup];
    } else if (indexPath.section == 4 && indexPath.row == 1) {
        [self importBackup];
    }
}

#pragma mark - Backup Export / Import

- (void)exportBackup {
    [self persistGlobalParams];
    NSData *data = [[RPStorageManager sharedManager] exportFullBackupJSONData];
    if (!data) return;
    NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"RoleChat-Backup.json"];
    [data writeToFile:tmpPath atomically:YES];
    NSURL *fileURL = [NSURL fileURLWithPath:tmpPath];
    UIActivityViewController *act = [[UIActivityViewController alloc] initWithActivityItems:@[fileURL] applicationActivities:nil];
    act.popoverPresentationController.sourceView = self.view;
    [self presentViewController:act animated:YES completion:nil];
}

- (void)importBackup {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON]];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    BOOL scoped = [url startAccessingSecurityScopedResource];
    NSData *data = [NSData dataWithContentsOfURL:url];
    if (scoped) [url stopAccessingSecurityScopedResource];

    NSError *err = nil;
    BOOL ok = data && [[RPStorageManager sharedManager] importFullBackupJSONData:data error:&err];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:(ok ? @"Nhập thành công ✅" : @"Nhập thất bại")
                                                                   message:(ok ? @"Đã khôi phục dữ liệu đoạn chat và cài đặt." : (err.localizedDescription ?: @"Không thể đọc tệp."))
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
