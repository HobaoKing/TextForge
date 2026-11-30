# TextForge

![iOS 15+](https://img.shields.io/badge/iOS-15%2B-007AFF?style=flat-square)
![Pure Swift 6](https://img.shields.io/badge/Core-Pure%20Swift%206-F05138?style=flat-square)
![Swift & Objective-C](https://img.shields.io/badge/Interop-Swift%20%26%20Objective--C-0A84FF?style=flat-square)
![Swift Package Manager](https://img.shields.io/badge/SPM-Compatible-4BC51D?style=flat-square)
![Zero 3rd-Party Dependencies](https://img.shields.io/badge/Dependencies-None%20(UIKit%20%C2%B7%20WebKit%20%C2%B7%20libxml2)-5856D6?style=flat-square)
![Apache 2.0 License](https://img.shields.io/badge/License-Apache--2.0-lightgrey?style=flat-square)

**iOS 15+ UIKit 富文本标签与输入框** — `UILabel` / `UITextView` 与 `YYLabel` / `YYTextView` 的现代替代方案

- **100% 纯 Swift 实现，双语言无缝接入**：源码全量采用纯 Swift（支持 Swift 6 严格并发）编写，无历史混编包袱；同时公开接口完整导出给 Objective-C，**Swift 新项目、混编工程以及 Objective-C 老项目都能直接引入使用**。
- **零第三方依赖，低成本替换 `YYText`**：仅依赖系统 `UIKit`、`WebKit` 与 `libxml2`。核心概念贴近 `YYLabel` / `YYTextView`，**老项目可按页面渐进迁移，无需推翻原有业务模型**。
- **日常走系统，复杂才接管**：普通纯文本与键盘编辑沿用系统原生绘制、基线对齐、Dynamic Type、VoiceOver 和拼音输入法；需要图文混排、局部点击、展开全文、选区菜单、输入高亮或列表异步缓存时，再由 TextForge 接管。

[快速上手](#快速上手) · [能力与 YYText 切换对照](#核心能力与-yytext-切换对照) · [安装](#安装) · [核心场景](#核心场景按使用频率排序) · [完整图文指南](docs/guide.md) · [整页可运行示例](docs/recipes.md)

<table>
  <tr>
    <td width="46%" align="center">
      <a href="docs/guide.md">
        <img src="docs/showcase/demo.gif" width="320" alt="TextForge 在 iPhone 上完整演示 7 大核心能力：UILabel 排版、点击展开与选区、输入框高亮限字长高、图文按钮标签、列表缓存、HTML 文章与自绘调试">
      </a>
    </td>
    <td width="54%" valign="middle">
      <b>实机运行演示（完整涵盖 7 大核心场景）</b><br><br>
      1. <b>替换 UILabel</b>：内边距与间距、<code>fixedLineHeight</code> 防撑高、缩字与基线对齐。<br>
      2. <b>交互与选区</b>：扩大点击热区、「…展开全文」、长按拖选与「引用」菜单。<br>
      3. <b>评论输入框</b>：占位、上屏后 <code>#话题#</code> <code>@提及</code> 高亮、UTF-16 限字与自动长高。<br>
      4. <b>图文与标签</b>：行内真 <code>UIButton</code>、惰性徽章、替代文本与双向圆角标签。<br>
      5. <b>列表多级缓存</b>：<code>TextForgeListLayoutCache</code> 预取命中与行高复用。<br>
      6. <b>HTML 文章</b>：阅读样式、占位先出、宿主接管图片后渐进替换。<br>
      7. <b>自绘与调试</b>：头像环绕、自绘荧光笔/下划线与 <code>debugOptions</code> 叠层。<br><br>
      <sub>完整双语源码见 <a href="docs/guide.md">图文指南</a> 与 <a href="docs/recipes.md">整页示例</a> · <a href="docs/showcase/demo.mp4">下载 / 查看 MP4 原片</a></sub>
    </td>
  </tr>
</table>

---

## 核心能力与 YYText 切换对照

老项目从 [YYText](https://github.com/ibireme/YYText) 迁移时，无需推翻上层业务模型，可按场景逐页平滑替换：

| 业务场景 | TextForge 组件 | 对应 YYText | 优势与迁移要点 |
| :--- | :--- | :--- | :--- |
| 替换标签，设内边距、行距、固定行高与自动缩字 | `TextForgeLabel` | `YYLabel` | 纯文本直接走系统 `UILabel` 绘制且与系统首行基线一致；保留 `contentInsets`、`truncationToken` 与 `exclusionPaths` |
| 协议/用户名点击、长按拖选与「引用」菜单 | `TextForgeHighlight` / `TextForgeSelectionAction` | `YYTextHighlight` | 扩大细小热区 `highlightTouchExtensionRadius`、支持 `userInfo` 传业务模型、iOS 16+ 自定义编辑菜单与 VoiceOver 转子 |
| 评论输入框占位、防打断拼音、高亮与自动长高 | `TextForgeTextView` | `YYTextView` | 保留系统键盘与安全输入；`onTextChange` 屏蔽拼音组字期回调，`updateTextAttributes` 就地染色不跳光标，UTF-16 限字不劈开 Emoji |
| 行内图片、真实可点按钮与「置顶」圆角标签 | `TextForgeAttachment` / `TextForgeBackground` / `TextForgeDrawing` | `yy_attachmentString` / `YYTextBorder` | 行内 `UIView` 支持惰性 `provider` 与滑出自动卸载；支持配置复制/朗读替代文本；`horizontalMargin` 隔开间距不插空格 |
| 长列表滚动防掉帧、预取与行高缓存 | `TextForgeListLayoutCache` / `TextForgeLayout` | `YYTextLayout` / `YYTextContainer` | `prefetchRowsAt`、`heightForRowAt` 与 `cellForRowAt` 共用同一份结果；首屏未命中同步测高，位图淘汰后几何仍命中 |
| 通知公告与 HTML 图文长文章渲染 | `TextForgeHTML` / `TextForgeHTMLReadingStyle` | — | 自动注入 App 默认字体与栏宽，宿主接管图片下载缓存并按 `didChangeSize` 增量刷新，支持切换文章取消旧任务 |

---

## 快速上手

下面两个高频场景直接覆盖了大多数页面的接入需求：第一段是信息流里的**动态正文标签**，第二段是底部的**评论输入框**。完整上下文与 Objective-C 对等写法见 [完整图文指南](docs/guide.md)。

### 1. 信息流正文标签（内边距 + 局部点击 + 展开全文）

```swift
@MainActor
final class FeedPostCell: UITableViewCell {
    let bodyLabel = TextForgeLabel()
    var onToggleExpand: (() -> Void)?

    func configure(author: String, content: String, isExpanded: Bool) {
        let font = UIFont.systemFont(ofSize: 15)
        let fullText = "\(author)：\(content)"
        let attributed = NSMutableAttributedString(
            string: fullText,
            attributes: [.font: font, .foregroundColor: UIColor.label]
        )

        // 1) 让作者名局部变蓝并响应点击，按下时给出圆角底色反馈
        let authorHighlight = TextForgeHighlight(
            color: .systemBlue,
            backgroundColor: UIColor.systemBlue.withAlphaComponent(0.15)
        )
        authorHighlight.cornerRadius = 4
        authorHighlight.tapAction = { _, _, _, _ in
            print("打开作者主页：\(author)")
        }
        authorHighlight.apply(to: attributed, range: (fullText as NSString).range(of: author))

        // 2) 配置标签：留出内边距、固定行距、支持长按拖选
        bodyLabel.contentInsets = UIEdgeInsets(top: 10, left: 14, bottom: 10, right: 14)
        bodyLabel.lineSpacing = 4
        bodyLabel.isSelectable = true
        bodyLabel.numberOfLines = isExpanded ? 0 : 3
        bodyLabel.lineBreakMode = .byTruncatingTail

        // 3) 收起状态下在末行插入可点的「…展开全文」；点击后通知列表刷新行高
        bodyLabel.truncationToken = isExpanded ? nil : TextForgeContainer.readMoreToken(title: "…展开全文") { [weak self] view, _, _, _ in
            (view as? TextForgeLabel)?.numberOfLines = 0
            self?.onToggleExpand?()
        }
        bodyLabel.attributedText = attributed
    }
}
```

### 2. 评论输入框（占位 + 拼音上屏后高亮话题 + 限字数 + 自动长高）

```swift
@MainActor
final class CommentComposerController: UIViewController, UITextViewDelegate {
    private let inputViewBar = TextForgeTextView()
    private let counterLabel = UILabel()
    private let sendButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()

        inputViewBar.font = .systemFont(ofSize: 16)
        inputViewBar.placeholder = "写下评论，支持 #话题# 和 @提及"
        inputViewBar.delegate = self

        // 1) 随内容在 1~4 行之间自动长高，第 5 行起内部滚动（Auto Layout 下无需手写高度约束）
        inputViewBar.minimumNumberOfLines = 1
        inputViewBar.maximumNumberOfLines = 4

        // 2) 限制最多输入 140 个 UTF-16 单元；截断时自动保证不劈开 Emoji，不打断拼音组字
        inputViewBar.maximumTextLength = 140

        // 3) 仅当拼音选词上屏、已提交正文变化时才回调，用于更新字数与发送按钮状态
        inputViewBar.onTextChange = { [weak self] committedText in
            let length = (committedText as NSString).length
            self?.counterLabel.text = "\(length)/140"
            self?.sendButton.isEnabled = !committedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    func textViewDidChange(_ textView: UITextView) {
        guard let input = textView as? TextForgeTextView else { return }
        // 4) 就地只改前景颜色、不重设 text：光标位置不跳，也不会二次触发 onTextChange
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

---

## 安装

在 Xcode 中选择 **File → Add Package Dependencies…**，输入仓库地址：

```text
https://github.com/HobaoKing/TextForge.git
```

建议选择 **Up to Next Minor Version**（起始版本 `1.0.81`），将 `TextForge` 加入目标 target。Swift 使用 `import TextForge`，Objective-C 使用 `@import TextForge;`。全库零第三方依赖。

<details>
<summary>在 Package.swift 中声明依赖、锁定精确版本或本地调试</summary>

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
        // 跟随同主版本内的兼容更新（推荐）：
        .package(url: "https://github.com/HobaoKing/TextForge.git", from: "1.0.81")
        // 生产环境严格锁定版本：
        // .package(url: "https://github.com/HobaoKing/TextForge.git", exact: "1.0.81")
        // 本地联调库源码：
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

- `WebKit` 与 `libxml2` 已由 SwiftPM 自动链接，无需在工程里手动添加。
- Objective-C target 若提示找不到模块，请确认已开启 **Enable Modules (C and Objective-C)**（`CLANG_ENABLE_MODULES = YES`）。

</details>

---

## 核心场景（按使用频率排序）

下面按大多数 iOS 项目的接入优先级从高到低排列。每一节在 [完整图文指南](docs/guide.md) 中都配有**问题背景、模拟器真机效果图、Swift + Objective-C 双语完整上下文代码与避坑说明**。

### 1. 替换 `UILabel`：间距、防撑高、缩字与基线对齐

零改造成本的第一站：加内边距不用外包一层视图，插大表情不会把单行撑高，纯文本的行高和首行基线也和系统 `UILabel` 保持一致。

<img src="docs/images/1.1-spacing.png" width="420" alt="系统 UILabel 与带内边距和行段距的 TextForgeLabel 对比">

- [1.1 内边距与字/行/段距](docs/guide.md#11-内边距与字行段距)：直接设置 `contentInsets`、`characterSpacing`、`lineSpacing`、`paragraphSpacing`。
- [1.2 固定行高与垂直对齐](docs/guide.md#12-固定行高与垂直对齐)：用 `fixedLineHeight` 锁定行高防大图标撑高单行，用 `textVerticalAlignment` 控制整段贴顶/居中/贴底。
- [1.3 单行与多行自动缩字](docs/guide.md#13-单行与多行自动缩字)：`adjustsFontSizeToFitWidth` 与 `minimumScaleFactor` 同时支持单行和多行限高场景。
- [1.4 与系统 UILabel 的一致性](docs/guide.md#14-与系统-uilabel-的一致性)：`UIStackView(.firstBaseline)` 基线对齐方式及两种排版路径存在差异的边界。

### 2. 交互、展开全文与自由选区

解决富文本交互痛点：局部文字点击与扩大热区、长文末尾「…展开全文」、以及长按拖选弹出「引用」等自定义菜单。

<img src="docs/images/2.1-highlight.png" width="420" alt="扩大热区范围与按住高亮态效果">

- [2.1 局部高亮点击与放大热区](docs/guide.md#21-局部高亮点击与放大热区)：`TextForgeHighlight` + `highlightTouchExtensionRadius` 避免用户点不到短链接。
- [2.2 尾部截断与「展开全文」](docs/guide.md#22-尾部截断与展开全文)：用 `readMoreToken` 占用末行位置，并演示在列表中同步展开状态与刷新行高。
- [2.3 长按选区、复制与自定义菜单](docs/guide.md#23-长按选区复制与自定义菜单)：`isSelectable` 拖选手柄、`selectionActions` 添加「引用」操作（iOS 16+）。

### 3. 评论与发帖输入框（`TextForgeTextView`）

沿用系统键盘与 `UITextViewDelegate`，专门解决输入法组字期乱回调、改颜色跳光标、Emoji 被截断成乱码和手动算高度这四个常见痛点。

<img src="docs/images/3.2-text-limit.png" width="420" alt="输入超出 UTF-16 上限后安全截断并保留完整表情">

- [3.1 占位文案与不挪光标的就地高亮](docs/guide.md#31-占位文案与不挪光标的就地高亮)：`onTextChange` 过滤拼音候选未上屏状态，`updateTextAttributes` 就地染色。
- [3.2 按 UTF-16 安全限制字数](docs/guide.md#32-按-utf-16-安全限制字数)：`maximumTextLength` + `onTextLimitReached`，超限时裁掉本次新增尾部且不劈开 Emoji。
- [3.3 随内容自适应增高](docs/guide.md#33-随内容自适应增高)：`minimumNumberOfLines` / `maximumNumberOfLines` 控制 1~4 行增高，超限自动切为内部滚动。

### 4. 图文混排与行内元素

把认证徽章、可点「关注」按钮和「置顶」圆角标签直接放进正文里，同时让复制和 VoiceOver 读屏都能正确拿到替代文本。

<img src="docs/images/4.4-pill.png" width="420" alt="行内圆角描边标签与双向混排间距">

- [4.1 行内图片与内容模式裁切](docs/guide.md#41-行内图片与内容模式裁切)：把图片放进固定槽位并按 `.scaleAspectFit` / `.scaleAspectFill` 等模式裁切对齐。
- [4.2 行内嵌入真实按钮与惰性加载](docs/guide.md#42-行内嵌入真实按钮与惰性加载)：用 `provider` 在滑入视口时才创建真 `UIButton`，滑出自动卸载。
- [4.3 附件的复制与朗读替代文本](docs/guide.md#43-附件的复制与朗读替代文本)：为图片/视图绑定 `[官方认证]` 等复制和 VoiceOver 文本。
- [4.4 行内圆角标签](docs/guide.md#44-行内圆角标签)：`TextForgeBackground` 通过 `horizontalMargin` 自动隔离左右间距，不插空格、不破坏字符串下标。

### 5. 长列表异步排版与缓存

让预取、测高和显示共用同一份结果，避免长文在主线程卡顿掉帧，也解决首屏未预取时的零高度和快速滑动复用错乱问题。

<img src="docs/images/5.2-list-cache.png" width="420" alt="列表多级缓存共用测高与截断布局">

- [5.1 后台异步预排版与取消](docs/guide.md#51-后台异步预排版与取消)：拿到 Cell 实际宽度后异步排版，复用或宽度改变时取消旧任务。
- [5.2 列表多级缓存：预取、测高与显示共用](docs/guide.md#52-列表多级缓存预取测高与显示共用)：串联 `prefetchRowsAt`、`heightForRowAt` 与 `cellForRowAt` 的完整生产写法。

### 6. HTML 富文本与图文文章

用原生 `TextForgeLabel` 承接通知公告或图文长文章，比直接嵌 `WKWebView` 更轻、更好控制首屏高度，且支持宿主接管图片下载与缓存。

<img src="docs/images/6.2-html-reading.png" width="420" alt="应用阅读样式与宿主加载图片后的 HTML 文章效果">

- [6.1 轻量 HTML 片段异步转换](docs/guide.md#61-轻量-html-片段异步转换)：快速把带粗体、内联样式、列表和链接的 HTML 片段显示到标签上并接管链接点击。
- [6.2 阅读样式与宿主接管图片加载](docs/guide.md#62-阅读样式与宿主接管图片加载)：`TextForgeHTMLReadingStyle` 注入默认样式，宿主按 `didChangeSize` 增量刷新高度并支持切换文章时取消。

### 7. 进阶排版、自绘装饰与调试

按需扩展底层能力：头像文字环绕、搜索词矩形定位、自定义荧光笔与下划线，以及可视化排版调试线。

<img src="docs/images/7.3-drawing.png" width="420" alt="自定义跨行荧光笔底色与指定线宽的红色下划线">

- [7.1 文字环绕避让区域](docs/guide.md#71-文字环绕避让区域)：通过 `exclusionPaths` 让正文自动绕开左上角头像或角标。
- [7.2 离屏预排版与几何查询](docs/guide.md#72-离屏预排版与几何查询)：不建控件直接拿尺寸、查关键词跨行矩形 `rects(forRange:)`、查点击字符下标。
- [7.3 自定义绘制装饰](docs/guide.md#73-自定义绘制装饰)：用 `TextForgeDrawing` 画荧光笔、引用竖线或指定偏移的粗下划线。
- [7.4 排版调试叠层](docs/guide.md#74-排版调试叠层)：一键画出蓝框行高、红线基线、绿框外接矩形和橙色附件槽。

### 8. 更多实用场景（见指南第 8 章）

更多不需额外截图但日常开发高频用到的能力，统一整理在 [docs/guide.md §8](docs/guide.md#8-更多实用场景)：

- [8.1 去掉系统链接下划线，并用 `userInfo` 绑定业务模型](docs/guide.md#81-去掉链接下划线并绑定业务模型)
- [8.2 仅长按复制整段，并与拷贝菜单显隐联动高亮](docs/guide.md#82-仅长按复制整段并与菜单显隐联动)
- [8.3 在数据层生成带间距的 `NSAttributedString`](docs/guide.md#83-脱离控件在数据层生成带间距的富文本)
- [8.4 适配动态字号（Dynamic Type）与深浅色外观切换](docs/guide.md#84-适配动态字号与深浅色外观切换)
- [8.5 用全局开关统一开启排版调试叠层](docs/guide.md#85-全局开启排版调试叠层)

---

## 整页可运行示例

如果你想直接看多个能力在一个页面里怎么配合（而不是零散 API），仓库内置了 Swift 与 Objective-C 两套独立 Xcode 示例工程，详见 [运行说明与页面讲解](docs/recipes.md)：

- **[滚动信息流](docs/recipes.md#1-信息流滚动复用与展开)**：预取、冷启动测高、复用防串行、行内惰性按钮与「展开/收起全文」状态持久化。
- **[HTML 图文文章](docs/recipes.md#2-html-文章配图与取消)**：占位快照、等高图/变高图分批更新、失败降级与切文章取消旧图片请求。
- **[评论输入栏](docs/recipes.md#3-评论输入栏随内容增高)**：输入法选词校验、`#话题#` 高亮、UTF-16 计数与 `keyboardLayoutGuide` 自适应增高。

---

## 设计参考与致谢

TextForge 的设计出发点来自 [YYText](https://github.com/ibireme/YYText)（`YYLabel` / `YYTextView`），并在架构与细节上参考了以下开源项目（仅作设计参考，不引入任何外部依赖）：

- [Litext 3.6.7](https://github.com/Lakr233/Litext/tree/3.6.7)：原生视图附件与文本混排机制。
- [STULabel 0.8.12](https://github.com/stephan-tolksdorf/STULabel/tree/0.8.12)：行距、基线与截断布局思路。
- [MPITextKit](https://github.com/meitu/MPITextKit)：基于 TextKit 的异步排版与位图预绘。
- [DTCoreText](https://github.com/Cocoanetics/DTCoreText)：HTML 到原生富文本的导入策略。

<details>
<summary>维护者开发与验证命令（单元测试 / 端到端示例 / 文档校验）</summary>

```bash
# 运行 XCTest 单元测试（含与系统 UILabel 对照、选区、HTML 与输入框测试）
bash scripts/test-ios.sh booted

# 运行 Swift 与 Objective-C 双语言独立示例与场景自检
bash scripts/verify-ios.sh booted

# 编译校验 README.md 与 docs/guide.md 中的全部 Swift 6 / Objective-C 代码块与图片索引
python3 scripts/verify-readme.py

# 重新在模拟器渲染 docs/images/*.png 与顶部动态演示 docs/showcase/demo.gif
bash scripts/render-readme-images.sh booted
bash scripts/render-showcase.sh booted
```

</details>

## License

TextForge 采用 [Apache License 2.0](LICENSE) 开源许可。
