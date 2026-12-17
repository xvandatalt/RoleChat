#import <UIKit/UIKit.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface RPProviderEditorViewController : UITableViewController
- (instancetype)initWithProvider:(RPProvider *)provider
                          onSave:(void (^)(RPProvider *provider))onSave;
@end

NS_ASSUME_NONNULL_END
