#import "RPMarkdownFormatter.h"

@implementation RPMarkdownFormatter

+ (UIFont *)boldItalicFontOfSize:(CGFloat)size {
    UIFont *base = [UIFont systemFontOfSize:size];
    UIFontDescriptor *desc = [base.fontDescriptor fontDescriptorWithSymbolicTraits:(UIFontDescriptorTraitBold | UIFontDescriptorTraitItalic)];
    if (desc) {
        return [UIFont fontWithDescriptor:desc size:size];
    }
    return [UIFont italicSystemFontOfSize:size];
}

+ (NSAttributedString *)attributedStringForBubbleText:(NSString *)text
                                            baseColor:(UIColor *)baseColor
                                             fontSize:(CGFloat)fontSize {
    NSString *safeText = text ?: @"";
    UIFont *regularFont = [UIFont systemFontOfSize:fontSize];
    UIFont *boldFont = [UIFont boldSystemFontOfSize:fontSize];
    UIFont *italicFont = [UIFont italicSystemFontOfSize:fontSize];
    UIFont *boldItalicFont = [self boldItalicFontOfSize:fontSize];
    UIFont *codeFont = [UIFont monospacedSystemFontOfSize:MAX(12.0, fontSize - 1.5) weight:UIFontWeightRegular];

    UIColor *italicColor = [baseColor colorWithAlphaComponent:0.78];

    NSMutableParagraphStyle *para = [[NSMutableParagraphStyle alloc] init];
    para.lineSpacing = 2.5;
    para.paragraphSpacing = 5.0;
    para.lineBreakMode = NSLineBreakByWordWrapping;

    NSDictionary *baseAttrs = @{
        NSFontAttributeName: regularFont,
        NSForegroundColorAttributeName: baseColor,
        NSParagraphStyleAttributeName: para
    };
    NSDictionary *boldAttrs = @{
        NSFontAttributeName: boldFont,
        NSForegroundColorAttributeName: baseColor,
        NSParagraphStyleAttributeName: para
    };
    NSDictionary *italicAttrs = @{
        NSFontAttributeName: italicFont,
        NSForegroundColorAttributeName: italicColor,
        NSObliquenessAttributeName: @(0.08),
        NSParagraphStyleAttributeName: para
    };
    NSDictionary *boldItalicAttrs = @{
        NSFontAttributeName: boldItalicFont,
        NSForegroundColorAttributeName: italicColor,
        NSObliquenessAttributeName: @(0.08),
        NSParagraphStyleAttributeName: para
    };
    NSDictionary *codeAttrs = @{
        NSFontAttributeName: codeFont,
        NSForegroundColorAttributeName: baseColor,
        NSParagraphStyleAttributeName: para
    };

    NSMutableAttributedString *result = [[NSMutableAttributedString alloc] init];
    NSUInteger i = 0;
    NSUInteger len = safeText.length;
    NSMutableString *buffer = [NSMutableString string];

    void (^flushBuffer)(void) = ^{
        if (buffer.length > 0) {
            [result appendAttributedString:[[NSAttributedString alloc] initWithString:buffer attributes:baseAttrs]];
            [buffer setString:@""];
        }
    };

    while (i < len) {
        unichar ch = [safeText characterAtIndex:i];

        // ***bold italic***
        if (ch == '*' && i + 2 < len &&
            [safeText characterAtIndex:i + 1] == '*' &&
            [safeText characterAtIndex:i + 2] == '*') {
            NSRange closeRange = [safeText rangeOfString:@"***" options:0 range:NSMakeRange(i + 3, len - (i + 3))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 3) {
                NSString *inner = [safeText substringWithRange:NSMakeRange(i + 3, closeRange.location - (i + 3))];
                if ([inner stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length > 0) {
                    flushBuffer();
                    [result appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:boldItalicAttrs]];
                    i = closeRange.location + 3;
                    continue;
                }
            }
        }

        // **bold**
        if (ch == '*' && i + 1 < len && [safeText characterAtIndex:i + 1] == '*') {
            NSRange closeRange = [safeText rangeOfString:@"**" options:0 range:NSMakeRange(i + 2, len - (i + 2))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 2) {
                NSString *inner = [safeText substringWithRange:NSMakeRange(i + 2, closeRange.location - (i + 2))];
                if ([inner stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length > 0) {
                    flushBuffer();
                    [result appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:boldAttrs]];
                    i = closeRange.location + 2;
                    continue;
                }
            }
        }

        // *italic* (roleplay action / narration)
        if (ch == '*') {
            // Find the next single '*' (not part of '**')
            NSUInteger searchPos = i + 1;
            NSUInteger closeLoc = NSNotFound;
            while (searchPos < len) {
                NSRange r = [safeText rangeOfString:@"*" options:0 range:NSMakeRange(searchPos, len - searchPos)];
                if (r.location == NSNotFound) break;
                BOOL isDouble = (r.location + 1 < len && [safeText characterAtIndex:r.location + 1] == '*');
                if (isDouble) {
                    searchPos = r.location + 2;
                    continue;
                }
                closeLoc = r.location;
                break;
            }
            if (closeLoc != NSNotFound && closeLoc > i + 1) {
                NSString *inner = [safeText substringWithRange:NSMakeRange(i + 1, closeLoc - (i + 1))];
                if ([inner stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]].length > 0) {
                    flushBuffer();
                    [result appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:italicAttrs]];
                    i = closeLoc + 1;
                    continue;
                }
            }
        }

        // `code`
        if (ch == '`') {
            NSRange closeRange = [safeText rangeOfString:@"`" options:0 range:NSMakeRange(i + 1, len - (i + 1))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 1) {
                flushBuffer();
                NSString *inner = [safeText substringWithRange:NSMakeRange(i + 1, closeRange.location - (i + 1))];
                [result appendAttributedString:[[NSAttributedString alloc] initWithString:inner attributes:codeAttrs]];
                i = closeRange.location + 1;
                continue;
            }
        }

        [buffer appendFormat:@"%C", ch];
        i++;
    }
    flushBuffer();
    return result;
}

+ (void)applyLiveMarkdownStylingToTextStorage:(NSTextStorage *)textStorage
                                    baseColor:(UIColor *)baseColor
                                     fontSize:(CGFloat)fontSize {
    NSString *text = textStorage.string;
    NSUInteger len = text.length;
    if (len == 0) return;

    UIFont *regularFont = [UIFont systemFontOfSize:fontSize];
    UIFont *boldFont = [UIFont boldSystemFontOfSize:fontSize];
    UIFont *italicFont = [UIFont italicSystemFontOfSize:fontSize];
    UIFont *boldItalicFont = [self boldItalicFontOfSize:fontSize];
    UIColor *delimColor = [baseColor colorWithAlphaComponent:0.38];
    UIColor *italicColor = [baseColor colorWithAlphaComponent:0.80];

    [textStorage beginEditing];
    [textStorage setAttributes:@{
        NSFontAttributeName: regularFont,
        NSForegroundColorAttributeName: baseColor
    } range:NSMakeRange(0, len)];

    NSUInteger i = 0;
    while (i < len) {
        unichar ch = [text characterAtIndex:i];

        // ***bold italic***
        if (ch == '*' && i + 2 < len &&
            [text characterAtIndex:i + 1] == '*' &&
            [text characterAtIndex:i + 2] == '*') {
            NSRange closeRange = [text rangeOfString:@"***" options:0 range:NSMakeRange(i + 3, len - (i + 3))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 3) {
                [textStorage addAttribute:NSForegroundColorAttributeName value:delimColor range:NSMakeRange(i, 3)];
                [textStorage addAttribute:NSForegroundColorAttributeName value:delimColor range:NSMakeRange(closeRange.location, 3)];
                NSRange innerRange = NSMakeRange(i + 3, closeRange.location - (i + 3));
                [textStorage addAttributes:@{
                    NSFontAttributeName: boldItalicFont,
                    NSForegroundColorAttributeName: italicColor,
                    NSObliquenessAttributeName: @(0.08)
                } range:innerRange];
                i = closeRange.location + 3;
                continue;
            }
        }

        // **bold**
        if (ch == '*' && i + 1 < len && [text characterAtIndex:i + 1] == '*') {
            NSRange closeRange = [text rangeOfString:@"**" options:0 range:NSMakeRange(i + 2, len - (i + 2))];
            if (closeRange.location != NSNotFound && closeRange.location > i + 2) {
                [textStorage addAttribute:NSForegroundColorAttributeName value:delimColor range:NSMakeRange(i, 2)];
                [textStorage addAttribute:NSForegroundColorAttributeName value:delimColor range:NSMakeRange(closeRange.location, 2)];
                NSRange innerRange = NSMakeRange(i + 2, closeRange.location - (i + 2));
                [textStorage addAttribute:NSFontAttributeName value:boldFont range:innerRange];
                i = closeRange.location + 2;
                continue;
            }
        }

        // *italic*
        if (ch == '*') {
            NSUInteger searchPos = i + 1;
            NSUInteger closeLoc = NSNotFound;
            while (searchPos < len) {
                NSRange r = [text rangeOfString:@"*" options:0 range:NSMakeRange(searchPos, len - searchPos)];
                if (r.location == NSNotFound) break;
                BOOL isDouble = (r.location + 1 < len && [text characterAtIndex:r.location + 1] == '*');
                if (isDouble) {
                    searchPos = r.location + 2;
                    continue;
                }
                closeLoc = r.location;
                break;
            }
            if (closeLoc != NSNotFound && closeLoc > i + 1) {
                [textStorage addAttribute:NSForegroundColorAttributeName value:delimColor range:NSMakeRange(i, 1)];
                [textStorage addAttribute:NSForegroundColorAttributeName value:delimColor range:NSMakeRange(closeLoc, 1)];
                NSRange innerRange = NSMakeRange(i + 1, closeLoc - (i + 1));
                [textStorage addAttributes:@{
                    NSFontAttributeName: italicFont,
                    NSForegroundColorAttributeName: italicColor,
                    NSObliquenessAttributeName: @(0.08)
                } range:innerRange];
                i = closeLoc + 1;
                continue;
            }
        }

        i++;
    }
    [textStorage endEditing];
}

+ (void)wrapSelectionInTextView:(UITextView *)textView withDelimiter:(NSString *)delimiter {
    if (!textView || delimiter.length == 0) return;
    NSRange sel = textView.selectedRange;
    NSString *current = textView.text ?: @"";
    if (sel.location > current.length) sel.location = current.length;
    if (sel.location + sel.length > current.length) sel.length = current.length - sel.location;

    NSString *selectedText = [current substringWithRange:sel];
    NSString *replacement = [NSString stringWithFormat:@"%@%@%@", delimiter, selectedText, delimiter];
    NSString *updated = [current stringByReplacingCharactersInRange:sel withString:replacement];
    textView.text = updated;

    if (sel.length == 0) {
        textView.selectedRange = NSMakeRange(sel.location + delimiter.length, 0);
    } else {
        textView.selectedRange = NSMakeRange(sel.location + replacement.length, 0);
    }

    if ([textView.delegate respondsToSelector:@selector(textViewDidChange:)]) {
        [textView.delegate textViewDidChange:textView];
    }
}

@end
