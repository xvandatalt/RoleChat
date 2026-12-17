#import <UIKit/UIKit.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface RPChatSettingsViewController : UITableViewController
@property (nonatomic, assign) BOOL isCreatingNew;
- (instancetype)initWithConversation:(RPConversation *)conversation
                              onSave:(void (^)(RPConversation *updated))onSave;
@end

NS_ASSUME_NONNULL_END
