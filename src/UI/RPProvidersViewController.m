#import "RPProvidersViewController.h"
#import "RPProviderEditorViewController.h"
#import "../Core/RPStorageManager.h"

@interface RPProvidersViewController ()
@property (nonatomic, strong) NSArray<RPProvider *> *providers;
@end

@implementation RPProvidersViewController

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Quản lý AI Providers";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                           target:self
                                                                                           action:@selector(addProviderTapped)];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadProviders) name:RPProvidersDidChangeNotification object:nil];
    [self reloadProviders];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)reloadProviders {
    self.providers = [[RPStorageManager sharedManager] providers];
    [self.tableView reloadData];
}

- (void)addProviderTapped {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Thêm Provider"
                                                                   message:@"Chọn mẫu có sẵn hoặc tự cấu hình endpoint OpenAI-compatible"
                                                            preferredStyle:UIAlertControllerStyleActionSheet];
    for (RPProvider *preset in [RPProvider presetProviders]) {
        [sheet addAction:[UIAlertAction actionWithTitle:preset.name style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [self openEditorForProvider:preset];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)openEditorForProvider:(RPProvider *)provider {
    RPProviderEditorViewController *vc = [[RPProviderEditorViewController alloc] initWithProvider:provider onSave:^(RPProvider *saved) {
        [[RPStorageManager sharedManager] saveProvider:saved];
    }];
    [self presentViewController:[[UINavigationController alloc] initWithRootViewController:vc] animated:YES completion:nil];
}

#pragma mark - Table DataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.providers.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (self.providers.count == 0) {
        return @"Bấm dấu + ở góc phải để thêm OpenRouter, OpenAI, DeepSeek, Groq, NVIDIA NIM, Ollama hoặc LM Studio.";
    }
    return @"Nhấn vào một Provider để đặt làm mặc định. Bấm nút (i) để chỉnh sửa hoặc kiểm tra kết nối.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ProviderCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ProviderCell"];
    }
    RPProvider *p = self.providers[indexPath.row];
    BOOL isDefault = [p.providerId isEqualToString:[[RPStorageManager sharedManager] defaultProviderId]];
    cell.textLabel.text = isDefault ? [NSString stringWithFormat:@"★ %@ (Mặc định)", p.name] : p.name;
    cell.textLabel.font = [UIFont systemFontOfSize:16.0 weight:isDefault ? UIFontWeightSemibold : UIFontWeightRegular];
    cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ • %@", p.defaultModel.length ? p.defaultModel : @"(chưa chọn model)", p.baseURL];
    cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    cell.accessoryType = UITableViewCellAccessoryDetailButton;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    RPProvider *p = self.providers[indexPath.row];
    [[RPStorageManager sharedManager] setDefaultProviderId:p.providerId];
}

- (void)tableView:(UITableView *)tableView accessoryButtonTappedForRowWithIndexPath:(NSIndexPath *)indexPath {
    [self openEditorForProvider:self.providers[indexPath.row]];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    RPProvider *p = self.providers[indexPath.row];
    UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"Xoá" handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
        [[RPStorageManager sharedManager] deleteProviderWithId:p.providerId];
        completionHandler(YES);
    }];
    return [UISwipeActionsConfiguration configurationWithActions:@[del]];
}

@end
