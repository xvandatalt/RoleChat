#import "RPChatListViewController.h"
#import "RPChatViewController.h"
#import "RPChatSettingsViewController.h"
#import "RPSettingsViewController.h"
#import "../Core/RPStorageManager.h"
#import "../Core/RPAppLockManager.h"
#import <Network/Network.h>

@interface RPConversationListCell : UITableViewCell
@property (nonatomic, strong) UIView *avatarContainer;
@property (nonatomic, strong) UIImageView *avatarImageView;
@property (nonatomic, strong) UILabel *avatarEmojiLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *timeLabel;
@property (nonatomic, strong) UILabel *previewLabel;
@property (nonatomic, strong) UILabel *badgeLabel;
@end

@implementation RPConversationListCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        self.avatarContainer = [[UIView alloc] init];
        self.avatarContainer.translatesAutoresizingMaskIntoConstraints = NO;
        self.avatarContainer.layer.cornerRadius = 26.0;
        self.avatarContainer.layer.masksToBounds = YES;
        [self.contentView addSubview:self.avatarContainer];

        self.avatarImageView = [[UIImageView alloc] init];
        self.avatarImageView.translatesAutoresizingMaskIntoConstraints = NO;
        self.avatarImageView.contentMode = UIViewContentModeScaleAspectFill;
        [self.avatarContainer addSubview:self.avatarImageView];

        self.avatarEmojiLabel = [[UILabel alloc] init];
        self.avatarEmojiLabel.translatesAutoresizingMaskIntoConstraints = NO;
        self.avatarEmojiLabel.textAlignment = NSTextAlignmentCenter;
        self.avatarEmojiLabel.font = [UIFont systemFontOfSize:26.0];
        [self.avatarContainer addSubview:self.avatarEmojiLabel];

        self.titleLabel = [[UILabel alloc] init];
        self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
        self.titleLabel.font = [UIFont systemFontOfSize:16.5 weight:UIFontWeightSemibold];
        self.titleLabel.textColor = [UIColor labelColor];
        [self.contentView addSubview:self.titleLabel];

        self.timeLabel = [[UILabel alloc] init];
        self.timeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        self.timeLabel.font = [UIFont systemFontOfSize:12.5];
        self.timeLabel.textColor = [UIColor secondaryLabelColor];
        [self.timeLabel setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [self.contentView addSubview:self.timeLabel];

        self.previewLabel = [[UILabel alloc] init];
        self.previewLabel.translatesAutoresizingMaskIntoConstraints = NO;
        self.previewLabel.font = [UIFont systemFontOfSize:14.0];
        self.previewLabel.textColor = [UIColor secondaryLabelColor];
        self.previewLabel.numberOfLines = 2;
        [self.contentView addSubview:self.previewLabel];

        self.badgeLabel = [[UILabel alloc] init];
        self.badgeLabel.translatesAutoresizingMaskIntoConstraints = NO;
        self.badgeLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightMedium];
        self.badgeLabel.textColor = [UIColor systemIndigoColor];
        [self.contentView addSubview:self.badgeLabel];

        [NSLayoutConstraint activateConstraints:@[
            [self.avatarContainer.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:14.0],
            [self.avatarContainer.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
            [self.avatarContainer.widthAnchor constraintEqualToConstant:52.0],
            [self.avatarContainer.heightAnchor constraintEqualToConstant:52.0],

            [self.avatarImageView.topAnchor constraintEqualToAnchor:self.avatarContainer.topAnchor],
            [self.avatarImageView.bottomAnchor constraintEqualToAnchor:self.avatarContainer.bottomAnchor],
            [self.avatarImageView.leadingAnchor constraintEqualToAnchor:self.avatarContainer.leadingAnchor],
            [self.avatarImageView.trailingAnchor constraintEqualToAnchor:self.avatarContainer.trailingAnchor],

            [self.avatarEmojiLabel.topAnchor constraintEqualToAnchor:self.avatarContainer.topAnchor],
            [self.avatarEmojiLabel.bottomAnchor constraintEqualToAnchor:self.avatarContainer.bottomAnchor],
            [self.avatarEmojiLabel.leadingAnchor constraintEqualToAnchor:self.avatarContainer.leadingAnchor],
            [self.avatarEmojiLabel.trailingAnchor constraintEqualToAnchor:self.avatarContainer.trailingAnchor],

            [self.titleLabel.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:10.0],
            [self.titleLabel.leadingAnchor constraintEqualToAnchor:self.avatarContainer.trailingAnchor constant:12.0],
            [self.titleLabel.trailingAnchor constraintLessThanOrEqualToAnchor:self.timeLabel.leadingAnchor constant:-8.0],

            [self.timeLabel.centerYAnchor constraintEqualToAnchor:self.titleLabel.centerYAnchor],
            [self.timeLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8.0],

            [self.previewLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:3.0],
            [self.previewLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],
            [self.previewLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8.0],

            [self.badgeLabel.topAnchor constraintEqualToAnchor:self.previewLabel.bottomAnchor constant:3.0],
            [self.badgeLabel.leadingAnchor constraintEqualToAnchor:self.titleLabel.leadingAnchor],
            [self.badgeLabel.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-8.0],
            [self.badgeLabel.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-10.0]
        ]];
    }
    return self;
}

- (void)configureWithConversation:(RPConversation *)conv {
    UIImage *img = [[RPStorageManager sharedManager] avatarImageForFilename:conv.avatarImageFilename];
    if (img) {
        self.avatarImageView.image = img;
        self.avatarImageView.hidden = NO;
        self.avatarEmojiLabel.hidden = YES;
        self.avatarContainer.backgroundColor = [UIColor clearColor];
    } else {
        self.avatarImageView.hidden = YES;
        self.avatarEmojiLabel.hidden = NO;
        self.avatarEmojiLabel.text = conv.avatarEmoji.length ? conv.avatarEmoji : @"✨";
        self.avatarContainer.backgroundColor = [conv avatarColor];
    }

    self.titleLabel.text = conv.isPinned ? [NSString stringWithFormat:@"📌 %@", conv.title] : conv.title;
    self.previewLabel.text = conv.lastMessagePreview.length ? conv.lastMessagePreview : @"Chưa có tin nhắn";

    static NSDateFormatter *todayFmt = nil;
    static NSDateFormatter *dateFmt = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        todayFmt = [[NSDateFormatter alloc] init];
        todayFmt.dateFormat = @"HH:mm";
        dateFmt = [[NSDateFormatter alloc] init];
        dateFmt.dateFormat = @"dd/MM";
    });
    NSCalendar *cal = [NSCalendar currentCalendar];
    if ([cal isDateInToday:conv.updatedAt]) {
        self.timeLabel.text = [todayFmt stringFromDate:conv.updatedAt];
    } else if ([cal isDateInYesterday:conv.updatedAt]) {
        self.timeLabel.text = @"Hôm qua";
    } else {
        self.timeLabel.text = [dateFmt stringFromDate:conv.updatedAt];
    }

    NSMutableArray<NSString *> *tags = [NSMutableArray array];
    if (conv.systemPrompt.length > 0) [tags addObject:@"System Prompt riêng"];
    if (conv.overrideModel.length > 0) [tags addObject:conv.overrideModel];
    if (conv.useCustomParams) [tags addObject:@"Tham số riêng"];
    self.badgeLabel.text = [tags componentsJoinedByString:@" • "];
}

@end

@interface RPChatListViewController () <UITableViewDataSource, UITableViewDelegate, UISearchResultsUpdating>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, strong) UILabel *offlineBanner;
@property (nonatomic, strong) NSLayoutConstraint *offlineBannerHeight;
@property (nonatomic, strong) NSArray<RPConversation *> *displayedConversations;
@property (nonatomic, strong) nw_path_monitor_t pathMonitor;
@end

@implementation RPChatListViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"RoleChat";
    self.view.backgroundColor = [UIColor systemBackgroundColor];
    self.navigationController.navigationBar.prefersLargeTitles = YES;

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"gearshape"]
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(openSettings)];

    UIBarButtonItem *newChatItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCompose
                                                                                 target:self
                                                                                 action:@selector(createNewChat)];
    self.navigationItem.rightBarButtonItem = newChatItem;

    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.searchResultsUpdater = self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.searchBar.placeholder = @"Tìm nhân vật, system prompt, tin nhắn...";
    self.navigationItem.searchController = self.searchController;
    self.definesPresentationContext = YES;

    self.offlineBanner = [[UILabel alloc] init];
    self.offlineBanner.translatesAutoresizingMaskIntoConstraints = NO;
    self.offlineBanner.backgroundColor = [[UIColor systemOrangeColor] colorWithAlphaComponent:0.18];
    self.offlineBanner.textColor = [UIColor systemOrangeColor];
    self.offlineBanner.font = [UIFont systemFontOfSize:12.5 weight:UIFontWeightMedium];
    self.offlineBanner.textAlignment = NSTextAlignmentCenter;
    self.offlineBanner.text = @"✈️ Chế độ Offline — Bạn vẫn có thể đọc, tìm kiếm & chỉnh sửa toàn bộ chat";
    self.offlineBanner.clipsToBounds = YES;
    [self.view addSubview:self.offlineBanner];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.tableView.translatesAutoresizingMaskIntoConstraints = NO;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.estimatedRowHeight = 82.0;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.tableFooterView = [[UIView alloc] init];
    [self.tableView registerClass:[RPConversationListCell class] forCellReuseIdentifier:@"RPConversationListCell"];
    [self.view addSubview:self.tableView];

    self.offlineBannerHeight = [self.offlineBanner.heightAnchor constraintEqualToConstant:0.0];

    [NSLayoutConstraint activateConstraints:@[
        [self.offlineBanner.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.offlineBanner.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.offlineBanner.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        self.offlineBannerHeight,

        [self.tableView.topAnchor constraintEqualToAnchor:self.offlineBanner.bottomAnchor],
        [self.tableView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.tableView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.tableView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor]
    ]];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadData) name:RPConversationsDidChangeNotification object:nil];
    [self startNetworkMonitor];
    [self reloadData];
}

- (void)dealloc {
    if (self.pathMonitor) {
        nw_path_monitor_cancel(self.pathMonitor);
    }
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)startNetworkMonitor {
    self.pathMonitor = nw_path_monitor_create();
    __weak typeof(self) weakSelf = self;
    nw_path_monitor_set_update_handler(self.pathMonitor, ^(nw_path_t path) {
        BOOL isOffline = (nw_path_get_status(path) != nw_path_status_satisfied);
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf.offlineBannerHeight.constant = isOffline ? 30.0 : 0.0;
            [UIView animateWithDuration:0.25 animations:^{
                [strongSelf.view layoutIfNeeded];
            }];
        });
    });
    nw_path_monitor_set_queue(self.pathMonitor, dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    nw_path_monitor_start(self.pathMonitor);
}

- (void)reloadData {
    NSString *query = self.searchController.searchBar.text ?: @"";
    self.displayedConversations = [[RPStorageManager sharedManager] searchConversationsWithQuery:query];
    [self.tableView reloadData];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    [self reloadData];
}

#pragma mark - Actions

- (void)openSettings {
    RPSettingsViewController *vc = [[RPSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)createNewChat {
    RPConversation *fresh = [RPConversation newConversationWithTitle:@"Nhân vật mới"];
    RPChatSettingsViewController *vc = [[RPChatSettingsViewController alloc] initWithConversation:fresh onSave:^(RPConversation *saved) {
        if (saved.firstMessage.length > 0) {
            RPMessage *greeting = [RPMessage messageWithRole:RPMessageRoleAssistant content:saved.firstMessage];
            [[RPStorageManager sharedManager] saveMessages:@[greeting] forConversationId:saved.conversationId];
            saved.lastMessagePreview = saved.firstMessage;
        }
        [[RPStorageManager sharedManager] saveConversation:saved];
        [self reloadData];
        RPChatViewController *chatVC = [[RPChatViewController alloc] initWithConversation:saved];
        [self.navigationController pushViewController:chatVC animated:YES];
    }];
    vc.isCreatingNew = YES;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}

#pragma mark - UITableViewDataSource & Delegate

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.displayedConversations.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    RPConversationListCell *cell = [tableView dequeueReusableCellWithIdentifier:@"RPConversationListCell" forIndexPath:indexPath];
    [cell configureWithConversation:self.displayedConversations[indexPath.row]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    RPConversation *conv = self.displayedConversations[indexPath.row];
    RPChatViewController *chatVC = [[RPChatViewController alloc] initWithConversation:conv];
    [self.navigationController pushViewController:chatVC animated:YES];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    RPConversation *conv = self.displayedConversations[indexPath.row];

    UIContextualAction *deleteAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"Xoá" handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
        [[RPStorageManager sharedManager] deleteConversationWithId:conv.conversationId];
        completionHandler(YES);
    }];

    UIContextualAction *pinAction = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal title:(conv.isPinned ? @"Bỏ ghim" : @"Ghim") handler:^(UIContextualAction *action, UIView *sourceView, void (^completionHandler)(BOOL)) {
        RPConversation *updated = [conv copy];
        updated.isPinned = !updated.isPinned;
        [[RPStorageManager sharedManager] saveConversation:updated];
        completionHandler(YES);
    }];
    pinAction.backgroundColor = [UIColor systemOrangeColor];

    return [UISwipeActionsConfiguration configurationWithActions:@[deleteAction, pinAction]];
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView
contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath
                                    point:(CGPoint)point {
    RPConversation *conv = self.displayedConversations[indexPath.row];
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggestedActions) {
        UIAction *editAction = [UIAction actionWithTitle:@"Chỉnh sửa nhân vật & System Prompt" image:[UIImage systemImageNamed:@"slider.horizontal.3"] identifier:nil handler:^(UIAction *a) {
            RPChatSettingsViewController *vc = [[RPChatSettingsViewController alloc] initWithConversation:conv onSave:^(RPConversation *updated) {
                [[RPStorageManager sharedManager] saveConversation:updated];
            }];
            [self presentViewController:[[UINavigationController alloc] initWithRootViewController:vc] animated:YES completion:nil];
        }];

        UIAction *dupAction = [UIAction actionWithTitle:@"Nhân bản (chat mới cùng System Prompt)" image:[UIImage systemImageNamed:@"doc.on.doc"] identifier:nil handler:^(UIAction *a) {
            [[RPStorageManager sharedManager] duplicateConversation:conv includeMessages:NO];
        }];

        UIAction *exportAction = [UIAction actionWithTitle:@"Xuất Markdown" image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil handler:^(UIAction *a) {
            NSString *md = [[RPStorageManager sharedManager] exportConversationAsMarkdown:conv];
            UIActivityViewController *act = [[UIActivityViewController alloc] initWithActivityItems:@[md] applicationActivities:nil];
            [self presentViewController:act animated:YES completion:nil];
        }];

        UIAction *delAction = [UIAction actionWithTitle:@"Xoá đoạn chat" image:[UIImage systemImageNamed:@"trash"] identifier:nil handler:^(UIAction *a) {
            [[RPStorageManager sharedManager] deleteConversationWithId:conv.conversationId];
        }];
        delAction.attributes = UIMenuElementAttributesDestructive;

        return [UIMenu menuWithTitle:conv.title children:@[editAction, dupAction, exportAction, delAction]];
    }];
}

@end
