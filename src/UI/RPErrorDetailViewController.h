#import <UIKit/UIKit.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface RPErrorDetailViewController : UIViewController
- (instancetype)initWithErrorInfo:(RPErrorInfo *)errorInfo;
@end

NS_ASSUME_NONNULL_END
