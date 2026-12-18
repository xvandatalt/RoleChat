#import "RPMessageEditorViewController.h"
#import "RPMarkdownFormatter.h"

@interface RPMessageEditorViewController () <UITextViewDelegate>
@property (nonatomic, copy) NSString *initialText;
@property (nonatomic, copy) NSString *editorTitle;
@property (nonatomic, copy) void (^onSave)(NSString *editedText);
@property (nonatomic, strong) UITextView *textView;
@property (nonatomic, strong) UILabel *countLabel;
@property (nonatomic, strong) NSLayoutConstraint *bottomConstraint;
@end

@implementation RPMessageEditorViewController

- (instancetype)initWithInitialText:(NSString *)text
                              title:(NSString *)title
                             onSave:(void (^)(NSString *))onSave {
    self = [super init];
    if (self) {
        _initialText = [text copy] ?: @"";
        _editorTitle = [title copy] ?: @"Chỉnh sửa tin nhắn";
        _onSave = [onSave copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.editorTitle;
    self.view.backgroundColor = [UIColor systemBackgroundColor];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Huỷ"
                                                                             style:UIBarButtonItemStylePlain
                                                                            target:self
                                                                            action:@selector(cancelTapped)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Lưu"
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(saveTapped)];

    self.countLabel = [[UILabel alloc] init];
    self.countLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.countLabel.font = [UIFont systemFontOfSize:12.0];
    self.countLabel.textColor = [UIColor secondaryLabelColor];
    [self.view addSubview:self.countLabel];

    self.textView = [[UITextView alloc] init];
    self.textView.translatesAutoresizingMaskIntoConstraints = NO;
    self.textView.font = [UIFont systemFontOfSize:16.0];
    self.textView.textColor = [UIColor labelColor];
    self.textView.backgroundColor = [UIColor secondarySystemBackgroundColor];
    self.textView.layer.cornerRadius = 12.0;
    self.textView.textContainerInset = UIEdgeInsetsMake(12, 10, 12, 10);
    self.textView.delegate = self;
    self.textView.text = self.initialText;
    UIToolbar *bar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, [UIScreen mainScreen].bounds.size.width, 40.0)];
    UIBarButtonItem *italicItem = [[UIBarButtonItem alloc] initWithTitle:@"*Hành động*" style:UIBarButtonItemStylePlain target:self action:@selector(insertActionItalic)];
    UIBarButtonItem *boldItem = [[UIBarButtonItem alloc] initWithTitle:@"**Nhấn mạnh**" style:UIBarButtonItemStylePlain target:self action:@selector(insertActionBold)];
    UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    UIBarButtonItem *doneItem = [[UIBarButtonItem alloc] initWithTitle:@"Ẩn phím" style:UIBarButtonItemStyleDone target:self action:@selector(dismissEditorKeyboard)];
    bar.items = @[italicItem, boldItem, flex, doneItem];
    self.textView.inputAccessoryView = bar;
    [RPMarkdownFormatter applyLiveMarkdownStylingToTextStorage:self.textView.textStorage baseColor:[UIColor labelColor] fontSize:16.0];
    [self.view addSubview:self.textView];

    self.bottomConstraint = [self.textView.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-12];

    [NSLayoutConstraint activateConstraints:@[
        [self.countLabel.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [self.countLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.countLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [self.textView.topAnchor constraintEqualToAnchor:self.countLabel.bottomAnchor constant:8],
        [self.textView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [self.textView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        self.bottomConstraint
    ]];

    [self updateCountLabel];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(keyboardChanged:) name:UIKeyboardWillChangeFrameNotification object:nil];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.textView becomeFirstResponder];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)updateCountLabel {
    self.countLabel.text = [NSString stringWithFormat:@"%lu ký tự • Nội dung sau khi lưu sẽ được dùng làm ngữ cảnh cho lượt trả lời tiếp theo.",
                            (unsigned long)self.textView.text.length];
}

- (void)insertActionItalic {
    [RPMarkdownFormatter wrapSelectionInTextView:self.textView withDelimiter:@"*"];
}

- (void)insertActionBold {
    [RPMarkdownFormatter wrapSelectionInTextView:self.textView withDelimiter:@"**"];
}

- (void)dismissEditorKeyboard {
    [self.textView resignFirstResponder];
}

- (void)textViewDidChange:(UITextView *)textView {
    if (textView.markedTextRange == nil) {
        [RPMarkdownFormatter applyLiveMarkdownStylingToTextStorage:textView.textStorage baseColor:[UIColor labelColor] fontSize:16.0];
    }
    [self updateCountLabel];
}

- (void)keyboardChanged:(NSNotification *)note {
    CGRect endFrame = [note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGRect localFrame = [self.view convertRect:endFrame fromView:nil];
    CGFloat overlap = MAX(0, CGRectGetHeight(self.view.bounds) - localFrame.origin.y - self.view.safeAreaInsets.bottom);
    self.bottomConstraint.constant = -(overlap + 12.0);
    [self.view layoutIfNeeded];
}

- (void)cancelTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)saveTapped {
    NSString *result = [self.textView.text stringByTrimmingCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    if (self.onSave) {
        self.onSave(result ?: @"");
    }
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
