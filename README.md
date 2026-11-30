# TextForge

**iOS 富文本标签与输入框** · UIKit · iOS 15+ · Swift / Objective-C

TextForge 最初是为了替换项目里的 `YYLabel` 和 `YYTextView`。随着 iOS 更新，我们希望保留 [YYText](https://github.com/ibireme/YYText) 灵活的图文排版，也让普通文字的显示和键盘输入尽量沿用系统行为。

需要在昵称旁放一枚徽章，或在长评论末尾加上「展开全文」，用 `TextForgeLabel`；需要一个能给话题上色、随内容长高的评论框，用 `TextForgeTextView`。

[试用示例](docs/recipes.md) · [安装](#安装) · [查功能](#功能速查) · [设计参考](#设计参考与致谢)

[![TextForgeLabel 预览：行内标签与展开全文](docs/art/label-preview.svg)](#41-截断与展开)
[![TextForgeTextView 预览：话题高亮与输入计数](docs/art/input-preview.svg)](#71-占位与就地高亮)

## 先试一个页面

- **[滚动信息流](docs/recipes.md#1-信息流滚动复用与展开)**：同一份排版结果既能算行高，也能交给 Cell 显示。点开一条长评论，再滚走滚回来，展开状态还在。
- **[图文文章](docs/recipes.md#2-html-文章配图与取消)**：正文先显示，配图陆续填进来。一张图没加载成功，不影响读者点链接或复制其他段落。
- **[评论输入栏](docs/recipes.md#3-评论输入栏随内容增高)**：给 `#话题#` 上色不挪光标，拼音选好字再计数。多写几行，输入框会自己长高。

<a name="swift-package-manager-spm-安装与配置"></a>

## 安装

在 Xcode 里选 **File → Add Package Dependencies…**，输入仓库地址：

```text
https://github.com/HobaoKing/TextForge.git
```

选 **Exact Version → 1.0.8**，把 `TextForge` 加到你的 target。Swift 用 `import TextForge`，Objective-C 用 `@import TextForge;`。

<details>
<summary>在 Package.swift 中声明依赖，或使用本地源码</summary>

在 Xcode 中想跟随补丁更新，可选 **Up to Next Minor Version**；调试本地源码时，用 **Add Local…** 添加仓库目录。如果你的模块本身是 Swift Package，用下面的声明：

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MyFeature",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "MyFeature", targets: ["MyFeature"])
    ],
    dependencies: [
        // 精确锁定版本：
        .package(url: "https://github.com/HobaoKing/TextForge.git", exact: "1.0.8")
        // 或跟随同一主版本内的次版本兼容更新：
        // .package(url: "https://github.com/HobaoKing/TextForge.git", from: "1.0.8")
        // 或本地联调：
        // .package(path: "../TextForge")
    ],
    targets: [
        .target(
            name: "MyFeature",
            dependencies: [
                .product(name: "TextForge", package: "TextForge")
            ]
        )
    ]
)
```

WebKit 和 libxml2 由 SwiftPM 链接，不必手动添加。Objective-C 找不到模块时，请检查 target 的 **Enable Modules (C and Objective-C)** 是否开启，并保留 Swift 生成的 Objective-C 头文件。

</details>

## 功能速查

选一个主题看效果图，代码只展开你用的语言。示例里的 UIKit 控件都在主线程创建和更新。

<details>
<summary><strong>1 · 标签排版</strong> — 内边距、行高、缩字和基线</summary>

## 1. 替换 UILabel

[1.1 间距](#11-内边距与间距) · [1.2 固定行高](#12-固定行高) · [1.3 自动缩字](#13-自动缩字) · [1.4 与 UILabel 对照](#14-与-uilabel-的一致性)

给一段正文留点内边距，或让两段文字之间多一点空白，直接在 `TextForgeLabel` 上设置就可以。字体、颜色和对齐方式，仍按 `UILabel` 的用法设置。

### 1.1 内边距与间距

直接在标签上设置内边距和字距、行距、段距，纯文本和富文本都生效，不用手拼 `NSParagraphStyle`。

<img src="docs/images/1.1-spacing.png" width="375" alt="左边是系统 UILabel，右边是设置了内边距、字距、行距和段距的 TextForgeLabel">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeSpacedLabel() -> TextForgeLabel {
    let label = TextForgeLabel()
    label.font = .systemFont(ofSize: 15)
    label.numberOfLines = 0
    label.contentInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
    label.characterSpacing = 0.5
    label.lineSpacing = 6
    label.paragraphSpacing = 10
    label.text = "第一段比较长，折行后能看到行距。\n第二段和上一段之间多出段距。"
    return label
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static TextForgeLabel *MakeSpacedLabel(void) {
    TextForgeLabel *label = [[TextForgeLabel alloc] init];
    label.font = [UIFont systemFontOfSize:15];
    label.numberOfLines = 0;
    label.contentInsets = UIEdgeInsetsMake(12, 16, 12, 16);
    label.characterSpacing = 0.5;
    label.lineSpacing = 6;
    label.paragraphSpacing = 10;
    label.text = @"第一段比较长，折行后能看到行距。\n第二段和上一段之间多出段距。";
    return label;
}
```

</details>

- `contentInsets` 计入 `intrinsicContentSize` 和 `sizeThatFits(_:)`，`textContainerInset` 是它的别名。
- 三个间距设为 0 时沿用富文本自己的段落样式。
- 不经过标签也能得到同样的间距：`TextForgeTypography.styledText(_:characterSpacing:lineSpacing:paragraphSpacing:)` 返回带间距的 `NSAttributedString`。

### 1.2 固定行高

大图标或大字号会把所在行撑高。想让每行等高，用 `fixedLineHeight`；想让**整段文字**贴着标签顶部、居中或贴底，用 `textVerticalAlignment`。这是两个独立设置。

<img src="docs/images/1.2-fixed-line-height.png" width="375" alt="上半部分对照自然行高与固定行高，下半部分展示整段文字顶对齐、居中和底对齐">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeFixedLineHeightLabel(badge: UIImage, alignment: TextForgeVerticalAlignment = .center) -> TextForgeLabel {
    let font = UIFont.systemFont(ofSize: 15)
    let text = NSMutableAttributedString(string: "第一行文字\n第二行 ", attributes: [.font: font])
    text.append(TextForgeAttachment.image(badge, size: CGSize(width: 34, height: 24), font: font, alignment: .center))
    text.append(NSAttributedString(string: " 图标\n第三行文字", attributes: [.font: font]))

    let label = TextForgeLabel()
    label.numberOfLines = 0
    label.fixedLineHeight = 26   // 每行都是 26 点；设回 0 恢复自然行高
    label.textVerticalAlignment = alignment   // .top / .center / .bottom
    label.attributedText = text
    return label
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static TextForgeLabel *MakeFixedLineHeightLabel(UIImage *badge, TextForgeVerticalAlignment alignment) {
    UIFont *font = [UIFont systemFontOfSize:15];
    NSDictionary *attributes = @{ NSFontAttributeName: font };
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:@"第一行文字\n第二行 " attributes:attributes];
    [text appendAttributedString:[TextForgeAttachment image:badge size:CGSizeMake(34, 24) font:font
                                                  alignment:TextForgeVerticalAlignmentCenter]];
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:@" 图标\n第三行文字" attributes:attributes]];

    TextForgeLabel *label = [[TextForgeLabel alloc] init];
    label.numberOfLines = 0;
    label.fixedLineHeight = 26;   // 每行都是 26 点；设回 0 恢复自然行高
    label.textVerticalAlignment = alignment;
    label.attributedText = text;
    return label;
}
```

</details>

- 标签**比内容更高**时，才看得出顶对齐和底对齐的区别。动态字号变大时，行高和附件也要留出空间，避免裁字。
- 直接用 `TextForgeContainer` 排版时也可以设置 `fixedLineHeight`；总高度包含上下内边距。

### 1.3 自动缩字

文字放不下时等比缩小字号，单行和多行都生效。

<img src="docs/images/1.3-shrink.png" width="375" alt="未开启时末尾截断；开启后单行和两行的标题都缩小到完整显示">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeShrinkingTitleLabel() -> TextForgeLabel {
    let label = TextForgeLabel()
    label.font = .boldSystemFont(ofSize: 18)
    label.numberOfLines = 1   // 多行同样生效：限定的行数或高度内放不下全文时等比缩小
    label.adjustsFontSizeToFitWidth = true
    label.minimumScaleFactor = 0.55
    label.text = "很长的标题会自动缩小字号，完整显示在同一行里"
    return label
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static TextForgeLabel *MakeShrinkingTitleLabel(void) {
    TextForgeLabel *label = [[TextForgeLabel alloc] init];
    label.font = [UIFont boldSystemFontOfSize:18];
    label.numberOfLines = 1;   // 多行同样生效：限定的行数或高度内放不下全文时等比缩小
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 0.55;
    label.text = @"很长的标题会自动缩小字号，完整显示在同一行里";
    return label;
}
```

</details>

- 缩到 `minimumScaleFactor` 仍放不下时停在该比例并截断。
- 多行缩字（`1.0.8` 起）只发生在按实际边界绘制时，`sizeThatFits(_:)` 和 `intrinsicContentSize` 返回未缩小的尺寸，与 `UILabel` 相同。

### 1.4 与 UILabel 的一致性

普通文字沿用 `UILabel`。需要点击、选区或行间距时，TextForge 会改用自己的排版。下面对照两个常见场景：大小不同的价格和说明沿基线对齐；同一段大号中文标题，加点击回调后仍然等高。

<img src="docs/images/1.4-uilabel-parity.png" width="375" alt="系统标签与带高亮的 TextForgeLabel 首行基线对齐；24 点中文标题加点击回调前后等高">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makePriceRow() -> UIStackView {
    let price = UILabel()
    price.font = .boldSystemFont(ofSize: 28)
    price.text = "¥128"

    let detail = TextForgeLabel()
    detail.font = .systemFont(ofSize: 13)
    detail.textColor = .secondaryLabel
    let raw = "已优惠 ¥20 查看明细"
    let text = NSMutableAttributedString(string: raw)
    TextForgeHighlight(color: .systemBlue, backgroundColor: nil)
        .apply(to: text, range: (raw as NSString).range(of: "查看明细"))
    detail.attributedText = text   // 带高亮，改用 TextForge 自己的排版
    detail.highlightTapAction = { _, _, _, _ in print("查看明细") }

    let row = UIStackView(arrangedSubviews: [price, detail])
    row.alignment = .firstBaseline   // 与系统标签按首行基线对齐
    row.spacing = 8
    return row
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static UIStackView *MakePriceRow(void) {
    UILabel *price = [[UILabel alloc] init];
    price.font = [UIFont boldSystemFontOfSize:28];
    price.text = @"¥128";

    TextForgeLabel *detail = [[TextForgeLabel alloc] init];
    detail.font = [UIFont systemFontOfSize:13];
    detail.textColor = UIColor.secondaryLabelColor;
    NSString *raw = @"已优惠 ¥20 查看明细";
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:raw];
    TextForgeHighlight *highlight = [[TextForgeHighlight alloc] initWithColor:UIColor.systemBlueColor backgroundColor:nil];
    [highlight applyTo:text range:[raw rangeOfString:@"查看明细"]];
    detail.attributedText = text;   // 带高亮，改用 TextForge 自己的排版
    detail.highlightTapAction = ^(UIView *view, NSAttributedString *attributedText, NSRange range, CGRect rect) {
        NSLog(@"查看明细");
    };

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[price, detail]];
    row.alignment = UIStackViewAlignmentFirstBaseline;   // 与系统标签按首行基线对齐
    row.spacing = 8;
    return row;
}
```

</details>

**从 1.0.8 起**

- **行高**：图中的 24 点系统字体纯中文标题，在两条路径上测得等高；段落样式里的行高设置仍然生效。其他字体、语言和内容可能排出不同的高度，下面列了几个常见例子。
- **基线**：`firstBaselineAnchor`、`lastBaselineAnchor` 和基线对齐的 `UIStackView` 与系统路径一致，`contentInsets`、`fixedLineHeight` 计入其中。
- **行数**：`.byCharWrapping` 遵守 `numberOfLines`；以换行符结尾的文本在行数用完时不多占一个空行。

**哪些情况不会和 `UILabel` 完全一样？**

- **中文标点密集**：系统会挤压行尾标点，自定义排版不会。同一列表里要稳定比较尺寸，可以让所有同类标签使用同一种排版路径。
- **自行传入 `textLayout`**：基线锚点落在标签顶边。需要精确对齐时，用布局中每行的 `baseline`。
- **多行标签有上下不等的内边距或标签级段距**：可能偏移基线。优先使用对称内边距，把段距写到富文本的段落样式里。
- **泰文、天城文、阿拉伯文**：自定义排版的行可能更高。不要为追求等高而把文字裁掉。

支持动态字号时，用 `UIFont.preferredFont(forTextStyle:)`（Objective-C：`preferredFontForTextStyle:`）。若富文本的每个字有自己的字体，字号变化时重新生成富文本，并刷新测高或缓存；只设置标签的 `adjustsFontForContentSizeCategory` 不会替换这些字体。

</details>

<details>
<summary><strong>2 · 行内图文</strong> — 图片、按钮和圆角标签</summary>

## 2. 图文混排与行内标签

[2.1 图片](#21-图片附件) · [2.2 按钮](#22-视图附件) · [2.3 复制与朗读](#23-附件的复制与朗读文本) · [2.4 圆角标签](#24-行内圆角标签)

### 2.1 图片附件

图里是同一张长方形图片，放进相同大小的方框。可以保留比例、裁掉超出的部分，也可以拉伸填满。方框随文字换行，垂直位置按字体对齐。

<img src="docs/images/2.1-image-attachment.png" width="375" alt="一张 48×24 的图片按四种内容模式放进 28×28 的槽">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeImageAttachmentText(icon: UIImage, font: UIFont) -> NSAttributedString {
    let modes: [(String, UIView.ContentMode)] = [
        ("center", .center), ("scaleAspectFit", .scaleAspectFit),
        ("scaleAspectFill", .scaleAspectFill), ("scaleToFill", .scaleToFill),
    ]
    let text = NSMutableAttributedString()
    for (index, (name, mode)) in modes.enumerated() {
        // 图片按内容模式画进 28×28 的槽，超出的部分裁掉；槽与文字垂直居中对齐
        text.append(TextForgeAttachment.image(
            icon, contentMode: mode, size: CGSize(width: 28, height: 28), font: font, alignment: .center
        ))
        text.append(NSAttributedString(string: " " + name + (index < modes.count - 1 ? "\n" : ""), attributes: [.font: font]))
    }
    return text
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static NSAttributedString *MakeImageAttachmentText(UIImage *icon, UIFont *font) {
    NSArray<NSString *> *names = @[@"center", @"scaleAspectFit", @"scaleAspectFill", @"scaleToFill"];
    UIViewContentMode modes[] = { UIViewContentModeCenter, UIViewContentModeScaleAspectFit,
                                  UIViewContentModeScaleAspectFill, UIViewContentModeScaleToFill };
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
    for (NSUInteger index = 0; index < names.count; index++) {
        // 图片按内容模式画进 28×28 的槽，超出的部分裁掉；槽与文字垂直居中对齐
        [text appendAttributedString:[TextForgeAttachment image:icon contentMode:modes[index] size:CGSizeMake(28, 28)
                                                           font:font alignment:TextForgeVerticalAlignmentCenter]];
        NSString *suffix = index < names.count - 1 ? @"\n" : @"";
        NSString *label = [NSString stringWithFormat:@" %@%@", names[index], suffix];
        [text appendAttributedString:[[NSAttributedString alloc] initWithString:label attributes:@{ NSFontAttributeName: font }]];
    }
    return text;
}
```

</details>

- `alignment` 可取 `.top`、`.center`、`.bottom`，分别与字体的顶部、中线、底部对齐。
- 四种之外的内容模式按 `.center` 处理。不传 `contentMode` 的 `image(_:size:font:alignment:)` 等同于 `.center`。

### 2.2 视图附件

图里的「关注」是一个真正的 `UIButton`，不是画出来的按钮。把它作为附件插入正文，文字换行时按钮也跟着移动，点击仍用平常的按钮回调。

<img src="docs/images/2.2-view-attachment.png" width="375" alt="文字中间是一个关注按钮，后面跟着 NEW 徽章">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeViewAttachmentText(followButton: UIButton, font: UIFont) -> NSAttributedString {
    let text = NSMutableAttributedString(string: "推荐作者 ", attributes: [.font: font])
    // 已有的视图：随标签挂载到对应位置
    text.append(TextForgeAttachment.view(followButton, size: CGSize(width: 58, height: 24), font: font, alignment: .center))
    text.append(NSAttributedString(string: " 新作品 ", attributes: [.font: font]))
    // 惰性创建：附件进入标签可见区域时才调用 provider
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
    return text
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static NSAttributedString *MakeViewAttachmentText(UIButton *followButton, UIFont *font) {
    NSDictionary *attributes = @{ NSFontAttributeName: font };
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:@"推荐作者 " attributes:attributes];
    // 已有的视图：随标签挂载到对应位置
    [text appendAttributedString:[TextForgeAttachment view:followButton size:CGSizeMake(58, 24) font:font
                                                 alignment:TextForgeVerticalAlignmentCenter]];
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:@" 新作品 " attributes:attributes]];
    // 惰性创建：附件进入标签可见区域时才调用 provider
    [text appendAttributedString:[TextForgeAttachment viewWithSize:CGSizeMake(40, 18) font:font
                                                         alignment:TextForgeVerticalAlignmentCenter provider:^UIView *{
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
    return text;
}
```

</details>

- 给 `followButton` 像普通按钮一样添加点击动作。多个标签不能共享一个按钮实例；可以共享创建按钮的代码。
- 用 `provider` 时，第一次滚到可见区域才创建视图。滚出视口会卸载，滚回来会挂上已创建的视图。可在[信息流](docs/recipes.md#1-信息流滚动复用与展开)里点第三条的「详情」。
- 含视图附件的文本交给后台预排版时，会退回主线程排版。

### 2.3 附件的复制与朗读文本

附件在字符串里只是一个占位符。给它配上替代文字后，用户复制得到的是这段文字，VoiceOver 朗读的也是它。

<img src="docs/images/2.3-attachment-text.png" width="375" alt="带认证徽章的标题，下面是复制和朗读时实际得到的文字">

<details>
<summary>Swift</summary>

```swift
@MainActor
func makeBadgeText(icon: UIImage, font: UIFont) -> NSAttributedString {
    let image = TextForgeAttachment.image(
        icon, contentMode: .scaleAspectFit, size: CGSize(width: 18, height: 18), font: font, alignment: .center
    )
    let text = NSMutableAttributedString()
    text.append(TextForgeAttachment.withTextAlternatives(image, copyText: "[官方认证]", accessibilityText: "官方认证徽章"))
    text.append(NSAttributedString(string: " 产品发布公告", attributes: [.font: font]))
    return text
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static NSAttributedString *MakeBadgeText(UIImage *icon, UIFont *font) {
    NSAttributedString *image = [TextForgeAttachment image:icon contentMode:UIViewContentModeScaleAspectFit
                                                      size:CGSizeMake(18, 18) font:font
                                                 alignment:TextForgeVerticalAlignmentCenter];
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc] init];
    [text appendAttributedString:[TextForgeAttachment attachmentString:image copyText:@"[官方认证]"
                                                     accessibilityText:@"官方认证徽章"]];
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:@" 产品发布公告"
                                                                 attributes:@{ NSFontAttributeName: font }]];
    return text;
}
```

</details>

- 标签的复制和朗读会采用替代文字。输入框在选区含替代文案时接管纯文本复制，其余情况沿用系统行为（含安全输入）。
- `accessibilityText` 是 `nil` 时先用 `copyText`；空串表示不朗读。HTML 图片还能回退到 `alt`。都没有时，从导出的纯文本中略去该附件。
- 需要自己取文本时用 `TextForgeAttachment.copyText(for:)` 和 `accessibilityText(for:)`，图里下面两行就是它们的返回值。

### 2.4 行内圆角标签

给一段文字加圆角底色或描边，做成「置顶」「精选」这样的行内标签。不往字符串里加空格，字符下标不变。

<img src="docs/images/2.4-pill.png" width="375" alt="置顶两个字带蓝色描边和底色，后面一个希伯来文单词带紫色底色">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configurePillLabel(_ label: TextForgeLabel) {
    let text = NSMutableAttributedString(
        string: "置顶精选 ABC אבגד DEF", attributes: [.font: UIFont.systemFont(ofSize: 15)]
    )
    let pill = TextForgeBackground(fillColor: UIColor.systemBlue.withAlphaComponent(0.12), cornerRadius: 5)
    pill.strokeColor = .systemBlue
    pill.strokeWidth = 1
    pill.insets = UIEdgeInsets(top: -1, left: -5, bottom: -1, right: -5)   // 负值向外扩
    // horizontalMargin 给标签两侧留出间距，不往字符串里加空格，下标不变
    pill.apply(to: text, range: NSRange(location: 0, length: 2), horizontalMargin: 6)

    let word = TextForgeBackground(fillColor: UIColor.systemPurple.withAlphaComponent(0.15), cornerRadius: 4)
    word.insets = UIEdgeInsets(top: -1, left: -4, bottom: -1, right: -4)
    word.apply(to: text, range: NSRange(location: 9, length: 4), horizontalMargin: 4)   // 从右到左的希伯来文

    label.attributedText = text
    // 行首的标签向左扩出 5 点，给控件留出内边距，否则会被控件边界裁掉
    label.contentInsets = UIEdgeInsets(top: 2, left: 6, bottom: 2, right: 6)
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigurePillLabel(TextForgeLabel *label) {
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
        initWithString:@"置顶精选 ABC אבגד DEF" attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15] }];
    TextForgeBackground *pill = [[TextForgeBackground alloc]
        initWithFillColor:[UIColor.systemBlueColor colorWithAlphaComponent:0.12] cornerRadius:5];
    pill.strokeColor = UIColor.systemBlueColor;
    pill.strokeWidth = 1;
    pill.insets = UIEdgeInsetsMake(-1, -5, -1, -5);   // 负值向外扩
    // horizontalMargin 给标签两侧留出间距，不往字符串里加空格，下标不变
    [pill applyTo:text range:NSMakeRange(0, 2) horizontalMargin:6];

    TextForgeBackground *word = [[TextForgeBackground alloc]
        initWithFillColor:[UIColor.systemPurpleColor colorWithAlphaComponent:0.15] cornerRadius:4];
    word.insets = UIEdgeInsetsMake(-1, -4, -1, -4);
    [word applyTo:text range:NSMakeRange(9, 4) horizontalMargin:4];   // 从右到左的希伯来文

    label.attributedText = text;
    // 行首的标签向左扩出 5 点，给控件留出内边距，否则会被控件边界裁掉
    label.contentInsets = UIEdgeInsetsMake(2, 6, 2, 6);
}
```

</details>

- `insets` 是底色相对文字矩形的边距，负值向外扩、正值向内收。
- 描边需要同时设置 `strokeColor` 和大于 0 的 `strokeWidth`。
- 范围跨行时每行各画一段。

</details>

<details>
<summary><strong>3 · 交互与选区</strong> — 短链接、拖选和复制</summary>

## 3. 交互与选区

[3.1 高亮点击](#31-高亮点击与热区) · [3.2 选区与复制](#32-选区与复制)

### 3.1 高亮点击与热区

比如「请阅读《用户协议》后继续」，只让《用户协议》几个字响应点击。短链接不好点时，可以把热区向外扩，不必给文字旁边补空格。

<img src="docs/images/3.1-highlight.png" width="375" alt="上面是常态，虚线框内都算点中；下面是按住时高亮带底色并变色">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureAgreementLabel(_ label: TextForgeLabel) {
    let raw = "请阅读《用户协议》后继续"
    let text = NSMutableAttributedString(string: raw, attributes: [.font: UIFont.systemFont(ofSize: 15)])

    let highlight = TextForgeHighlight(color: .systemBlue, backgroundColor: UIColor.systemBlue.withAlphaComponent(0.18))
    highlight.highlightedTextColor = .systemIndigo   // 按住时的文字颜色
    highlight.cornerRadius = 5
    highlight.backgroundInsets = UIEdgeInsets(top: -2, left: -3, bottom: -2, right: -3)
    highlight.tapAction = { _, text, range, _ in
        print("点击：", text.attributedSubstring(from: range).string)
    }
    highlight.apply(to: text, range: (raw as NSString).range(of: "《用户协议》"))

    label.attributedText = text
    label.highlightTouchExtensionRadius = 10   // 高亮四周 10 点以内都算点中
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureAgreementLabel(TextForgeLabel *label) {
    NSString *raw = @"请阅读《用户协议》后继续";
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
        initWithString:raw attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15] }];

    TextForgeHighlight *highlight = [[TextForgeHighlight alloc]
        initWithColor:UIColor.systemBlueColor backgroundColor:[UIColor.systemBlueColor colorWithAlphaComponent:0.18]];
    highlight.highlightedTextColor = UIColor.systemIndigoColor;   // 按住时的文字颜色
    highlight.cornerRadius = 5;
    highlight.backgroundInsets = UIEdgeInsetsMake(-2, -3, -2, -3);
    highlight.tapAction = ^(UIView *view, NSAttributedString *attributedText, NSRange range, CGRect rect) {
        NSLog(@"点击：%@", [attributedText attributedSubstringFromRange:range].string);
    };
    [highlight applyTo:text range:[raw rangeOfString:@"《用户协议》"]];

    label.attributedText = text;
    label.highlightTouchExtensionRadius = 10;   // 高亮四周 10 点以内都算点中
}
```

</details>

- 回调拿到标签、富文本、命中的 UTF-16 范围和标签内的矩形。点到截断标记时，返回的是**标记**的内容和范围。
- 局部点击用 `tapAction`，长按用 `longPressAction`。没配局部回调时，才用标签的 `highlightTapAction` / `highlightLongPressAction`。整段文字的点击回调可以与局部点击回调同时触发，不要绑两次相同的动作。
- `.link` 也可以命中，标签却不会自己打开网址。看 [6.1](#61-html-片段) 怎样把链接交给宿主处理。可见且能点击的链接会进入 VoiceOver 的「链接」转子。

### 3.2 选区与复制

长按正文按词选中，拖动两端的手柄调整范围，松手后弹出系统菜单。菜单里可以加自己的操作。

<img src="docs/images/3.2-selection.png" width="375" alt="一段文字中间几个字被选中，两端带手柄">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureSelectableLabel(_ label: TextForgeLabel) {
    label.font = .systemFont(ofSize: 15)
    label.numberOfLines = 0
    label.text = "长按正文按词选中，拖动两端的手柄调整范围，松手后弹出系统菜单。"
    label.isSelectable = true
    // 菜单里接在"拷贝""全选"之后的自定义项，iOS 16 起显示
    label.selectionActions = [
        TextForgeSelectionAction(title: "引用") { label, text, _ in
            print("引用：", text)
            label.clearSelection()
        },
    ]
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureSelectableLabel(TextForgeLabel *label) {
    label.font = [UIFont systemFontOfSize:15];
    label.numberOfLines = 0;
    label.text = @"长按正文按词选中，拖动两端的手柄调整范围，松手后弹出系统菜单。";
    label.isSelectable = YES;
    // 菜单里接在"拷贝""全选"之后的自定义项，iOS 16 起显示
    label.selectionActions = @[
        [[TextForgeSelectionAction alloc] initWithTitle:@"引用" handler:^(TextForgeLabel *source, NSString *text, NSRange range) {
            NSLog(@"引用：%@", text);
            [source clearSelection];
        }],
    ];
}
```

</details>

- 用代码选择：标签有了尺寸之后调用 `selectText(in:)` 或 `selectWord(at:)`，图里的选区就是这样建立的。`selectedRange`、`selectedText` 读取当前选区，`clearSelection()` 清除。
- **复制整段**：只开 `allowsCopy`，长按复制原文，连已截断的正文也保留。`copyMenuVisibilityHandler` 可观察菜单显示和收起。
- **复制一部分**：开 `isSelectable`，拖手柄选可见文字；附件替换为 [2.3 的文案](#23-附件的复制与朗读文本)。中间截断时选区不能跨过省略号。
- iOS 15 有系统复制菜单；自定义「引用」从 iOS 16 起出现。图中只展示手柄，在[文章页](docs/recipes.md#2-html-文章配图与取消)可长按试菜单。
- 有选区时点到标签以外的地方会清除选区。标签外有按钮要读取 `selectedText` 时设 `clearsSelectionOnOutsideTap = false`。
- 换文、改变尺寸或离开窗口时选区自动清除。全选、`selectionActions` 和点外清除从 `1.0.8` 起提供。

</details>

<details>
<summary><strong>4 · 复杂排版</strong> — 展开全文、文字环绕和位置查询</summary>

## 4. 复杂排版

[4.1 展开全文](#41-截断与展开) · [4.2 文字环绕](#42-文字环绕) · [4.3 查询位置](#43-预排版与几何查询) · [4.4 自定义绘制](#44-自定义绘制) · [4.5 调试](#45-排版调试)

### 4.1 截断与展开

正文超过行数上限时，把普通省略号换成可点的「…展开全文」。标记会占用最后一行的位置，不必另外在标签上盖一个按钮。

<img src="docs/images/4.1-truncation.png" width="375" alt="上面三行截断，末尾是蓝色的展开全文；下面是展开后的全部内容">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureReadMoreLabel(_ label: TextForgeLabel, onExpand: @escaping () -> Void) {
    label.font = .systemFont(ofSize: 15)
    label.numberOfLines = 3
    label.lineBreakMode = .byTruncatingTail
    label.truncationToken = TextForgeContainer.readMoreToken(title: "…展开全文") { view, _, _, _ in
        (view as? TextForgeLabel)?.numberOfLines = 0
        onExpand()   // 通知容器更新高度；不必在闭包里持有 label
    }
    label.text = "这是一段用来演示收起与展开的长文本。超过三行时，末行末尾换成可以点击的「…展开全文」，点击后把行数改为不限即可显示全部内容，标记也随之消失。"
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureReadMoreLabel(TextForgeLabel *label, dispatch_block_t onExpand) {
    label.font = [UIFont systemFontOfSize:15];
    label.numberOfLines = 3;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.truncationToken = [TextForgeContainer readMoreTokenWithTitle:@"…展开全文"
                                                                action:^(UIView *view, NSAttributedString *token, NSRange range, CGRect rect) {
        ((TextForgeLabel *)view).numberOfLines = 0;
        onExpand();   // 通知容器更新高度
    }];
    label.text = @"这是一段用来演示收起与展开的长文本。超过三行时，末行末尾换成可以点击的「…展开全文」，点击后把行数改为不限即可显示全部内容，标记也随之消失。";
}
```

</details>

- 设 `numberOfLines = 0` 后，还要给标签足够的高度。列表中把展开状态存到条目上，并更新行高；否则滚动复用时可能丢掉状态。可试[会展开和收起的信息流](docs/recipes.md#1-信息流滚动复用与展开)。
- 标记只在 `.byTruncatingTail` 且内容确实放不下时出现。`isTruncated`、`showsTruncationToken`、`truncationTokenRect` 可以查询当前状态。
- 标记是普通的富文本，也可以自己拼：带 `TextForgeHighlight` 或 `.link` 的部分可点击，没有指定的字体和颜色沿用截断处的正文。

### 4.2 文字环绕

让正文绕开头像、角标这样的区域。

<img src="docs/images/4.2-exclusion.png" width="375" alt="正文先排在头像右侧，过了头像底部后恢复整行宽度">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureWrappingLabel(_ label: TextForgeLabel) {
    label.font = .systemFont(ofSize: 15)
    label.numberOfLines = 0
    label.contentInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
    // 坐标以扣除内边距后的内容区左上角为原点：左上角留出 64×64 的头像和 8 点间距
    label.exclusionPaths = [UIBezierPath(rect: CGRect(x: 0, y: 0, width: 72, height: 68))]
    label.text = "正文避开左上角的头像，先排在它的右侧。头像高 64 点，旁边能放下四行文字；排过头像底部之后恢复整行宽度，继续往下排，直到全部内容结束。"
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureWrappingLabel(TextForgeLabel *label) {
    label.font = [UIFont systemFontOfSize:15];
    label.numberOfLines = 0;
    label.contentInsets = UIEdgeInsetsMake(10, 12, 10, 12);
    // 坐标以扣除内边距后的内容区左上角为原点：左上角留出 64×64 的头像和 8 点间距
    label.exclusionPaths = @[[UIBezierPath bezierPathWithRect:CGRectMake(0, 0, 72, 68)]];
    label.text = @"正文避开左上角的头像，先排在它的右侧。头像高 64 点，旁边能放下四行文字；排过头像底部之后恢复整行宽度，继续往下排，直到全部内容结束。";
}
```

</details>

- 标签只负责让出位置，头像本身是宿主自己的视图。图里的头像放在标签的 `(12, 10)` 处，也就是内容区的原点。
- 预排版时在 `TextForgeContainer.exclusionPaths` 上设置，坐标系相同。

### 4.3 预排版与几何查询

不经过控件直接排版，得到尺寸、每一行的位置，以及任意一段文字在布局内的矩形。适合在数据层提前算行高，或给搜索词画底色。

<img src="docs/images/4.3-layout-query.png" width="375" alt="蓝框是每一行的矩形，红线是基线，橙色底是关键词所在的矩形">

<details>
<summary>Swift</summary>

```swift
@MainActor
func measureAndInspect(text: NSAttributedString, keyword: String, width: CGFloat) -> TextForgeLayout {
    let container = TextForgeContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
    container.insets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
    container.maximumNumberOfRows = 4
    let layout = TextForgeLayout(container: container, attributedText: text)

    print("尺寸", layout.textBoundingSize, "行数", layout.rowCount, "是否截断", layout.isTruncated)
    for line in layout.lines {
        print("第 \(line.row) 行", line.range, line.rect, "基线", line.baseline)
    }
    // 关键词在布局坐标里的矩形，跨行时每行一段
    let range = (text.string as NSString).range(of: keyword)
    print("关键词", layout.rects(forRange: range))
    // 点到字符：返回原文的 UTF-16 下标，落在空白处为 NSNotFound
    print("点中", layout.characterIndex(at: CGPoint(x: 40, y: 20)))
    return layout
}

@MainActor
func makeSearchPreview(text: NSAttributedString, keyword: String, width: CGFloat) -> TextForgeLabel {
    let layout = measureAndInspect(text: text, keyword: keyword, width: width)
    let label = TextForgeLabel(frame: CGRect(x: 0, y: 0, width: width, height: layout.textBoundingSize.height))
    label.textVerticalAlignment = .top   // 标签原点与布局原点一致
    label.textLayout = layout
    let range = (text.string as NSString).range(of: keyword)
    if range.location != NSNotFound, range.length > 0 {
        let path = UIBezierPath()
        for rect in layout.rects(forRange: range) { path.append(UIBezierPath(roundedRect: rect, cornerRadius: 3)) }
        let marker = CAShapeLayer()
        marker.path = path.cgPath
        marker.fillColor = UIColor.systemOrange.withAlphaComponent(0.3).cgColor
        label.layer.insertSublayer(marker, at: 0)
    }
    return label
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static TextForgeLayout *MeasureAndInspect(NSAttributedString *text, NSString *keyword, CGFloat width) {
    TextForgeContainer *container = [[TextForgeContainer alloc] initWithSize:CGSizeMake(width, CGFLOAT_MAX)];
    container.insets = UIEdgeInsetsMake(10, 12, 10, 12);
    container.maximumNumberOfRows = 4;
    TextForgeLayout *layout = [[TextForgeLayout alloc] initWithContainer:container attributedText:text];

    NSLog(@"尺寸 %@ 行数 %ld 是否截断 %d", NSStringFromCGSize(layout.textBoundingSize), (long)layout.rowCount, layout.isTruncated);
    for (TextForgeLine *line in layout.lines) {
        NSLog(@"第 %ld 行 %@ %@ 基线 %.1f", (long)line.row, NSStringFromRange(line.range), NSStringFromCGRect(line.rect), line.baseline);
    }
    // 关键词在布局坐标里的矩形，跨行时每行一段
    NSRange range = [text.string rangeOfString:keyword];
    NSLog(@"关键词 %@", [layout rectsForRange:range]);
    // 点到字符：返回原文的 UTF-16 下标，落在空白处为 NSNotFound
    NSLog(@"点中 %ld", (long)[layout characterIndexAtPoint:CGPointMake(40, 20)]);
    return layout;
}

static TextForgeLabel *MakeSearchPreview(NSAttributedString *text, NSString *keyword, CGFloat width) {
    TextForgeLayout *layout = MeasureAndInspect(text, keyword, width);
    TextForgeLabel *label = [[TextForgeLabel alloc] initWithFrame:CGRectMake(0, 0, width, layout.textBoundingSize.height)];
    label.textVerticalAlignment = TextForgeVerticalAlignmentTop;
    label.textLayout = layout;
    NSRange range = [text.string rangeOfString:keyword];
    if (range.location != NSNotFound && range.length > 0) {
        UIBezierPath *path = [UIBezierPath bezierPath];
        for (NSValue *value in [layout rectsForRange:range]) {
            [path appendPath:[UIBezierPath bezierPathWithRoundedRect:value.CGRectValue cornerRadius:3]];
        }
        CAShapeLayer *marker = [CAShapeLayer layer];
        marker.path = path.CGPath;
        marker.fillColor = [UIColor.systemOrangeColor colorWithAlphaComponent:0.3].CGColor;
        [label.layer insertSublayer:marker atIndex:0];
    }
    return label;
}
```

</details>

- **要显示这份布局**：赋给 `label.textLayout`，保持同样的宽度，按 `textBoundingSize.height` 留足高度。宽度改变时新建布局；设 `textLayout = nil` 回到标签自己的内容。
- **要画搜索结果**：先判断关键词存在，再用 `rects(forRange:)` 逐块画。跨行或双向文字可能返回多块；排除路径也可能把一行切成几段，可按 `line.row` 分组。
- **别混用坐标**：布局和标签各自从左上角起算，标签可能另有垂直偏移。原生 `UILabel` 绘制时，`displayedTextLayout` 只是近似；需要对准实际画面时，可赋入显式布局。中间截断时 `visibleRange` 可能包含隐藏字形，以矩形查询或命中结果为准。

### 4.4 自定义绘制

波浪线、荧光笔、引用竖线这类装饰各不相同。`TextForgeDrawing` 把一段文字在每一行的矩形交给你自己画（`1.0.8` 起）。

<img src="docs/images/4.4-drawing.png" width="375" alt="一段跨行的文字刷上黄色荧光笔，另外几个字带两点粗的红色下划线">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureDecoratedLabel(_ label: TextForgeLabel) {
    let raw = "自绘装饰跟着文字排版：这一段跨行的重点内容刷上了荧光笔，这几个字加了两点粗的下划线。"
    let text = NSMutableAttributedString(string: raw, attributes: [.font: UIFont.systemFont(ofSize: 15)])

    // 跨行时每行回调一次；isFirst、isLast 标明整段的首段和末段，用来决定圆头画在哪一侧
    let marker = TextForgeDrawing { context, rect, isFirst, isLast in
        var corners: UIRectCorner = []
        if isFirst { corners.formUnion([.topLeft, .bottomLeft]) }
        if isLast { corners.formUnion([.topRight, .bottomRight]) }
        let path = UIBezierPath(roundedRect: rect.insetBy(dx: 0, dy: 1), byRoundingCorners: corners,
                                cornerRadii: CGSize(width: 6, height: 6))
        context.setFillColor(UIColor.systemYellow.withAlphaComponent(0.55).cgColor)
        context.addPath(path.cgPath)
        context.fillPath()
    }
    marker.apply(to: text, range: (raw as NSString).range(of: "这一段跨行的重点内容刷上了荧光笔"))

    // 现成的下划线：线宽 2 点，画在文字底边下方 1 点处
    TextForgeDrawing.underline(color: .systemRed, width: 2, offset: 1)
        .apply(to: text, range: (raw as NSString).range(of: "两点粗的下划线"))

    label.numberOfLines = 0
    label.lineSpacing = 4
    label.attributedText = text
    // 末行的下划线画在文字区域下方，给控件留出底部内边距，否则会被控件边界裁掉
    label.contentInsets = UIEdgeInsets(top: 0, left: 0, bottom: 4, right: 0)
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureDecoratedLabel(TextForgeLabel *label) {
    NSString *raw = @"自绘装饰跟着文字排版：这一段跨行的重点内容刷上了荧光笔，这几个字加了两点粗的下划线。";
    NSMutableAttributedString *text = [[NSMutableAttributedString alloc]
        initWithString:raw attributes:@{ NSFontAttributeName: [UIFont systemFontOfSize:15] }];

    // 跨行时每行回调一次；isFirst、isLast 标明整段的首段和末段，用来决定圆头画在哪一侧
    TextForgeDrawing *marker = [[TextForgeDrawing alloc] initWithHandler:^(CGContextRef context, CGRect rect, BOOL isFirst, BOOL isLast) {
        UIRectCorner corners = 0;
        if (isFirst) { corners |= UIRectCornerTopLeft | UIRectCornerBottomLeft; }
        if (isLast) { corners |= UIRectCornerTopRight | UIRectCornerBottomRight; }
        UIBezierPath *path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, 0, 1)
                                                   byRoundingCorners:corners cornerRadii:CGSizeMake(6, 6)];
        CGContextSetFillColorWithColor(context, [UIColor.systemYellowColor colorWithAlphaComponent:0.55].CGColor);
        CGContextAddPath(context, path.CGPath);
        CGContextFillPath(context);
    }];
    [marker applyTo:text range:[raw rangeOfString:@"这一段跨行的重点内容刷上了荧光笔"]];

    // 现成的下划线：线宽 2 点，画在文字底边下方 1 点处
    [[TextForgeDrawing underlineWithColor:UIColor.systemRedColor width:2 offset:1]
        applyTo:text range:[raw rangeOfString:@"两点粗的下划线"]];

    label.numberOfLines = 0;
    label.lineSpacing = 4;
    label.attributedText = text;
    // 末行的下划线画在文字区域下方，给控件留出底部内边距，否则会被控件边界裁掉
    label.contentInsets = UIEdgeInsetsMake(0, 0, 4, 0);
}
```

</details>

- 回调在主线程执行。`rect` 横向是这段文字的宽度，纵向是基线上下的字体升部和降部，不含行距。
- 默认画在文字之下、`TextForgeBackground` 之上；设 `drawsAboveText = true` 改为画在文字之上。
- 画的内容超出 `rect` 时，把最大的超出距离写进 `outset`，局部重绘才不会漏画。
- 含自定义绘制的文本交给后台预排版时，会退回主线程排版，不生成预绘位图。

### 4.5 排版调试

对齐或行高不对时，把行框、基线、文字的外接矩形和附件槽直接画在标签上（`1.0.8` 起）。

<img src="docs/images/4.5-debug.png" width="375" alt="标签上画出蓝色行框、红色基线、绿色外接矩形和橙色附件槽">

<details>
<summary>Swift</summary>

```swift
@MainActor
func enableLayoutDebugging(for label: TextForgeLabel) {
    label.debugOptions = .standard()   // 只调试这一个标签；设回 nil 关闭
    // TextForgeDebugOptions.shared = .standard()   // 对之后创建或重新赋值的全部标签生效
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void EnableLayoutDebugging(TextForgeLabel *label) {
    label.debugOptions = [TextForgeDebugOptions standard];   // 只调试这一个标签；设回 nil 关闭
    // TextForgeDebugOptions.shared = [TextForgeDebugOptions standard];   // 对之后创建或重新赋值的全部标签生效
}
```

</details>

- 四种标记各有一个颜色属性：`lineColor`、`baselineColor`、`textBoundsColor`、`attachmentColor`，设为 `nil` 的不画。
- 开启后标签改用自己的排版绘制，画出的线与文字位置一致。
- `shared` 对已经显示的标签不会立刻生效，重新赋一次内容即可。

</details>

<details>
<summary><strong>5 · 长文与列表</strong> — 后台排版、预取和行高缓存</summary>

## 5. 异步排版与列表缓存

[5.1 后台排版](#51-异步预排版) · [5.2 列表缓存](#52-列表缓存)

列表先问一条评论有多高，Cell 随后才显示它。下面先看怎样提前准备一份布局，再看怎样缓存起来，让测高和显示用同一个结果。

### 5.1 异步预排版

正文很长时，可先在后台排版，再回到主线程显示。这段代码让 Cell 在拿到实际宽度后才开始；宽度变化会重新排，复用时会取消旧任务。

<img src="docs/images/5.1-async.png" width="375" alt="一段在后台排版并预绘后显示出来的正文">

<details>
<summary>Swift</summary>

```swift
final class ArticleCell: UITableViewCell {
    let body = TextForgeLabel()
    private var task: TextForgeLayoutTask?
    private var pending: (text: NSAttributedString, ready: () -> Void)?
    private var requestedWidth: CGFloat = 0

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        body.frame = contentView.bounds
        body.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        contentView.addSubview(body)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Use init(style:reuseIdentifier:)") }

    override func prepareForReuse() {
        super.prepareForReuse()
        task?.cancel()
        task = nil
        pending = nil
        body.attributedText = nil
    }

    func bind(_ text: NSAttributedString, ready: @escaping () -> Void) {
        task?.cancel()
        pending = (text, ready)
        requestedWidth = 0
        body.attributedText = nil
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let width = body.bounds.width
        guard let pending, width > 0, width != requestedWidth || task?.isCancelled == true else { return }
        task?.cancel()
        requestedWidth = width
        body.numberOfLines = 0
        task = body.setAttributedTextAsynchronously(
            pending.text, size: CGSize(width: width, height: .greatestFiniteMagnitude),
            rendersAsynchronously: true, completion: pending.ready
        )
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface ArticleCell : UITableViewCell
@property (nonatomic, strong, readonly) TextForgeLabel *body;
@property (nonatomic, strong, nullable) TextForgeLayoutTask *task;
@property (nonatomic, copy, nullable) NSAttributedString *pendingText;
@property (nonatomic, copy, nullable) dispatch_block_t ready;
@property (nonatomic) CGFloat requestedWidth;
- (void)bindText:(NSAttributedString *)text ready:(dispatch_block_t)ready;
@end

@implementation ArticleCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    if ((self = [super initWithStyle:style reuseIdentifier:reuseIdentifier])) {
        _body = [[TextForgeLabel alloc] initWithFrame:self.contentView.bounds];
        _body.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self.contentView addSubview:_body];
    }
    return self;
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [self.task cancel];
    self.task = nil;
    self.pendingText = nil;
    self.ready = nil;
    self.body.attributedText = nil;
}

- (void)bindText:(NSAttributedString *)text ready:(dispatch_block_t)ready {
    [self.task cancel];
    self.pendingText = text;
    self.ready = ready;
    self.requestedWidth = 0;
    self.body.attributedText = nil;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.body.bounds);
    if (!self.pendingText || width <= 0 || (width == self.requestedWidth && !self.task.isCancelled)) { return; }
    [self.task cancel];
    self.requestedWidth = width;
    self.body.numberOfLines = 0;
    self.task = [self.body setAttributedTextAsynchronously:self.pendingText size:CGSizeMake(width, CGFLOAT_MAX)
                                     rendersAsynchronously:YES completion:self.ready];
}

@end
```

</details>

- **先等宽度**，不要直接拿刚创建的 Cell 的 `bounds.width`。结果和实际宽度不匹配时可能被取消，取消不会调用完成回调。示例保留正文，因此新宽度确定后可以重试。
- **行高由列表决定**。可用 [5.2](#52-列表缓存) 的方式测高；固定高度不会因为后台排完而自动变长。给 `ready` 传闭包时避免强持有 Cell。
- 只要布局、不绑定标签时，用 `TextForgeLayout.prepare`。`renderScale = 0` 只排版；含视图附件或自定义绘制时可能回到主线程处理。长文超过单张位图的像素预算时，也可能只得到布局。

### 5.2 列表缓存

让预取、测高和显示共用同一个缓存。已经预取的行直接用结果；没预取过的行，也要能立刻测高和显示。

<img src="docs/images/5.2-list-cache.png" width="375" alt="三条长度不同的内容，行高各不相同，第三条按三行截断">

<details>
<summary>Swift</summary>

```swift
@MainActor
final class FeedLayouts {
    // 预绘位图最多占 16 MB，另外最多保留 128 份排版结果
    let cache = TextForgeListLayoutCache(bitmapByteLimit: 16 * 1024 * 1024, layoutCountLimit: 128)

    private func container(for size: CGSize) -> TextForgeContainer {
        let box = TextForgeContainer(size: size)
        box.maximumNumberOfRows = 3
        box.lineBreakMode = .byTruncatingTail
        return box
    }

    func makeItem(_ text: NSAttributedString, width: CGFloat) -> TextForgeListItem {
        let size = CGSize(width: width, height: .greatestFiniteMagnitude)
        return TextForgeListItem(attributedText: text, container: container(for: size))
    }

    func height(for item: TextForgeListItem, size: CGSize, traits: UITraitCollection) -> CGFloat {
        if let cached = cache.cachedSize(for: item, size: size, traitCollection: traits) {
            return cached.cgSizeValue.height
        }
        return TextForgeLayout(container: container(for: size), attributedText: item.attributedText).textBoundingSize.height
    }

    /// 从 prefetchRowsAt 调用；不用这条预取时，取消返回的任务。
    func prefetch(_ item: TextForgeListItem, size: CGSize, traits: UITraitCollection) -> TextForgeLayoutTask {
        cache.prepare(item, size: size, renderScale: traits.displayScale, traitCollection: traits) { _ in }
    }

    /// 在 cellForRowAt 里绑定：命中缓存直接显示，否则异步准备。返回的任务在 Cell 复用时取消
    func bind(_ label: TextForgeLabel, item: TextForgeListItem, size: CGSize, traits: UITraitCollection) -> TextForgeLayoutTask? {
        if let layout = cache.cachedLayout(for: item, size: size, traitCollection: traits) {
            label.textLayout = layout
            return nil
        }
        label.textLayout = nil
        label.numberOfLines = 3
        label.lineBreakMode = .byTruncatingTail
        label.attributedText = item.attributedText   // 先显示新正文，不让上一条留在屏幕上
        return cache.prepare(item, size: size, renderScale: traits.displayScale, traitCollection: traits) { [weak label] layout in
            label?.textLayout = layout
        }
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface FeedLayouts : NSObject
@property (nonatomic, strong) TextForgeListLayoutCache *cache;
@end

@implementation FeedLayouts

- (instancetype)init {
    if ((self = [super init])) {
        // 预绘位图最多占 16 MB，另外最多保留 128 份排版结果
        _cache = [[TextForgeListLayoutCache alloc] initWithBitmapByteLimit:16 * 1024 * 1024 layoutCountLimit:128];
    }
    return self;
}

- (TextForgeContainer *)containerForSize:(CGSize)size {
    TextForgeContainer *box = [[TextForgeContainer alloc] initWithSize:size];
    box.maximumNumberOfRows = 3;
    box.lineBreakMode = NSLineBreakByTruncatingTail;
    return box;
}

- (TextForgeListItem *)makeItem:(NSAttributedString *)text width:(CGFloat)width {
    return [[TextForgeListItem alloc] initWithAttributedText:text container:[self containerForSize:CGSizeMake(width, CGFLOAT_MAX)]];
}

- (CGFloat)heightForItem:(TextForgeListItem *)item size:(CGSize)size traits:(UITraitCollection *)traits {
    NSValue *cached = [self.cache cachedSizeForItem:item size:size traitCollection:traits];
    if (cached) { return cached.CGSizeValue.height; }
    return [[TextForgeLayout alloc] initWithContainer:[self containerForSize:size] attributedText:item.attributedText].textBoundingSize.height;
}

/// 从 prefetchRowsAtIndexPaths 调用；不用这条预取时，取消返回的任务。
- (TextForgeLayoutTask *)prefetch:(TextForgeListItem *)item size:(CGSize)size traits:(UITraitCollection *)traits {
    return [self.cache prepareItem:item size:size renderScale:traits.displayScale traitCollection:traits
                        completion:^(TextForgeLayout *layout) {}];
}

/// 在 cellForRowAtIndexPath 里绑定：命中缓存直接显示，否则异步准备。返回的任务在 Cell 复用时取消
- (nullable TextForgeLayoutTask *)bindLabel:(TextForgeLabel *)label item:(TextForgeListItem *)item
                                       size:(CGSize)size traits:(UITraitCollection *)traits {
    TextForgeLayout *layout = [self.cache cachedLayoutForItem:item size:size traitCollection:traits];
    if (layout) {
        label.textLayout = layout;
        return nil;
    }
    label.textLayout = nil;
    label.numberOfLines = 3;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.attributedText = item.attributedText;
    __weak TextForgeLabel *weakLabel = label;
    return [self.cache prepareItem:item size:size renderScale:traits.displayScale traitCollection:traits
                        completion:^(TextForgeLayout *ready) {
        weakLabel.textLayout = ready;
    }];
}

@end
```

</details>

- **第一次打开列表也得显示。** 预取不一定先到；没有缓存行高就用同一组约束测量，别把 `nil` 当成高度 `0`。
- **重新绑定也要取消旧任务**，不能只等 `prepareForReuse()`。回调仍需确认是同一条内容、同一宽度。[可运行的信息流](docs/recipes.md#1-信息流滚动复用与展开)展示了怎样校验和取消。
- **一个列表用一个缓存。** 预取、测高、显示用同样的尺寸和字号环境。正文、样式、回调或容器配置变了就建新 `item`。位图被淘汰后，行高和几何仍可能命中；换深浅色只改变颜色时可共用几何，尺寸跟着变时要重新排。

</details>

<details>
<summary><strong>6 · HTML 文章</strong> — 显示片段、加载配图</summary>

## 6. HTML 导入

[6.1 HTML 片段](#61-html-片段) · [6.2 阅读样式与图片](#62-阅读样式与图片)

### 6.1 HTML 片段

把一小段 HTML 变成标签能直接显示的富文本，不必为几行带粗体和链接的说明单独放一个网页视图。用户点了链接，去哪里由页面决定。

<img src="docs/images/6.1-html.png" width="375" alt="一段带粗体、斜体、橙色文字、链接和列表的 HTML 显示在标签里">

<details>
<summary>Swift</summary>

```swift
@MainActor
func loadHTMLSnippet(
    into label: TextForgeLabel, onLink: @escaping (URL) -> Void,
    completion: @escaping @MainActor @Sendable () -> Void
) {
    label.numberOfLines = 0
    label.highlightTapAction = { _, text, range, _ in
        if let url = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL {
            onLink(url)
        }
    }
    let html = "<p>支持<b>粗体</b>、<i>斜体</i>、<span style='color:#d9480f'>内联样式</span>和<a href='https://example.com'>链接</a>。</p><ul><li>列表第一项</li><li>列表第二项</li></ul>"
    TextForgeHTML.attributedString(from: html, baseURL: nil) { [weak label] text, error in
        if let text, error == nil { label?.attributedText = text }
        completion()
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void LoadHTMLSnippet(TextForgeLabel *label, void (^onLink)(NSURL *), dispatch_block_t completion) {
    label.numberOfLines = 0;
    label.highlightTapAction = ^(UIView *view, NSAttributedString *text, NSRange range, CGRect rect) {
        id url = [text attribute:NSLinkAttributeName atIndex:range.location effectiveRange:NULL];
        if ([url isKindOfClass:NSURL.class]) { onLink(url); }
    };
    NSString *html = @"<p>支持<b>粗体</b>、<i>斜体</i>、<span style='color:#d9480f'>内联样式</span>和<a href='https://example.com'>链接</a>。</p><ul><li>列表第一项</li><li>列表第二项</li></ul>";
    __weak TextForgeLabel *weakLabel = label;
    [TextForgeHTML attributedStringFromHTML:html baseURL:nil completion:^(NSAttributedString *text, NSError *error) {
        if (text && !error) { weakLabel.attributedText = text; }
        completion();
    }];
}
```

</details>

- 转换由系统的 WebKit 完成，是异步的；回调在主线程，成功或失败都只调用一次。
- 字号、颜色用的是 HTML 自己的默认样式，所以图里的字比其他示例大。要统一成 App 的字体和颜色，用 6.2 的阅读样式。
- `onLink` 收到 URL 后，可以打开站内页面或浏览器。来自外部的链接应先检查协议和目标地址。HTML 的链接样式与打开动作互相独立。
- 用在 Cell 里时，给每次绑定一个编号，完成后先确认编号没变再赋值。需要可取消的任务，改用 [6.2](#62-阅读样式与图片) 的接口。

### 6.2 阅读样式与图片

先显示文章和图片占位，再用加载到的图片替换。可以设默认字号、颜色和栏宽；也可以把下载和缓存交给自己的图片服务。

<img src="docs/images/6.2-html-reading.png" width="375" alt="一篇带标题、橙色标签、绿色链接和一张等宽图片的文章">

<details>
<summary>Swift</summary>

```swift
@MainActor
func importArticle(
    _ html: String, baseURL: URL, into label: TextForgeLabel, width: CGFloat,
    imageLoader: @escaping TextForgeHTMLImageLoader, completion: @escaping @MainActor @Sendable (Error?) -> Void
) -> TextForgeHTMLImportTask {
    label.numberOfLines = 0
    let style = TextForgeHTMLReadingStyle()
    style.defaultFont = .systemFont(ofSize: 15)   // 文章没有指定时使用；作者自己写的 CSS 优先
    style.textColor = .label
    style.linkColor = .systemGreen
    style.underlinesLinks = false
    style.maximumImageWidth = width               // 超宽的图片等比缩到栏宽
    style.placeholderSize = CGSize(width: width, height: 120)

    var showedSnapshot = false
    return TextForgeHTML.importHTML(
        html, baseURL: baseURL, readingStyle: style,
        imageLoader: imageLoader,   // 图片交给宿主自己的下载和缓存，见下方调用处
        imageUpdate: { [weak label] update in
            showedSnapshot = true
            label?.attributedText = update.attributedText   // 先占位，再分批更新
            // 手动测高的容器在 update.didChangeSize 为 true 时检查行高。
        },
        completion: { [weak label] text, error in
            // 没有宿主图片时可能只收到 completion；最后一批已显示则不用重复赋值。
            if !showedSnapshot, error == nil { label?.attributedText = text }
            completion(error)
        }
    )
}

// imageLoader 收到解析好的地址，可从任意线程回传图片或 nil，并返回取消请求的闭包。
@MainActor
func loadArticleUsingURLSession(
    _ html: String, baseURL: URL, into label: TextForgeLabel, width: CGFloat,
    completion: @escaping @MainActor @Sendable (Error?) -> Void
) -> TextForgeHTMLImportTask {
    importArticle(html, baseURL: baseURL, into: label, width: width, imageLoader: { url, deliver in
        guard url.scheme == "https" else { deliver(nil); return nil }
        let download = URLSession.shared.dataTask(with: url) { data, response, error in
            guard error == nil, let status = (response as? HTTPURLResponse)?.statusCode,
                  (200..<300).contains(status), let data else { deliver(nil); return }
            deliver(UIImage(data: data))
        }
        download.resume()
        return { download.cancel() }
    }, completion: completion)
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static TextForgeHTMLImportTask *ImportArticle(NSString *html, NSURL *baseURL, TextForgeLabel *label,
                                              CGFloat width, void (^completion)(NSError *)) {
    label.numberOfLines = 0;
    TextForgeHTMLReadingStyle *style = [[TextForgeHTMLReadingStyle alloc] init];
    style.defaultFont = [UIFont systemFontOfSize:15];   // 文章没有指定时使用；作者自己写的 CSS 优先
    style.textColor = UIColor.labelColor;
    style.linkColor = UIColor.systemGreenColor;
    style.underlinesLinks = @NO;
    style.maximumImageWidth = width;                    // 超宽的图片等比缩到栏宽
    style.placeholderSize = CGSizeMake(width, 120);

    __weak TextForgeLabel *weakLabel = label;
    __block BOOL showedSnapshot = NO;
    return [TextForgeHTML importHTML:html baseURL:baseURL readingStyle:style
                         imageLoader:^dispatch_block_t(NSURL *url, void (^deliver)(UIImage *)) {
        if (![url.scheme isEqualToString:@"https"]) { deliver(nil); return nil; }
        NSURLSessionDataTask *download = [NSURLSession.sharedSession dataTaskWithURL:url
            completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
                NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? ((NSHTTPURLResponse *)response).statusCode : 0;
                deliver(!error && status >= 200 && status < 300 && data ? [UIImage imageWithData:data] : nil);
            }];
        [download resume];
        return ^{ [download cancel]; };
    } imageUpdate:^(TextForgeHTMLImageUpdate *update) {
        showedSnapshot = YES;
        weakLabel.attributedText = update.attributedText;   // 先占位，再分批更新
        // 手动测高的容器在 update.didChangeSize 为 YES 时检查行高。
    } completion:^(NSAttributedString *text, NSError *error) {
        if (!showedSnapshot && !error) { weakLabel.attributedText = text; }
        completion(error);
    }];
}
```

</details>

<details>
<summary>示例用的 HTML 原文</summary>

标题和正文沿用阅读样式，「新手友好」的橙色来自文章自己的 CSS。图片声明宽 600，显示时缩到栏宽：

```html
<style>.tag { color: #d9480f; font-weight: 600 }</style>
<h3>周末徒步路线</h3>
<p>全程 <b>12 公里</b>，<span class="tag">新手友好</span>，详情见<a href="route">路线说明</a>。</p>
<p><img src="cover.png" width="600" height="300" alt="路线封面"></p>
<p>出发前请确认天气。</p>
```

</details>

- 同一次导入里相同的图片地址只请求一次。单张图片失败时保留占位，不影响其余内容。
- **宽和高都声明**时，加载前后占用同样的尺寸。只声明一边时，另一边会按真实图片比例计算；都没声明时先用 `placeholderSize`。要看见占位图片，可设 `placeholderImage`。相对值（如百分比）不会当作像素值。
- `isInitial` 是占位快照，`isFinal` 是最后一批结果。按 `changedIndexes` 找变动的附件；`didChangeSize` 为真时再检查行高，不必每张图都刷新整页。
- 阅读样式中的动态颜色会在**导入时**转成 CSS；切换外观后需要新配色时，按目标界面的环境重新导入。
- 保存返回的任务。`task.cancel()` 会取消还没完成的图片请求，之后不再有任何回调。Cell 在 `prepareForReuse()` 和重新绑定时都要取消上一次的任务。
- `baseURL` 传文章的实际地址，用来解析相对路径。不传 `imageLoader` 就由 WebKit 加载。想复现占位、部分成功、失败和换文，不必准备服务器：[示例文章页](docs/recipes.md#2-html-文章配图与取消)使用本地图片。

</details>

<details>
<summary><strong>7 · 输入框</strong> — 话题高亮、字数上限和自适应高度</summary>

## 7. 输入框

[7.1 占位与高亮](#71-占位与就地高亮) · [7.2 长度上限](#72-字数上限) · [7.3 随内容增高](#73-高度自适应)

`TextForgeTextView` 仍然使用系统键盘、`UITextViewDelegate` 和编辑通知。下面用一个评论输入框拆开讲：怎样给话题上色，怎样限制长度，以及怎样让输入栏随内容长高。

### 7.1 占位与就地高亮

输入框留空时显示占位文字。给话题或提及上色时，只改相应范围的样式，不重新赋整段正文；拼音还在组字时，等候选字上屏再更新。

<img src="docs/images/7.1-placeholder-highlight.png" width="375" alt="上面是显示占位文字的空输入框，下面是输入后话题和提及变成蓝色">

<details>
<summary>Swift</summary>

```swift
final class ComposerDelegate: NSObject, UITextViewDelegate {
    func configure(_ input: TextForgeTextView) {
        input.font = .systemFont(ofSize: 16)
        input.placeholder = "说点什么，支持 #话题# 和 @提及"
        input.delegate = self
        input.onTextChange = { text in
            print("已上屏的正文：", text)   // 拼音组字期间不回调
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        guard let input = textView as? TextForgeTextView else { return }
        // 只改属性、不改文字：光标和选区保持不动，也不会多触发一次 onTextChange
        input.updateTextAttributes { text in
            let full = NSRange(location: 0, length: text.length)
            text.addAttribute(.foregroundColor, value: UIColor.label, range: full)
            let pattern = try? NSRegularExpression(pattern: "#[^#\\s]+#|@[\\p{Han}A-Za-z0-9_]+")
            pattern?.enumerateMatches(in: text.string, range: full) { match, _, _ in
                if let range = match?.range { text.addAttribute(.foregroundColor, value: UIColor.systemBlue, range: range) }
            }
        }
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
@interface ComposerDelegate : NSObject <UITextViewDelegate>
- (void)configure:(TextForgeTextView *)input;
@end

@implementation ComposerDelegate

- (void)configure:(TextForgeTextView *)input {
    input.font = [UIFont systemFontOfSize:16];
    input.placeholder = @"说点什么，支持 #话题# 和 @提及";
    input.delegate = self;
    input.onTextChange = ^(NSString *text) {
        NSLog(@"已上屏的正文：%@", text);   // 拼音组字期间不回调
    };
}

- (void)textViewDidChange:(UITextView *)textView {
    if (![textView isKindOfClass:TextForgeTextView.class]) { return; }
    // 只改属性、不改文字：光标和选区保持不动，也不会多触发一次 onTextChange
    [(TextForgeTextView *)textView updateTextAttributes:^(NSMutableAttributedString *text) {
        NSRange full = NSMakeRange(0, text.length);
        [text addAttribute:NSForegroundColorAttributeName value:UIColor.labelColor range:full];
        NSRegularExpression *pattern = [NSRegularExpression regularExpressionWithPattern:@"#[^#\\s]+#|@[\\p{Han}A-Za-z0-9_]+"
                                                                                 options:0 error:nil];
        [pattern enumerateMatchesInString:text.string options:0 range:full
                               usingBlock:^(NSTextCheckingResult *match, NSMatchingFlags flags, BOOL *stop) {
            [text addAttribute:NSForegroundColorAttributeName value:UIColor.systemBlueColor range:match.range];
        }];
    }];
}

@end
```

</details>

- `UITextView.delegate` 是弱引用，宿主需要持有 `ComposerDelegate`。`onTextChange` 只有一个回调：要同时计数、更新按钮和保存草稿，就在同一个闭包里做，不要从多个示例分别赋值。
- 占位的字体和颜色用 `placeholderFont`、`placeholderColor`，需要富文本时用 `placeholderAttributedText`。
- `onTextChange` 只在已上屏的正文变化时回调：拼音还在组字、取消组字恢复原文时都不触发，粘贴和剪切各触发一次。直接给 `text` 赋值不触发。
- `updateTextAttributes` 只能改属性。组字期间或闭包里改了文字时返回 `false`、不做任何修改，等候选字上屏后的下一次回调再上色。

### 7.2 字数上限

限制用户能输入的长度。超出的部分自动去掉，不用在代理里手写判断，也不会打断拼音输入（`1.0.8` 起）。

<img src="docs/images/7.2-text-limit.png" width="375" alt="输入了超过上限的内容后只留下前 20 个，下面显示提示和 20/20 的计数">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureLimitedInput(_ input: TextForgeTextView, counter: UILabel, hint: UILabel) {
    input.font = .systemFont(ofSize: 16)
    input.maximumTextLength = 20
    input.onTextChange = { text in
        counter.text = "\((text as NSString).length)/20"
    }
    input.onTextLimitReached = {
        hint.text = "已达到输入上限"
    }
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureLimitedInput(TextForgeTextView *input, UILabel *counter, UILabel *hint) {
    input.font = [UIFont systemFontOfSize:16];
    input.maximumTextLength = 20;
    input.onTextChange = ^(NSString *text) {
        counter.text = [NSString stringWithFormat:@"%lu/20", (unsigned long)text.length];
    };
    input.onTextLimitReached = ^{
        hint.text = @"已达到输入上限";
    };
}
```

</details>

- **这里限制的不是肉眼看到的字符数。** 按 UTF-16 计，一个汉字通常占 1，表情可能占 2 或更多。图里 18 个汉字加 😀 正好占 20。服务端若也校验长度，应先统一计数规则。
- 超出时去掉的是这次新输入内容的尾部，原有文字不动；放不下一个完整的表情时整个去掉。
- 粘贴同样处理：粘贴到中间或替换选区时，去掉的是粘贴内容的尾部，光标停在保留下来的内容之后。
- 拼音组字期间不截断，候选字上屏后再处理。
- 只限制用户输入。直接给 `text` 赋值不受限制；这样赋进来的正文已经超限时，用户不能再加长，但可以删除。
- 发生截断时：`onTextChange` 只收到截断后的正文；`textViewDidChange:` 会先后收到截断前、截断后两次，计数请放在 `onTextChange` 里；撤销记录被清空。

### 7.3 高度自适应

输入框随内容增高，到指定行数后不再增高，改为在框内滚动（`1.0.8` 起）。

<img src="docs/images/7.3-auto-height.png" width="375" alt="三个输入框：1 行时较矮，3 行时增高，7 行时停在 4 行的高度并滚动到末尾">

<details>
<summary>Swift</summary>

```swift
@MainActor
func configureGrowingInput(_ input: TextForgeTextView, usesFrameLayout: Bool = false) {
    input.font = .systemFont(ofSize: 16)
    // Auto Layout 不加固定高度；只有手工设 frame 时才在回调里改高度。
    if usesFrameLayout {
        input.onPreferredHeightChange = { [weak input] height in input?.frame.size.height = height }
    }
    input.minimumNumberOfLines = 1
    input.maximumNumberOfLines = 4   // 超过 4 行后高度不再增加，改为在框内滚动
}
```

</details>

<details>
<summary>Objective-C</summary>

```objc
static void ConfigureGrowingInput(TextForgeTextView *input, BOOL usesFrameLayout) {
    input.font = [UIFont systemFontOfSize:16];
    // Auto Layout 不加固定高度；只有手工设 frame 时才在回调里改高度。
    if (usesFrameLayout) {
        __weak TextForgeTextView *weakInput = input;
        input.onPreferredHeightChange = ^(CGFloat height) {
            CGRect frame = weakInput.frame;
            frame.size.height = height;
            weakInput.frame = frame;
        };
    }
    input.minimumNumberOfLines = 1;
    input.maximumNumberOfLines = 4;   // 超过 4 行后高度不再增加，改为在框内滚动
}
```

</details>

- 两个行数都为 0 时关闭（默认），输入框保持 `UITextView` 原有行为。开启后 `isScrollEnabled` 由输入框自己管理。
- 当前应有的高度随时可以从 `preferredHeight` 读取，包含上下 `textContainerInset`，按当前宽度计算，宽度变了会自动更新。
- 一次粘贴很多行时，高度到上限后滚到光标处。用 Auto Layout 搭输入栏时，约束宽度、不写死高度，再把底栏连到 `keyboardLayoutGuide`；参见[完整评论输入栏](docs/recipes.md#3-评论输入栏随内容增高)。
- 正文可能很长时请设置 `maximumNumberOfLines`：有上限时每次按键只看开头一段，只设最少行数则每次都要量全文。

</details>

## 设计参考与致谢

TextForge 的起点是 [YYText](https://github.com/ibireme/YYText) 的 **YYLabel** 和 **YYTextView**。在处理行内附件、预排版和 HTML 文章时，我们也参考了这些开源项目：

- [Litext 3.6.7](https://github.com/Lakr233/Litext/tree/3.6.7)：让原生视图作为附件，和文字一起排版。
- [STULabel 0.8.12](https://github.com/stephan-tolksdorf/STULabel/tree/0.8.12)：标签的行距、基线和截断布局。
- [MPITextKit](https://github.com/meitu/MPITextKit)：基于 TextKit 的异步排版和绘制。
- [DTCoreText](https://github.com/Cocoanetics/DTCoreText)：把 HTML 内容带入原生富文本排版。

感谢这些项目的作者和贡献者。上面列的是设计参考，不是安装依赖。

## 独立示例与自动化验证

[Swift 和 Objective-C 示例 App](docs/recipes.md#运行方法) 都可以直接在模拟器运行，不需要账号或服务器。想核对排版和编辑细节，可以看[与系统 UILabel 的逐行对照](Tests/TextForgeTests/LineMetricsParityTests.swift)和[输入框的组字、粘贴测试](Tests/TextForgeTests/TextViewTests.swift)。

<details>
<summary>运行测试、检查示例代码和重新生成配图</summary>

**验证示例行为。** 在已启动的模拟器上编译并运行两个独立 App，执行原有的回归断言和三个场景的自检：

```bash
bash scripts/verify-ios.sh booted
# 或指定具体模拟器 UDID：
# bash scripts/verify-ios.sh <booted-simulator-udid>
```

**运行单元测试。** [`Tests/TextForgeTests`](Tests/TextForgeTests) 中的 XCTest 覆盖了系统 `UILabel` 对照、命中与选区、HTML 图片和输入框等行为，在模拟器上运行：

```bash
bash scripts/test-ios.sh booted
# 等价于：xcodebuild test -scheme TextForge -destination 'platform=iOS Simulator,id=<UDID>'
```

**检查 README。** 用 Xcode 和 Python 3 编译文档中的 Swift（Swift 6 模式）、Objective-C 和安装示例，并核对图与章节。不需要启动模拟器：

```bash
python3 scripts/verify-readme.py
```

**重生成配图。** 改了示例或排版效果时，在已启动的模拟器上运行：

```bash
bash scripts/render-readme-images.sh booted
```

</details>

## License

TextForge 采用 [Apache License 2.0](LICENSE) 开源许可。
