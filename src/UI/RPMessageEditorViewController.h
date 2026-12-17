#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface RPMessageEditorViewController : UIViewController
- (instancetype)initWithInitialText:(NSString *)text
                              title:(NSString *)title
                             onSave:(void (^)(NSString *editedText))onSave;
@end

NS_ASSUME_NONNULL_END
