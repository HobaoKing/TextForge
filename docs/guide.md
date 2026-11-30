# TextForge 完整图文指南

[返回 README](../README.md) · [整页可运行示例](recipes.md)

本指南按**真实 iOS 业务使用优先级**编排：从最基础的替换 `UILabel` 开始，依次覆盖高频交互、评论输入框、图文混排、长列表缓存、HTML 文章、底层自绘调试以及更多进阶用法。

> 所有 UIKit 控件请在主线程创建与更新；后台预排版任务会自动切换到工作线程执行，并在主线程回调结果。

## 目录

1. [替换 UILabel：基础排版与对齐](#1-替换-uilabel基础排版与对齐)
2. [交互、展开全文与自由选区](#2-交互展开全文与自由选区)
3. [评论与发帖输入框](#3-评论与发帖输入框)
4. [图文混排与行内元素](#4-图文混排与行内元素)
5. [长列表异步排版与缓存](#5-长列表异步排版与缓存)
6. [HTML 富文本与图文文章](#6-html-富文本与图文文章)
7. [进阶排版、自绘装饰与调试](#7-进阶排版自绘装饰与调试)
8. [更多实用场景](#8-更多实用场景)

---

## 1. 替换 UILabel：基础排版与对齐

### 1.1 内边距与字/行/段距

**解决什么问题：** 系统 `UILabel` 没有内置内边距，往往要外包一层 `UIView`；想要同时调字距、行距、段后距时，又得反复拷贝 `NSMutableParagraphStyle` 模板代码。`TextForgeLabel` 直接把这些做成属性，纯文本和富文本都能直接生效。

<img src="images/1.1-spacing.png" width="420" alt="左边是系统 UILabel，右边是设置了内边距、字距、行距和段距的 TextForgeLabel">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class NoticeCardView: UIView {
    let bodyLabel = TextForgeLabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .secondarySystemBackground
        layer.cornerRadius = 10

        bodyLabel.font = .systemFont(ofSize: 15)
        bodyLabel.textColor = .label
        bodyLabel.numberOfLines = 0
        // 内边距直接计入 intrinsicContentSize 与 sizeThatFits，无需额外包一层容器视图
        bodyLabel.contentInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        // 字距、行距、段后距设为正数即覆盖默认排版；设回 0 则恢复富文本自己的样式
        bodyLabel.characterSpacing = 0.5
        bodyLabel.lineSpacing = 6
        bodyLabel.paragraphSpacing = 10
        bodyLabel.text = "第一段比较长，折行后能看到行距。\n第二段和上一段之间多出段距。"

        bodyLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(bodyLabel)
        NSLayoutConstraint.activate([
            bodyLabel.topAnchor.constraint(equalTo: topAnchor),
            bodyLabel.bottomAnchor.constraint(equalTo: bottomAnchor),
            bodyLabel.leadingAnchor.constraint(equalTo: leadingAnchor),
            bodyLabel.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface NoticeCardView : UIView
@property (nonatomic, strong, readonly) TextForgeLabel *bodyLabel;
@end

@implementation NoticeCardView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.secondarySystemBackgroundColor;
        self.layer.cornerRadius = 10;

        _bodyLabel = [[TextForgeLabel alloc] init];
        _bodyLabel.font = [UIFont systemFontOfSize:15];
        _bodyLabel.textColor = UIColor.labelColor;
        _bodyLabel.numberOfLines = 0;
        // 内边距直接计入 intrinsicContentSize 与 sizeThatFits
        _bodyLabel.contentInsets = UIEdgeInsetsMake(12, 16, 12, 16);
        _bodyLabel.characterSpacing = 0.5;
        _bodyLabel.lineSpacing = 6;
        _bodyLabel.paragraphSpacing = 10;
        _bodyLabel.text = @"第一段比较长，折行后能看到行距。\n第二段和上一段之间多出段距。";

        _bodyLabel.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_bodyLabel];
        [NSLayoutConstraint activateConstraints:@[
            [_bodyLabel.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_bodyLabel.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_bodyLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_bodyLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        ]];
    }
    return self;
}

@end
```

</details>

- `textContainerInset` 是 `contentInsets` 的别名，写法与 `UITextView` 保持习惯一致。
- 三个间距设为 `0` 时，不覆盖 `attributedText` 原有的 `.kern` 或 `.paragraphStyle`。
- 需要在不创建控件的数据层提前生成带间距富文本时，使用 [8.3 脱离控件在数据层生成带间距的富文本](#83-脱离控件在数据层生成带间距的富文本)。

---

### 1.2 固定行高与垂直对齐

**解决什么问题：** 文本里一旦插入比较高的图标（例如 `34×24` 的「HOT」徽章）、大表情或混排大字号，那一行的自然行高就会突然变高，导致整段话行距参差不齐。`fixedLineHeight` 可以锁死每一行的高度，让多行始终整齐；而当标签固定了比内容更高的高度（例如表格固定行高的单行区域）时，`textVerticalAlignment` 可以决定整段内容贴顶、居中还是贴底。

<img src="images/1.2-fixed-line-height.png" width="420" alt="上半部分对照自然行高与固定行高，下半部分展示整段文字顶对齐、居中和底对齐">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureFeedSummaryLabel(
    _ label: TextForgeLabel,
    hotBadge: UIImage,
    verticalAlignment: TextForgeVerticalAlignment = .center
) {
    let font = UIFont.systemFont(ofSize: 15)
    let text = NSMutableAttributedString(string: "第一行文字\n第二行 ", attributes: [.font: font])
    // 即使插入 24pt 高的徽章，下面的 fixedLineHeight = 26 也会锁住整行高度不被撑开
    text.append(TextForgeAttachment.image(hotBadge, size: CGSize(width: 34, height: 24), font: font, alignment: .center))
    text.append(NSAttributedString(string: " 图标\n第三行文字", attributes: [.font: font]))

    label.numberOfLines = 0
    label.fixedLineHeight = 26          // 每行统一 26 点；设为 0 恢复自然行高
    label.textVerticalAlignment = verticalAlignment   // 标签高度大于文字高度时生效（.top / .center / .bottom）
    label.attributedText = text
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureFeedSummaryLabel(
    TextForgeLabel *label,
    UIImage *hotBadge,
    TextForgeVerticalAlignment verticalAlignment
) {
    UIFont *font = [UIFont systemFontOfSize:15];
    NSDictionary *attributes = @{ NSFontAttributeName: font };
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:@"第一行文字\n第二行 " attributes:attributes];
    // 即使插入 24pt 高的徽章，fixedLineHeight = 26 也能锁住整行高度
    [text appendAttributedString:[TextForgeAttachment image:hotBadge
                                                       size:CGSizeMake(34, 24)
                                                       font:font
                                                  alignment:TextForgeVerticalAlignmentCenter]];
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:@" 图标\n第三行文字" attributes:attributes]];

    label.numberOfLines = 0;
    label.fixedLineHeight = 26;
    label.textVerticalAlignment = verticalAlignment;
    label.attributedText = text;
}
```

</details>

- 只有当标签实际高度**大于**内容高度时，`.top`、`.center`、`.bottom` 才看得出位置差异。
- 开启系统动态字号放大时，记得同步放大 `fixedLineHeight`（或改回 `0`），否则行高过小会裁掉上下边缘的字形。
- 在离线预排版 `TextForgeContainer` 上也可以设置 `fixedLineHeight`。

---

### 1.3 单行与多行自动缩字

**解决什么问题：** 系统 `UILabel` 的 `adjustsFontSizeToFitWidth` 主要只覆盖单行；商品标题、活动标签经常需要在限定 1 行或 2 行固定高度内完整显示所有文字而不出省略号。`TextForgeLabel` 把等比缩字同时做到了单行和多行场景。

<img src="images/1.3-shrink.png" width="420" alt="未开启时末尾截断；开启后单行和两行的标题都缩小到完整显示">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureBannerHeadline(_ label: TextForgeLabel, maxLines: Int, title: String) {
    label.font = .boldSystemFont(ofSize: 18)
    label.numberOfLines = maxLines          // 传 1 或 2 均可：在限定行数与高度内自动缩小字号
    label.lineBreakMode = .byTruncatingTail
    label.adjustsFontSizeToFitWidth = true
    label.minimumScaleFactor = 0.55         // 最小缩到 18 * 0.55 = 9.9pt；仍放不下则按该比例截断
    label.text = title
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureBannerHeadline(TextForgeLabel *label, NSInteger maxLines, NSString *title) {
    label.font = [UIFont boldSystemFontOfSize:18];
    label.numberOfLines = maxLines;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 0.55;
    label.text = title;
}
```

</details>

- 与系统 `UILabel` 行为一致：`sizeThatFits(_:)` 和 `intrinsicContentSize` 返回的是**未缩小字号前**的理想尺寸；缩字发生在有明确宽高约束的实际绘制阶段。

---

### 1.4 与系统 UILabel 的一致性

**解决什么问题：** 电商/列表行里经常一边是系统 `UILabel` 显示大字号价格 `¥128`，旁边是带点击交互的 `TextForgeLabel` 显示小字号说明 `已优惠 ¥20 查看明细`，两者需要沿首行基线完美对齐；同时同一个标题加上点击回调切换到 TextForge 自有排版引擎后，高度不能突然跳变。

<img src="images/1.4-uilabel-parity.png" width="420" alt="系统标签与带高亮的 TextForgeLabel 首行基线对齐；24 点中文标题加点击回调前后等高">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makePriceRow(onTapDetail: @escaping @MainActor () -> Void) -> UIStackView {
    // 左侧大号价格沿用系统 UILabel
    let priceLabel = UILabel()
    priceLabel.font = .boldSystemFont(ofSize: 28)
    priceLabel.text = "¥128"

    // 右侧说明需要局部点击：加了 TextForgeHighlight 后会自动切到 TextForge 引擎，但首行基线仍与左侧一致
    let detailLabel = TextForgeLabel()
    detailLabel.font = .systemFont(ofSize: 13)
    detailLabel.textColor = .secondaryLabel
    let raw = "已优惠 ¥20 查看明细"
    let text = NSMutableAttributedString(string: raw)
    let highlight = TextForgeHighlight(color: .systemBlue, backgroundColor: nil)
    highlight.apply(to: text, range: (raw as NSString).range(of: "查看明细"))
    detailLabel.attributedText = text
    detailLabel.highlightTapAction = { _, _, _, _ in onTapDetail() }

    let row = UIStackView(arrangedSubviews: [priceLabel, detailLabel])
    row.alignment = .firstBaseline   // 大小字体自动沿首行文字基线对齐
    row.spacing = 8
    return row
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static UIStackView *MakePriceRow(dispatch_block_t onTapDetail) {
    UILabel *priceLabel = [[UILabel alloc] init];
    priceLabel.font = [UIFont boldSystemFontOfSize:28];
    priceLabel.text = @"¥128";

    TextForgeLabel *detailLabel = [[TextForgeLabel alloc] init];
    detailLabel.font = [UIFont systemFontOfSize:13];
    detailLabel.textColor = UIColor.secondaryLabelColor;
    NSString *raw = @"已优惠 ¥20 查看明细";
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:raw];
    TextForgeHighlight *highlight = [[TextForgeHighlight alloc] initWithColor:UIColor.systemBlueColor backgroundColor:nil];
    [highlight applyTo:text range:[raw rangeOfString:@"查看明细"]];
    detailLabel.attributedText = text;
    detailLabel.highlightTapAction = ^(UIView *view, NSAttributedString *attributedText, NSRange range, CGRect rect) {
        if (onTapDetail) { onTapDetail(); }
    };

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[priceLabel, detailLabel]];
    row.alignment = UIStackViewAlignmentFirstBaseline;
    row.spacing = 8;
    return row;
}
```

</details>

**以下边界情况会与系统 `UILabel` 有细微差异，接入时请留意：**

- **中文密集标点压缩**：系统会在行尾自动挤压连续中文标点，自定义引擎不会。同一列表中若需要严格等高比较，建议同类标签统一排版路径。
- **外部直接赋入 `textLayout`**：此时系统基线约束锚点落在顶边；需要精准对齐时请直接读取布局中每行的 `line.baseline`。
- **上下不对称的内边距 / 标签级段距**：多行文本加了不对称 `contentInsets` 或标签级 `paragraphSpacing` 时可能微调基线；建议保持对称内边距，或将段距写入富文本自身的 `NSParagraphStyle`。
- **复杂文字（泰文、天城文、阿拉伯文）**：自定义排版行高可能略高，切勿按死高度裁剪文字。

---

## 2. 交互、展开全文与自由选区

### 2.1 局部高亮点击与放大热区

**解决什么问题：** 登录页的「请阅读《用户协议》后继续」、社交动态里的 `@用户名` 都只需要其中几个字可点。但短词的文字面积很小，手指很容易点歪。`TextForgeHighlight` 不仅提供常态色和按下变色圆角底纹，还能通过 `highlightTouchExtensionRadius` 无痛扩大点击热区，不必在文字两边硬加空格。

<img src="images/2.1-highlight.png" width="420" alt="上面是常态，虚线框内都算点中；下面是按住时高亮带底色并变色">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureAgreementFooter(
    _ label: TextForgeLabel,
    onOpenTerms: @escaping @MainActor () -> Void
) {
    let raw = "请阅读《用户协议》后继续"
    let text = NSMutableAttributedString(
        string: raw,
        attributes: [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.secondaryLabel]
    )

    let highlight = TextForgeHighlight(
        color: .systemBlue,
        backgroundColor: UIColor.systemBlue.withAlphaComponent(0.18)
    )
    highlight.highlightedTextColor = .systemIndigo   // 手指按住时的前景色
    highlight.cornerRadius = 5
    highlight.backgroundInsets = UIEdgeInsets(top: -2, left: -3, bottom: -2, right: -3)
    highlight.tapAction = { _, _, _, _ in
        onOpenTerms()
    }
    highlight.apply(to: text, range: (raw as NSString).range(of: "《用户协议》"))

    label.attributedText = text
    // 热区向外扩 10 点，手指落在虚线范围以内都算点中《用户协议》
    label.highlightTouchExtensionRadius = 10
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureAgreementFooter(TextForgeLabel *label, dispatch_block_t onOpenTerms) {
    NSString *raw = @"请阅读《用户协议》后继续";
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
        initWithString:raw
            attributes:@{
                NSFontAttributeName: [UIFont systemFontOfSize:15],
                NSForegroundColorAttributeName: UIColor.secondaryLabelColor,
            }];

    TextForgeHighlight *highlight = [[TextForgeHighlight alloc]
        initWithColor:UIColor.systemBlueColor
      backgroundColor:[UIColor.systemBlueColor colorWithAlphaComponent:0.18]];
    highlight.highlightedTextColor = UIColor.systemIndigoColor;
    highlight.cornerRadius = 5;
    highlight.backgroundInsets = UIEdgeInsetsMake(-2, -3, -2, -3);
    highlight.tapAction = ^(UIView *view, NSAttributedString *attributedText, NSRange range, CGRect rect) {
        if (onOpenTerms) { onOpenTerms(); }
    };
    [highlight applyTo:text range:[raw rangeOfString:@"《用户协议》"]];

    label.attributedText = text;
    // 热区向外扩 10 点，防止短链接难点击
    label.highlightTouchExtensionRadius = 10;
}
```

</details>

- 同时需要处理整段默认点击和局部覆盖时：局部有 `tapAction` 就优先走局部，没有配置时才会回落到标签的 `highlightTapAction` / `highlightLongPressAction`。
- 原生 `.link` 属性也能被点击命中并自动加入 VoiceOver 的「链接」转子，但标签不会擅自 `openURL`，跳转路由完全交给宿主回调（参见 [6.1](#61-轻量-html-片段异步转换)）。

---

### 2.2 尾部截断与「展开全文」

**解决什么问题：** 信息流或评论超过 3 行时，需要把默认的 `...` 替换成蓝色可点击的 `…展开全文`。如果自己用绝对定位在右下角盖一个按钮，不仅容易挡住最后一行的字，还很难在滚动复用时精准对齐。`truncationToken` 会直接参与末行排版、挤让前文并响应点击与无障碍操作。

<img src="images/2.2-truncation.png" width="420" alt="上面三行截断，末尾是蓝色的展开全文；下面是展开后的全部内容">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class ExpandableCommentCell: UITableViewCell {
    let commentLabel = TextForgeLabel()
    var onRequestExpand: (() -> Void)?

    func bind(comment: String, isExpanded: Bool) {
        commentLabel.font = .systemFont(ofSize: 15)
        commentLabel.lineBreakMode = .byTruncatingTail
        commentLabel.numberOfLines = isExpanded ? 0 : 3
        commentLabel.truncationToken = isExpanded ? nil : TextForgeContainer.readMoreToken(title: "…展开全文") { [weak self] view, _, _, _ in
            // 1) 把当前标签改为不限行数，标记自动消失
            (view as? TextForgeLabel)?.numberOfLines = 0
            // 2) 通知外层列表把展开状态保存到数据模型，并调用 reloadRows / performBatchUpdates 更新行高
            self?.onRequestExpand?()
        }
        commentLabel.text = comment
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface ExpandableCommentCell : UITableViewCell
@property (nonatomic, strong, readonly) TextForgeLabel *commentLabel;
@property (nonatomic, copy, nullable) dispatch_block_t onRequestExpand;
- (void)bindComment:(NSString *)comment isExpanded:(BOOL)isExpanded;
@end

@implementation ExpandableCommentCell

- (void)bindComment:(NSString *)comment isExpanded:(BOOL)isExpanded {
    self.commentLabel.font = [UIFont systemFontOfSize:15];
    self.commentLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    self.commentLabel.numberOfLines = isExpanded ? 0 : 3;
    if (isExpanded) {
        self.commentLabel.truncationToken = nil;
    } else {
        __weak typeof(self) weakSelf = self;
        self.commentLabel.truncationToken = [TextForgeContainer readMoreTokenWithTitle:@"…展开全文"
                                                                                action:^(UIView *view, NSAttributedString *token, NSRange range, CGRect rect) {
            ((TextForgeLabel *)view).numberOfLines = 0;
            if (weakSelf.onRequestExpand) { weakSelf.onRequestExpand(); }
        }];
    }
    self.commentLabel.text = comment;
}

@end
```

</details>

- 在 `UITableView` / `UICollectionView` 中，一定要在 `onRequestExpand` 里把展开状态存回数据模型并触发高度更新，否则 Cell 滑出屏幕再滑回来状态会重置（完整列表状态持久化示例见 [信息流 Recipe](recipes.md#1-信息流滚动复用与展开)）。
- 只在 `.byTruncatingTail` 且文本确实超出容器时才会显示标记；可通过 `isTruncated`、`showsTruncationToken`、`truncationTokenRect` 查询当前状态。

---

### 2.3 长按选区、复制与自定义菜单

**解决什么问题：** 长文章或评论详情里，用户往往只想复制其中一句话，或者选完一句话后直接点系统菜单里的「引用」插进回复框。`TextForgeLabel` 支持像系统文本一样长按按词选中、拖动手柄微调、弹出系统编辑菜单并附加自定义菜单项。

<img src="images/2.3-selection.png" width="420" alt="一段文字中间几个字被选中，两端带手柄">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class QuoteableParagraphView: UIView {
    let bodyLabel = TextForgeLabel()
    var onQuoteSelectedText: ((String) -> Void)?

    func configure(body: String) {
        bodyLabel.font = .systemFont(ofSize: 15)
        bodyLabel.numberOfLines = 0
        bodyLabel.text = body
        // 开启长按按词选中 + 拖选手柄 + 系统拷贝/全选菜单
        bodyLabel.isSelectable = true
        // iOS 16+ 在系统菜单“拷贝”“全选”之后追加自定义操作；iOS 15 保留系统默认菜单
        bodyLabel.selectionActions = [
            TextForgeSelectionAction(title: "引用") { [weak self] label, selectedText, _ in
                self?.onQuoteSelectedText?(selectedText)
                label.clearSelection()
            }
        ]
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface QuoteableParagraphView : UIView
@property (nonatomic, strong, readonly) TextForgeLabel *bodyLabel;
@property (nonatomic, copy, nullable) void (^onQuoteSelectedText)(NSString *);
- (void)configureWithBody:(NSString *)body;
@end

@implementation QuoteableParagraphView

- (void)configureWithBody:(NSString *)body {
    self.bodyLabel.font = [UIFont systemFontOfSize:15];
    self.bodyLabel.numberOfLines = 0;
    self.bodyLabel.text = body;
    self.bodyLabel.isSelectable = YES;
    __weak typeof(self) weakSelf = self;
    self.bodyLabel.selectionActions = @[
        [[TextForgeSelectionAction alloc] initWithTitle:@"引用"
                                                handler:^(TextForgeLabel *label, NSString *selectedText, NSRange range) {
            if (weakSelf.onQuoteSelectedText) { weakSelf.onQuoteSelectedText(selectedText); }
            [label clearSelection];
        }],
    ];
}

@end
```

</details>

- 也可以在代码里主动建立或读取选区：`selectText(in:)`、`selectWord(at:)`、`selectedRange`、`selectedText`、`clearSelection()`。
- 如果界面外部有一个独立按钮需要读取 `label.selectedText`，记得把 `clearsSelectionOnOutsideTap` 设为 `false`，否则点击外部按钮的一瞬间就会先把选区清掉。
- 如果不需要手柄拖选、只想让用户长按一键复制整段内容，改用 `allowsCopy = true`（见 [8.2](#82-仅长按复制整段并与菜单显隐联动)）。

---

## 3. 评论与发帖输入框

`TextForgeTextView` 继承自系统 `UITextView`，继续保留系统键盘、`UITextViewDelegate`、拼写检查与密码安全输入能力，专门解决社交评论与发帖输入栏里的常见痛点。

### 3.1 占位文案与不挪光标的就地高亮

**解决什么问题：** 在原生 `UITextView` 里，如果用户正在用中文拼音输入法打字（比如打 `huati` 还没按空格选词），每次击键重新给 `attributedText` 上色不仅会把光标踢到文末，还会把输入法的蓝色下划线组字状态打断；业务监听 `textViewDidChange` 时也常在组字中间误触发敏感词检查或字数统计。

<img src="images/3.1-placeholder-highlight.png" width="420" alt="上面是显示占位文字的空输入框，下面是输入后话题和提及变成蓝色">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class TopicComposerCoordinator: NSObject, UITextViewDelegate {
    private let input: TextForgeTextView
    private let onCommittedText: (String) -> Void

    init(input: TextForgeTextView, onCommittedText: @escaping (String) -> Void) {
        self.input = input
        self.onCommittedText = onCommittedText
        super.init()

        input.font = .systemFont(ofSize: 16)
        input.placeholder = "说点什么，支持 #话题# 和 @提及"
        input.placeholderColor = .placeholderText
        input.delegate = self
        // 仅当拼音候选词上屏、正式文本发生变化时才回调；组字期间或取消组字都不触发
        input.onTextChange = { [weak self] text in
            self?.onCommittedText(text)
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        // 就地更新属性：组字期间调用会自动返回 false 并跳过，等候选词上屏后安全染色，且光标不动
        input.updateTextAttributes { text in
            let full = NSRange(location: 0, length: text.length)
            text.addAttribute(.foregroundColor, value: UIColor.label, range: full)
            let regex = try? NSRegularExpression(pattern: "#[^#\\s]+#|@[\\p{Han}A-Za-z0-9_]+")
            regex?.enumerateMatches(in: text.string, range: full) { match, _, _ in
                if let range = match?.range {
                    text.addAttribute(.foregroundColor, value: UIColor.systemBlue, range: range)
                }
            }
        }
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface TopicComposerCoordinator : NSObject <UITextViewDelegate>
- (instancetype)initWithInput:(TextForgeTextView *)input onCommittedText:(void (^)(NSString *))onCommittedText;
@end

@implementation TopicComposerCoordinator {
    __weak TextForgeTextView *_input;
    void (^_onCommittedText)(NSString *);
}

- (instancetype)initWithInput:(TextForgeTextView *)input onCommittedText:(void (^)(NSString *))onCommittedText {
    if ((self = [super init])) {
        _input = input;
        _onCommittedText = [onCommittedText copy];

        input.font = [UIFont systemFontOfSize:16];
        input.placeholder = @"说点什么，支持 #话题# 和 @提及";
        input.placeholderColor = UIColor.placeholderTextColor;
        input.delegate = self;
        input.onTextChange = ^(NSString *text) {
            if (onCommittedText) { onCommittedText(text); }
        };
    }
    return self;
}

- (void)textViewDidChange:(UITextView *)textView {
    [_input updateTextAttributes:^(NSMutableAttributedString *text) {
        NSRange full = NSMakeRange(0, text.length);
        [text addAttribute:NSForegroundColorAttributeName value:UIColor.labelColor range:full];
        NSRegularExpression *regex = [NSRegularExpression regularExpressionWithPattern:@"#[^#\\s]+#|@[\\p{Han}A-Za-z0-9_]+"
                                                                               options:0 error:nil];
        [regex enumerateMatchesInString:text.string options:0 range:full
                             usingBlock:^(NSTextCheckingResult *match, NSMatchingFlags flags, BOOL *stop) {
            [text addAttribute:NSForegroundColorAttributeName value:UIColor.systemBlueColor range:match.range];
        }];
    }];
}

@end
```

</details>

- 宿主必须强持有上述 `TopicComposerCoordinator`（因为 `UITextView.delegate` 是弱引用）。
- 只有**一个** `onTextChange` 属性：需要同时更新计数、按钮状态、本地草稿时，请集中在一个闭包里处理；代码里直接给 `input.text` 赋值不会触发它。
- 需要自定义占位样式时，可使用 `placeholderFont`、`placeholderColor` 或富文本 `placeholderAttributedText`。

---

### 3.2 按 UTF-16 安全限制字数

**解决什么问题：** 在 `shouldChangeTextIn` 里手动拦截字数有两个经典 Bug：一是拦截掉了正在输入的拼音字母导致打不出汉字；二是直接 `substring(to: max)` 把 2 个或多个 UTF-16 单元组成的 Emoji（如 `😀`、`👩🏽‍💻`）从中间劈成乱码。`maximumTextLength` 会自动跳过拼音组字期，等上屏后再从**本次新增片段的尾部**安全截断，且不劈开完整 Emoji。

<img src="images/3.2-text-limit.png" width="420" alt="输入了超过上限的内容后只留下前 20 个，下面显示提示和 20/20 的计数">

<details>
<summary>Swift</summary>

```swift
@MainActor
func bindCommentLengthLimit(
    input: TextForgeTextView,
    counterLabel: UILabel,
    warningLabel: UILabel,
    maxUTF16Length: Int = 20
) {
    input.font = .systemFont(ofSize: 16)
    input.maximumTextLength = maxUTF16Length

    // 发生超限截断时，onTextChange 只会收到截断后的最终正文，因此计数放在这里最准确
    input.onTextChange = { [weak counterLabel, weak warningLabel] committedText in
        let current = (committedText as NSString).length
        counterLabel?.text = "\(current)/\(maxUTF16Length)"
        if current < maxUTF16Length {
            warningLabel?.text = nil
        }
    }

    // 在超限截断发生后触发，提示用户已达到上限
    input.onTextLimitReached = { [weak warningLabel] in
        warningLabel?.text = "已达到 \(maxUTF16Length) 字输入上限"
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void BindCommentLengthLimit(
    TextForgeTextView *input,
    UILabel *counterLabel,
    UILabel *warningLabel,
    NSInteger maxUTF16Length
) {
    input.font = [UIFont systemFontOfSize:16];
    input.maximumTextLength = maxUTF16Length;

    __weak UILabel *weakCounter = counterLabel;
    __weak UILabel *weakWarning = warningLabel;
    input.onTextChange = ^(NSString *committedText) {
        NSUInteger current = committedText.length;
        weakCounter.text = [NSString stringWithFormat:@"%lu/%ld", (unsigned long)current, (long)maxUTF16Length];
        if ((NSInteger)current < maxUTF16Length) {
            weakWarning.text = nil;
        }
    };

    input.onTextLimitReached = ^{
        weakWarning.text = [NSString stringWithFormat:@"已达到 %ld 字输入上限", (long)maxUTF16Length];
    };
}
```

</details>

- 计数单位与 Objective-C `NSString.length` 一致（UTF-16 代码单元数）：普通汉字占 1，基础 Emoji 通常占 2，组合 Emoji 可能更多。如果服务端按 Unicode 标量或字素数校验，接入前请先对齐规则。
- 在正文中间插入或粘贴超长文本时，原有文字保持不动，只裁掉**新输入/新粘贴部分的尾部**；如果原本通过代码赋值的草稿已经超限，用户无法继续加长但可以正常删除。

---

### 3.3 随内容自适应增高

**解决什么问题：** 底部评论栏常需要“平时占 1 行，随换行自动长高到 4 行，第 5 行起停在 4 行高度并允许框内滚动”。设置 `minimumNumberOfLines` 和 `maximumNumberOfLines` 后，Auto Layout 下无需手写或更新高度约束，输入框会自行计算 `intrinsicContentSize` 并切换 `isScrollEnabled`。

<img src="images/3.3-auto-height.png" width="420" alt="三个输入框：1 行时较矮，3 行时增高，7 行时停在 4 行的高度并滚动到末尾">

<details>
<summary>Swift</summary>

```swift
@MainActor
func setupAutoGrowingComposerBar(
    input: TextForgeTextView,
    in containerView: UIView,
    heightConstraintForFrameLayout: NSLayoutConstraint? = nil
) {
    input.font = .systemFont(ofSize: 16)
    input.minimumNumberOfLines = 1
    input.maximumNumberOfLines = 4   // 超过 4 行后不再增高，自动开启内部滚动

    // 推荐用 Auto Layout 仅约束左右和上下边距，不设固定高度约束（让 intrinsicContentSize 驱动）。
    // 如果你的外层仍依赖 frame 或显式高度约束，可在回调中读取最新 height：
    if let heightConstraint = heightConstraintForFrameLayout {
        input.onPreferredHeightChange = { [weak heightConstraint, weak containerView] height in
            heightConstraint?.constant = height
            containerView?.layoutIfNeeded()
        }
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void SetupAutoGrowingComposerBar(
    TextForgeTextView *input,
    UIView *containerView,
    NSLayoutConstraint * _Nullable heightConstraintForFrameLayout
) {
    input.font = [UIFont systemFontOfSize:16];
    input.minimumNumberOfLines = 1;
    input.maximumNumberOfLines = 4;

    if (heightConstraintForFrameLayout) {
        __weak NSLayoutConstraint *weakConstraint = heightConstraintForFrameLayout;
        __weak UIView *weakContainer = containerView;
        input.onPreferredHeightChange = ^(CGFloat height) {
            weakConstraint.constant = height;
            [weakContainer layoutIfNeeded];
        };
    }
}
```

</details>

- 两个属性都为 `0`（默认值）时保持原生 `UITextView` 行为；开启期间由 `TextForgeTextView` 自动接管 `isScrollEnabled`，不要在外部手动覆写。
- 强烈建议同时设置 `maximumNumberOfLines`：有上限时每次按键只检查开头片段即可决定是否已溢出，避免万字长文时每次按键重算全篇高度引起卡顿。
- 结合系统 `view.keyboardLayoutGuide.topAnchor` 搭完整底栏的方法见 [评论输入栏 Recipe](recipes.md#3-评论输入栏随内容增高)。

---

## 4. 图文混排与行内元素

### 4.1 行内图片与内容模式裁切

**解决什么问题：** 系统 `NSTextAttachment` 直接放进高分辨率或非正方形图片时，往往要自己用 `UIGraphicsImageRenderer` 先裁切缩放，否则图片比例会变形。`TextForgeAttachment.image` 支持指定目标槽位尺寸、字体基线对齐（顶/中/底）以及 `UIView.ContentMode` 裁切模式。

<img src="images/4.1-image-attachment.png" width="420" alt="一张 48×24 的图片按四种内容模式放进 28×28 的槽">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeContentModeShowcase(icon: UIImage, font: UIFont = .systemFont(ofSize: 15)) -> NSAttributedString {
    let modes: [(String, UIView.ContentMode)] = [
        ("center", .center),
        ("scaleAspectFit", .scaleAspectFit),
        ("scaleAspectFill", .scaleAspectFill),
        ("scaleToFill", .scaleToFill),
    ]
    let result = NSMutableAttributedString()
    for (index, (title, mode)) in modes.enumerated() {
        // 把 48×24 原图按指定内容模式画进 28×28 槽位，并与当前字体垂直居中对齐
        result.append(TextForgeAttachment.image(
            icon,
            contentMode: mode,
            size: CGSize(width: 28, height: 28),
            font: font,
            alignment: .center
        ))
        let lineBreak = index < modes.count - 1 ? "\n" : ""
        result.append(NSAttributedString(string: " \(title)\(lineBreak)", attributes: [.font: font]))
    }
    return result
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static NSAttributedString *MakeContentModeShowcase(UIImage *icon, UIFont *font) {
    NSArray<NSString *> *names = @[@"center", @"scaleAspectFit", @"scaleAspectFill", @"scaleToFill"];
    UIViewContentMode modes[] = {
        UIViewContentModeCenter,
        UIViewContentModeScaleAspectFit,
        UIViewContentModeScaleAspectFill,
        UIViewContentModeScaleToFill,
    };
    NSMutableAttributedString *result = [[NSMutableAttributedString alloc] init];
    for (NSUInteger i = 0; i < names.count; i++) {
        [result appendAttributedString:[TextForgeAttachment image:icon
                                                      contentMode:modes[i]
                                                             size:CGSizeMake(28, 28)
                                                             font:font
                                                        alignment:TextForgeVerticalAlignmentCenter]];
        NSString *lineBreak = (i < names.count - 1) ? @"\n" : @"";
        NSString *line = [NSString stringWithFormat:@" %@%@", names[i], lineBreak];
        [result appendAttributedString:[[NSAttributedString alloc] initWithString:line
                                                                       attributes:@{ NSFontAttributeName: font }]];
    }
    return result;
}
```

</details>

- 支持 `.center`、`.scaleAspectFit`、`.scaleAspectFill`、`.scaleToFill` 四种内容模式；传入其他模式会按 `.center` 处理。

---

### 4.2 行内嵌入真实按钮与惰性加载

**解决什么问题：** 如果行内元素不仅是一张静态图，而是需要按压动画、独立点击状态、甚至动态变化的真 `UIButton` 或自定义徽章视图，`TextForgeAttachment.view` 可以把真实 `UIView` 放进文本流里跟着换行。对于长文章底部的视图附件，还可以用惰性 `provider` 闭包，等附件真正滚入屏幕可见区域时才创建视图，滚出视口时自动卸载。

<img src="images/4.2-view-attachment.png" width="420" alt="文字中间是一个关注按钮，后面跟着 NEW 徽章">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureInlineActionLabel(_ label: TextForgeLabel, onTapFollow: @escaping @MainActor () -> Void) {
    let font = UIFont.systemFont(ofSize: 15)

    // 1) 直接嵌入一个已有 UIButton，保持常规触摸事件与按压反馈
    let followButton = UIButton(type: .system)
    followButton.setTitle("关注", for: .normal)
    followButton.titleLabel?.font = .boldSystemFont(ofSize: 12)
    followButton.setTitleColor(.white, for: .normal)
    followButton.backgroundColor = .systemBlue
    followButton.layer.cornerRadius = 12
    followButton.addAction(UIAction { _ in onTapFollow() }, for: .touchUpInside)

    let text = NSMutableAttributedString(string: "推荐作者 ", attributes: [.font: font])
    text.append(TextForgeAttachment.view(followButton, size: CGSize(width: 58, height: 24), font: font, alignment: .center))
    text.append(NSAttributedString(string: " 新作品 ", attributes: [.font: font]))

    // 2) 惰性视图附件：只有滚入屏幕可见区域时才执行 provider 创建 UIView，滚出视口会自动移除
    text.append(TextForgeAttachment.view(size: CGSize(width: 40, height: 18), font: font, alignment: .center) {
        let badge = UILabel()
        badge.text = "NEW"
        badge.font = .boldSystemFont(ofSize: 11)
        badge.textColor = .white
        badge.backgroundColor = .systemOrange
        badge.textAlignment = .center
        badge.layer.cornerRadius = 4
        badge.layer.masksToBounds = true
        return badge
    })

    label.numberOfLines = 0
    label.attributedText = text
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureInlineActionLabel(TextForgeLabel *label, dispatch_block_t onTapFollow) {
    UIFont *font = [UIFont systemFontOfSize:15];
    NSDictionary *attributes = @{ NSFontAttributeName: font };

    UIButton *followButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [followButton setTitle:@"关注" forState:UIControlStateNormal];
    followButton.titleLabel.font = [UIFont boldSystemFontOfSize:12];
    [followButton setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    followButton.backgroundColor = UIColor.systemBlueColor;
    followButton.layer.cornerRadius = 12;
    [followButton addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) {
        if (onTapFollow) { onTapFollow(); }
    }] forControlEvents:UIControlEventTouchUpInside];

    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:@"推荐作者 " attributes:attributes];
    [text appendAttributedString:[TextForgeAttachment view:followButton
                                                      size:CGSizeMake(58, 24)
                                                      font:font
                                                 alignment:TextForgeVerticalAlignmentCenter]];
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:@" 新作品 " attributes:attributes]];
    [text appendAttributedString:[TextForgeAttachment viewWithSize:CGSizeMake(40, 18)
                                                              font:font
                                                         alignment:TextForgeVerticalAlignmentCenter
                                                          provider:^UIView *{
        UILabel *badge = [[UILabel alloc] init];
        badge.text = @"NEW";
        badge.font = [UIFont boldSystemFontOfSize:11];
        badge.textColor = UIColor.whiteColor;
        badge.backgroundColor = UIColor.systemOrangeColor;
        badge.textAlignment = NSTextAlignmentCenter;
        badge.layer.cornerRadius = 4;
        badge.layer.masksToBounds = YES;
        return badge;
    }]];

    label.numberOfLines = 0;
    label.attributedText = text;
}
```

</details>

- 同一个 `UIView` 实例不能同时挂在多个不同的 `TextForgeLabel` 上；列表复用时请用 `provider` 或为每个条目生成独立实例。
- 包含视图附件的文本如果交给后台异步排版，会自动回到主线程安全完成排版（因为 `UIView` 操作必须在主线程）。

---

### 4.3 附件的复制与朗读替代文本

**解决什么问题：** 行内图片或按钮在字符串底层只是一个不可见占位符 `\u{FFFC}`。用户复制包含认证图标的标题并粘贴到微信里时，或者视障用户开启 VoiceOver 朗读时，直接读到占位符体验极差。`withTextAlternatives` 可以分别指定复制文本和朗读文本。

<img src="images/4.3-attachment-text.png" width="420" alt="带认证徽章的标题，下面是复制和朗读时实际得到的文字">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeVerifiedAnnouncement(badgeIcon: UIImage, font: UIFont = .systemFont(ofSize: 15)) -> NSAttributedString {
    let badge = TextForgeAttachment.image(
        badgeIcon,
        contentMode: .scaleAspectFit,
        size: CGSize(width: 18, height: 18),
        font: font,
        alignment: .center
    )
    // 用户复制或选区拷贝得到 "[官方认证]"，VoiceOver 朗读为 "官方认证徽章"
    let accessibleBadge = TextForgeAttachment.withTextAlternatives(
        badge,
        copyText: "[官方认证]",
        accessibilityText: "官方认证徽章"
    )

    let text = NSMutableAttributedString()
    text.append(accessibleBadge)
    text.append(NSAttributedString(string: " 产品发布公告", attributes: [.font: font]))
    return text
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static NSAttributedString *MakeVerifiedAnnouncement(UIImage *badgeIcon, UIFont *font) {
    NSAttributedString *badge = [TextForgeAttachment image:badgeIcon
                                               contentMode:UIViewContentModeScaleAspectFit
                                                      size:CGSizeMake(18, 18)
                                                      font:font
                                                 alignment:TextForgeVerticalAlignmentCenter];
    NSAttributedString *accessibleBadge = [TextForgeAttachment attachmentString:badge
                                                                       copyText:@"[官方认证]"
                                                              accessibilityText:@"官方认证徽章"];

    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
    [text appendAttributedString:accessibleBadge];
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:@" 产品发布公告"
                                                                 attributes:@{ NSFontAttributeName: font }]];
    return text;
}
```

</details>

- `accessibilityText` 传 `nil` 时朗读会回退到 `copyText`；传空串 `""` 表示该装饰性图标对读屏静音；HTML 图片还会回退到 `<img alt="...">`。
- 业务侧想自己导出纯文本（如草稿分享或摘要提取）时，可调用 `TextForgeAttachment.copyText(for:)`。

---

### 4.4 行内圆角标签

**解决什么问题：** 在正文前面加「置顶」「精选」这样的圆角描边标签，传统做法往往要插入图片，导致标签内文字不能随着系统字体一起缩放。用 `TextForgeBackground` 给普通文字范围加上圆角底色与描边，并通过 `horizontalMargin` 自动在左右留出空隙——**不需要往字符串里加空格，因此字符串下标、正则匹配和选区范围都不会被打乱**。

<img src="images/4.4-pill.png" width="420" alt="置顶两个字带蓝色描边和底色，后面一个希伯来文单词带紫色底色">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureTagBadges(on label: TextForgeLabel) {
    let raw = "置顶精选 ABC אבגד DEF"
    let text = NSMutableAttributedString(string: raw, attributes: [.font: UIFont.systemFont(ofSize: 15)])

    let pinnedTag = TextForgeBackground(
        fillColor: UIColor.systemBlue.withAlphaComponent(0.12),
        cornerRadius: 5
    )
    pinnedTag.strokeColor = .systemBlue
    pinnedTag.strokeWidth = 1
    pinnedTag.insets = UIEdgeInsets(top: -1, left: -5, bottom: -1, right: -5)   // 负值代表在文字外框基础上向外扩
    // horizontalMargin 会在标签两侧自动挤出 6pt 留白，且不向字符串里插空格
    pinnedTag.apply(to: text, range: NSRange(location: 0, length: 2), horizontalMargin: 6)

    // 支持希伯来文/阿拉伯文等从右到左（RTL）混排片段
    let rtlTag = TextForgeBackground(
        fillColor: UIColor.systemPurple.withAlphaComponent(0.15),
        cornerRadius: 4
    )
    rtlTag.insets = UIEdgeInsets(top: -1, left: -4, bottom: -1, right: -4)
    rtlTag.apply(to: text, range: NSRange(location: 9, length: 4), horizontalMargin: 4)

    label.attributedText = text
    // 顶部“置顶”向左外扩了 5pt，因此标签自身至少留出 >=5pt 的左侧内边距以免描边被边界裁掉
    label.contentInsets = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6)
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureTagBadges(TextForgeLabel *label) {
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
        initWithString:@"置顶精选 ABC אבגד DEF"
            attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15] }];

    TextForgeBackground *pinnedTag = [[TextForgeBackground alloc]
        initWithFillColor:[UIColor.systemBlueColor colorWithAlphaComponent:0.12] cornerRadius:5];
    pinnedTag.strokeColor = UIColor.systemBlueColor;
    pinnedTag.strokeWidth = 1;
    pinnedTag.insets = UIEdgeInsetsMake(-1, -5, -1, -5);
    [pinnedTag applyTo:text range:NSMakeRange(0, 2) horizontalMargin:6];

    TextForgeBackground *rtlTag = [[TextForgeBackground alloc]
        initWithFillColor:[UIColor.systemPurpleColor colorWithAlphaComponent:0.15] cornerRadius:4];
    rtlTag.insets = UIEdgeInsetsMake(-1, -4, -1, -4);
    [rtlTag applyTo:text range:NSMakeRange(9, 4) horizontalMargin:4];

    label.attributedText = text;
    label.contentInsets = UIEdgeInsetsMake(2, 6, 2, 6);
}
```

</details>

- `insets` 为负值向外扩、正值向内收；行首外扩时记得配合 `label.contentInsets` 留出足够边距以免切掉边框。
- 范围跨越多行时，每行会分别绘制一段圆角背景。

---

## 5. 长列表异步排版与缓存

### 5.1 后台异步预排版与取消

**解决什么问题：** 超长文本在主线程直接赋值并绘制很容易在滚动时掉帧。`setAttributedTextAsynchronously` 会在后台完成 CoreText 排版甚至预绘成位图再回到主线程贴图；在 Cell 复用场景里，必须等到 Cell 拿到非零实际宽度再发起，并在复用或宽度改变时取消上一次的异步任务防止串行。

<img src="images/5.1-async.png" width="420" alt="一段在后台排版并预绘后显示出来的正文">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class AsyncLongTextCell: UITableViewCell {
    let bodyLabel = TextForgeLabel()
    private var layoutTask: TextForgeLayoutTask?
    private var pendingText: NSAttributedString?
    private var onReady: (() -> Void)?
    private var lastWidth: CGFloat = 0

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        bodyLabel.numberOfLines = 0
        bodyLabel.frame = contentView.bounds
        bodyLabel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(bodyLabel)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Use init(style:reuseIdentifier:)") }

    override func prepareForReuse() {
        super.prepareForReuse()
        layoutTask?.cancel()
        layoutTask = nil
        pendingText = nil
        onReady = nil
        bodyLabel.attributedText = nil
    }

    func bind(_ text: NSAttributedString, ready: @escaping () -> Void) {
        layoutTask?.cancel()
        pendingText = text
        onReady = ready
        lastWidth = 0
        bodyLabel.attributedText = nil
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = bodyLabel.bounds.width
        // 必须等到 Cell 拥有真实宽度后再排；宽度不变且旧任务未取消时不重复发起
        guard let text = pendingText, width > 0, width != lastWidth || layoutTask?.isCancelled == true else { return }
        layoutTask?.cancel()
        lastWidth = width
        layoutTask = bodyLabel.setAttributedTextAsynchronously(
            text,
            size: CGSize(width: width, height: .greatestFiniteMagnitude),
            rendersAsynchronously: true,
            completion: onReady
        )
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface AsyncLongTextCell : UITableViewCell
@property (nonatomic, strong, readonly) TextForgeLabel *bodyLabel;
- (void)bindText:(NSAttributedString *)text ready:(dispatch_block_t)ready;
@end

@implementation AsyncLongTextCell {
    TextForgeLayoutTask *_layoutTask;
    NSAttributedString *_pendingText;
    dispatch_block_t _onReady;
    CGFloat _lastWidth;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        _bodyLabel = [[TextForgeLabel alloc] initWithFrame:self.contentView.bounds];
        _bodyLabel.numberOfLines = 0;
        _bodyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self.contentView addSubview:_bodyLabel];
    }
    return self;
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [_layoutTask cancel];
    _layoutTask = nil;
    _pendingText = nil;
    _onReady = nil;
    _bodyLabel.attributedText = nil;
}

- (void)bindText:(NSAttributedString *)text ready:(dispatch_block_t)ready {
    [_layoutTask cancel];
    _pendingText = [text copy];
    _onReady = [ready copy];
    _lastWidth = 0;
    _bodyLabel.attributedText = nil;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bodyLabel.bounds);
    if (!_pendingText || width <= 0 || (width == _lastWidth && !_layoutTask.isCancelled)) { return; }
    [_layoutTask cancel];
    _lastWidth = width;
    _layoutTask = [self.bodyLabel setAttributedTextAsynchronously:_pendingText
                                                             size:CGSizeMake(width, CGFLOAT_MAX)
                                            rendersAsynchronously:YES
                                                       completion:_onReady];
}

@end
```

</details>

- 异步排版本身不会改变外层列表 Cell 已经算好的高度，列表中请结合 [5.2](#52-列表多级缓存预取测高与显示共用) 使用缓存统一测高。
- 不需要绑定控件、只想自己后台拿布局对象时，可调用 `TextForgeLayout.prepare`。

---

### 5.2 列表多级缓存：预取、测高与显示共用

**解决什么问题：** 在标准信息流里，`UITableView` 会先问 `heightForRowAt`，再通过 `prefetchRowsAt` 提前预取下一屏，最后在 `cellForRowAt` 绑定展示。如果三处各自排版，不仅重复计算，首屏没经过预取时还容易因为拿不到缓存高度返回 0。`TextForgeListLayoutCache` 把「尺寸缓存、纯几何缓存、预绘位图缓存」分开管理，三处共用同一把键。

<img src="images/5.2-list-cache.png" width="420" alt="三条长度不同的内容，行高各不相同，第三条按三行截断">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class FeedLayoutStore {
    // 预绘位图上限 16 MB，纯布局几何最多保留 128 份
    let cache = TextForgeListLayoutCache(bitmapByteLimit: 16 * 1024 * 1024, layoutCountLimit: 128)

    private func makeContainer(width: CGFloat) -> TextForgeContainer {
        let box = TextForgeContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
        box.maximumNumberOfRows = 3
        box.lineBreakMode = .byTruncatingTail
        return box
    }

    func makeItem(text: NSAttributedString, width: CGFloat) -> TextForgeListItem {
        TextForgeListItem(attributedText: text, container: makeContainer(width: width))
    }

    /// 1) 供 tableView(_:heightForRowAt:) 调用：命中缓存直接返回，首屏冷启动未预取时用同约束同步测高
    func height(for item: TextForgeListItem, width: CGFloat, traits: UITraitCollection) -> CGFloat {
        let constraint = CGSize(width: width, height: .greatestFiniteMagnitude)
        if let cachedSize = cache.cachedSize(for: item, size: constraint, traitCollection: traits) {
            return cachedSize.cgSizeValue.height
        }
        return TextForgeLayout(container: makeContainer(width: width), attributedText: item.attributedText).textBoundingSize.height
    }

    /// 2) 供 tableView(_:prefetchRowsAt:) 调用；在 cancelPrefetchingForRowsAt 时取消返回的任务
    func prefetch(item: TextForgeListItem, width: CGFloat, traits: UITraitCollection) -> TextForgeLayoutTask {
        let constraint = CGSize(width: width, height: .greatestFiniteMagnitude)
        return cache.prepare(item, size: constraint, renderScale: traits.displayScale, traitCollection: traits) { _ in }
    }

    /// 3) 供 cellForRowAt 调用：命中即刻贴图；未命中先同步设上正文，后台算完再赋值
    func bind(label: TextForgeLabel, item: TextForgeListItem, width: CGFloat, traits: UITraitCollection) -> TextForgeLayoutTask? {
        let constraint = CGSize(width: width, height: .greatestFiniteMagnitude)
        if let cachedLayout = cache.cachedLayout(for: item, size: constraint, traitCollection: traits) {
            label.textLayout = cachedLayout
            return nil
        }
        label.textLayout = nil
        label.numberOfLines = 3
        label.lineBreakMode = .byTruncatingTail
        label.attributedText = item.attributedText
        return cache.prepare(item, size: constraint, renderScale: traits.displayScale, traitCollection: traits) { [weak label] layout in
            // 实际 Cell 里还应校验当前绑定令牌（例如 cell.itemID == itemID）以防高速滑过时写回旧布局
            label?.textLayout = layout
        }
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface FeedLayoutStore : NSObject
@property (nonatomic, strong, readonly) TextForgeListLayoutCache *cache;
- (TextForgeListItem *)makeItemWithText:(NSAttributedString *)text width:(CGFloat)width;
- (CGFloat)heightForItem:(TextForgeListItem *)item width:(CGFloat)width traits:(UITraitCollection *)traits;
- (TextForgeLayoutTask *)prefetchItem:(TextForgeListItem *)item width:(CGFloat)width traits:(UITraitCollection *)traits;
- (nullable TextForgeLayoutTask *)bindLabel:(TextForgeLabel *)label item:(TextForgeListItem *)item width:(CGFloat)width traits:(UITraitCollection *)traits;
@end

@implementation FeedLayoutStore

- (instancetype)init {
    if ((self = [super init])) {
        _cache = [[TextForgeListLayoutCache alloc] initWithBitmapByteLimit:16 * 1024 * 1024 layoutCountLimit:128];
    }
    return self;
}

- (TextForgeContainer *)containerForWidth:(CGFloat)width {
    TextForgeContainer *box = [[TextForgeContainer alloc] initWithSize:CGSizeMake(width, CGFLOAT_MAX)];
    box.maximumNumberOfRows = 3;
    box.lineBreakMode = NSLineBreakByTruncatingTail;
    return box;
}

- (TextForgeListItem *)makeItemWithText:(NSAttributedString *)text width:(CGFloat)width {
    return [[TextForgeListItem alloc] initWithAttributedText:text container:[self containerForWidth:width]];
}

- (CGFloat)heightForItem:(TextForgeListItem *)item width:(CGFloat)width traits:(UITraitCollection *)traits {
    CGSize constraint = CGSizeMake(width, CGFLOAT_MAX);
    NSValue *cached = [self.cache cachedSizeForItem:item size:constraint traitCollection:traits];
    if (cached) { return cached.CGSizeValue.height; }
    return [[TextForgeLayout alloc] initWithContainer:[self containerForWidth:width] attributedText:item.attributedText].textBoundingSize.height;
}

- (TextForgeLayoutTask *)prefetchItem:(TextForgeListItem *)item width:(CGFloat)width traits:(UITraitCollection *)traits {
    CGSize constraint = CGSizeMake(width, CGFLOAT_MAX);
    return [self.cache prepareItem:item size:constraint renderScale:traits.displayScale traitCollection:traits completion:^(TextForgeLayout *layout) {}];
}

- (nullable TextForgeLayoutTask *)bindLabel:(TextForgeLabel *)label item:(TextForgeListItem *)item width:(CGFloat)width traits:(UITraitCollection *)traits {
    CGSize constraint = CGSizeMake(width, CGFLOAT_MAX);
    TextForgeLayout *cached = [self.cache cachedLayoutForItem:item size:constraint traitCollection:traits];
    if (cached) {
        label.textLayout = cached;
        return nil;
    }
    label.textLayout = nil;
    label.numberOfLines = 3;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.attributedText = item.attributedText;
    __weak TextForgeLabel *weakLabel = label;
    return [self.cache prepareItem:item size:constraint renderScale:traits.displayScale traitCollection:traits completion:^(TextForgeLayout *ready) {
        weakLabel.textLayout = ready;
    }];
}

@end
```

</details>

- 当位图内存到达预算被回收时，几何布局与行高仍能命中缓存，滚动位置不会跳动。
- 内容、展开状态、回调闭包或宽度改变时，重新构造新的 `TextForgeListItem`；完整含令牌校验和展开联动的工程示例见 [滚动信息流 Recipe](recipes.md#1-信息流滚动复用与展开)。

---

## 6. HTML 富文本与图文文章

### 6.1 轻量 HTML 片段异步转换

**解决什么问题：** 运营活动说明或系统公告经常只是一小段带粗体、颜色、列表和链接的 HTML。为了这几行字单独起一个 `WKWebView` 既重又不好算高度；用 `TextForgeHTML.attributedString(from:)` 直接转为原生 `NSAttributedString`，交给 `TextForgeLabel` 展示并统一接管链接跳转。

<img src="images/6.1-html.png" width="420" alt="一段带粗体、斜体、橙色文字、链接和列表的 HTML 显示在标签里">

<details>
<summary>Swift</summary>

```swift
@MainActor
func loadNoticeBanner(
    into label: TextForgeLabel,
    onOpenLink: @escaping @MainActor (URL) -> Void,
    completion: @escaping @MainActor @Sendable () -> Void
) {
    label.numberOfLines = 0
    // 用户点击 HTML 里的 <a> 标签时，由宿主自行校验协议并决定跳站内页或浏览器
    label.highlightTapAction = { _, text, range, _ in
        if let url = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL {
            onOpenLink(url)
        }
    }

    let html = "<p>支持<b>粗体</b>、<i>斜体</i>、<span style='color:#d9480f'>内联样式</span>和<a href='https://example.com'>链接</a>。</p><ul><li>列表第一项</li><li>列表第二项</li></ul>"
    TextForgeHTML.attributedString(from: html, baseURL: nil) { [weak label] attributed, error in
        if let attributed, error == nil {
            label?.attributedText = attributed
        }
        completion()
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void LoadNoticeBanner(
    TextForgeLabel *label,
    void (^onOpenLink)(NSURL *),
    dispatch_block_t completion
) {
    label.numberOfLines = 0;
    label.highlightTapAction = ^(UIView *view, NSAttributedString *text, NSRange range, CGRect rect) {
        id url = [text attribute:NSLinkAttributeName atIndex:range.location effectiveRange:NULL];
        if ([url isKindOfClass:NSURL.class] && onOpenLink) {
            onOpenLink(url);
        }
    };

    NSString *html = @"<p>支持<b>粗体</b>、<i>斜体</i>、<span style='color:#d9480f'>内联样式</span>和<a href='https://example.com'>链接</a>。</p><ul><li>列表第一项</li><li>列表第二项</li></ul>";
    __weak TextForgeLabel *weakLabel = label;
    [TextForgeHTML attributedStringFromHTML:html baseURL:nil completion:^(NSAttributedString *attributed, NSError *error) {
        if (attributed && !error) {
            weakLabel.attributedText = attributed;
        }
        if (completion) { completion(); }
    }];
}
```

</details>

- 底层通过系统 WebKit 异步转换并在主线程回调一次。如果只想按 HTML 自带样式显示几行说明，用本接口即可；如果要统一改成 App 自己的默认字号和配色，或带网络配图，使用 [6.2](#62-阅读样式与宿主接管图片加载)。

---

### 6.2 阅读样式与宿主接管图片加载

**解决什么问题：** 长图文文章里常见三大痛点：1）服务端下发的 HTML 没写全局字体和夜间模式颜色；2）文章里图片太大把排版撑破，或者等待所有图片全下完才展示文字导致长时间白屏；3）用户在图片下载到一半时切走了文章，旧图片覆盖到新文章上。`TextForgeHTML.importHTML` 通过 `TextForgeHTMLReadingStyle` 注入默认样式，先输出带占位图的正文快照，再分批把图片交给宿主加载，并返回一个可取消的 `TextForgeHTMLImportTask`。

<img src="images/6.2-html-reading.png" width="420" alt="一篇带标题、橙色标签、绿色链接和一张等宽图片的文章">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class ArticleReaderPresenter {
    private var currentTask: TextForgeHTMLImportTask?

    func loadArticle(
        html: String,
        baseURL: URL,
        into label: TextForgeLabel,
        columnWidth: CGFloat,
        onHeightChanged: @escaping @MainActor () -> Void,
        completion: @escaping @MainActor @Sendable (Error?) -> Void
    ) {
        // 切换文章前先取消尚未结束的旧导入与图片下载任务
        currentTask?.cancel()

        label.numberOfLines = 0
        let style = TextForgeHTMLReadingStyle()
        style.defaultFont = .systemFont(ofSize: 15)     // 文章作者自己写了 CSS 的元素会保留 CSS 样式
        style.textColor = .label
        style.linkColor = .systemGreen
        style.underlinesLinks = false
        style.maximumImageWidth = columnWidth           // 超宽图片等比缩放到栏宽
        style.placeholderSize = CGSize(width: columnWidth, height: 120)

        var appliedUpdateSnapshot = false
        currentTask = TextForgeHTML.importHTML(
            html,
            baseURL: baseURL,
            readingStyle: style,
            imageLoader: { url, deliver in
                // 宿主在此对接自己的图片库（如 SDWebImage/Kingfisher 或 URLSession），并返回取消闭包
                guard url.scheme == "https" else { deliver(nil); return nil }
                let task = URLSession.shared.dataTask(with: url) { data, response, error in
                    guard error == nil,
                          let code = (response as? HTTPURLResponse)?.statusCode,
                          (200..<300).contains(code),
                          let data else {
                        deliver(nil)
                        return
                    }
                    deliver(UIImage(data: data))
                }
                task.resume()
                return { task.cancel() }
            },
            imageUpdate: { [weak label] update in
                appliedUpdateSnapshot = true
                label?.attributedText = update.attributedText   // 首次为占位快照，后续分批替换为真实图片
                if update.didChangeSize {
                    // 只有图片尺寸变化（例如只声明宽度未声明高度的图加载完成）时才通知容器重算高度
                    onHeightChanged()
                }
            },
            completion: { [weak label] finalText, error in
                // 若文章不含图片或未走 imageUpdate，则在 completion 补写最终富文本；已有快照则避免重复赋值
                if !appliedUpdateSnapshot, error == nil {
                    label?.attributedText = finalText
                }
                completion(error)
            }
        )
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface ArticleReaderPresenter : NSObject
- (void)loadArticleHTML:(NSString *)html
                baseURL:(NSURL *)baseURL
              intoLabel:(TextForgeLabel *)label
            columnWidth:(CGFloat)columnWidth
        onHeightChanged:(dispatch_block_t)onHeightChanged
             completion:(void (^)(NSError * _Nullable))completion;
@end

@implementation ArticleReaderPresenter {
    TextForgeHTMLImportTask *_currentTask;
}

- (void)loadArticleHTML:(NSString *)html
                baseURL:(NSURL *)baseURL
              intoLabel:(TextForgeLabel *)label
            columnWidth:(CGFloat)columnWidth
        onHeightChanged:(dispatch_block_t)onHeightChanged
             completion:(void (^)(NSError * _Nullable))completion {
    [_currentTask cancel];

    label.numberOfLines = 0;
    TextForgeHTMLReadingStyle *style = [[TextForgeHTMLReadingStyle alloc] init];
    style.defaultFont = [UIFont systemFontOfSize:15];
    style.textColor = UIColor.labelColor;
    style.linkColor = UIColor.systemGreenColor;
    style.underlinesLinks = @NO;
    style.maximumImageWidth = columnWidth;
    style.placeholderSize = CGSizeMake(columnWidth, 120);

    __weak TextForgeLabel *weakLabel = label;
    __block BOOL appliedUpdateSnapshot = NO;
    _currentTask = [TextForgeHTML importHTML:html
                                     baseURL:baseURL
                                readingStyle:style
                                 imageLoader:^dispatch_block_t(NSURL *url, void (^deliver)(UIImage *)) {
        if (![url.scheme isEqualToString:@"https"]) { deliver(nil); return nil; }
        NSURLSessionDataTask *task = [NSURLSession.sharedSession dataTaskWithURL:url
            completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
                NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
                deliver(!error && status >= 200 && status < 300 && data ? [UIImage imageWithData:data] : nil);
            }];
        [task resume];
        return ^{ [task cancel]; };
    } imageUpdate:^(TextForgeHTMLImageUpdate *update) {
        appliedUpdateSnapshot = YES;
        weakLabel.attributedText = update.attributedText;
        if (update.didChangeSize && onHeightChanged) {
            onHeightChanged();
        }
    } completion:^(NSAttributedString *finalText, NSError *error) {
        if (!appliedUpdateSnapshot && !error) {
            weakLabel.attributedText = finalText;
        }
        if (completion) { completion(error); }
    }];
}

@end
```

</details>

- HTML 中同一张图片出现多次时，TextForge 只会触发一次 `imageLoader` 请求；单张失败时该位置保留占位，不影响其余内容与链接点击。
- `style.textColor` 等动态颜色会在导入时固化为 CSS 颜色；切换深浅色模式后如需同步更新文章颜色，应取消当前任务并重新导入（见 [8.4](#84-适配动态字号与深浅色外观切换)）。

---

## 7. 进阶排版、自绘装饰与调试

### 7.1 文字环绕避让区域

**解决什么问题：** 个人主页或卡片左上角常放一个 `64×64` 的头像，希望前面几行简介自动避开头像排在右侧，越过头像高度后恢复整行宽度。`exclusionPaths` 负责让出空白区域，头像控件依然由宿主自己作为普通子视图管理。

<img src="images/7.1-exclusion.png" width="420" alt="正文先排在头像右侧，过了头像底部后恢复整行宽度">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureProfileBioCard(label: TextForgeLabel, avatarView: UIImageView, bio: String) {
    label.font = .systemFont(ofSize: 15)
    label.numberOfLines = 0
    label.contentInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)

    // 坐标系原点是扣除 contentInsets 后的内容区左上角：
    // 在左上角留出 64×64 头像 + 右侧 8pt 间距 + 底部 4pt 间距
    label.exclusionPaths = [UIBezierPath(rect: CGRect(x: 0, y: 0, width: 72, height: 68))]
    label.text = bio

    // 头像放在内容区左上角对应位置 (left = 12, top = 10)
    avatarView.frame = CGRect(x: 12, y: 10, width: 64, height: 64)
    if avatarView.superview !== label {
        label.addSubview(avatarView)
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureProfileBioCard(TextForgeLabel *label, UIImageView *avatarView, NSString *bio) {
    label.font = [UIFont systemFontOfSize:15];
    label.numberOfLines = 0;
    label.contentInsets = UIEdgeInsetsMake(10, 12, 10, 12);
    // 原点为扣除 contentInsets 后的内容区左上角
    label.exclusionPaths = @[[UIBezierPath bezierPathWithRect:CGRectMake(0, 0, 72, 68)]];
    label.text = bio;

    avatarView.frame = CGRectMake(12, 10, 64, 64);
    if (avatarView.superview != label) {
        [label addSubview:avatarView];
    }
}
```

</details>

---

### 7.2 离屏预排版与几何查询

**解决什么问题：** 在做搜索结果关键词底色标注、文本精准气泡定位，或者需要在不创建 `TextForgeLabel` 的情况下在数据层精确知道一共几行、某一行在哪、某个点击坐标落在第几个字符上时，可直接构建 `TextForgeLayout` 进行离屏排版与几何查询。

<img src="images/7.2-layout-query.png" width="420" alt="蓝框是每一行的矩形，红线是基线，橙色底是关键词所在的矩形">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureSearchHighlightLabel(
    _ label: TextForgeLabel,
    text: NSAttributedString,
    keyword: String,
    width: CGFloat,
    tapPoint: CGPoint? = nil
) {
    // 1) 离屏容器排版，获得精确尺寸与每一行几何信息
    let container = TextForgeContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
    container.insets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
    container.maximumNumberOfRows = 4
    let layout = TextForgeLayout(container: container, attributedText: text)

    // 2) 直接复用同一份 layout 显示在标签上，并确保顶部对齐使坐标系完全一致
    label.frame = CGRect(origin: label.frame.origin, size: CGSize(width: width, height: layout.textBoundingSize.height))
    label.textVerticalAlignment = .top
    label.textLayout = layout

    // 3) 查出搜索关键词在布局里的矩形（跨行时返回多段），加上橙色圆角高亮层
    let keywordRange = (text.string as NSString).range(of: keyword)
    if keywordRange.location != NSNotFound, keywordRange.length > 0 {
        let path = UIBezierPath()
        for rect in layout.rects(forRange: keywordRange) {
            path.append(UIBezierPath(roundedRect: rect, cornerRadius: 3))
        }
        let highlightLayer = CAShapeLayer()
        highlightLayer.path = path.cgPath
        highlightLayer.fillColor = UIColor.systemOrange.withAlphaComponent(0.3).cgColor
        label.layer.insertSublayer(highlightLayer, at: 0)
    }

    // 4) 若需做命中测试：传入点位置即可反查原文 UTF-16 字符下标（未命中返回 NSNotFound）
    if let tapPoint {
        _ = layout.characterIndex(at: tapPoint)
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureSearchHighlightLabel(
    TextForgeLabel *label,
    NSAttributedString *text,
    NSString *keyword,
    CGFloat width
) {
    TextForgeContainer *container = [[TextForgeContainer alloc] initWithSize:CGSizeMake(width, CGFLOAT_MAX)];
    container.insets = UIEdgeInsetsMake(10, 12, 10, 12);
    container.maximumNumberOfRows = 4;
    TextForgeLayout *layout = [[TextForgeLayout alloc] initWithContainer:container attributedText:text];

    CGRect frame = label.frame;
    frame.size = CGSizeMake(width, layout.textBoundingSize.height);
    label.frame = frame;
    label.textVerticalAlignment = TextForgeVerticalAlignmentTop;
    label.textLayout = layout;

    NSRange keywordRange = [text.string rangeOfString:keyword];
    if (keywordRange.location != NSNotFound && keywordRange.length > 0) {
        UIBezierPath *path = [UIBezierPath bezierPath];
        for (NSValue *rectValue in [layout rectsForRange:keywordRange]) {
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:rectValue.CGRectValue cornerRadius:3]];
        }
        CAShapeLayer *highlightLayer = [CAShapeLayer layer];
        highlightLayer.path = path.CGPath;
        highlightLayer.fillColor = [UIColor.systemOrangeColor colorWithAlphaComponent:0.3].CGColor;
        [label.layer insertSublayer:highlightLayer atIndex:0];
    }
}
```

</details>

- 标签垂直对齐设为 `.top` 后，`layout` 坐标系的 `(0, 0)` 与 `label` 视图左上角完全重合；若需要垂直居中对齐，记得加上居中偏移再叠加子图层。

---

### 7.3 自定义绘制装饰

**解决什么问题：** 系统 `.underlineStyle` 既改不了线宽，也控制不了下划线与文字的距离；而荧光笔标记、波浪线、引用块左竖线等视觉效果又各不相同。`TextForgeDrawing` 会把某段文字在每一行里的精确矩形交给你自己在主线程 `CGContext` 中绘制，并通过 `isFirst` / `isLast` 告诉你哪一段是首行、哪一段是末行。

<img src="images/7.3-drawing.png" width="420" alt="一段跨行的文字刷上黄色荧光笔，另外几个字带两点粗的红色下划线">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureStudyNotesLabel(_ label: TextForgeLabel) {
    let raw = "自绘装饰跟着文字排版：这一段跨行的重点内容刷上了荧光笔，这几个字加了两点粗的下划线。"
    let text = NSMutableAttributedString(string: raw, attributes: [.font: UIFont.systemFont(ofSize: 15)])

    // 1) 自定义跨行荧光笔：只给整段的首端加左圆角、末端加右圆角
    let highlighter = TextForgeDrawing { context, rect, isFirst, isLast in
        var corners: UIRectCorner = []
        if isFirst { corners.formUnion([.topLeft, .bottomLeft]) }
        if isLast { corners.formUnion([.topRight, .bottomRight]) }
        let path = UIBezierPath(
            roundedRect: rect.insetBy(dx: 0, dy: 1),
            byRoundingCorners: corners,
            cornerRadii: CGSize(width: 6, height: 6)
        )
        context.setFillColor(UIColor.systemYellow.withAlphaComponent(0.55).cgColor)
        context.addPath(path.cgPath)
        context.fillPath()
    }
    highlighter.apply(to: text, range: (raw as NSString).range(of: "这一段跨行的重点内容刷上了荧光笔"))

    // 2) 内置可调线宽与偏移的下划线：画在文字底边下方 1 点处，线宽 2 点
    TextForgeDrawing.underline(color: .systemRed, width: 2, offset: 1)
        .apply(to: text, range: (raw as NSString).range(of: "两点粗的下划线"))

    label.numberOfLines = 0
    label.lineSpacing = 4
    label.attributedText = text
    // 末行下划线向下延伸了 offset + width，预留底部内边距防止被控件边界裁掉
    label.contentInsets = UIEdgeInsets(top: 0, left: 0, bottom: 4, right: 0)
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureStudyNotesLabel(TextForgeLabel *label) {
    NSString *raw = @"自绘装饰跟着文字排版：这一段跨行的重点内容刷上了荧光笔，这几个字加了两点粗的下划线。";
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
        initWithString:raw attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15] }];

    TextForgeDrawing *highlighter = [[TextForgeDrawing alloc]
        initWithHandler:^(CGContextRef context, CGRect rect, BOOL isFirst, BOOL isLast) {
            UIRectCorner corners = 0;
            if (isFirst) { corners |= UIRectCornerTopLeft | UIRectCornerBottomLeft; }
            if (isLast) { corners |= UIRectCornerTopRight | UIRectCornerBottomRight; }
            UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, 0, 1)
                                                       byRoundingCorners:corners
                                                             cornerRadii:CGSizeMake(6, 6)];
            CGContextSetFillColorWithColor(context, [UIColor.systemYellowColor colorWithAlphaComponent:0.55].CGColor);
            CGContextAddPath(context, path.CGPath);
            CGContextFillPath(context);
        }];
    [highlighter applyTo:text range:[raw rangeOfString:@"这一段跨行的重点内容刷上了荧光笔"]];

    [[TextForgeDrawing underlineWithColor:UIColor.systemRedColor width:2 offset:1]
        applyTo:text range:[raw rangeOfString:@"两点粗的下划线"]];

    label.numberOfLines = 0;
    label.lineSpacing = 4;
    label.attributedText = text;
    label.contentInsets = UIEdgeInsetsMake(0, 0, 4, 0);
}
```

</details>

- 默认画在文字字形之下、`TextForgeBackground` 之上；设 `drawsAboveText = true` 可改到字形上方（例如删除线或遮罩）。
- 自绘内容如果超出回调传入的 `rect`，把最大超出量写进 `drawing.outset`，保证局部重绘不缺角。
- 含自定义绘制的文本交给后台预排版时，会自动回退主线程执行以保证 `CGContext` 绘制安全。

---

### 7.4 排版调试叠层

**解决什么问题：** 当混排时发现行高、基线对不齐，或者图片槽位偏高偏低时，肉眼很难判断到底是文字框本身偏移还是外层约束问题。打开 `debugOptions` 可以把每一行的真实行框、基线、外接矩形与附件槽位直接画在标签上。

<img src="images/7.4-debug.png" width="420" alt="标签上画出蓝色行框、红色基线、绿色外接矩形和橙色附件槽">

<details>
<summary>Swift</summary>

```swift
@MainActor
func inspectAlignment(on label: TextForgeLabel, onlyBaselineAndSlots: Bool = false) {
    if onlyBaselineAndSlots {
        let custom = TextForgeDebugOptions()
        custom.baselineColor = .systemRed
        custom.attachmentColor = .systemOrange
        label.debugOptions = custom
    } else {
        // 标准配色：蓝=行框、红=基线、绿=外接矩形、橙=附件槽；设 nil 关闭
        label.debugOptions = .standard()
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void InspectAlignment(TextForgeLabel *label, BOOL onlyBaselineAndSlots) {
    if (onlyBaselineAndSlots) {
        TextForgeDebugOptions *custom = [[TextForgeDebugOptions alloc] init];
        custom.baselineColor = UIColor.systemRedColor;
        custom.attachmentColor = UIColor.systemOrangeColor;
        label.debugOptions = custom;
    } else {
        label.debugOptions = [TextForgeDebugOptions standard];
    }
}
```

</details>

---

## 8. 更多实用场景

下面的高频扩展用法不需要额外截图，你可以直接按需抄进项目里。

### 8.1 去掉链接下划线并绑定业务模型

**解决什么问题：** 后台下发的 `NSAttributedString`（或 HTML 导入结果）里常带着系统 `.link` 属性；默认情况下你想保留蓝色去掉下划线，或者在点击 `@用户名` 高亮时直接通过 `userInfo` 拿到用户 ID，而不用再从字符串重新正则解析一次。

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureMentionWithPayload(
    on label: TextForgeLabel,
    userName: String,
    userID: String,
    onOpenUser: @escaping @MainActor (String) -> Void,
    onOpenURL: @escaping @MainActor (URL) -> Void
) {
    // 1) 自定义所有原生 .link 范围的叠加外观（此处保持蓝色，不要下划线；传 [:] 则完全保留文本原样）
    label.linkTextAttributes = [.foregroundColor: UIColor.systemBlue]

    let raw = "回复 @\(userName)：详情见 https://example.com"
    let text = NSMutableAttributedString(string: raw, attributes: [.font: UIFont.systemFont(ofSize: 15)])

    // 2) 通过 userInfo 把业务模型 ID 绑在 TextForgeHighlight 上
    let mention = TextForgeHighlight(color: .systemTeal, backgroundColor: UIColor.systemTeal.withAlphaComponent(0.15))
    mention.userInfo = ["userID": userID]
    mention.apply(to: text, range: (raw as NSString).range(of: "@\(userName)"))

    if let url = URL(string: "https://example.com") {
        text.addAttribute(.link, value: url, range: (raw as NSString).range(of: "https://example.com"))
    }

    // 3) 统一在 highlightTapAction 里按 userInfo / .link 分流路由
    label.highlightTapAction = { _, attributed, range, _ in
        if let highlight = TextForgeHighlight.highlight(in: attributed, at: range.location),
           let id = highlight.userInfo?["userID"] as? String {
            onOpenUser(id)
        } else if let url = attributed.attribute(.link, at: range.location, effectiveRange: nil) as? URL {
            onOpenURL(url)
        }
    }
    label.attributedText = text
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureMentionWithPayload(
    TextForgeLabel *label,
    NSString *userName,
    NSString *userID,
    void (^onOpenUser)(NSString *),
    void (^onOpenURL)(NSURL *)
) {
    label.linkTextAttributes = @{ NSForegroundColorAttributeName: UIColor.systemBlueColor };

    NSString *mentionText = [NSString stringWithFormat:@"@%@", userName];
    NSString *raw = [NSString stringWithFormat:@"回复 %@：详情见 https://example.com", mentionText];
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
        initWithString:raw attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15] }];

    TextForgeHighlight *mention = [[TextForgeHighlight alloc]
        initWithColor:UIColor.systemTealColor
      backgroundColor:[UIColor.systemTealColor colorWithAlphaComponent:0.15]];
    mention.userInfo = @{ @"userID": userID };
    [mention applyTo:text range:[raw rangeOfString:mentionText]];

    NSURL *url = [NSURL URLWithString:@"https://example.com"];
    if (url) {
        [text addAttribute:NSLinkAttributeName value:url range:[raw rangeOfString:@"https://example.com"]];
    }

    label.highlightTapAction = ^(UIView *view, NSAttributedString *attributed, NSRange range, CGRect rect) {
        TextForgeHighlight *highlight = [TextForgeHighlight highlightIn:attributed at:range.location];
        NSString *targetID = highlight.userInfo[@"userID"];
        if ([targetID isKindOfClass:NSString.class]) {
            if (onOpenUser) { onOpenUser(targetID); }
            return;
        }
        id link = [attributed attribute:NSLinkAttributeName atIndex:range.location effectiveRange:NULL];
        if ([link isKindOfClass:NSURL.class] && onOpenURL) {
            onOpenURL(link);
        }
    };
    label.attributedText = text;
}
```

</details>

---

### 8.2 仅长按复制整段并与菜单显隐联动

**解决什么问题：** 聊天消息气泡或短评通常不需要复杂的多词拖选手柄，只要长按弹出系统「拷贝」并把整段原文（哪怕当前折叠截断了）复制到剪贴板，同时在菜单弹出期间给气泡加一层高亮反馈。

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureWholeCopyBubble(_ label: TextForgeLabel, message: String) {
    label.font = .systemFont(ofSize: 15)
    label.numberOfLines = 3
    label.text = message

    // 只开 allowsCopy（不开启 isSelectable）：长按直接弹系统复制菜单，拷贝完整原文（含被省略号隐藏的部分）
    label.allowsCopy = true
    label.backgroundColor = .secondarySystemBackground
    label.copyMenuVisibilityHandler = { [weak label] isVisible in
        label?.backgroundColor = isVisible ? .systemGray4 : .secondarySystemBackground
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureWholeCopyBubble(TextForgeLabel *label, NSString *message) {
    label.font = [UIFont systemFontOfSize:15];
    label.numberOfLines = 3;
    label.text = message;

    label.allowsCopy = YES;
    label.backgroundColor = UIColor.secondarySystemBackgroundColor;
    __weak TextForgeLabel *weakLabel = label;
    label.copyMenuVisibilityHandler = ^(BOOL isVisible) {
        weakLabel.backgroundColor = isVisible ? UIColor.systemGray4Color : UIColor.secondarySystemBackgroundColor;
    };
}
```

</details>

---

### 8.3 脱离控件在数据层生成带间距的富文本

**解决什么问题：** 在把数据交给 `TextForgeListItem` 做离屏计算、或者想把同样的一段富文本既交给列表又交给弹窗展示时，可以直接用 `TextForgeTypography.styledText` 批量补齐字距、行距和段距，同时保留文本里原本的 `TextForgeBackground` 留白边距。

<details>
<summary>Swift</summary>

```swift
func makeStyledArticleSummary(_ rawBody: NSAttributedString) -> NSAttributedString {
    // 传入 nil 表示保留原有该项属性；传入 0 表示显式清零；数值单位为点
    TextForgeTypography.styledText(
        rawBody,
        characterSpacing: 0.4,
        lineSpacing: 5,
        paragraphSpacing: 8
    )
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static NSAttributedString *MakeStyledArticleSummary(NSAttributedString *rawBody) {
    return [TextForgeTypography styledText:rawBody
                          characterSpacing:@0.4
                               lineSpacing:@5
                          paragraphSpacing:@8];
}
```

</details>

---

### 8.4 适配动态字号与深浅色外观切换

**解决什么问题：** 纯文本标签使用 `UIFont.preferredFont(forTextStyle:)` 且设 `adjustsFontForContentSizeCategory = true` 时会自动跟随系统字号变化；但一旦文本是多段不同字体拼出的 `attributedText`，或者是由 `TextForgeHTML` 导入的 CSS 富文本，动态字号和深浅色切换后都需要按新的 `traitCollection` 重建内容。

<details>
<summary>Swift</summary>

```swift
@MainActor
final class AdaptiveHeaderView: UIView {
    let titleLabel = TextForgeLabel()
    private var rawTitle = ""

    func update(title: String) {
        rawTitle = title
        rebuildAttributedTitle()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard let previousTraitCollection else { return }
        if previousTraitCollection.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory
            || previousTraitCollection.hasDifferentColorAppearance(comparedTo: traitCollection) {
            rebuildAttributedTitle()
        }
    }

    private func rebuildAttributedTitle() {
        let font = UIFont.preferredFont(forTextStyle: .headline, compatibleWith: traitCollection)
        titleLabel.attributedText = NSAttributedString(
            string: rawTitle,
            attributes: [.font: font, .foregroundColor: UIColor.label]
        )
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface AdaptiveHeaderView : UIView
@property (nonatomic, strong, readonly) TextForgeLabel *titleLabel;
- (void)updateWithTitle:(NSString *)title;
@end

@implementation AdaptiveHeaderView {
    NSString *_rawTitle;
}

- (void)updateWithTitle:(NSString *)title {
    _rawTitle = [title copy];
    [self rebuildAttributedTitle];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (!previousTraitCollection) { return; }
    if (![previousTraitCollection.preferredContentSizeCategory isEqualToString:self.traitCollection.preferredContentSizeCategory]
        || [previousTraitCollection hasDifferentColorAppearanceComparedToTraitCollection:self.traitCollection]) {
        [self rebuildAttributedTitle];
    }
}

- (void)rebuildAttributedTitle {
    UIFont *font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline compatibleWithTraitCollection:self.traitCollection];
    self.titleLabel.attributedText = [[NSAttributedString alloc]
        initWithString:_rawTitle ?: @""
            attributes:@{
                NSFontAttributeName: font,
                NSForegroundColorAttributeName: UIColor.labelColor,
            }];
}

@end
```

</details>

---

### 8.5 全局开启排版调试叠层

**解决什么问题：** 排查整个列表页面里多个标签的基线对齐问题时，逐个修改每个 Cell 的 `debugOptions` 太繁琐；在 App 启动或 Debug 开关里设置 `TextForgeDebugOptions.shared`，之后创建或重新赋值的标签都会自动画上调试线。

<details>
<summary>Swift</summary>

```swift
@MainActor
func toggleGlobalLayoutDebug(enabled: Bool) {
    TextForgeDebugOptions.shared = enabled ? .standard() : nil
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ToggleGlobalLayoutDebug(BOOL enabled) {
    TextForgeDebugOptions.shared = enabled ? [TextForgeDebugOptions standard] : nil;
}
```

</details>

- `shared` 只对之后新建或重新赋值的标签生效；屏幕上已经显示出来的旧标签重新赋一次 `attributedText` 或 `text` 即可看到调试叠层。
