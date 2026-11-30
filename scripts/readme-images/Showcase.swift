import TextForge
import UIKit

/// 在模拟器渲染包含全部 7 大场景的带手机外壳实机演示动画帧，并输出 timeline.json 供打包 GIF/MP4。
@main
final class ShowcaseApp: UIResponder, UIApplicationDelegate {
    func application(
        _ application: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: session.role)
        config.delegateClass = ShowcaseScene.self
        return config
    }
}

final class ShowcaseScene: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = .light
        window.rootViewController = ShowcaseController()
        window.makeKeyAndVisible()
        self.window = window
    }
}

@MainActor
final class ShowcaseController: UIViewController {
    private var started = false
    private let docsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    private var frameIndex = 0
    private var timeline: [[String: Any]] = []

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started else { return }
        started = true
        view.backgroundColor = .white
        Task { @MainActor in
            await renderAllScenes()
            if let json = try? JSONSerialization.data(withJSONObject: timeline, options: []) {
                try? json.write(to: docsDir.appendingPathComponent("timeline.json"))
            }
            try? "DONE".write(to: docsDir.appendingPathComponent("result.txt"), atomically: true, encoding: .utf8)
        }
    }

    private func renderAllScenes() async {
        let shell = PhoneShell(contentHeight: 590)
        view.addSubview(shell)
        shell.frame = CGRect(origin: .zero, size: shell.bounds.size)

        await runScene1_LabelBasics(shell: shell)
        await runScene2_InteractionAndSelection(shell: shell)
        await runScene3_TextViewComposer(shell: shell)
        await runScene4_AttachmentsAndPills(shell: shell)
        await runScene5_AsyncAndListCache(shell: shell)
        await runScene6_HTMLArticle(shell: shell)
        await runScene7_AdvancedAndDebug(shell: shell)
    }

    private func capture(_ shell: PhoneShell, durationMs: Int) async {
        shell.layoutIfNeeded()
        try? await Task.sleep(nanoseconds: 30_000_000)
        shell.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: shell.bounds.size, format: format).image { ctx in
            shell.layer.render(in: ctx.cgContext)
        }
        guard let data = image.pngData() else { return }
        let name = String(format: "frame-%04d.png", frameIndex)
        frameIndex += 1
        try? data.write(to: docsDir.appendingPathComponent(name))
        timeline.append(["file": name, "durationMs": durationMs])
    }

    // MARK: - 1. 替换 UILabel（间距、固定行高、缩字、基线对齐）

    private func runScene1_LabelBasics(shell: PhoneShell) async {
        shell.setHeader(step: "1/7", title: "替换 UILabel · 排版与基线")
        shell.clearContent()
        let w = shell.contentView.bounds.width - 28
        let half = floor((w - 36) / 2)

        // Card 1: 内边距与间距 vs 固定行高
        let card1 = makeCard()
        let cap1 = makeCaption("1.1 内边距与行段距", width: w - 28)
        let spaced = TextForgeLabel()
        spaced.font = .systemFont(ofSize: 14)
        spaced.numberOfLines = 0
        spaced.backgroundColor = UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1)
        spaced.layer.cornerRadius = 8
        spaced.layer.masksToBounds = true
        spaced.contentInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        spaced.characterSpacing = 0.5
        spaced.lineSpacing = 5
        spaced.paragraphSpacing = 8
        spaced.text = "自带 contentInsets，无需外包容器；\n字距、行距与段后距直接生效。"
        fit(spaced, width: w - 28)

        let cap2 = makeCaption("1.2 固定行高（防大图标撑高单行）", width: w - 28)
        let hot = badge("HOT", color: .systemRed, size: CGSize(width: 34, height: 22))
        let font = UIFont.systemFont(ofSize: 14)
        let mixed = NSMutableAttributedString(string: "第一行文字\n第二行 ", attributes: [.font: font])
        mixed.append(TextForgeAttachment.image(hot, size: CGSize(width: 34, height: 22), font: font, alignment: .center))
        mixed.append(NSAttributedString(string: " 徽章\n第三行文字", attributes: [.font: font]))

        let nat = TextForgeLabel()
        nat.numberOfLines = 0
        nat.attributedText = mixed
        let linesDbg = TextForgeDebugOptions()
        linesDbg.lineColor = .systemBlue
        nat.debugOptions = linesDbg
        fit(nat, width: half)

        let fix = TextForgeLabel()
        fix.numberOfLines = 0
        fix.fixedLineHeight = 25
        fix.attributedText = mixed
        fix.debugOptions = linesDbg
        fit(fix, width: half)

        layoutCard(card1, originY: 12, width: w, items: [
            (cap1, 0), (spaced, 6), (cap2, 14),
        ])
        let rowY = card1.frame.height - 14
        nat.frame.origin = CGPoint(x: 14, y: rowY)
        fix.frame.origin = CGPoint(x: 14 + half + 8, y: rowY)
        card1.addSubview(nat)
        card1.addSubview(fix)
        card1.frame.size.height = rowY + max(nat.frame.height, fix.frame.height) + 14
        shell.contentView.addSubview(card1)

        // Card 2: 自动缩字 & UILabel 首行基线对齐
        let card2 = makeCard()
        let cap3 = makeCaption("1.3 多行自动缩字 + 1.4 基线对齐", width: w - 28)
        let shrink = TextForgeLabel(frame: CGRect(x: 0, y: 0, width: w - 28, height: 42))
        shrink.font = .boldSystemFont(ofSize: 17)
        shrink.numberOfLines = 2
        shrink.adjustsFontSizeToFitWidth = true
        shrink.minimumScaleFactor = 0.55
        shrink.backgroundColor = UIColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1)
        shrink.layer.cornerRadius = 8
        shrink.layer.masksToBounds = true
        shrink.contentInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        shrink.text = "两行也放不下的商品长标题会自动等比缩小字号直到完整展示"

        let price = UILabel()
        price.font = .boldSystemFont(ofSize: 26)
        price.text = "¥128"
        let detail = TextForgeLabel()
        detail.font = .systemFont(ofSize: 13)
        detail.textColor = .secondaryLabel
        let rawPrice = "已优惠 ¥20 查看明细"
        let pText = NSMutableAttributedString(string: rawPrice)
        TextForgeHighlight(color: .systemBlue, backgroundColor: nil).apply(to: pText, range: (rawPrice as NSString).range(of: "查看明细"))
        detail.attributedText = pText
        let stack = UIStackView(arrangedSubviews: [price, detail])
        stack.alignment = .firstBaseline
        stack.spacing = 8
        let sSize = stack.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        stack.frame = CGRect(origin: .zero, size: sSize)

        layoutCard(card2, originY: card1.frame.maxY + 12, width: w, items: [
            (cap3, 0), (shrink, 6), (stack, 12),
        ])
        shell.contentView.addSubview(card2)
        await capture(shell, durationMs: 1600)
    }

    // MARK: - 2. 交互点击、展开全文与自由选区

    private func runScene2_InteractionAndSelection(shell: PhoneShell) async {
        shell.setHeader(step: "2/7", title: "点击热区 · 展开全文 · 选区")
        shell.clearContent()
        let w = shell.contentView.bounds.width - 28

        // Card 1: 扩大热区高亮
        let card1 = makeCard()
        let cap1 = makeCaption("2.1 扩大点击热区 + 按住反馈", width: w - 28)
        let agree = TextForgeLabel()
        let agreeRaw = "请阅读《用户协议》后继续使用服务"
        let agreeAttr = NSMutableAttributedString(string: agreeRaw, attributes: [.font: UIFont.systemFont(ofSize: 15)])
        let hl = TextForgeHighlight(color: .systemBlue, backgroundColor: UIColor.systemBlue.withAlphaComponent(0.18))
        hl.highlightedTextColor = .systemIndigo
        hl.cornerRadius = 5
        hl.apply(to: agreeAttr, range: (agreeRaw as NSString).range(of: "《用户协议》"))
        agree.attributedText = agreeAttr
        agree.highlightTouchExtensionRadius = 10
        fit(agree, width: w - 28)
        layoutCard(card1, originY: 12, width: w, items: [(cap1, 0), (agree, 8)])
        shell.contentView.addSubview(card1)

        // Card 2: 展开全文
        let card2 = makeCard()
        let cap2 = makeCaption("2.2 尾部截断与「展开全文」", width: w - 28)
        let feed = TextForgeLabel()
        feed.font = .systemFont(ofSize: 15)
        feed.lineSpacing = 3
        feed.numberOfLines = 3
        feed.lineBreakMode = .byTruncatingTail
        feed.truncationToken = TextForgeContainer.readMoreToken(title: "…展开全文") { _, _, _, _ in }
        feed.text = "超过三行的信息流长评论会把默认省略号替换成可点的「…展开全文」，点击后自动将行数改为不限并通知列表刷新高度。"
        fit(feed, width: w - 28)
        layoutCard(card2, originY: card1.frame.maxY + 12, width: w, items: [(cap2, 0), (feed, 8)])
        shell.contentView.addSubview(card2)

        // Card 3: 长按选区与菜单
        let card3 = makeCard()
        let cap3 = makeCaption("2.3 自由选区拖动手柄与「引用」菜单", width: w - 28)
        let sel = TextForgeLabel()
        sel.font = .systemFont(ofSize: 15)
        sel.numberOfLines = 0
        sel.isSelectable = true
        sel.text = "长按正文按词选中，拖动两端手柄微调范围，并在菜单里追加「引用」按钮。"
        fit(sel, width: w - 28)
        layoutCard(card3, originY: card2.frame.maxY + 12, width: w, items: [(cap3, 0), (sel, 8)])
        shell.contentView.addSubview(card3)

        // 先展示常态
        await capture(shell, durationMs: 700)

        // 演示 1: 点击「…展开全文」并建立选区
        let tokenRect = feed.truncationTokenRect
        let tapDot = makeTapRing(center: CGPoint(x: card2.frame.minX + feed.frame.minX + tokenRect.midX,
                                                 y: card2.frame.minY + feed.frame.minY + tokenRect.midY))
        shell.contentView.addSubview(tapDot)
        await capture(shell, durationMs: 320)
        tapDot.removeFromSuperview()

        feed.numberOfLines = 0
        feed.truncationToken = nil
        fit(feed, width: w - 28)
        layoutCard(card2, originY: card1.frame.maxY + 12, width: w, items: [(cap2, 0), (feed, 8)])
        card3.frame.origin.y = card2.frame.maxY + 12

        let target = ((sel.text ?? "") as NSString).range(of: "拖动两端手柄")
        _ = sel.selectText(in: target)
        let menuBubble = makeMenuBubble(items: ["拷贝", "全选", "引用"], anchorX: card3.frame.midX, topY: card3.frame.maxY + 6)
        shell.contentView.addSubview(menuBubble)
        await capture(shell, durationMs: 1400)
        sel.clearSelection()
    }

    // MARK: - 3. 评论输入框 TextForgeTextView

    private func runScene3_TextViewComposer(shell: PhoneShell) async {
        shell.setHeader(step: "3/7", title: "输入框 · 高亮 · 限字 · 长高")
        shell.clearContent()
        let w = shell.contentView.bounds.width - 28

        let box = makeCard()
        let input = TextForgeTextView()
        input.font = .systemFont(ofSize: 16)
        input.placeholder = "写一条评论，支持 #话题# 和 @提及"
        input.minimumNumberOfLines = 1
        input.maximumNumberOfLines = 4
        input.maximumTextLength = 42
        input.backgroundColor = .clear
        input.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)

        let counter = UILabel()
        counter.font = .monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        counter.textColor = .secondaryLabel
        counter.text = "0 / 42 · UTF-16"

        let limitHint = UILabel()
        limitHint.font = .systemFont(ofSize: 12.5, weight: .medium)
        limitHint.textColor = .systemRed

        let send = UILabel()
        send.text = "发送"
        send.font = .systemFont(ofSize: 13, weight: .semibold)
        send.textAlignment = .center
        send.layer.cornerRadius = 14
        send.layer.masksToBounds = true
        send.backgroundColor = .systemGray5
        send.textColor = .tertiaryLabel

        box.addSubview(input)
        shell.contentView.addSubview(box)
        shell.contentView.addSubview(counter)
        shell.contentView.addSubview(limitHint)
        shell.contentView.addSubview(send)

        let innerW = w
        input.frame = CGRect(x: 0, y: 0, width: innerW, height: 44)
        func relayout() {
            let h = max(44, input.preferredHeight)
            input.frame = CGRect(x: 0, y: 0, width: innerW, height: h)
            box.frame = CGRect(x: 14, y: 18, width: innerW, height: h)
            counter.frame = CGRect(x: 16, y: box.frame.maxY + 12, width: 130, height: 26)
            limitHint.frame = CGRect(x: 148, y: box.frame.maxY + 12, width: 130, height: 26)
            send.frame = CGRect(x: box.frame.maxX - 64, y: box.frame.maxY + 12, width: 64, height: 28)
        }

        let regex = try! NSRegularExpression(pattern: "#[^#\\s]+#|@[\\p{Han}A-Za-z0-9_]+")
        input.onTextChange = { text in
            counter.text = "\((text as NSString).length) / 42 · UTF-16"
            let ok = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            send.backgroundColor = ok ? .systemBlue : .systemGray5
            send.textColor = ok ? .white : .tertiaryLabel
            input.updateTextAttributes { attr in
                let full = NSRange(location: 0, length: attr.length)
                attr.addAttribute(.foregroundColor, value: UIColor.label, range: full)
                for m in regex.matches(in: attr.string, range: full) {
                    attr.addAttribute(.foregroundColor, value: UIColor.systemBlue, range: m.range)
                }
            }
        }
        input.onTextLimitReached = {
            limitHint.text = "已达上限，保留完整😀"
        }

        relayout()
        await capture(shell, durationMs: 650)
        _ = input.becomeFirstResponder()

        for chunk in ["#周末# ", "去拍照，", "@设计同学 ", "看看效果\n", "第二行自动增高\n", "第三行继续增高\n", "第四行达到上限😀超出被安全截断"] {
            input.insertText(chunk)
            relayout()
            await capture(shell, durationMs: 260)
        }
        input.resignFirstResponder()
        await capture(shell, durationMs: 1100)
    }

    // MARK: - 4. 图文混排、行内按钮与圆角标签

    private func runScene4_AttachmentsAndPills(shell: PhoneShell) async {
        shell.setHeader(step: "4/7", title: "图文混排 · 按钮 · 圆角标签")
        shell.clearContent()
        let w = shell.contentView.bounds.width - 28
        let font = UIFont.systemFont(ofSize: 15)

        // Card 1: 行内真按钮 + 惰性徽章
        let card1 = makeCard()
        let cap1 = makeCaption("4.2 行内真 UIButton + 惰性 NEW 徽章", width: w - 28)
        let follow = UIButton(type: .system)
        follow.setTitle("关注", for: .normal)
        follow.titleLabel?.font = .boldSystemFont(ofSize: 12)
        follow.setTitleColor(.white, for: .normal)
        follow.backgroundColor = .systemBlue
        follow.layer.cornerRadius = 11

        let viewAttr = NSMutableAttributedString(string: "推荐作者 ", attributes: [.font: font])
        viewAttr.append(TextForgeAttachment.view(follow, size: CGSize(width: 56, height: 22), font: font, alignment: .center))
        viewAttr.append(NSAttributedString(string: " 新作品 ", attributes: [.font: font]))
        viewAttr.append(TextForgeAttachment.view(size: CGSize(width: 38, height: 18), font: font, alignment: .center) {
            let b = UILabel()
            b.text = "NEW"
            b.font = .boldSystemFont(ofSize: 11)
            b.textColor = .white
            b.backgroundColor = .systemOrange
            b.textAlignment = .center
            b.layer.cornerRadius = 4
            b.layer.masksToBounds = true
            return b
        })
        let vLabel = TextForgeLabel()
        vLabel.numberOfLines = 0
        vLabel.attributedText = viewAttr
        fit(vLabel, width: w - 28)
        layoutCard(card1, originY: 12, width: w, items: [(cap1, 0), (vLabel, 8)])
        shell.contentView.addSubview(card1)

        // Card 2: 复制与朗读文本 + 圆角标签
        let card2 = makeCard()
        let cap2 = makeCaption("4.3 复制/朗读替代 + 4.4 双向圆角标签", width: w - 28)
        let seal = UIImage(systemName: "checkmark.seal.fill")!.withTintColor(.systemBlue, renderingMode: .alwaysOriginal)
        let badgeStr = TextForgeAttachment.withTextAlternatives(
            TextForgeAttachment.image(seal, contentMode: .scaleAspectFit, size: CGSize(width: 18, height: 18), font: font, alignment: .center),
            copyText: "[官方认证]",
            accessibilityText: "官方认证徽章"
        )
        let mixText = NSMutableAttributedString(attributedString: badgeStr)
        mixText.append(NSAttributedString(string: " 置顶精选 ABC אבגד 发布", attributes: [.font: font]))

        let pill = TextForgeBackground(fillColor: UIColor.systemBlue.withAlphaComponent(0.12), cornerRadius: 5)
        pill.strokeColor = .systemBlue
        pill.strokeWidth = 1.5
        pill.insets = UIEdgeInsets(top: -1, left: -5, bottom: -1, right: -5)
        pill.apply(to: mixText, range: (mixText.string as NSString).range(of: "置顶"), horizontalMargin: 6)

        let rtl = TextForgeBackground(fillColor: UIColor.systemPurple.withAlphaComponent(0.15), cornerRadius: 4)
        rtl.insets = UIEdgeInsets(top: -1, left: -4, bottom: -1, right: -4)
        rtl.apply(to: mixText, range: (mixText.string as NSString).range(of: "אבגד"), horizontalMargin: 4)

        let mixLabel = TextForgeLabel()
        mixLabel.contentInsets = UIEdgeInsets(top: 2, left: 4, bottom: 2, right: 4)
        mixLabel.numberOfLines = 0
        mixLabel.attributedText = mixText
        fit(mixLabel, width: w - 28)

        let copyNote = UILabel()
        copyNote.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        copyNote.textColor = .secondaryLabel
        copyNote.numberOfLines = 0
        copyNote.text = "拷贝导出：" + TextForgeAttachment.copyText(for: mixText)
        fit(copyNote, width: w - 28)

        layoutCard(card2, originY: card1.frame.maxY + 12, width: w, items: [(cap2, 0), (mixLabel, 8), (copyNote, 8)])
        shell.contentView.addSubview(card2)

        await capture(shell, durationMs: 850)

        // 点击行内按钮切换「已关注」
        follow.setTitle("已关注", for: .normal)
        follow.backgroundColor = .systemGray4
        follow.setTitleColor(.label, for: .normal)
        await capture(shell, durationMs: 1000)
    }

    // MARK: - 5. 长列表异步排版与多级缓存

    private func runScene5_AsyncAndListCache(shell: PhoneShell) async {
        shell.setHeader(step: "5/7", title: "列表异步排版与多级缓存")
        shell.clearContent()
        let w = shell.contentView.bounds.width - 28
        let cache = TextForgeListLayoutCache()
        let font = UIFont.systemFont(ofSize: 14.5)
        let samples = [
            "第 1 条：命中预取缓存直接显示（1 行）",
            "第 2 条：prefetch 与 heightForRowAt 共用同一个 cachedSize 结果，首屏冷启动也能同步测出准确行高。",
            "第 3 条：超过三行的超长内容按列表容器配置自动截断并显示省略号，滚动复用时取消旧任务防止布局错位，位图淘汰后几何缓存仍然命中不会跳行。"
        ]
        var curY: CGFloat = 12
        for (idx, str) in samples.enumerated() {
            let card = makeCard()
            let box = TextForgeContainer(size: CGSize(width: w - 28, height: .greatestFiniteMagnitude))
            box.maximumNumberOfRows = 3
            box.lineBreakMode = .byTruncatingTail
            let item = TextForgeListItem(attributedText: NSAttributedString(string: str, attributes: [.font: font]), container: box)
            let layout = await withCheckedContinuation { (cont: CheckedContinuation<TextForgeLayout, Never>) in
                _ = cache.prepare(item, size: box.size, renderScale: 2, traitCollection: shell.traitCollection) { cont.resume(returning: $0) }
            }
            let cap = makeCaption("Cache 命中 · 行高 \(Int(ceil(layout.textBoundingSize.height)))pt", width: w - 28)
            let lbl = TextForgeLabel(frame: CGRect(x: 0, y: 0, width: w - 28, height: layout.textBoundingSize.height))
            lbl.textVerticalAlignment = .top
            lbl.textLayout = layout
            layoutCard(card, originY: curY, width: w, items: [(cap, 0), (lbl, 6)])
            shell.contentView.addSubview(card)
            curY = card.frame.maxY + 10
            if idx == 0 { await capture(shell, durationMs: 280) }
        }
        await capture(shell, durationMs: 1200)
    }

    // MARK: - 6. HTML 富文本与阅读样式配图

    private func runScene6_HTMLArticle(shell: PhoneShell) async {
        shell.setHeader(step: "6/7", title: "HTML 片段与图文文章")
        shell.clearContent()
        let w = shell.contentView.bounds.width - 28
        let innerW = w - 28

        let card = makeCard()
        let label = TextForgeLabel()
        label.numberOfLines = 0
        card.addSubview(label)
        shell.contentView.addSubview(card)

        let cover = UIGraphicsImageRenderer(size: CGSize(width: 600, height: 240)).image { ctx in
            let colors = [UIColor.systemTeal.cgColor, UIColor.systemIndigo.cgColor] as CFArray
            let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            ctx.cgContext.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 600, y: 240), options: [])
            let t = NSAttributedString(string: "周末徒步路线", attributes: [.font: UIFont.boldSystemFont(ofSize: 30), .foregroundColor: UIColor.white])
            let s = t.size()
            t.draw(at: CGPoint(x: (600 - s.width) / 2, y: (240 - s.height) / 2))
        }
        let placeholder = UIGraphicsImageRenderer(size: CGSize(width: innerW, height: 120)).image { _ in
            UIColor.systemGray5.setFill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: innerW, height: 120), cornerRadius: 8).fill()
            let t = NSAttributedString(string: "图片加载中…", attributes: [.font: UIFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: UIColor.secondaryLabel])
            let s = t.size()
            t.draw(at: CGPoint(x: (innerW - s.width) / 2, y: (120 - s.height) / 2))
        }

        let html = """
        <style>.tag { color: #d9480f; font-weight: 600 }</style>
        <h3>周末徒步路线</h3>
        <p>全程 <b>12 公里</b>，<span class="tag">新手友好</span>，详情见<a href="route">路线说明</a>。</p>
        <p><img src="cover.png" width="600" height="240" alt="封面"></p>
        <p>文字与占位先渲染，宿主接管图片缓存后再分批替换。</p>
        """
        let style = TextForgeHTMLReadingStyle()
        style.defaultFont = .systemFont(ofSize: 15)
        style.textColor = .label
        style.linkColor = .systemBlue
        style.underlinesLinks = false
        style.maximumImageWidth = innerW
        style.placeholderSize = CGSize(width: innerW, height: 120)
        style.placeholderImage = placeholder

        var deliverCover: (@Sendable (UIImage?) -> Void)?
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            _ = TextForgeHTML.importHTML(html, baseURL: URL(string: "https://example.com/a/"), readingStyle: style, imageLoader: { _, d in
                deliverCover = d
                return nil
            }, imageUpdate: { update in
                label.attributedText = update.attributedText
                self.fit(label, width: innerW)
                self.layoutCard(card, originY: 14, width: w, items: [(label, 0)])
                if update.isInitial { cont.resume() }
            }, completion: { _, _ in })
        }
        await capture(shell, durationMs: 750)
        deliverCover?(cover)
        try? await Task.sleep(nanoseconds: 100_000_000)
        await capture(shell, durationMs: 1200)
    }

    // MARK: - 7. 进阶排版：环绕、自绘装饰与调试叠层

    private func runScene7_AdvancedAndDebug(shell: PhoneShell) async {
        shell.setHeader(step: "7/7", title: "环绕 · 自绘 · 排版调试")
        shell.clearContent()
        let w = shell.contentView.bounds.width - 28

        // Card 1: 文字环绕
        let card1 = makeCard()
        let cap1 = makeCaption("7.1 头像文字环绕 + 7.3 自绘荧光笔/下划线", width: w - 28)
        let wrap = TextForgeLabel()
        wrap.font = .systemFont(ofSize: 14.5)
        wrap.numberOfLines = 0
        wrap.exclusionPaths = [UIBezierPath(rect: CGRect(x: 0, y: 0, width: 64, height: 58))]
        let wrapRaw = "个人主页介绍文字自动避开左上角的头像，排过头像底部后恢复整行宽度；重点内容刷上荧光笔，关键字加粗红下划线。"
        let wrapAttr = NSMutableAttributedString(string: wrapRaw, attributes: [.font: UIFont.systemFont(ofSize: 14.5)])
        let hlDraw = TextForgeDrawing { ctx, rect, first, last in
            var c: UIRectCorner = []
            if first { c.formUnion([.topLeft, .bottomLeft]) }
            if last { c.formUnion([.topRight, .bottomRight]) }
            let p = UIBezierPath(roundedRect: rect.insetBy(dx: 0, dy: 1), byRoundingCorners: c, cornerRadii: CGSize(width: 5, height: 5))
            ctx.setFillColor(UIColor.systemYellow.withAlphaComponent(0.55).cgColor)
            ctx.addPath(p.cgPath)
            ctx.fillPath()
        }
        hlDraw.apply(to: wrapAttr, range: (wrapRaw as NSString).range(of: "重点内容刷上荧光笔"))
        TextForgeDrawing.underline(color: .systemRed, width: 2, offset: 1).apply(to: wrapAttr, range: (wrapRaw as NSString).range(of: "粗红下划线"))
        wrap.attributedText = wrapAttr
        fit(wrap, width: w - 28)
        let avatar = UIImageView(image: UIImage(systemName: "person.crop.square.fill"))
        avatar.tintColor = .systemTeal
        avatar.frame = CGRect(x: 0, y: 0, width: 56, height: 56)
        wrap.addSubview(avatar)
        layoutCard(card1, originY: 12, width: w, items: [(cap1, 0), (wrap, 8)])
        shell.contentView.addSubview(card1)

        // Card 2: 排版调试叠层切换
        let card2 = makeCard()
        let cap2 = makeCaption("7.4 开启 debugOptions 画出基线、行框与槽位", width: w - 28)
        let dbgLabel = TextForgeLabel()
        let font = UIFont.systemFont(ofSize: 15)
        let mix = NSMutableAttributedString(string: "混排 ", attributes: [.font: font])
        mix.append(NSAttributedString(string: "大标题 ", attributes: [.font: UIFont.boldSystemFont(ofSize: 21)]))
        mix.append(TextForgeAttachment.image(badge("VIP", color: .systemPurple, size: CGSize(width: 30, height: 18)),
                                             size: CGSize(width: 30, height: 18), font: font, alignment: .center))
        mix.append(NSAttributedString(string: " 检查对齐基线与附件槽。", attributes: [.font: font]))
        dbgLabel.numberOfLines = 0
        dbgLabel.attributedText = mix
        fit(dbgLabel, width: w - 28)
        layoutCard(card2, originY: card1.frame.maxY + 12, width: w, items: [(cap2, 0), (dbgLabel, 8)])
        shell.contentView.addSubview(card2)

        await capture(shell, durationMs: 750)

        // 打开调试叠层
        dbgLabel.debugOptions = .standard()
        wrap.debugOptions = .standard()
        await capture(shell, durationMs: 1400)
    }

    // MARK: - Helpers

    @discardableResult
    private func fit<T: UIView>(_ view: T, width: CGFloat) -> T {
        let h = ceil(view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
        view.frame = CGRect(x: 0, y: 0, width: width, height: h)
        return view
    }

    private func makeCard() -> UIView {
        let card = UIView()
        card.backgroundColor = .white
        card.layer.cornerRadius = 14
        card.layer.borderWidth = 0.5
        card.layer.borderColor = UIColor(red: 0.85, green: 0.88, blue: 0.93, alpha: 1).cgColor
        return card
    }

    private func makeCaption(_ text: String, width: CGFloat) -> UILabel {
        let l = UILabel(frame: CGRect(x: 0, y: 0, width: width, height: 18))
        l.text = text
        l.font = .systemFont(ofSize: 12.5, weight: .semibold)
        l.textColor = UIColor(red: 0.23, green: 0.29, blue: 0.40, alpha: 1)
        return l
    }

    private func layoutCard(_ card: UIView, originY: CGFloat, width: CGFloat, items: [(UIView, CGFloat)]) {
        card.subviews.forEach { $0.removeFromSuperview() }
        var y: CGFloat = 14
        for (view, gap) in items {
            y += gap
            view.frame.origin = CGPoint(x: 14, y: y)
            card.addSubview(view)
            y += view.frame.height
        }
        card.frame = CGRect(x: 14, y: originY, width: width, height: y + 14)
    }

    private func badge(_ title: String, color: UIColor, size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in
            color.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 5).fill()
            let t = NSAttributedString(string: title, attributes: [.font: UIFont.boldSystemFont(ofSize: 11), .foregroundColor: UIColor.white])
            let s = t.size()
            t.draw(at: CGPoint(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2))
        }
    }

    private func makeTapRing(center: CGPoint) -> UIView {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: 32, height: 32))
        v.center = center
        v.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.22)
        v.layer.cornerRadius = 16
        v.layer.borderWidth = 1.5
        v.layer.borderColor = UIColor.systemBlue.cgColor
        return v
    }

    private func makeMenuBubble(items: [String], anchorX: CGFloat, topY: CGFloat) -> UIView {
        let pill = UIView(frame: CGRect(x: anchorX - 96, y: topY, width: 192, height: 32))
        pill.backgroundColor = UIColor(white: 0.14, alpha: 0.94)
        pill.layer.cornerRadius = 10
        let stack = UIStackView(frame: pill.bounds)
        stack.distribution = .fillEqually
        for title in items {
            let l = UILabel()
            l.text = title
            l.textColor = .white
            l.font = .systemFont(ofSize: 12.5, weight: .medium)
            l.textAlignment = .center
            stack.addArrangedSubview(l)
        }
        pill.addSubview(stack)
        return pill
    }
}

@MainActor
private final class PhoneShell: UIView {
    let contentView = UIView()
    private let titleLabel = UILabel()
    private let stepBadge = UILabel()

    init(contentHeight: CGFloat) {
        let screenW: CGFloat = 378
        let statusH: CGFloat = 48
        let navH: CGFloat = 38
        let homeH: CGFloat = 26
        let outerRim: CGFloat = 3.5
        let innerGlass: CGFloat = 7.5
        let screenH = statusH + navH + contentHeight + homeH
        let innerW = screenW + 2 * innerGlass
        let innerH = screenH + 2 * innerGlass
        let phoneW = innerW + 2 * outerRim
        let phoneH = innerH + 2 * outerRim
        let margin: CGFloat = 16

        super.init(frame: CGRect(x: 0, y: 0, width: phoneW + 2 * margin, height: phoneH + 2 * margin))
        backgroundColor = UIColor(red: 0.965, green: 0.973, blue: 0.984, alpha: 1)

        let phone = GradientRimView(frame: CGRect(x: margin, y: margin, width: phoneW, height: phoneH))
        phone.layer.cornerRadius = 49
        phone.layer.shadowColor = UIColor(red: 0.06, green: 0.09, blue: 0.16, alpha: 1).cgColor
        phone.layer.shadowOpacity = 0.22
        phone.layer.shadowOffset = CGSize(width: 0, height: 14)
        phone.layer.shadowRadius = 24
        addSubview(phone)

        let innerBezel = UIView(frame: CGRect(x: outerRim, y: outerRim, width: innerW, height: innerH))
        innerBezel.backgroundColor = UIColor(red: 0.04, green: 0.045, blue: 0.055, alpha: 1)
        innerBezel.layer.cornerRadius = 45.5
        innerBezel.layer.borderWidth = 0.8
        innerBezel.layer.borderColor = UIColor(white: 0.22, alpha: 0.8).cgColor
        phone.addSubview(innerBezel)

        let screen = UIView(frame: CGRect(x: innerGlass, y: innerGlass, width: screenW, height: screenH))
        screen.backgroundColor = UIColor(red: 0.949, green: 0.953, blue: 0.969, alpha: 1)
        screen.layer.cornerRadius = 38
        screen.layer.masksToBounds = true
        innerBezel.addSubview(screen)

        let header = UIView(frame: CGRect(x: 0, y: 0, width: screenW, height: statusH + navH))
        header.backgroundColor = UIColor(white: 1, alpha: 0.96)
        screen.addSubview(header)

        let time = UILabel(frame: CGRect(x: 32, y: 15, width: 48, height: 18))
        time.text = "9:41"
        time.font = .systemFont(ofSize: 14, weight: .semibold)
        header.addSubview(time)

        let island = UIView(frame: CGRect(x: (screenW - 92) / 2, y: 11, width: 92, height: 25))
        island.backgroundColor = .black
        island.layer.cornerRadius = 12.5
        let lens = UIView(frame: CGRect(x: 70, y: 7.5, width: 10, height: 10))
        lens.backgroundColor = UIColor(red: 0.08, green: 0.12, blue: 0.22, alpha: 1)
        lens.layer.cornerRadius = 5
        lens.layer.borderWidth = 1
        lens.layer.borderColor = UIColor(white: 0.16, alpha: 1).cgColor
        island.addSubview(lens)
        header.addSubview(island)

        let statusIcons = UIImageView(frame: CGRect(x: screenW - 92, y: 16, width: 64, height: 16))
        statusIcons.image = UIGraphicsImageRenderer(size: statusIcons.bounds.size).image { _ in
            UIColor.label.setFill()
            for idx in 0..<4 {
                let bh = CGFloat(4 + idx * 2)
                UIBezierPath(roundedRect: CGRect(x: CGFloat(idx) * 4.2, y: 12 - bh, width: 2.6, height: bh), cornerRadius: 1).fill()
            }
            if let wifi = UIImage(systemName: "wifi")?.withTintColor(.label, renderingMode: .alwaysOriginal) {
                wifi.draw(in: CGRect(x: 20, y: 1.5, width: 15, height: 12.5))
            }
            let bat = UIBezierPath(roundedRect: CGRect(x: 39, y: 2.5, width: 21, height: 10.5), cornerRadius: 2.8)
            bat.lineWidth = 1.1
            UIColor.label.withAlphaComponent(0.4).setStroke()
            bat.stroke()
            UIColor.label.setFill()
            UIBezierPath(roundedRect: CGRect(x: 41, y: 4.5, width: 16, height: 6.5), cornerRadius: 1.4).fill()
            UIBezierPath(roundedRect: CGRect(x: 61, y: 5.5, width: 1.8, height: 4.5), cornerRadius: 0.9).fill()
        }
        header.addSubview(statusIcons)

        stepBadge.frame = CGRect(x: 16, y: statusH + 7, width: 42, height: 20)
        stepBadge.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        stepBadge.textColor = .systemBlue
        stepBadge.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.12)
        stepBadge.textAlignment = .center
        stepBadge.layer.cornerRadius = 6
        stepBadge.layer.masksToBounds = true
        header.addSubview(stepBadge)

        titleLabel.frame = CGRect(x: 62, y: statusH + 5, width: screenW - 78, height: 24)
        titleLabel.font = .systemFont(ofSize: 15.5, weight: .semibold)
        titleLabel.textAlignment = .left
        header.addSubview(titleLabel)

        let sep = UIView(frame: CGRect(x: 0, y: statusH + navH - 0.5, width: screenW, height: 0.5))
        sep.backgroundColor = UIColor.separator.withAlphaComponent(0.35)
        header.addSubview(sep)

        contentView.frame = CGRect(x: 0, y: statusH + navH, width: screenW, height: contentHeight)
        screen.addSubview(contentView)

        let home = UIView(frame: CGRect(x: (screenW - 122) / 2, y: screenH - 13, width: 122, height: 4.5))
        home.backgroundColor = UIColor.label.withAlphaComponent(0.75)
        home.layer.cornerRadius = 2.25
        screen.addSubview(home)

        // 侧边按键
        let buttonColor = UIColor(red: 0.36, green: 0.39, blue: 0.45, alpha: 1)
        for (offsetY, h) in [(104, 22), (140, 40), (190, 40)] as [(CGFloat, CGFloat)] {
            let btn = UIView(frame: CGRect(x: phone.frame.minX - 2, y: phone.frame.minY + offsetY, width: 2, height: h))
            btn.backgroundColor = buttonColor
            btn.layer.cornerRadius = 1
            addSubview(btn)
        }
        let power = UIView(frame: CGRect(x: phone.frame.maxX, y: phone.frame.minY + 156, width: 2, height: 56))
        power.backgroundColor = buttonColor
        power.layer.cornerRadius = 1
        addSubview(power)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func setHeader(step: String, title: String) {
        stepBadge.text = step
        titleLabel.text = title
    }

    func clearContent() { contentView.subviews.forEach { $0.removeFromSuperview() } }
}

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
