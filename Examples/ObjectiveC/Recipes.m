#import "Recipes.h"
@import TextForge;

static BOOL Verifying(void) {
    return [NSProcessInfo.processInfo.arguments containsObject:@"--verify-recipe"];
}

static void Report(BOOL passed, NSString *failure) {
    NSURL *directory = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
    [(passed ? @"PASS" : failure) writeToURL:[directory URLByAppendingPathComponent:@"result.txt"]
                                 atomically:YES encoding:NSUTF8StringEncoding error:NULL];
}

// MARK: - 1. 信息流

@interface TFRecipeCell : UITableViewCell
@property (nonatomic, strong) TextForgeLabel *body;
@property (nonatomic, strong) TextForgeLayoutTask *task;
@property (nonatomic, strong) NSUUID *binding;
- (void)reset;
@end

@implementation TFRecipeCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    if ((self = [super initWithStyle:style reuseIdentifier:identifier])) {
        _body = [TextForgeLabel new];
        _body.textVerticalAlignment = TextForgeVerticalAlignmentTop;
        _body.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:_body];
        [NSLayoutConstraint activateConstraints:@[
            [_body.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
            [_body.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],
            [_body.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:12],
            [_body.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-12]
        ]];
    }
    return self;
}
- (void)reset {
    [self.task cancel];
    self.task = nil;
    self.binding = NSUUID.UUID;
    self.body.textLayout = nil;
    self.body.attributedText = nil;
    self.body.truncationToken = nil;
}
- (void)prepareForReuse { [super prepareForReuse]; [self reset]; }
@end

@interface TFRecipeFeed : UITableViewController <UITableViewDataSourcePrefetching>
@property (nonatomic, strong) TextForgeListLayoutCache *cache;
@property (nonatomic, strong) NSMutableIndexSet *expanded;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, TextForgeListItem *> *items;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, TextForgeContainer *> *boxes;
@property (nonatomic, strong) NSMutableDictionary<NSIndexPath *, TextForgeLayoutTask *> *prefetches;
@property (nonatomic) CGFloat width;
@property (nonatomic) BOOL checked;
@end

@implementation TFRecipeFeed
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"滚动信息流";
    self.cache = [TextForgeListLayoutCache new];
    self.expanded = [NSMutableIndexSet new];
    self.items = [NSMutableDictionary new];
    self.boxes = [NSMutableDictionary new];
    self.prefetches = [NSMutableDictionary new];
    self.tableView.insetsContentViewsToSafeArea = NO;
    self.tableView.separatorInset = UIEdgeInsetsMake(0, 16, 0, 16);
    self.tableView.estimatedRowHeight = 85;
    self.tableView.prefetchDataSource = self;
    [self.tableView registerClass:TFRecipeCell.class forCellReuseIdentifier:@"feed"];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = MAX(1, CGRectGetWidth(self.tableView.bounds) - 32);
    if (self.width != width) { self.width = width; [self reloadForNewConstraints]; }
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (self.items && previous && ![previous.preferredContentSizeCategory isEqual:self.traitCollection.preferredContentSizeCategory]) {
        [self reloadForNewConstraints];
    }
}
- (void)reloadForNewConstraints {
    for (TextForgeLayoutTask *task in self.prefetches.allValues) { [task cancel]; }
    [self.prefetches removeAllObjects];
    for (TFRecipeCell *cell in self.tableView.visibleCells) { [cell reset]; }
    [self.items removeAllObjects];
    [self.boxes removeAllObjects];
    [self.tableView reloadData];
}
- (CGSize)size { return CGSizeMake(self.width, CGFLOAT_MAX); }

- (TextForgeListItem *)item:(NSInteger)row {
    TextForgeListItem *cached = self.items[@(row)];
    if (cached) { return cached; }
    UIFont *font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody compatibleWithTraitCollection:self.traitCollection];
    NSArray<NSString *> *paragraphs = @[
        @"点末尾的「展开全文」可以读完整内容，再点「收起全文」恢复。展开后也可以滚到下面再回来，状态不会丢失。",
        @"滚动时，列表会提前准备下一批内容。第一次看到一条内容，没预取到也能正常测高和显示。",
        @"此行展示行内徽章。正文变宽、变窄或系统字号改变时，表格会用新的尺寸重新排版。"
    ];
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"第 %ld 条 · ", (long)row + 1]
        attributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: UIColor.secondaryLabelColor}];
    __weak typeof(self) weakSelf = self;
    if (row % 3 == 2) {
        NSAttributedString *attachment = [TextForgeAttachment viewWithSize:CGSizeMake(64, 44) font:font alignment:TextForgeVerticalAlignmentCenter provider:^UIView *{
            UIButtonConfiguration *config = UIButtonConfiguration.tintedButtonConfiguration;
            config.contentInsets = NSDirectionalEdgeInsetsMake(4, 8, 4, 8);
            config.title = @"详情";
            UIButton *button = [UIButton buttonWithConfiguration:config primaryAction:nil];
            button.titleLabel.numberOfLines = 1;
            [button addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) { [weakSelf toggle:row]; }] forControlEvents:UIControlEventTouchUpInside];
            return button;
        }];
        [text appendAttributedString:[TextForgeAttachment attachmentString:attachment copyText:@"[详情按钮]" accessibilityText:@"详情"]];
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:@" " attributes:@{NSFontAttributeName: font}]];
    }
    NSString *paragraph = paragraphs[row % paragraphs.count];
    if (row % 3 != 1) { paragraph = [NSString stringWithFormat:@"%@\n%@", paragraph, paragraph]; }
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:paragraph attributes:@{NSFontAttributeName:font, NSForegroundColorAttributeName:UIColor.labelColor}]];
    TextForgeContainer *box = [[TextForgeContainer alloc] initWithSize:self.size];
    if ([self.expanded containsIndex:row]) {
        NSString *title = @"\n收起全文";
        NSMutableAttributedString *collapse = [[NSMutableAttributedString alloc] initWithString:title attributes:@{NSFontAttributeName:font}];
        TextForgeHighlight *highlight = [[TextForgeHighlight alloc] initWithColor:UIColor.linkColor backgroundColor:nil];
        highlight.tapAction = ^(UIView *source, NSAttributedString *string, NSRange range, CGRect rect) { [weakSelf toggle:row]; };
        [highlight applyTo:collapse range:[title rangeOfString:@"收起全文"]];
        [text appendAttributedString:collapse];
    } else {
        box.maximumNumberOfRows = 3;
        box.lineBreakMode = NSLineBreakByTruncatingTail;
        box.truncationToken = [TextForgeContainer readMoreTokenWithTitle:@"…展开全文" action:^(UIView *source, NSAttributedString *token, NSRange range, CGRect rect) {
            [weakSelf toggle:row];
        }];
    }
    TextForgeListItem *item = [[TextForgeListItem alloc] initWithAttributedText:text container:box];
    self.items[@(row)] = item;
    self.boxes[@(row)] = box;
    return item;
}

- (void)toggle:(NSInteger)row {
    if ([self.expanded containsIndex:row]) { [self.expanded removeIndex:row]; }
    else { [self.expanded addIndex:row]; }
    self.items[@(row)] = nil;
    self.boxes[@(row)] = nil;
    NSIndexPath *index = [NSIndexPath indexPathForRow:row inSection:0];
    [self.prefetches[index] cancel];
    self.prefetches[index] = nil;
    [self.tableView reloadRowsAtIndexPaths:@[index] withRowAnimation:UITableViewRowAnimationNone];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.width > 0 ? 36 : 0; }
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)index {
    TextForgeListItem *item = [self item:index.row];
    NSValue *measured = [self.cache cachedSizeForItem:item size:self.size traitCollection:self.traitCollection];
    // 首屏和缓存淘汰都有可能未命中；用相同的容器同步补测。
    CGFloat height = measured ? measured.CGSizeValue.height :
        [[TextForgeLayout alloc] initWithContainer:self.boxes[@(index.row)] attributedText:item.attributedText].textBoundingSize.height;
    return ceil(height) + 24;
}
- (void)bind:(TFRecipeCell *)cell row:(NSInteger)row {
    [cell reset];
    TextForgeListItem *item = [self item:row];
    TextForgeContainer *box = self.boxes[@(row)];
    CGSize size = self.size;
    UITraitCollection *traits = self.traitCollection;
    TextForgeLayout *layout = [self.cache cachedLayoutForItem:item size:size traitCollection:traits];
    if (layout) { cell.body.textLayout = layout; return; }
    // 不闪回旧内容，也不必空等后台任务；先显示新正文。
    cell.body.numberOfLines = box.maximumNumberOfRows;
    cell.body.lineBreakMode = box.lineBreakMode;
    cell.body.truncationToken = box.truncationToken;
    cell.body.attributedText = item.attributedText;
    NSUUID *binding = cell.binding;
    __weak TFRecipeCell *weakCell = cell;
    __weak typeof(self) weakSelf = self;
    cell.task = [self.cache prepareItem:item size:size renderScale:traits.displayScale traitCollection:traits completion:^(TextForgeLayout *ready) {
        TFRecipeCell *current = weakCell;
        TFRecipeFeed *owner = weakSelf;
        if (owner && [current.binding isEqual:binding] && CGSizeEqualToSize(owner.size, size)) {
            current.body.textLayout = ready;
            current.task = nil;
        }
    }];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
    TFRecipeCell *cell = [tableView dequeueReusableCellWithIdentifier:@"feed" forIndexPath:index];
    [self bind:cell row:index.row];
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
    [tableView deselectRowAtIndexPath:index animated:YES];
    if ([self.expanded containsIndex:index.row]) { [self toggle:index.row]; }
}
- (void)tableView:(UITableView *)tableView prefetchRowsAtIndexPaths:(NSArray<NSIndexPath *> *)paths {
    for (NSIndexPath *index in paths) {
        if (self.prefetches[index]) { continue; }
        UITraitCollection *traits = self.traitCollection;
        __weak typeof(self) weakSelf = self;
        self.prefetches[index] = [self.cache prepareItem:[self item:index.row] size:self.size renderScale:traits.displayScale traitCollection:traits
                                             completion:^(TextForgeLayout *layout) { weakSelf.prefetches[index] = nil; }];
    }
}
- (void)tableView:(UITableView *)tableView cancelPrefetchingForRowsAtIndexPaths:(NSArray<NSIndexPath *> *)paths {
    for (NSIndexPath *index in paths) { [self.prefetches[index] cancel]; self.prefetches[index] = nil; }
}

- (BOOL)activate:(NSString *)title atRow:(NSIndexPath *)row {
    [self.tableView layoutIfNeeded];
    TFRecipeCell *cell = [self.tableView cellForRowAtIndexPath:row];
    if (!cell || fabs(CGRectGetWidth(cell.body.bounds) - self.width) >= 0.5) { return NO; }
    for (UIAccessibilityCustomAction *action in cell.body.accessibilityCustomActions) {
        if ([action.name containsString:title] && action.actionHandler) { return action.actionHandler(action); }
    }
    return NO;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!Verifying() || self.checked) { return; }
    self.checked = YES;
    NSIndexPath *coldRow = [NSIndexPath indexPathForRow:33 inSection:0];
    BOOL cold = ![self.cache cachedSizeForItem:[self item:coldRow.row] size:self.size traitCollection:self.traitCollection] &&
        [self tableView:self.tableView heightForRowAtIndexPath:coldRow] > 24;
    [self tableView:self.tableView prefetchRowsAtIndexPaths:@[coldRow]];
    TextForgeLayoutTask *prefetch = self.prefetches[coldRow];
    [self tableView:self.tableView cancelPrefetchingForRowsAtIndexPaths:@[coldRow]];
    BOOL cancelled = prefetch.isCancelled && !self.prefetches[coldRow];
    NSIndexPath *row = [NSIndexPath indexPathForRow:0 inSection:0];
    CGFloat closed = [self tableView:self.tableView heightForRowAtIndexPath:row];
    BOOL didExpand = [self activate:@"展开全文" atRow:row];
    CGFloat open = [self tableView:self.tableView heightForRowAtIndexPath:row];
    BOOL didCollapse = [self activate:@"收起全文" atRow:row];
    CGFloat closedAgain = [self tableView:self.tableView heightForRowAtIndexPath:row];
    TFRecipeCell *cell = [[TFRecipeCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    [self bind:cell row:34];
    TextForgeLayoutTask *old = cell.task;
    [self bind:cell row:35];
    Report(cold && cancelled && didExpand && didCollapse && closedAgain == closed && open > closed &&
           old.isCancelled && [cell.body.attributedText.string hasPrefix:@"第 36 条"],
           @"Feed: cold height, prefetch cancellation, expansion or stale binding");
}
@end

// MARK: - 2. HTML 文章

static UIImage *Tile(UIColor *color, NSString *title, CGSize size) {
    return [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [color setFill];
        [ctx fillRect:(CGRect){CGPointZero, size}];
        NSDictionary *attrs = @{NSForegroundColorAttributeName:UIColor.whiteColor, NSFontAttributeName:[UIFont boldSystemFontOfSize:27]};
        CGSize text = [title sizeWithAttributes:attrs];
        [title drawAtPoint:CGPointMake((size.width - text.width) / 2, (size.height - text.height) / 2) withAttributes:attrs];
    }];
}

@interface TFRecipeArticle : UIViewController
@property (nonatomic, strong) TextForgeLabel *body;
@property (nonatomic, strong) UILabel *hint;
@property (nonatomic, strong) UIScrollView *scroll;
@property (nonatomic, strong) NSLayoutConstraint *bodyHeight;
@property (nonatomic, strong) TextForgeHTMLImportTask *task;
@property (nonatomic, strong) NSUUID *revision;
@property (nonatomic) NSInteger page;
@property (nonatomic) CGFloat width;
@property (nonatomic) BOOL verificationStarted;
@property (nonatomic) BOOL cancelledInitialLoader;
@end

@implementation TFRecipeArticle
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"HTML 文章页";
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"换一篇" style:UIBarButtonItemStylePlain target:self action:@selector(switchArticle)];
    self.hint = [UILabel new];
    self.hint.numberOfLines = 0;
    self.hint.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.hint.textColor = UIColor.secondaryLabelColor;
    self.body = [TextForgeLabel new];
    self.body.numberOfLines = 0;
    self.body.textVerticalAlignment = TextForgeVerticalAlignmentTop;
    self.body.isSelectable = YES;
    __weak typeof(self) weakSelf = self;
    self.body.selectionActions = @[[[TextForgeSelectionAction alloc] initWithTitle:@"引用" handler:^(TextForgeLabel *label, NSString *text, NSRange range) {
        weakSelf.hint.text = [@"已引用：" stringByAppendingString:text];
        [label clearSelection];
    }]];
    self.body.highlightTapAction = ^(UIView *view, NSAttributedString *text, NSRange range, CGRect rect) {
        id link = [text attribute:NSLinkAttributeName atIndex:range.location effectiveRange:NULL];
        if (![link isKindOfClass:NSURL.class]) { return; }
        NSURL *url = link;
        if (![url.scheme isEqualToString:@"https"] || ![url.host isEqualToString:@"example.invalid"] ||
            ![url.path isEqualToString:@"/trails/details"]) { return; }
        UIAlertController *details = [UIAlertController alertControllerWithTitle:@"路线详情"
            message:@"这是示例的站内页面，不会访问网络。" preferredStyle:UIAlertControllerStyleAlert];
        [details addAction:[UIAlertAction actionWithTitle:@"返回文章" style:UIAlertActionStyleDefault handler:nil]];
        [weakSelf presentViewController:details animated:YES completion:nil];
    };
    self.bodyHeight = [self.body.heightAnchor constraintEqualToConstant:0];
    self.bodyHeight.active = YES;
    self.scroll = [UIScrollView new];
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[self.hint, self.body]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    self.scroll.translatesAutoresizingMaskIntoConstraints = NO;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.scroll];
    [self.scroll addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    UILayoutGuide *content = self.scroll.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor], [self.scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.scroll.topAnchor constraintEqualToAnchor:safe.topAnchor], [self.scroll.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:20], [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-20],
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:16], [stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-20],
        [stack.widthAnchor constraintEqualToAnchor:self.scroll.frameLayoutGuide.widthAnchor constant:-40]
    ]];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat width = CGRectGetWidth(self.scroll.bounds) - 40;
    if (width > 0 && self.width != width) { self.width = width; [self loadArticle]; }
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    if (self.isMovingFromParentViewController) { [self.task cancel]; }
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    if (previous && self.width > 0 && ([previous hasDifferentColorAppearanceComparedToTraitCollection:self.traitCollection] ||
        ![previous.preferredContentSizeCategory isEqual:self.traitCollection.preferredContentSizeCategory])) { [self loadArticle]; }
}
- (void)switchArticle { self.page = 1 - self.page; if (self.width > 0) { [self loadArticle]; } }
- (void)loadArticle {
    [self.task cancel];
    NSUUID *revision = NSUUID.UUID;
    self.revision = revision;
    NSInteger page = self.page;
    NSString *title = page == 0 ? @"沿海散步" : @"山间来信";
    NSString *html = [NSString stringWithFormat:@"<h2>%@</h2><p>这是本地演示。试试<a href='details'>路线详情</a>，或长按正文复制。</p>"
         "<img src='cover.png' width='720' height='260' alt='路线封面'>"
         "<p>下一张没有声明高度，图片到达后页面会重新布局。</p><img src='view.png' width='300' alt='沿途风景'>"
         "<p>最后一张模拟失败，保留占位。</p><img src='missing.png' width='300' height='60' alt='图片加载失败'>", title];
    self.body.attributedText = nil;
    self.bodyHeight.constant = 0;
    self.hint.text = @"正在读入文章…";
    TextForgeHTMLReadingStyle *style = [TextForgeHTMLReadingStyle new];
    style.defaultFont = [UIFont preferredFontForTextStyle:UIFontTextStyleBody compatibleWithTraitCollection:self.traitCollection];
    style.textColor = [UIColor.labelColor resolvedColorWithTraitCollection:self.traitCollection];
    style.linkColor = [UIColor.linkColor resolvedColorWithTraitCollection:self.traitCollection];
    style.maximumImageWidth = self.width;
    style.placeholderSize = CGSizeMake(240, 84);
    style.placeholderImage = Tile([UIColor colorWithWhite:0.35 alpha:1], @"图片占位", style.placeholderSize);
    __weak typeof(self) weakSelf = self;
    __block BOOL receivedSnapshot = NO, sawFixedSizeUpdate = NO, sawResizedUpdate = NO;
    self.task = [TextForgeHTML importHTML:html baseURL:[NSURL URLWithString:@"https://example.invalid/trails/"] readingStyle:style
        imageLoader:^dispatch_block_t(NSURL *url, void (^deliver)(UIImage *)) {
            NSString *name = url.lastPathComponent;
            BOOL cover = [name isEqualToString:@"cover.png"], missing = [name isEqualToString:@"missing.png"];
            dispatch_block_t work = dispatch_block_create(0, ^{
                UIColor *color = page == 0 ? [UIColor colorWithRed:0.05 green:0.37 blue:0.40 alpha:1] : UIColor.systemIndigoColor;
                deliver(missing ? nil : Tile(color, cover ? title : @"沿途风景", CGSizeMake(540, 220)));
            });
            double delay = cover ? 0.55 : missing ? 1.7 : 1.2;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)), dispatch_get_main_queue(), work);
            return ^{
                dispatch_block_cancel(work);
                if (page == 0) { weakSelf.cancelledInitialLoader = YES; }
            };
        } imageUpdate:^(TextForgeHTMLImageUpdate *batch) {
            TFRecipeArticle *owner = weakSelf;
            if (![owner.revision isEqual:revision]) { return; }
            receivedSnapshot = YES;
            CGFloat previousHeight = owner.bodyHeight.constant;
            owner.body.attributedText = batch.attributedText;
            // 占位先测一次；只换图不换尺寸时沿用旧高度。
            if (batch.isInitial || batch.didChangeSize) { [owner measureBody]; }
            if (!batch.isInitial && !batch.isFinal) {
                if (batch.didChangeSize) { sawResizedUpdate = owner.bodyHeight.constant != previousHeight; }
                else { sawFixedSizeUpdate = owner.bodyHeight.constant == previousHeight; }
            }
            if (batch.isInitial) { owner.hint.text = @"等待配图…"; }
            else if (batch.isFinal) { owner.hint.text = @"加载结束 · 失败的图片保留占位"; }
            else { owner.hint.text = batch.didChangeSize ? @"图片尺寸变化，已更新正文高度" : @"已更新配图，正文高度不变"; }
            if (batch.isInitial && Verifying() && !owner.verificationStarted) {
                owner.verificationStarted = YES;
                dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf switchArticle]; });
            }
        } completion:^(NSAttributedString *text, NSError *error) {
            TFRecipeArticle *owner = weakSelf;
            if (![owner.revision isEqual:revision]) { return; }
            if (error) { owner.hint.text = [@"导入失败：" stringByAppendingString:error.localizedDescription]; }
            else if (!receivedSnapshot) { owner.body.attributedText = text; [owner measureBody]; }
            owner.task = nil;
            if (Verifying() && page == 1) {
                NSString *plain = owner.body.attributedText ? [TextForgeAttachment copyTextForAttributedString:owner.body.attributedText] : @"";
                BOOL articleOK = owner.cancelledInitialLoader && sawFixedSizeUpdate && sawResizedUpdate && !error &&
                    [plain containsString:title] && ![plain containsString:@"沿海散步"] && [plain containsString:@"图片加载失败"];
                [owner.view layoutIfNeeded];
                BOOL linkOK = NO;
                for (UIAccessibilityCustomAction *action in owner.body.accessibilityCustomActions) {
                    if ([action.name isEqualToString:@"路线详情"] && action.actionHandler) {
                        linkOK = action.actionHandler(action) && [owner.presentedViewController isKindOfClass:UIAlertController.class] &&
                            [owner.presentedViewController.title isEqualToString:@"路线详情"];
                        break;
                    }
                }
                Report(articleOK && linkOK, articleOK ? @"Article: link did not open the local details" :
                    @"Article: cancelled loader, image height or stale article");
            }
        }];
}
- (void)measureBody {
    self.bodyHeight.constant = ceil([self.body sizeThatFits:CGSizeMake(self.width, CGFLOAT_MAX)].height);
}
@end

// MARK: - 3. 评论输入栏

@interface TFRecipeComposer : UIViewController <UITextViewDelegate>
@property (nonatomic, strong) TextForgeTextView *input;
@property (nonatomic, strong) UILabel *counter;
@property (nonatomic, strong) UILabel *preview;
@property (nonatomic, strong) UIButton *sendButton;
@property (nonatomic, strong) NSRegularExpression *pattern;
@property (nonatomic) BOOL checked;
@end

@implementation TFRecipeComposer
static const NSInteger InputLimit = 80;
static NSString *const DraftKey = @"textforge.example.commentDraft";
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"评论输入栏";
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.input = [[TextForgeTextView alloc] initWithFrame:CGRectZero textContainer:nil];
    self.input.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.input.adjustsFontForContentSizeCategory = YES;
    self.input.placeholder = @"写一条评论，用 #话题# 或 @提及";
    self.input.minimumNumberOfLines = 1;
    self.input.maximumNumberOfLines = 4;
    self.input.maximumTextLength = InputLimit;
    self.input.delegate = self;
    self.input.backgroundColor = UIColor.secondarySystemBackgroundColor;
    self.input.layer.cornerRadius = 10;
    self.input.accessibilityLabel = @"评论正文";
    self.pattern = [NSRegularExpression regularExpressionWithPattern:@"#[^#\\s]+#|@[\\p{Han}A-Za-z0-9_]+" options:0 error:NULL];
    __weak typeof(self) weakSelf = self;
    self.input.onTextChange = ^(NSString *text) { [weakSelf refresh:text]; };
    self.input.onTextLimitReached = ^{ weakSelf.counter.textColor = UIColor.systemRedColor; };
    self.counter = [UILabel new];
    self.counter.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.counter.adjustsFontForContentSizeCategory = YES;
    self.counter.numberOfLines = 0;
    self.preview = [UILabel new];
    self.preview.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.preview.adjustsFontForContentSizeCategory = YES;
    self.preview.numberOfLines = 0;
    self.preview.text = @"试着输入 #周末#，或粘贴一段带换行的文字。发送后的评论会显示在这里。";
    self.sendButton = [UIButton buttonWithConfiguration:UIButtonConfiguration.filledButtonConfiguration primaryAction:nil];
    [self.sendButton setTitle:@"发送" forState:UIControlStateNormal];
    [self.sendButton addTarget:self action:@selector(send) forControlEvents:UIControlEventTouchUpInside];
    [self.sendButton setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [self.sendButton.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    UIStackView *footer = [[UIStackView alloc] initWithArrangedSubviews:@[self.counter, self.sendButton]];
    footer.alignment = UIStackViewAlignmentCenter;
    footer.spacing = 8;
    UIStackView *bar = [[UIStackView alloc] initWithArrangedSubviews:@[self.input, footer]];
    bar.axis = UILayoutConstraintAxisVertical;
    bar.spacing = 8;
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    self.preview.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.preview];
    [self.view addSubview:bar];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.preview.topAnchor constraintEqualToAnchor:safe.topAnchor constant:20],
        [self.preview.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:20],
        [self.preview.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-20],
        [self.preview.bottomAnchor constraintLessThanOrEqualToAnchor:bar.topAnchor constant:-12],
        [bar.leadingAnchor constraintEqualToAnchor:self.preview.leadingAnchor], [bar.trailingAnchor constraintEqualToAnchor:self.preview.trailingAnchor],
        [bar.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-8]
    ]];
    NSString *draft = Verifying() ? nil : [NSUserDefaults.standardUserDefaults stringForKey:DraftKey];
    self.input.text = draft ?: @"#周末# ";
    [self refresh:self.input.text]; // 草稿赋值不会触发用户编辑回调
    [self colorTopics];
}
- (void)textViewDidChange:(UITextView *)view { [self colorTopics]; }
- (void)colorTopics {
    NSRegularExpression *pattern = self.pattern;
    [self.input updateTextAttributes:^(NSMutableAttributedString *text) {
        NSRange all = NSMakeRange(0, text.length);
        [text addAttribute:NSForegroundColorAttributeName value:UIColor.labelColor range:all];
        for (NSTextCheckingResult *match in [pattern matchesInString:text.string options:0 range:all]) {
            [text addAttribute:NSForegroundColorAttributeName value:UIColor.linkColor range:match.range];
        }
    }];
}
- (void)refresh:(NSString *)text {
    self.counter.text = [NSString stringWithFormat:@"%lu / %ld · UTF-16", (unsigned long)text.length, (long)InputLimit];
    self.counter.textColor = UIColor.secondaryLabelColor;
    self.sendButton.enabled = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length > 0;
    if (!Verifying()) { [NSUserDefaults.standardUserDefaults setObject:text forKey:DraftKey]; }
}
- (void)send {
    if (self.input.markedTextRange || !self.sendButton.enabled) { return; }
    self.preview.text = [@"已发送\n" stringByAppendingString:self.input.text];
    self.input.text = @"";
    [self refresh:@""];
    [self.input resignFirstResponder];
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!Verifying() || self.checked) { return; }
    self.checked = YES;
    self.input.text = @"";
    [self.input becomeFirstResponder];
    NSMutableString *sample = [NSMutableString stringWithString:@"#试试#\n"];
    for (NSInteger i = 0; i < 40; i++) { [sample appendString:@"评论\n"]; }
    [self.input insertText:sample];
    [self.view layoutIfNeeded];
    [self.input layoutIfNeeded];
    CGFloat tall = self.input.preferredHeight;
    BOOL filled = self.input.text.length == InputLimit && self.input.scrollEnabled && tall > 0 &&
        [self.counter.text hasPrefix:@"80 / 80"] && self.sendButton.enabled;
    self.input.selectedRange = NSMakeRange(0, InputLimit);
    NSString *shortText = @"#话题# 👩🏽‍💻";
    [self.input insertText:shortText];
    [self.view layoutIfNeeded];
    [self.input layoutIfNeeded];
    id color = self.input.textStorage.length ? [self.input.textStorage attribute:NSForegroundColorAttributeName atIndex:0 effectiveRange:NULL] : nil;
    NSString *count = [NSString stringWithFormat:@"%lu / 80", (unsigned long)shortText.length];
    BOOL shrunk = [self.input.text isEqualToString:shortText] && !self.input.scrollEnabled && self.input.preferredHeight < tall &&
        [self.counter.text hasPrefix:count] && [color isEqual:UIColor.linkColor];
    [self send];
    Report(filled && shrunk && !self.input.text.length && !self.sendButton.enabled && [self.preview.text hasSuffix:shortText],
           @"Composer: limit, selection replacement, height, highlighting or sending");
}
@end

// MARK: - Menu

static UIViewController *Recipe(NSInteger row) {
    switch (row) {
        case 0: return [[TFRecipeFeed alloc] initWithStyle:UITableViewStylePlain];
        case 1: return [TFRecipeArticle new];
        default: return [TFRecipeComposer new];
    }
}

@interface TFRecipeMenu : UITableViewController
@end
@implementation TFRecipeMenu
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"TextForge";
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"recipe"];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return 3; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"recipe" forIndexPath:index];
    UIListContentConfiguration *content = cell.defaultContentConfiguration;
    content.text = (@[@"滚动信息流", @"HTML 文章页", @"评论输入栏"])[index.row];
    content.secondaryText = (@[@"预取、复用，以及展开和收起", @"图片占位、失败和换文", @"话题高亮、计数和高度自适应"])[index.row];
    cell.contentConfiguration = content;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
    [tableView deselectRowAtIndexPath:index animated:YES];
    [self.navigationController pushViewController:Recipe(index.row) animated:YES];
}
@end

UIViewController *TextForgeRecipeRoot(void) {
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    NSArray<NSString *> *names = @[@"--recipe-feed", @"--recipe-article", @"--recipe-composer"];
    UIViewController *root = [[TFRecipeMenu alloc] initWithStyle:UITableViewStyleInsetGrouped];
    for (NSInteger i = 0; i < (NSInteger)names.count; i++) {
        if ([args containsObject:names[i]]) { root = Recipe(i); break; }
    }
    return [[UINavigationController alloc] initWithRootViewController:root];
}
