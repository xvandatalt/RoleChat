#import <UIKit/UIKit.h>
#import "../Models/RPModels.h"

NS_ASSUME_NONNULL_BEGIN

@class RPMessageCell;

@protocol RPMessageCellDelegate <NSObject>
- (void)messageCellDidTapErrorDetails:(RPMessageCell *)cell;
- (void)messageCellDidTapRetry:(RPMessageCell *)cell;
- (void)messageCellDidTapPrevVersion:(RPMessageCell *)cell;
- (void)messageCellDidTapNextVersion:(RPMessageCell *)cell;
- (void)messageCellDidTapEdit:(RPMessageCell *)cell;
@end

@interface RPMessageCell : UITableViewCell
@property (nonatomic, weak, nullable) id<RPMessageCellDelegate> delegate;
- (void)configureWithMessage:(RPMessage *)message
         showReasoningContent:(BOOL)showReasoning;
@end

NS_ASSUME_NONNULL_END
