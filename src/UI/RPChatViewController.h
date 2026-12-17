#import <UIKit/UIKit.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface RPChatViewController : UIViewController
- (instancetype)initWithConversation:(RPConversation *)conversation;
@end

NS_ASSUME_NONNULL_END
