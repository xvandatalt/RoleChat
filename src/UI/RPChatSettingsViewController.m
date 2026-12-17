#import "RPChatSettingsViewController.h"
#import "RPErrorDetailViewController.h"
#import "../Core/RPStorageManager.h"
#import "../Core/RPKeychainHelper.h"
#import "../Network/RPAPIClient.h"
#import <PhotosUI/PhotosUI.h>

@interface RPChatSettingsViewController () <PHPickerViewControllerDelegate>
@property (nonatomic, strong) RPConversation *conv;
@property (nonatomic, copy) void (^onSave)(RPConversation *updated);

@property (nonatomic, strong) UITextField *titleField;
@property (nonatomic, strong) UITextField *emojiField;
@property (nonatomic, strong) UITextView *systemPromptView;
@property (nonatomic, strong) UITextView *firstMessageView;
@property (nonatomic, strong) UITextField *personaNameField;
@property (nonatomic, strong) UITextView *personaDescView;

@property (nonatomic, strong) UITextField *modelOverrideField;
@property (nonatomic, strong) UISwitch *useCustomParamsSwitch;

// Custom params controls
@property (nonatomic, strong) UISlider *tempSlider;
@property (nonatomic, strong) UILabel *tempValueLabel;
@property (nonatomic, strong) UISlider *topPSlider;
@property (nonatomic, strong) UILabel *topPValueLabel;
@property (nonatomic, strong) UITextField *maxTokensField;
@property (nonatomic, strong) UISlider *presenceSlider;
@property (nonatomic, strong) UILabel *presenceValueLabel;
@property (nonatomic, strong) UISlider *frequencySlider;
@property (nonatomic, strong) UILabel *frequencyValueLabel;
@property (nonatomic, strong) UITextField *contextLimitField;
@property (nonatomic, strong) UISwitch *streamingSwitch;
@property (nonatomic, strong) UISwitch *reasoningSwitch;
@property (nonatomic, strong) UITextView *stopSequencesView;
@property (nonatomic, strong) UITextView *extraBodyView;
@end

@implementation RPChatSettingsViewController

- (instancetype)initWithConversation:(RPConversation *)conversation
                              onSave:(void (^)(RPConversation *))onSave {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _conv = [conversation copy];
        if (!_conv.customParams) _conv.customParams = [RPGenerationParams defaultParams];
        _onSave = [onSave copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.isCreatingNew ? @"Tạo đoạn chat mới" : @"Cài đặt đoạn chat";
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Huỷ" style:UIBarButtonItemStylePlain target:self action:@selector(cancelTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:(self.isCreatingNew ? @"Tạo" : @"Lưu") style:UIBarButtonItemStyleDone target:self action:@selector(saveTapped)];

    [self setupControls];
}

- (void)setupControls {
    self.titleField = [self makeField:@"Tên nhân vật / đoạn chat" text:self.conv.title];
    self.emojiField = [self makeField:@"✨" text:self.conv.avatarEmoji];

    self.systemPromptView = [self makeTextView:self.conv.systemPrompt mono:NO];
    self.firstMessageView = [self makeTextView:self.conv.firstMessage mono:NO];
    self.personaNameField = [self makeField:@"VD: Bạn, Minh, Kỵ sĩ..." text:self.conv.userPersonaName];
    self.personaDescView = [self makeTextView:self.conv.userPersonaDescription mono:NO];

    self.modelOverrideField = [self makeField:@"Để trống để dùng model mặc định của Provider" text:self.conv.overrideModel];
    self.modelOverrideField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.modelOverrideField.autocorrectionType = UITextAutocorrectionTypeNo;

    self.useCustomParamsSwitch = [[UISwitch alloc] init];
    self.useCustomParamsSwitch.on = self.conv.useCustomParams;
    [self.useCustomParamsSwitch addTarget:self action:@selector(customParamsToggled:) forControlEvents:UIControlEventValueChanged];

    RPGenerationParams *p = self.conv.customParams;
    self.tempSlider = [self makeSliderMin:0.0 max:2.0 value:(float)p.temperature action:@selector(slidersChanged)];
    self.tempValueLabel = [self makeValueLabel];
    self.topPSlider = [self makeSliderMin:0.0 max:1.0 value:(float)p.topP action:@selector(slidersChanged)];
    self.topPValueLabel = [self makeValueLabel];
    self.maxTokensField = [self makeField:@"0 = mặc định máy chủ" text:[NSString stringWithFormat:@"%ld", (long)p.maxTokens]];
    self.maxTokensField.keyboardType = UIKeyboardTypeNumberPad;

    self.presenceSlider = [self makeSliderMin:-2.0 max:2.0 value:(float)p.presencePenalty action:@selector(slidersChanged)];
    self.presenceValueLabel = [self makeValueLabel];
    self.frequencySlider = [self makeSliderMin:-2.0 max:2.0 value:(float)p.frequencyPenalty action:@selector(slidersChanged)];
    self.frequencyValueLabel = [self makeValueLabel];

    self.contextLimitField = [self makeField:@"0 = gửi toàn bộ lịch sử" text:[NSString stringWithFormat:@"%ld", (long)p.contextMessageLimit]];
    self.contextLimitField.keyboardType = UIKeyboardTypeNumberPad;

    self.streamingSwitch = [[UISwitch alloc] init];
    self.streamingSwitch.on = p.streamingEnabled;

    self.reasoningSwitch = [[UISwitch alloc] init];
    self.reasoningSwitch.on = p.showReasoningContent;

    self.stopSequencesView = [self makeTextView:p.stopSequences mono:YES];
    self.extraBodyView = [self makeTextView:p.extraBodyJSON mono:YES];

    [self slidersChanged];
}

- (UITextField *)makeField:(NSString *)placeholder text:(NSString *)text {
    UITextField *tf = [[UITextField alloc] init];
    tf.placeholder = placeholder;
    tf.text = text ?: @"";
    tf.font = [UIFont systemFontOfSize:15.5];
    tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    tf.translatesAutoresizingMaskIntoConstraints = NO;
    return tf;
}

- (UITextView *)makeTextView:(NSString *)text mono:(BOOL)mono {
    UITextView *tv = [[UITextView alloc] init];
    tv.text = text ?: @"";
    tv.font = mono ? [UIFont monospacedSystemFontOfSize:13.0 weight:UIFontWeightRegular] : [UIFont systemFontOfSize:15.0];
    tv.backgroundColor = [UIColor clearColor];
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    if (mono) {
        tv.autocapitalizationType = UITextAutocapitalizationTypeNone;
        tv.autocorrectionType = UITextAutocorrectionTypeNo;
    }
    return tv;
}

- (UISlider *)makeSliderMin:(float)min max:(float)max value:(float)val action:(SEL)action {
    UISlider *s = [[UISlider alloc] init];
    s.minimumValue = min;
    s.maximumValue = max;
    s.value = val;
    s.translatesAutoresizingMaskIntoConstraints = NO;
    [s addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    return s;
}

- (UILabel *)makeValueLabel {
    UILabel *l = [[UILabel alloc] init];
    l.font = [UIFont monospacedDigitSystemFontOfSize:14.0 weight:UIFontWeightSemibold];
    l.textColor = [UIColor systemIndigoColor];
    l.textAlignment = NSTextAlignmentRight;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

- (void)slidersChanged {
    self.tempValueLabel.text = [NSString stringWithFormat:@"%.2f", self.tempSlider.value];
    self.topPValueLabel.text = [NSString stringWithFormat:@"%.2f", self.topPSlider.value];
    self.presenceValueLabel.text = [NSString stringWithFormat:@"%.2f", self.presenceSlider.value];
    self.frequencyValueLabel.text = [NSString stringWithFormat:@"%.2f", self.frequencySlider.value];
}

- (void)customParamsToggled:(UISwitch *)sw {
    self.conv.useCustomParams = sw.on;
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:5] withRowAnimation:UITableViewRowAnimationAutomatic];
}

#pragma mark - Save / Cancel

- (void)cancelTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)saveTapped {
    NSString *title = [self.titleField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.conv.title = title.length ? title : @"Nhân vật mới";
    NSString *emoji = [self.emojiField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.conv.avatarEmoji = emoji.length ? emoji : @"✨";
    self.conv.systemPrompt = self.systemPromptView.text ?: @"";
    self.conv.firstMessage = self.firstMessageView.text ?: @"";
    self.conv.userPersonaName = [self.personaNameField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.conv.userPersonaDescription = self.personaDescView.text ?: @"";
    self.conv.overrideModel = [self.modelOverrideField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    self.conv.useCustomParams = self.useCustomParamsSwitch.on;

    RPGenerationParams *p = self.conv.customParams;
    p.temperature = round(self.tempSlider.value * 100.0) / 100.0;
    p.topP = round(self.topPSlider.value * 100.0) / 100.0;
    p.maxTokens = MAX(0, [self.maxTokensField.text integerValue]);
    p.presencePenalty = round(self.presenceSlider.value * 100.0) / 100.0;
    p.frequencyPenalty = round(self.frequencySlider.value * 100.0) / 100.0;
    p.contextMessageLimit = MAX(0, [self.contextLimitField.text integerValue]);
    p.streamingEnabled = self.streamingSwitch.on;
    p.showReasoningContent = self.reasoningSwitch.on;
    p.stopSequences = self.stopSequencesView.text ?: @"";
    p.extraBodyJSON = [self.extraBodyView.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    if (self.onSave) self.onSave(self.conv);
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table DataSource

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 6;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 4; // Title, Emoji, Color, Pick Photo
        case 1: return 1; // System Prompt
        case 2: return 1; // First Message
        case 3: return 2; // Persona Name, Persona Desc
        case 4: return 3; // Provider override, Model override, Fetch models
        case 5: return self.useCustomParamsSwitch.on ? 11 : 1; // Toggle + 10 params
        default: return 0;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"Nhân vật & Ảnh đại diện";
        case 1: return @"System Prompt riêng cho đoạn chat này";
        case 2: return @"Lời chào mở đầu (tuỳ chọn)";
        case 3: return @"Vai trò của bạn (User Persona)";
        case 4: return @"AI Provider & Model";
        case 5: return @"Tham số sinh văn bản";
        default: return nil;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 1) return @"Mỗi đoạn chat có thể có một System Prompt hoàn toàn khác nhau để nhập vai từng nhân vật hoặc kịch bản riêng.";
    if (section == 5 && self.useCustomParamsSwitch.on) return @"Stop Sequences: mỗi chuỗi dừng trên 1 dòng. Extra Body JSON: dùng để thêm tham số riêng như {\"top_k\": 40, \"min_p\": 0.05}.";
    return nil;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1) return 150.0;
    if (indexPath.section == 2) return 96.0;
    if (indexPath.section == 3 && indexPath.row == 1) return 86.0;
    if (indexPath.section == 5) {
        if (indexPath.row == 1 || indexPath.row == 2 || indexPath.row == 4 || indexPath.row == 5) return 70.0;
        if (indexPath.row == 9 || indexPath.row == 10) return 84.0;
    }
    return 48.0;
}

- (UITableViewCell *)labeledFieldCell:(NSString *)title field:(UITextField *)field {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UILabel *lbl = [[UILabel alloc] init];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.text = title;
    lbl.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    lbl.textColor = [UIColor secondaryLabelColor];
    [cell.contentView addSubview:lbl];
    [cell.contentView addSubview:field];
    [NSLayoutConstraint activateConstraints:@[
        [lbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [lbl.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [lbl.widthAnchor constraintEqualToConstant:110],
        [field.leadingAnchor constraintEqualToAnchor:lbl.trailingAnchor constant:8],
        [field.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-14],
        [field.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor],
        [field.heightAnchor constraintEqualToConstant:36]
    ]];
    return cell;
}

- (UITableViewCell *)textViewCell:(UITextView *)tv {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    [cell.contentView addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:6],
        [tv.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-6],
        [tv.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:12],
        [tv.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-12]
    ]];
    return cell;
}

- (UITableViewCell *)sliderCellWithTitle:(NSString *)title slider:(UISlider *)slider valueLabel:(UILabel *)valLabel {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UILabel *lbl = [[UILabel alloc] init];
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    lbl.text = title;
    lbl.font = [UIFont systemFontOfSize:14.5 weight:UIFontWeightMedium];
    [cell.contentView addSubview:lbl];
    [cell.contentView addSubview:valLabel];
    [cell.contentView addSubview:slider];
    [NSLayoutConstraint activateConstraints:@[
        [lbl.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:8],
        [lbl.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [valLabel.centerYAnchor constraintEqualToAnchor:lbl.centerYAnchor],
        [valLabel.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16],
        [valLabel.widthAnchor constraintEqualToConstant:60],
        [slider.topAnchor constraintEqualToAnchor:lbl.bottomAnchor constant:4],
        [slider.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
        [slider.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16]
    ]];
    return cell;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        if (indexPath.row == 0) return [self labeledFieldCell:@"Tên nhân vật" field:self.titleField];
        if (indexPath.row == 1) return [self labeledFieldCell:@"Emoji Avatar" field:self.emojiField];
        if (indexPath.row == 2) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
            c.textLabel.text = @"Màu nền Avatar";
            c.detailTextLabel.text = self.conv.avatarColorHex;
            c.detailTextLabel.textColor = [self.conv avatarColor];
            c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            return c;
        }
        UITableViewCell *photoCell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
        photoCell.textLabel.text = @"Chọn ảnh đại diện từ Thư viện";
        photoCell.textLabel.textColor = [UIColor systemBlueColor];
        photoCell.detailTextLabel.text = self.conv.avatarImageFilename.length ? @"Đã chọn ảnh" : @"";
        return photoCell;
    }
    if (indexPath.section == 1) return [self textViewCell:self.systemPromptView];
    if (indexPath.section == 2) return [self textViewCell:self.firstMessageView];
    if (indexPath.section == 3) {
        if (indexPath.row == 0) return [self labeledFieldCell:@"Tên của bạn" field:self.personaNameField];
        return [self textViewCell:self.personaDescView];
    }
    if (indexPath.section == 4) {
        if (indexPath.row == 0) {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
            c.textLabel.text = @"Provider";
            RPProvider *p = [[RPStorageManager sharedManager] providerWithId:self.conv.overrideProviderId];
            c.detailTextLabel.text = p ? p.name : @"Dùng mặc định toàn cục";
            c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            return c;
        }
        if (indexPath.row == 1) return [self labeledFieldCell:@"Model riêng" field:self.modelOverrideField];
        UITableViewCell *fetch = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        fetch.textLabel.text = @"Chọn Model từ máy chủ (/models)";
        fetch.textLabel.textColor = [UIColor systemBlueColor];
        return fetch;
    }
    // Section 5: Generation params
    if (indexPath.row == 0) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        c.textLabel.text = @"Tuỳ chỉnh tham số riêng";
        c.accessoryView = self.useCustomParamsSwitch;
        return c;
    }
    switch (indexPath.row) {
        case 1: return [self sliderCellWithTitle:@"Temperature" slider:self.tempSlider valueLabel:self.tempValueLabel];
        case 2: return [self sliderCellWithTitle:@"Top-P" slider:self.topPSlider valueLabel:self.topPValueLabel];
        case 3: return [self labeledFieldCell:@"Max Tokens" field:self.maxTokensField];
        case 4: return [self sliderCellWithTitle:@"Presence Penalty" slider:self.presenceSlider valueLabel:self.presenceValueLabel];
        case 5: return [self sliderCellWithTitle:@"Frequency Penalty" slider:self.frequencySlider valueLabel:self.frequencyValueLabel];
        case 6: return [self labeledFieldCell:@"Giới hạn tin gửi" field:self.contextLimitField];
        case 7: {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
            c.textLabel.text = @"Streaming (hiện chữ từng phần)";
            c.accessoryView = self.streamingSwitch;
            return c;
        }
        case 8: {
            UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
            c.selectionStyle = UITableViewCellSelectionStyleNone;
            c.textLabel.text = @"Hiện khối suy nghĩ (Reasoning)";
            c.accessoryView = self.reasoningSwitch;
            return c;
        }
        case 9: return [self textViewCell:self.stopSequencesView];
        case 10: return [self textViewCell:self.extraBodyView];
        default: return [[UITableViewCell alloc] init];
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row == 2) {
        [self pickAvatarColor];
    } else if (indexPath.section == 0 && indexPath.row == 3) {
        [self pickAvatarPhoto];
    } else if (indexPath.section == 4 && indexPath.row == 0) {
        [self pickProviderOverride];
    } else if (indexPath.section == 4 && indexPath.row == 2) {
        [self fetchModelsForEffectiveProvider];
    }
}

#pragma mark - Pickers

- (void)pickAvatarColor {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Chọn màu nền Avatar" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray<NSString *> *names = @[@"Tím Indigo", @"Xanh dương", @"Tím Lavender", @"Hồng đỏ", @"Cam", @"Xanh lá", @"Xanh ngọc", @"Xanh trời", @"Nâu ấm", @"Xám"];
    NSArray<NSString *> *hexes = RPAvatarColorPalette();
    for (NSUInteger i = 0; i < hexes.count; i++) {
        NSString *hex = hexes[i];
        NSString *name = i < names.count ? names[i] : hex;
        [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"%@ (%@)", name, hex] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            self.conv.avatarColorHex = hex;
            [self.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:2 inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)pickAvatarPhoto {
    if (self.conv.avatarImageFilename.length > 0) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Ảnh đại diện" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Chọn ảnh mới" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self openPhotoPicker];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Xoá ảnh (dùng lại Emoji)" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            self.conv.avatarImageFilename = nil;
            [self.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:3 inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = self.view;
        [self presentViewController:sheet animated:YES completion:nil];
    } else {
        [self openPhotoPicker];
    }
}

- (void)openPhotoPicker {
    PHPickerConfiguration *cfg = [[PHPickerConfiguration alloc] init];
    cfg.filter = [PHPickerFilter imagesFilter];
    cfg.selectionLimit = 1;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:cfg];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    PHPickerResult *first = results.firstObject;
    if (!first || ![first.itemProvider canLoadObjectOfClass:[UIImage class]]) return;
    [first.itemProvider loadObjectOfClass:[UIImage class] completionHandler:^(__kindof id<NSItemProviderReading> _Nullable object, NSError * _Nullable error) {
        UIImage *img = [object isKindOfClass:[UIImage class]] ? (UIImage *)object : nil;
        if (!img) return;
        NSString *filename = [[RPStorageManager sharedManager] saveAvatarImage:img forConversationId:self.conv.conversationId];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.conv.avatarImageFilename = filename;
            [self.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:3 inSection:0]] withRowAnimation:UITableViewRowAnimationNone];
        });
    }];
}

- (void)pickProviderOverride {
    NSArray<RPProvider *> *providers = [[RPStorageManager sharedManager] providers];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Chọn Provider cho đoạn chat" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Dùng mặc định toàn cục" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.conv.overrideProviderId = @"";
        [self.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:4]] withRowAnimation:UITableViewRowAnimationNone];
    }]];
    for (RPProvider *p in providers) {
        [sheet addAction:[UIAlertAction actionWithTitle:p.name style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            self.conv.overrideProviderId = p.providerId;
            [self.tableView reloadRowsAtIndexPaths:@[[NSIndexPath indexPathForRow:0 inSection:4]] withRowAnimation:UITableViewRowAnimationNone];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)fetchModelsForEffectiveProvider {
    RPProvider *p = [[RPStorageManager sharedManager] effectiveProviderForConversation:self.conv];
    if (!p) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Chưa có Provider" message:@"Hãy thêm ít nhất một AI Provider trong Cài đặt trước." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    NSString *key = [RPKeychainHelper apiKeyForProviderId:p.providerId];
    UIAlertController *loading = [UIAlertController alertControllerWithTitle:@"Đang tải danh sách model..." message:p.name preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:loading animated:YES completion:nil];

    [[RPAPIClient sharedClient] fetchModelsForProvider:p apiKey:key completion:^(NSArray<NSString *> * _Nullable models, RPErrorInfo * _Nullable errorInfo) {
        [loading dismissViewControllerAnimated:YES completion:^{
            if (errorInfo) {
                RPErrorDetailViewController *vc = [[RPErrorDetailViewController alloc] initWithErrorInfo:errorInfo];
                [self presentViewController:[[UINavigationController alloc] initWithRootViewController:vc] animated:YES completion:nil];
                return;
            }
            UIAlertController *picker = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"Model từ %@", p.name] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
            NSUInteger limit = MIN(models.count, 40);
            for (NSUInteger i = 0; i < limit; i++) {
                NSString *mid = models[i];
                [picker addAction:[UIAlertAction actionWithTitle:mid style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    self.modelOverrideField.text = mid;
                }]];
            }
            [picker addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
            picker.popoverPresentationController.sourceView = self.view;
            [self presentViewController:picker animated:YES completion:nil];
        }];
    }];
}

@end
