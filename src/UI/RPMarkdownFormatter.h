#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface RPMarkdownFormatter : NSObject

/// Formats roleplay markdown for display in chat bubbles (hides * / ** / *** / ` delimiters).
/// Supports ***bold italic***, **bold**, *italic* (roleplay action/narration), and `code`.
+ (NSAttributedString *)attributedStringForBubbleText:(NSString *)text
                                            baseColor:(UIColor *)baseColor
                                             fontSize:(CGFloat)fontSize;

/// Applies live markdown styling directly to a UITextView's NSTextStorage while typing
/// (keeps * delimiters visible in a subtle muted color and italicizes text between *...*).
+ (void)applyLiveMarkdownStylingToTextStorage:(NSTextStorage *)textStorage
                                    baseColor:(UIColor *)baseColor
                                     fontSize:(CGFloat)fontSize;

/// Wraps the current selection in `textView` with `wrapper` (e.g. @"*" or @"**"),
/// or inserts `wrapper + wrapper` and places the cursor in the middle if nothing is selected.
+ (void)wrapSelectionInTextView:(UITextView *)textView withDelimiter:(NSString *)delimiter;

@end

NS_ASSUME_NONNULL_END
