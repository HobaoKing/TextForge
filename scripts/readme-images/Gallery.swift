import UIKit
@testable import TextForge   // 仅 3.1 的按压态需要内部绘制入口，其余示例只用公开接口

// README 配图的生成程序。前半部分每个以 `/// N.M` 开头的函数或类就是 README 对应小节的 Swift 示例，改动时两边一起改；
// `Gallery.renderAll()` 把示例放进卡片渲染成 PNG，文件名以小节编号开头。由 scripts/render-readme-images.sh 运行。

@main
final class GalleryApp: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = GalleryScene.self
        return configuration
    }
}

final class GalleryScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = GalleryViewController()
        window.makeKeyAndVisible()
        self.window = window
    }
}

final class GalleryViewController: UIViewController {
    private var started = false

    /// 窗口出现后渲染全部配图，写完后在沙盒里留下结果文件供脚本读取。
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started else { return }
        started = true
        view.backgroundColor = .systemBackground
        Task { @MainActor in
            let gallery = Gallery(host: view)
            await gallery.renderAll()
            gallery.finish()
        }
    }
}

// MARK: - 1. 替换 UILabel

/// 1.1 内边距与字距、行距、段距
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

/// 1.2 固定行高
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

/// 1.3 自动缩字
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

/// 1.4 与系统 UILabel 的一致性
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

// MARK: - 2. 图文混排与行内标签

/// 2.1 图片附件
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

/// 2.2 视图附件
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

/// 2.3 附件的复制与朗读文本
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

/// 2.4 行内圆角标签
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

// MARK: - 3. 交互与选区

/// 3.1 高亮点击与热区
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

/// 3.2 选区与复制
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

// MARK: - 4. 复杂排版

/// 4.1 截断与展开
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

/// 4.2 文字环绕
@MainActor
func configureWrappingLabel(_ label: TextForgeLabel) {
    label.font = .systemFont(ofSize: 15)
    label.numberOfLines = 0
    label.contentInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
    // 坐标以扣除内边距后的内容区左上角为原点：左上角留出 64×64 的头像和 8 点间距
    label.exclusionPaths = [UIBezierPath(rect: CGRect(x: 0, y: 0, width: 72, height: 68))]
    label.text = "正文避开左上角的头像，先排在它的右侧。头像高 64 点，旁边能放下四行文字；排过头像底部之后恢复整行宽度，继续往下排，直到全部内容结束。"
}

/// 4.3 预排版与几何查询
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

/// 4.4 自定义绘制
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

/// 4.5 排版调试叠层
@MainActor
func enableLayoutDebugging(for label: TextForgeLabel) {
    label.debugOptions = .standard()   // 只调试这一个标签；设回 nil 关闭
    // TextForgeDebugOptions.shared = .standard()   // 对之后创建或重新赋值的全部标签生效
}

// MARK: - 5. 异步排版与列表缓存

/// 5.1 异步预排版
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

/// 5.2 列表缓存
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

// MARK: - 6. HTML 导入

/// 6.1 HTML 片段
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

/// 6.2 阅读样式与图片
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

// MARK: - 7. 输入框 TextForgeTextView

/// 7.1 占位与就地高亮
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

/// 7.2 字数上限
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

/// 7.3 高度自适应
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

// MARK: - 渲染

@MainActor
final class Gallery {
    /// 一格内容：可选的小标题和一个已经定好尺寸的视图。
    typealias Panel = (caption: String?, view: UIView)

    /// 卡片内容区的宽度，单位为点（配合 398pt 手机屏幕宽度）。
    static let width: CGFloat = 350
    private let host: UIView
    private let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var failures: [String] = []
    private let panelColor = UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1)

    private static let screenTitles: [String: String] = [
        "1.1-spacing": "间距与内边距",
        "1.2-fixed-line-height": "固定行高与垂直对齐",
        "1.3-shrink": "单行与多行缩字",
        "1.4-uilabel-parity": "UILabel 基线与行高一致",
        "2.1-highlight": "局部点击与扩大热区",
        "2.2-truncation": "尾部截断与展开全文",
        "2.3-selection": "长按选区与菜单",
        "3.1-placeholder-highlight": "占位与就地高亮",
        "3.2-text-limit": "UTF-16 字数上限",
        "3.3-auto-height": "输入框高度自适应",
        "4.1-image-attachment": "行内图片与裁切",
        "4.2-view-attachment": "行内视图与惰性加载",
        "4.3-attachment-text": "附件复制与朗读文本",
        "4.4-pill": "行内圆角标签",
        "5.1-async": "后台异步预排版",
        "5.2-list-cache": "列表多级缓存",
        "6.1-html": "HTML 片段转换",
        "6.2-html-reading": "阅读样式与图片加载",
        "7.1-exclusion": "文字环绕避让",
        "7.2-layout-query": "离屏排版与几何查询",
        "7.3-drawing": "自定义绘制装饰",
        "7.4-debug": "排版调试叠层",
    ]

    init(host: UIView) { self.host = host }

    /// 两栏并排时每栏的宽度。
    private var half: CGFloat { floor((Self.width - 12) / 2) }

    /// 按给定宽度把视图的高度定为内容高度。
    @discardableResult
    private func fit<T: UIView>(_ view: T, width: CGFloat) -> T {
        let height = view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        view.frame = CGRect(x: 0, y: 0, width: width, height: ceil(height))
        return view
    }

    /// 把若干行内容排进白色圆角卡片并套上精致 iPhone 外壳，渲染成 2x PNG 写入沙盒。
    /// prepare 在内容就位后、截图前执行，用于需要标签已在窗口里才能做的事（如建立选区）。
    private func save(_ name: String, _ rows: [[Panel]], prepare: (() -> Void)? = nil) async {
        let padding: CGFloat = 14, gap: CGFloat = 12
        let screenInset: CGFloat = 12
        let outerRim: CGFloat = 3.5
        let innerGlass: CGFloat = 7.5
        let outerMargin: CGFloat = 16
        let statusBarHeight: CGFloat = 48
        let navBarHeight: CGFloat = 38
        let homeBarHeight: CGFloat = 26

        let canvas = UIView()
        canvas.backgroundColor = UIColor(red: 0.965, green: 0.973, blue: 0.984, alpha: 1)

        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 0.5
        card.layer.borderColor = UIColor(red: 0.85, green: 0.88, blue: 0.93, alpha: 1).cgColor
        card.layer.shadowColor = UIColor(red: 0.08, green: 0.12, blue: 0.22, alpha: 1).cgColor
        card.layer.shadowOpacity = 0.05
        card.layer.shadowOffset = CGSize(width: 0, height: 2)
        card.layer.shadowRadius = 6

        let screen = UIView()
        screen.backgroundColor = UIColor(red: 0.949, green: 0.953, blue: 0.969, alpha: 1)
        screen.layer.cornerRadius = 38
        screen.layer.masksToBounds = true

        // 内层纯黑玻璃边框
        let innerBezel = UIView()
        innerBezel.backgroundColor = UIColor(red: 0.04, green: 0.045, blue: 0.055, alpha: 1)
        innerBezel.layer.cornerRadius = 45.5
        innerBezel.layer.borderWidth = 0.8
        innerBezel.layer.borderColor = UIColor(white: 0.22, alpha: 0.8).cgColor

        // 外层钛金属质感边框
        let phone = GradientRimView()
        phone.layer.cornerRadius = 49
        phone.layer.shadowColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1).cgColor
        phone.layer.shadowOpacity = 0.22
        phone.layer.shadowOffset = CGSize(width: 0, height: 14)
        phone.layer.shadowRadius = 24

        canvas.addSubview(phone)
        phone.addSubview(innerBezel)
        innerBezel.addSubview(screen)
        screen.addSubview(card)
        // 先挂进窗口再放内容：已经在窗口里的输入框和标签换父视图时不会经历离开窗口。
        host.addSubview(canvas)

        var y = padding
        for row in rows {
            let width = floor((Self.width - gap * CGFloat(row.count - 1)) / CGFloat(row.count))
            var rowHeight: CGFloat = 0
            for (index, panel) in row.enumerated() {
                let x = padding + CGFloat(index) * (width + gap)
                var top = y
                if let caption = panel.caption {
                    let label = UILabel(frame: CGRect(x: x, y: top, width: width, height: 17))
                    label.font = .systemFont(ofSize: 12.5, weight: .semibold)
                    label.textColor = UIColor(red: 0.23, green: 0.29, blue: 0.40, alpha: 1)
                    label.adjustsFontSizeToFitWidth = true
                    label.minimumScaleFactor = 0.78
                    label.text = caption
                    card.addSubview(label)
                    top += 23
                }
                panel.view.frame.origin = CGPoint(x: x, y: top)
                card.addSubview(panel.view)
                rowHeight = max(rowHeight, top - y + panel.view.frame.height)
            }
            y += rowHeight + padding
        }

        let cardWidth = Self.width + 2 * padding
        let screenWidth = cardWidth + 2 * screenInset
        let topChromeH = statusBarHeight + navBarHeight
        // 保证最小屏幕高度使手机外壳始终维持修长比例，避免矮内容被压成扁饼
        let minBodyHeight: CGFloat = 290
        let contentBlockH = max(y + 24, minBodyHeight)
        let cardY = topChromeH + floor((contentBlockH - y) / 2)
        card.frame = CGRect(x: screenInset, y: cardY, width: cardWidth, height: y)

        let screenHeight = topChromeH + contentBlockH + homeBarHeight
        screen.frame = CGRect(x: innerGlass, y: innerGlass, width: screenWidth, height: screenHeight)

        let innerW = screenWidth + 2 * innerGlass
        let innerH = screenHeight + 2 * innerGlass
        innerBezel.frame = CGRect(x: outerRim, y: outerRim, width: innerW, height: innerH)

        let phoneWidth = innerW + 2 * outerRim
        let phoneHeight = innerH + 2 * outerRim
        phone.frame = CGRect(x: outerMargin, y: outerMargin, width: phoneWidth, height: phoneHeight)
        canvas.frame = CGRect(x: 0, y: 0, width: phoneWidth + 2 * outerMargin, height: phoneHeight + 2 * outerMargin)

        // 手机外壳状态栏、灵动岛、导航栏与底部指示条
        addPhoneChrome(to: screen, width: screenWidth, height: screenHeight, statusBarHeight: statusBarHeight,
                       navBarHeight: navBarHeight, title: Self.screenTitles[name] ?? name)
        addSideButtons(to: canvas, phoneFrame: phone.frame)

        canvas.layoutIfNeeded()
        prepare?()
        // 视图附件、选区手柄和输入框的文字都在布局后才就位。
        try? await Task.sleep(nanoseconds: 80_000_000)
        canvas.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: canvas.bounds.size, format: format).image { context in
            canvas.layer.render(in: context.cgContext)
        }
        canvas.removeFromSuperview()
        do {
            guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: directory.appendingPathComponent(name + ".png"))
        } catch {
            failures.append("\(name): \(error)")
        }
    }

    private func addPhoneChrome(
        to screen: UIView,
        width: CGFloat,
        height: CGFloat,
        statusBarHeight: CGFloat,
        navBarHeight: CGFloat,
        title: String
    ) {
        let headerBg = UIView(frame: CGRect(x: 0, y: 0, width: width, height: statusBarHeight + navBarHeight))
        headerBg.backgroundColor = UIColor(white: 1, alpha: 0.96)
        screen.insertSubview(headerBg, at: 0)

        let timeLabel = UILabel(frame: CGRect(x: 32, y: 15, width: 48, height: 18))
        timeLabel.text = "9:41"
        timeLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        timeLabel.textColor = .label
        headerBg.addSubview(timeLabel)

        let island = UIView(frame: CGRect(x: (width - 92) / 2, y: 11, width: 92, height: 25))
        island.backgroundColor = .black
        island.layer.cornerRadius = 12.5
        let lens = UIView(frame: CGRect(x: 70, y: 7.5, width: 10, height: 10))
        lens.backgroundColor = UIColor(red: 0.08, green: 0.12, blue: 0.22, alpha: 1)
        lens.layer.cornerRadius = 5
        lens.layer.borderWidth = 1
        lens.layer.borderColor = UIColor(white: 0.16, alpha: 1).cgColor
        island.addSubview(lens)
        headerBg.addSubview(island)

        let statusIcons = UIImageView(frame: CGRect(x: width - 92, y: 16, width: 64, height: 16))
        statusIcons.image = renderStatusIcons(size: statusIcons.bounds.size)
        headerBg.addSubview(statusIcons)

        let titleLabel = UILabel(frame: CGRect(x: 24, y: statusBarHeight + 4, width: width - 48, height: 26))
        titleLabel.text = title
        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.85
        headerBg.addSubview(titleLabel)

        let separator = UIView(frame: CGRect(x: 0, y: statusBarHeight + navBarHeight - 0.5, width: width, height: 0.5))
        separator.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        headerBg.addSubview(separator)

        let homeIndicator = UIView(frame: CGRect(x: (width - 122) / 2, y: height - 13, width: 122, height: 4.5))
        homeIndicator.backgroundColor = UIColor.label.withAlphaComponent(0.75)
        homeIndicator.layer.cornerRadius = 2.25
        screen.addSubview(homeIndicator)
    }

    private func addSideButtons(to canvas: UIView, phoneFrame: CGRect) {
        let buttonColor = UIColor(red: 0.36, green: 0.39, blue: 0.45, alpha: 1)
        let leftHeights: [(CGFloat, CGFloat)] = [(104, 22), (140, 40), (190, 40)]
        for (offsetY, h) in leftHeights {
            guard offsetY + h < phoneFrame.height - 46 else { continue }
            let btn = UIView(frame: CGRect(x: phoneFrame.minX - 2, y: phoneFrame.minY + offsetY, width: 2, height: h))
            btn.backgroundColor = buttonColor
            btn.layer.cornerRadius = 1
            canvas.addSubview(btn)
        }
        if 220 < phoneFrame.height - 46 {
            let power = UIView(frame: CGRect(x: phoneFrame.maxX, y: phoneFrame.minY + 156, width: 2, height: 56))
            power.backgroundColor = buttonColor
            power.layer.cornerRadius = 1
            canvas.addSubview(power)
        }
    }

    private func renderStatusIcons(size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.label.setFill()
            for idx in 0..<4 {
                let barHeight = CGFloat(4 + idx * 2)
                UIBezierPath(roundedRect: CGRect(x: CGFloat(idx) * 4.2, y: 12 - barHeight, width: 2.6, height: barHeight), cornerRadius: 1).fill()
            }
            if let wifi = UIImage(systemName: "wifi")?.withTintColor(.label, renderingMode: .alwaysOriginal) {
                wifi.draw(in: CGRect(x: 20, y: 1.5, width: 15, height: 12.5))
            }
            let batteryOutline = UIBezierPath(roundedRect: CGRect(x: 39, y: 2.5, width: 21, height: 10.5), cornerRadius: 2.8)
            batteryOutline.lineWidth = 1.1
            UIColor.label.withAlphaComponent(0.4).setStroke()
            batteryOutline.stroke()
            UIColor.label.setFill()
            UIBezierPath(roundedRect: CGRect(x: 41, y: 4.5, width: 16, height: 6.5), cornerRadius: 1.4).fill()
            UIBezierPath(roundedRect: CGRect(x: 61, y: 5.5, width: 1.8, height: 4.5), cornerRadius: 0.9).fill()
        }
    }

    /// 给内容视图垫一层浅灰底，便于看出控件的边界和内边距。
    @discardableResult
    private func boxed(_ view: UIView) -> UIView {
        view.backgroundColor = panelColor
        return view
    }

    /// 写出结果文件：全部成功为 DONE，否则逐行列出失败项。
    func finish() {
        let result = failures.isEmpty ? "DONE" : failures.joined(separator: "\n")
        try? result.write(to: directory.appendingPathComponent("result.txt"), atomically: true, encoding: .utf8)
    }

    /// 文字颜色为白色的圆角色块图片，用作示例里的徽章。
    private func badge(_ title: String, color: UIColor, size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in
            color.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 5).fill()
            let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 11), .foregroundColor: UIColor.white]
            let text = NSAttributedString(string: title, attributes: attributes)
            let bounds = text.size()
            text.draw(at: CGPoint(x: (size.width - bounds.width) / 2, y: (size.height - bounds.height) / 2))
        }
    }

    func renderAll() async {
        await render1()
        await render2()
        await render3()
        await render4()
        await render5()
        await render6()
        await render7()
    }

    // MARK: 1

    private func render1() async {
        // 1.1：同样的文字，左边是系统标签
        let plain = UILabel()
        plain.font = .systemFont(ofSize: 15)
        plain.numberOfLines = 0
        plain.text = makeSpacedLabel().text
        await save("1.1-spacing", [[("UILabel", boxed(fit(plain, width: half))),
                                    ("内边距 + 字距、行距、段距", boxed(fit(makeSpacedLabel(), width: half)))]])

        // 1.2：行框用调试叠层画出来
        let hot = badge("HOT", color: .systemRed, size: CGSize(width: 34, height: 24))
        let lines = TextForgeDebugOptions()
        lines.lineColor = .systemBlue
        let natural = makeFixedLineHeightLabel(badge: hot)
        natural.fixedLineHeight = 0
        let fixed = makeFixedLineHeightLabel(badge: hot)
        for label in [natural, fixed] { label.debugOptions = lines }
        let alignments: [(String, TextForgeVerticalAlignment)] = [("贴顶", .top), ("居中", .center), ("贴底", .bottom)]
        let alignmentPanels: [Panel] = alignments.map { caption, alignment in
            let label = makeFixedLineHeightLabel(badge: hot, alignment: alignment)
            label.text = "正文"
            label.textAlignment = .center
            label.frame = CGRect(x: 0, y: 0, width: 99, height: 64)
            return (caption, boxed(label))
        }
        await save("1.2-fixed-line-height", [[("自然行高：第二行被图标撑高", boxed(fit(natural, width: half))),
                                              ("固定：每行 26 点", boxed(fit(fixed, width: half)))], alignmentPanels])

        // 1.3
        let off = makeShrinkingTitleLabel()
        off.adjustsFontSizeToFitWidth = false
        let multi = makeShrinkingTitleLabel()
        multi.numberOfLines = 2
        multi.text = "两行也放不下的长标题同样会缩小字号，直到全文在两行里完整显示出来为止，不再出现省略号"
        multi.textTapAction = { _, _, _, _ in }
        multi.frame = CGRect(x: 0, y: 0, width: Self.width, height: 48)
        await save("1.3-shrink", [[("未开启：末尾截断", boxed(fit(off, width: Self.width)))],
                                  [("单行缩字", boxed(fit(makeShrinkingTitleLabel(), width: Self.width)))],
                                  [("两行、固定高度 48 点", boxed(multi))]])

        // 1.4：基线对齐，以及加了点击回调后高度不变
        let row = makePriceRow()
        let size = row.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        row.frame = CGRect(origin: .zero, size: size)
        row.layoutIfNeeded()
        let stage = UIView(frame: CGRect(x: 0, y: 0, width: Self.width, height: size.height))
        if let price = row.arrangedSubviews.first as? UILabel {
            let guide = UIView(frame: CGRect(x: 0, y: price.frame.minY + price.font.ascender, width: Self.width, height: 0.5))
            guide.backgroundColor = .systemRed
            stage.addSubview(guide)
        }
        stage.addSubview(row)
        let title = "二十四号的纯中文标题折成三行"
        let system = UILabel()
        system.font = .boldSystemFont(ofSize: 24)
        system.numberOfLines = 0
        system.text = title
        let forged = TextForgeLabel()
        forged.font = .boldSystemFont(ofSize: 24)
        forged.numberOfLines = 0
        forged.text = title
        forged.textTapAction = { _, _, _, _ in }
        fit(system, width: half)
        fit(forged, width: half)
        await save("1.4-uilabel-parity", [
            [("UILabel 与带高亮的 TextForgeLabel 首行基线对齐（红线）", stage)],
            [("UILabel：高 \(Int(system.frame.height)) 点", boxed(system)),
             ("加点击回调后：高 \(Int(forged.frame.height)) 点", boxed(forged))],
        ])
    }

    // MARK: 2

    private func render2() async {
        let font = UIFont.systemFont(ofSize: 15)

        // 2.1：48×24 的横向图片放进 28×28 的槽，槽的边框用调试叠层画出
        let wide = UIGraphicsImageRenderer(size: CGSize(width: 48, height: 24)).image { context in
            let colors = [UIColor.systemTeal.cgColor, UIColor.systemIndigo.cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 48, y: 0), options: [])
            UIColor.white.setFill()
            UIBezierPath(ovalIn: CGRect(x: 4, y: 4, width: 16, height: 16)).fill()
        }
        let modes = TextForgeLabel()
        modes.numberOfLines = 0
        modes.lineSpacing = 6
        modes.attributedText = makeImageAttachmentText(icon: wide, font: font)
        let slots = TextForgeDebugOptions()
        slots.attachmentColor = .systemOrange
        modes.debugOptions = slots
        let original = UIImageView(image: wide)
        original.frame = CGRect(x: 0, y: 0, width: 48, height: 24)
        let originalStage = UIView(frame: CGRect(x: 0, y: 0, width: half, height: 24))
        originalStage.addSubview(original)
        await save("4.1-image-attachment", [[("原图 48×24", originalStage)],
                                            [("放进 28×28 的槽（橙色框）", fit(modes, width: Self.width))]])

        // 4.2
        let button = UIButton(type: .system)
        button.setTitle("关注", for: .normal)
        button.titleLabel?.font = .boldSystemFont(ofSize: 12)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = .systemBlue
        button.layer.cornerRadius = 12
        let views = TextForgeLabel()
        views.numberOfLines = 0
        views.attributedText = makeViewAttachmentText(followButton: button, font: font)
        await save("4.2-view-attachment", [[(nil, fit(views, width: Self.width))]])

        // 4.3：下面两行是接口实际返回的字符串
        let seal = UIImage(systemName: "checkmark.seal.fill")!.withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
        let text = makeBadgeText(icon: seal, font: font)
        let shown = TextForgeLabel()
        shown.attributedText = text
        let copied = UILabel()
        copied.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        copied.textColor = .secondaryLabel
        copied.numberOfLines = 0
        copied.text = "复制得到：" + TextForgeAttachment.copyText(for: text) + "\n朗读内容：" + TextForgeAttachment.accessibilityText(for: text)
        await save("4.3-attachment-text", [[("显示", fit(shown, width: Self.width))],
                                           [("copyText(for:) 与 accessibilityText(for:)", fit(copied, width: Self.width))]])

        // 4.4
        let pills = TextForgeLabel()
        configurePillLabel(pills)
        await save("4.4-pill", [[(nil, fit(pills, width: Self.width))]])
    }

    // MARK: 3

    private func render3() async {
        // 3.1：上面是常态，虚线为扩大后的触摸范围；下面是按住时的样子
        let label = TextForgeLabel()
        configureAgreementLabel(label)
        fit(label, width: Self.width)
        let raw = label.attributedText?.string ?? ""
        let range = (raw as NSString).range(of: "《用户协议》")
        let normal = UIView(frame: CGRect(x: 0, y: 0, width: Self.width, height: label.frame.height + 20))
        label.frame.origin.y = 10
        normal.addSubview(label)
        let radius = label.highlightTouchExtensionRadius
        let area = label.rect(forRange: range).offsetBy(dx: 0, dy: label.frame.minY).insetBy(dx: -radius, dy: -radius)
        let dashed = CAShapeLayer()
        dashed.path = UIBezierPath(roundedRect: area, cornerRadius: radius).cgPath
        dashed.strokeColor = UIColor.systemGreen.cgColor
        dashed.fillColor = UIColor.systemGreen.withAlphaComponent(0.08).cgColor
        dashed.lineDashPattern = [4, 3]
        normal.layer.addSublayer(dashed)

        let pressedLabel = TextForgeLabel()
        configureAgreementLabel(pressedLabel)
        fit(pressedLabel, width: Self.width)
        var pressed: UIView = pressedLabel
        if let layout = pressedLabel.displayedTextLayout,
           let highlight = TextForgeHighlight.highlight(in: layout.attributedText, at: range.location) {
            pressed = PressedPreview(layout: layout, range: range, highlight: highlight, frame: pressedLabel.bounds)
        } else {
            failures.append("3.1: pressed state unavailable")
        }
        await save("2.1-highlight", [[("常态，虚线内都算点中", normal)], [("按住时", pressed)]])

        // 2.3
        let selectable = TextForgeLabel()
        configureSelectableLabel(selectable)
        fit(selectable, width: Self.width)
        let stage = UIView(frame: CGRect(x: 0, y: 0, width: Self.width, height: selectable.frame.height + 16))
        selectable.frame.origin.y = 8
        stage.addSubview(selectable)
        let target = ((selectable.text ?? "") as NSString).range(of: "拖动两端的手柄")
        // 选区底色和手柄是标签的子视图，随标签一起渲染；标签进了窗口才能建立选区。
        await save("2.3-selection", [[(nil, stage)]]) {
            if !selectable.selectText(in: target) { self.failures.append("2.3: selection failed") }
        }
        selectable.clearSelection()
    }

    // MARK: 4

    private func render4() async {
        // 2.2
        let collapsed = TextForgeLabel()
        configureReadMoreLabel(collapsed) {}
        let expanded = TextForgeLabel()
        var expandedByAction = false
        configureReadMoreLabel(expanded) { expandedByAction = true }
        fit(expanded, width: Self.width)
        if let action = expanded.accessibilityCustomActions?.first {
            _ = action.actionHandler?(action)
        }
        if !expandedByAction || expanded.numberOfLines != 0 {
            failures.append("2.2: read-more action did not expand")
        }
        await save("2.2-truncation", [[("收起：numberOfLines = 3", fit(collapsed, width: Self.width))],
                                      [("点击后：numberOfLines = 0", fit(expanded, width: Self.width))]])

        // 7.1：头像是普通子视图，放在让出来的位置上
        let wrapped = TextForgeLabel()
        configureWrappingLabel(wrapped)
        boxed(fit(wrapped, width: Self.width))
        let avatar = UIImageView(image: UIImage(systemName: "person.crop.square.fill"))
        avatar.tintColor = .systemTeal
        avatar.contentMode = .scaleAspectFill
        avatar.frame = CGRect(x: 12, y: 10, width: 64, height: 64)
        wrapped.addSubview(avatar)
        await save("7.1-exclusion", [[(nil, wrapped)]])

        // 7.2：叠加的行框、基线和关键词矩形都取自布局的查询结果
        let body = NSAttributedString(
            string: "预排版把测量从控件里拿出来，可以查到每一行的范围、矩形和基线，也能查到任意一段文字在布局里的位置。",
            attributes: [.font: UIFont.systemFont(ofSize: 15)]
        )
        let keyword = "每一行的范围、矩形和基线"
        let measured = makeSearchPreview(text: body, keyword: keyword, width: Self.width)
        guard let layout = measured.textLayout else {
            failures.append("7.2: search preview has no layout")
            return
        }
        boxed(measured)
        let frames = CAShapeLayer()
        let framePath = UIBezierPath()
        let baselines = CAShapeLayer()
        let baselinePath = UIBezierPath()
        for line in layout.lines {
            framePath.append(UIBezierPath(rect: line.rect))
            baselinePath.move(to: CGPoint(x: line.rect.minX, y: line.baseline))
            baselinePath.addLine(to: CGPoint(x: line.rect.maxX, y: line.baseline))
        }
        frames.path = framePath.cgPath
        frames.strokeColor = UIColor.systemBlue.withAlphaComponent(0.6).cgColor
        frames.fillColor = nil
        frames.lineWidth = 0.5
        baselines.path = baselinePath.cgPath
        baselines.strokeColor = UIColor.systemRed.cgColor
        baselines.lineWidth = 0.5
        measured.layer.addSublayer(frames)
        measured.layer.addSublayer(baselines)
        await save("7.2-layout-query", [[("蓝框 lines[i].rect，红线 baseline，橙底 rects(forRange:)", measured)]])

        // 7.3
        let drawn = TextForgeLabel()
        configureDecoratedLabel(drawn)
        await save("7.3-drawing", [[(nil, fit(drawn, width: Self.width))]])

        // 7.4
        let font = UIFont.systemFont(ofSize: 15)
        let mixed = NSMutableAttributedString(string: "调试叠层 ", attributes: [.font: font])
        mixed.append(NSAttributedString(string: "大号 Title ", attributes: [.font: UIFont.boldSystemFont(ofSize: 22)]))
        mixed.append(TextForgeAttachment.image(badge("VIP", color: .systemPurple, size: CGSize(width: 30, height: 18)),
                                               size: CGSize(width: 30, height: 18), font: font, alignment: .center))
        mixed.append(NSAttributedString(string: " 画出行框、基线、外接矩形和附件槽。", attributes: [.font: font]))
        let debugged = TextForgeLabel()
        debugged.numberOfLines = 0
        debugged.attributedText = mixed
        enableLayoutDebugging(for: debugged)
        await save("7.4-debug", [[("蓝：行框　红：基线　绿：外接矩形　橙：附件槽", fit(debugged, width: Self.width))]])
    }

    // MARK: 5

    private func render5() async {
        let font = UIFont.systemFont(ofSize: 15)

        // 5.1：等后台排版交付后再截图
        let article = NSAttributedString(
            string: "正文很长时，把排版和绘制放到后台。这张卡片里的文字先在后台排好并画成位图，回到主线程后直接贴上去；期间 Cell 被复用就取消，旧内容不会再显示出来。",
            attributes: [.font: font]
        )
        let cell = ArticleCell(style: .default, reuseIdentifier: nil)
        cell.frame = CGRect(x: 0, y: 0, width: Self.width, height: 10)
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            cell.bind(article) { done.resume() }
            cell.layoutIfNeeded()
        }
        fit(cell.body, width: Self.width)
        await save("5.1-async", [[(nil, cell.body)]])

        // 5.2：三条内容经同一个缓存排版，行高取自 cachedSize
        let feed = FeedLayouts()
        let traits = host.traitCollection
        let size = CGSize(width: Self.width, height: .greatestFiniteMagnitude)
        let texts = [
            "第一条：只有一行。",
            "第二条：内容多一些，折成两行以后高度也跟着变，行高直接从缓存里读。",
            "第三条：超过三行的内容按容器的行数上限截断，末尾显示省略号。预取和绑定用的是同一份排版结果，滚动时不会重复计算，换肤也不需要重新排版。",
        ]
        let items = texts.map { feed.makeItem(NSAttributedString(string: $0, attributes: [.font: font]), width: Self.width) }
        let coldHeights = items.map { feed.height(for: $0, size: size, traits: traits) }
        for item in items {
            await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
                _ = feed.cache.prepare(item, size: size, renderScale: traits.displayScale, traitCollection: traits) { _ in done.resume() }
            }
        }
        let list = UIView()
        var y: CGFloat = 0
        for (index, item) in items.enumerated() {
            let height = feed.cache.cachedSize(for: item, size: size, traitCollection: traits)?.cgSizeValue.height ?? 0
            if height == 0 || height != coldHeights[index] { failures.append("5.2: row \(index) cold/cache height mismatch") }
            let label = TextForgeLabel(frame: CGRect(x: 0, y: y + 8, width: Self.width, height: height))
            label.textVerticalAlignment = .top
            if feed.bind(label, item: item, size: size, traits: traits) != nil { failures.append("5.2: row \(index) missed the cache") }
            list.addSubview(label)
            y += height + 16
            if index < items.count - 1 {
                let separator = UIView(frame: CGRect(x: 0, y: y, width: Self.width, height: 0.5))
                separator.backgroundColor = .separator
                list.addSubview(separator)
            }
        }
        list.frame = CGRect(x: 0, y: 0, width: Self.width, height: y)
        await save("5.2-list-cache", [[(nil, list)]])
    }

    // MARK: 6

    private func render6() async {
        // 6.1
        let snippet = TextForgeLabel()
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            loadHTMLSnippet(into: snippet, onLink: { _ in }) { done.resume() }
        }
        if (snippet.attributedText?.length ?? 0) == 0 { failures.append("6.1: empty HTML result") }
        await save("6.1-html", [[(nil, fit(snippet, width: Self.width))]])

        // 6.2：图片由宿主提供，这里直接交一张本地生成的图
        let cover = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 300)).image { context in
            let colors = [UIColor.systemTeal.cgColor, UIColor.systemGreen.cgColor] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 600, y: 300), options: [])
            UIColor.white.withAlphaComponent(0.85).setFill()
            let hill = UIBezierPath()
            hill.move(to: CGPoint(x: 0, y: 300))
            hill.addLine(to: CGPoint(x: 180, y: 120))
            hill.addLine(to: CGPoint(x: 300, y: 220))
            hill.addLine(to: CGPoint(x: 430, y: 80))
            hill.addLine(to: CGPoint(x: 600, y: 300))
            hill.close()
            hill.fill()
        }
        let html = """
        <style>.tag { color: #d9480f; font-weight: 600 }</style>
        <h3>周末徒步路线</h3>
        <p>全程 <b>12 公里</b>，<span class="tag">新手友好</span>，详情见<a href="route">路线说明</a>。</p>
        <p><img src="cover.png" width="600" height="300" alt="路线封面"></p>
        <p>出发前请确认天气。</p>
        """
        let articleLabel = TextForgeLabel()
        var requested: [URL] = []
        var task: TextForgeHTMLImportTask?
        let importError = await withCheckedContinuation { (done: CheckedContinuation<Error?, Never>) in
            task = importArticle(html, baseURL: URL(string: "https://example.com/articles/")!, into: articleLabel, width: Self.width, imageLoader: { url, deliver in
                requested.append(url)
                deliver(cover)
                return nil
            }, completion: { error in done.resume(returning: error) })
        }
        _ = task
        if let importError { failures.append("6.2: \(importError)") }
        if requested.map(\.absoluteString) != ["https://example.com/articles/cover.png"] { failures.append("6.2: image requests \(requested)") }
        await save("6.2-html-reading", [[(nil, fit(articleLabel, width: Self.width))]])
    }

    // MARK: 7

    private func render7() async {
        // 7.1：上面为空时的占位，下面是输入后的就地高亮
        let composer = ComposerDelegate()
        let empty = TextForgeTextView(frame: CGRect(x: 0, y: 0, width: Self.width, height: 44))
        composer.configure(empty)
        let typed = TextForgeTextView(frame: CGRect(x: 0, y: 0, width: Self.width, height: 66))
        composer.configure(typed)
        host.addSubview(typed)
        _ = typed.becomeFirstResponder()
        typed.insertText("今天试了 #TextForge# 的输入框，@设计同学 来看看效果")
        typed.resignFirstResponder()
        await save("3.1-placeholder-highlight", [[("没有内容时显示占位", boxed(empty))], [("输入后话题和提及变色", boxed(typed))]])

        // 3.2：输入超出上限的文字，只留下前 20 个 UTF-16 代码单元
        let limited = TextForgeTextView(frame: CGRect(x: 0, y: 0, width: Self.width, height: 66))
        let counter = UILabel(frame: CGRect(x: 0, y: 70, width: Self.width, height: 16))
        counter.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        counter.textColor = .secondaryLabel
        counter.textAlignment = .right
        counter.text = "0/20"
        let hint = UILabel(frame: CGRect(x: 0, y: 70, width: Self.width, height: 16))
        hint.font = .systemFont(ofSize: 12)
        hint.textColor = .systemRed
        configureLimitedInput(limited, counter: counter, hint: hint)
        let limitStage = UIView(frame: CGRect(x: 0, y: 0, width: Self.width, height: 86))
        limitStage.addSubview(boxed(limited))
        limitStage.addSubview(hint)
        limitStage.addSubview(counter)
        host.addSubview(limitStage)
        _ = limited.becomeFirstResponder()
        let typedText = "一二三四五六七八九十一二三四五六七八😀十后面这些字放不下"
        limited.insertText(typedText)
        limited.resignFirstResponder()
        if (limited.text as NSString).length != 20 || counter.text != "20/20" || hint.text == nil {
            failures.append("3.2: limit not enforced: \(limited.text ?? "")")
        }
        await save("3.2-text-limit", [[("输入长度为 \((typedText as NSString).length) 的内容后，只留下前 20", limitStage)]])

        // 3.3：一行、三行、超过四行
        var panels: [[Panel]] = []
        for (caption, lines) in [("1 行", 1), ("3 行", 3), ("7 行：停在 4 行的高度，框内滚动", 7)] {
            let input = TextForgeTextView(frame: CGRect(x: 0, y: 0, width: Self.width, height: 10))
            configureGrowingInput(input, usesFrameLayout: true)
            host.addSubview(input)
            _ = input.becomeFirstResponder()
            input.insertText((1...lines).map { "第 \($0) 行内容" }.joined(separator: "\n"))
            input.resignFirstResponder()
            input.layoutIfNeeded()
            if input.frame.height != input.preferredHeight { failures.append("3.3: height \(input.frame.height) vs \(input.preferredHeight)") }
            panels.append([(caption + "，高 \(Int(input.preferredHeight)) 点", boxed(input))])
        }
        await save("3.3-auto-height", panels)
        withExtendedLifetime(composer) {}
    }
}

/// 钛金属边框渐变层，让手机外壳更有真实机身质感。
private final class GradientRimView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }

    override init(frame: CGRect) {
        super.init(frame: frame)
        if let gradient = layer as? CAGradientLayer {
            gradient.colors = [
                UIColor(red: 0.45, green: 0.48, blue: 0.54, alpha: 1).cgColor,
                UIColor(red: 0.24, green: 0.26, blue: 0.31, alpha: 1).cgColor,
                UIColor(red: 0.36, green: 0.39, blue: 0.45, alpha: 1).cgColor,
                UIColor(red: 0.22, green: 0.24, blue: 0.29, alpha: 1).cgColor,
            ]
            gradient.locations = [0.0, 0.28, 0.65, 1.0]
            gradient.startPoint = CGPoint(x: 0.1, y: 0.0)
            gradient.endPoint = CGPoint(x: 0.9, y: 1.0)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }
}

/// 用布局的内部绘制入口画出某段高亮被按住时的样子，与标签在触摸期间的绘制走同一段代码。
private final class PressedPreview: UIView {
    private let layout: TextForgeLayout
    private let range: NSRange
    private let highlight: TextForgeHighlight

    init(layout: TextForgeLayout, range: NSRange, highlight: TextForgeHighlight, frame: CGRect) {
        self.layout = layout
        self.range = range
        self.highlight = highlight
        super.init(frame: frame)
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ rect: CGRect) {
        let top = max(0, bounds.height - layout.textBoundingSize.height) / 2
        layout.draw(at: CGPoint(x: layout.insets.left, y: layout.insets.top + top), activeRange: range, activeInToken: false,
                    activeBackground: highlight.pressedBackground, activeForeground: highlight.highlightedTextColor,
                    highlightedColor: nil, clip: bounds, traits: traitCollection)
    }
}
