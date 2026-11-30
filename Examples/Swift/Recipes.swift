import TextForge
import UIKit

/// 从菜单进入，也可由验证脚本直接打开一个场景。
@MainActor
enum Recipe: String, CaseIterable {
    case feed, article, composer

    var title: String {
        switch self {
        case .feed: "滚动信息流"
        case .article: "HTML 文章页"
        case .composer: "评论输入栏"
        }
    }

    var subtitle: String {
        switch self {
        case .feed: "预取、复用，以及展开和收起"
        case .article: "图片占位、失败和换文"
        case .composer: "话题高亮、计数和高度自适应"
        }
    }

    func makeScreen() -> UIViewController {
        switch self {
        case .feed: FeedRecipe()
        case .article: ArticleRecipe()
        case .composer: ComposerRecipe()
        }
    }

    static var selected: Self? {
        let prefix = "--recipe-"
        return ProcessInfo.processInfo.arguments.filter { $0.hasPrefix(prefix) }
            .compactMap { Self(rawValue: String($0.dropFirst(prefix.count))) }.first
    }

    static var verifying: Bool { ProcessInfo.processInfo.arguments.contains("--verify-recipe") }

    static func report(_ failures: [String]) {
        guard verifying else { return }
        let file = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("result.txt")
        try? (failures.isEmpty ? "PASS" : failures.joined(separator: "\n")).write(to: file, atomically: true, encoding: .utf8)
    }
}

@MainActor
final class RecipeMenu: UITableViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "TextForge"
        navigationController?.navigationBar.prefersLargeTitles = true
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { Recipe.allCases.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "recipe") ?? UITableViewCell(style: .default, reuseIdentifier: "recipe")
        let recipe = Recipe.allCases[indexPath.row]
        var content = cell.defaultContentConfiguration()
        content.text = recipe.title
        content.secondaryText = recipe.subtitle
        cell.contentConfiguration = content
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        navigationController?.pushViewController(Recipe.allCases[indexPath.row].makeScreen(), animated: true)
    }
}

// MARK: - 1. 信息流

private final class FeedRecipeCell: UITableViewCell {
    let body = TextForgeLabel()
    var row: Int?
    var task: TextForgeLayoutTask?
    var binding = UUID()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        body.textVerticalAlignment = .top
        body.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(body)
        NSLayoutConstraint.activate([
            body.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            body.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            body.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            body.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        ])
    }
    required init?(coder: NSCoder) { nil }

    override func prepareForReuse() {
        super.prepareForReuse()
        reset()
    }

    func reset() {
        task?.cancel()
        task = nil
        binding = UUID()
        row = nil
        body.textLayout = nil
        body.attributedText = nil
        body.truncationToken = nil
    }
}

private final class FeedRecipe: UITableViewController, UITableViewDataSourcePrefetching {
    private let cache = TextForgeListLayoutCache()
    private var expanded = Set<Int>()
    private var entries: [Int: (TextForgeListItem, TextForgeContainer)] = [:]
    private var prefetches: [IndexPath: TextForgeLayoutTask] = [:]
    private var width: CGFloat = 0
    private var checked = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "滚动信息流"
        tableView.register(FeedRecipeCell.self, forCellReuseIdentifier: "feed")
        tableView.insetsContentViewsToSafeArea = false   // Cell 与测量使用相同宽度
        tableView.separatorInset = UIEdgeInsets(top: 0, left: 16, bottom: 0, right: 16)
        tableView.prefetchDataSource = self
        tableView.estimatedRowHeight = 85
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let next = max(1, tableView.bounds.width - 32)
        guard width != next else { return }
        width = next
        reloadForNewConstraints()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard isViewLoaded, let previousTraitCollection,
              previousTraitCollection.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory else { return }
        reloadForNewConstraints()
    }

    private func reloadForNewConstraints() {
        prefetches.values.forEach { $0.cancel() }
        prefetches.removeAll()
        tableView.visibleCells.compactMap { $0 as? FeedRecipeCell }.forEach { $0.reset() }
        entries.removeAll()
        tableView.reloadData()
    }

    private var size: CGSize { CGSize(width: width, height: .greatestFiniteMagnitude) }

    private func entry(_ row: Int) -> (TextForgeListItem, TextForgeContainer) {
        if let entry = entries[row] { return entry }
        let font = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traitCollection)
        let paragraphs = [
            "点末尾的「展开全文」可以读完整内容，再点「收起全文」恢复。展开后也可以滚到下面再回来，状态不会丢失。",
            "滚动时，列表会提前准备下一批内容。第一次看到一条内容，没预取到也能正常测高和显示。",
            "此行展示行内徽章。正文变宽、变窄或系统字号改变时，表格会用新的尺寸重新排版。"
        ]
        let body = NSMutableAttributedString(string: "第 \(row + 1) 条 · ", attributes: [.font: font, .foregroundColor: UIColor.secondaryLabel])
        if row % 3 == 2 {
            // 只在进入视口时创建；每个条目拥有自己的按钮和回调。
            let attachment = TextForgeAttachment.view(size: CGSize(width: 64, height: 44), font: font, alignment: .center) { [weak self] in
                var config = UIButton.Configuration.tinted()
                config.contentInsets = NSDirectionalEdgeInsets(top: 4, leading: 8, bottom: 4, trailing: 8)
                config.title = "详情"
                let button = UIButton(configuration: config)
                button.titleLabel?.numberOfLines = 1
                button.addAction(UIAction { _ in self?.toggle(row) }, for: .touchUpInside)
                return button
            }
            body.append(TextForgeAttachment.withTextAlternatives(attachment, copyText: "[详情按钮]", accessibilityText: "详情"))
            body.append(NSAttributedString(string: " ", attributes: [.font: font]))
        }
        let paragraph = paragraphs[row % paragraphs.count]
        let copy = row % 3 == 1 ? paragraph : [paragraph, paragraph].joined(separator: "\n")
        body.append(NSAttributedString(string: copy, attributes: [.font: font, .foregroundColor: UIColor.label]))
        let box = TextForgeContainer(size: size)
        if expanded.contains(row) {
            let title = "\n收起全文"
            let collapse = NSMutableAttributedString(string: title, attributes: [.font: font])
            let highlight = TextForgeHighlight(color: .link, backgroundColor: nil)
            highlight.tapAction = { [weak self] _, _, _, _ in self?.toggle(row) }
            highlight.apply(to: collapse, range: (title as NSString).range(of: "收起全文"))
            body.append(collapse)
        } else {
            box.maximumNumberOfRows = 3
            box.lineBreakMode = .byTruncatingTail
            box.truncationToken = TextForgeContainer.readMoreToken(title: "…展开全文") { [weak self] _, _, _, _ in self?.toggle(row) }
        }
        let entry = (TextForgeListItem(attributedText: body, container: box), box)
        entries[row] = entry
        return entry
    }

    private func toggle(_ row: Int) {
        if expanded.remove(row) == nil { expanded.insert(row) }
        entries[row] = nil
        let index = IndexPath(row: row, section: 0)
        prefetches.removeValue(forKey: index)?.cancel()
        tableView.reloadRows(at: [index], with: .none)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { width > 0 ? 36 : 0 }

    override func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat {
        let (item, box) = entry(indexPath.row)
        // 首屏不保证经过预取。缓存未命中时用同样的容器测量，不返回零高度。
        let height = cache.cachedSize(for: item, size: size, traitCollection: traitCollection)?.cgSizeValue.height
            ?? TextForgeLayout(container: box, attributedText: item.attributedText).textBoundingSize.height
        return ceil(height) + 24
    }

    private func bind(_ cell: FeedRecipeCell, row: Int) {
        cell.reset()   // 重新绑定同一个 cell 时不一定调用 prepareForReuse
        cell.row = row
        let (item, box) = entry(row)
        let size = self.size
        let traits = traitCollection
        if let cached = cache.cachedLayout(for: item, size: size, traitCollection: traits) {
            cell.body.textLayout = cached
            return
        }
        // 先显示当前正文。它与预取使用相同的限行和截断规则。
        cell.body.numberOfLines = box.maximumNumberOfRows
        cell.body.lineBreakMode = box.lineBreakMode
        cell.body.truncationToken = box.truncationToken
        cell.body.attributedText = item.attributedText
        let binding = cell.binding
        cell.task = cache.prepare(item, size: size, renderScale: traits.displayScale, traitCollection: traits) { [weak self, weak cell] layout in
            guard let self, let cell, cell.row == row, cell.binding == binding, self.size == size else { return }
            cell.body.textLayout = layout
            cell.task = nil
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "feed", for: indexPath) as! FeedRecipeCell
        bind(cell, row: indexPath.row)
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if expanded.contains(indexPath.row) { toggle(indexPath.row) }
    }

    func tableView(_ tableView: UITableView, prefetchRowsAt indexPaths: [IndexPath]) {
        for index in indexPaths where prefetches[index] == nil {
            prefetches[index] = cache.prepare(entry(index.row).0, size: size, renderScale: traitCollection.displayScale,
                                              traitCollection: traitCollection) { [weak self] _ in
                self?.prefetches[index] = nil
            }
        }
    }

    func tableView(_ tableView: UITableView, cancelPrefetchingForRowsAt indexPaths: [IndexPath]) {
        indexPaths.forEach { prefetches.removeValue(forKey: $0)?.cancel() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard Recipe.verifying, !checked else { return }
        checked = true
        let coldRow = IndexPath(row: 33, section: 0)
        let coldItem = entry(coldRow.row).0
        let cold = cache.cachedSize(for: coldItem, size: size, traitCollection: traitCollection) == nil
            && tableView(tableView, heightForRowAt: coldRow) > 24
        tableView(tableView, prefetchRowsAt: [coldRow])
        let prefetch = prefetches[coldRow]
        tableView(tableView, cancelPrefetchingForRowsAt: [coldRow])
        let cancelled = prefetch?.isCancelled == true && prefetches[coldRow] == nil
        let row = IndexPath(row: 0, section: 0)
        let closed = tableView(tableView, heightForRowAt: row)
        // 从可见 Cell 的动作入口展开和收起，而不是直接改状态。
        func activate(_ title: String) -> Bool {
            tableView.layoutIfNeeded()
            guard let label = (tableView.cellForRow(at: row) as? FeedRecipeCell)?.body,
                  abs(label.bounds.width - width) < 0.5,
                  let action = label.accessibilityCustomActions?.first(where: { $0.name.contains(title) }) else { return false }
            return action.actionHandler?(action) == true
        }
        let didExpand = activate("展开全文")
        let open = tableView(tableView, heightForRowAt: row)
        let didCollapse = activate("收起全文")
        let closedAgain = tableView(tableView, heightForRowAt: row)
        let cell = FeedRecipeCell(style: .default, reuseIdentifier: nil)
        bind(cell, row: 34)
        let old = cell.task
        bind(cell, row: 35)
        let newText = cell.body.attributedText?.string.hasPrefix("第 36 条") == true
        Recipe.report(cold && cancelled && didExpand && didCollapse && closedAgain == closed && open > closed
                      && old?.isCancelled == true && newText
                      ? [] : ["Feed: cold height, prefetch cancellation, expansion or stale binding"])
    }
}

// MARK: - 2. HTML 文章

private final class ArticleRecipe: UIViewController {
    private let body = TextForgeLabel()
    private let hint = UILabel()
    private let scroll = UIScrollView()
    private var bodyHeight: NSLayoutConstraint!
    private var task: TextForgeHTMLImportTask?
    private var page = 0
    private var width: CGFloat = 0
    private var revision = UUID()
    private var verificationStarted = false
    private var cancelledInitialLoader = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "HTML 文章页"
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "换一篇", style: .plain, target: self, action: #selector(switchArticle))
        hint.font = .preferredFont(forTextStyle: .footnote)
        hint.textColor = .secondaryLabel
        hint.numberOfLines = 0
        body.textVerticalAlignment = .top
        body.numberOfLines = 0
        body.isSelectable = true
        body.selectionActions = [TextForgeSelectionAction(title: "引用") { [weak self] label, text, _ in
            self?.hint.text = "已引用：\(text)"
            label.clearSelection()
        }]
        body.highlightTapAction = { [weak self] _, text, range, _ in
            guard let url = text.attribute(.link, at: range.location, effectiveRange: nil) as? URL,
                  url.scheme == "https", url.host == "example.invalid", url.path == "/trails/details" else { return }
            let details = UIAlertController(title: "路线详情", message: "这是示例的站内页面，不会访问网络。", preferredStyle: .alert)
            details.addAction(UIAlertAction(title: "返回文章", style: .default))
            self?.present(details, animated: true)
        }
        bodyHeight = body.heightAnchor.constraint(equalToConstant: 0)
        bodyHeight.isActive = true
        let stack = UIStackView(arrangedSubviews: [hint, body])
        stack.axis = .vertical
        stack.spacing = 16
        scroll.translatesAutoresizingMaskIntoConstraints = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        scroll.addSubview(stack)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            scroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor), scroll.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: safe.topAnchor), scroll.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -20),
            stack.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor, constant: -40)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let next = scroll.bounds.width - 40
        if next > 0, next != width { width = next; loadArticle() }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if isMovingFromParent { task?.cancel() }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        guard isViewLoaded, let previousTraitCollection, width > 0 else { return }
        if previousTraitCollection.hasDifferentColorAppearance(comparedTo: traitCollection)
            || previousTraitCollection.preferredContentSizeCategory != traitCollection.preferredContentSizeCategory { loadArticle() }
    }

    @objc private func switchArticle() {
        page = 1 - page
        if width > 0 { loadArticle() }
    }

    private func loadArticle() {
        task?.cancel()
        revision = UUID()
        let active = revision, article = page
        let title = article == 0 ? "沿海散步" : "山间来信"
        let html = """
        <h2>\(title)</h2><p>这是本地演示。试试<a href="details">路线详情</a>，或长按正文复制。</p>
        <img src="cover.png" width="720" height="260" alt="路线封面">
        <p>下一张没有声明高度，图片到达后页面会重新布局。</p><img src="view.png" width="300" alt="沿途风景">
        <p>最后一张模拟失败，保留占位。</p><img src="missing.png" width="300" height="60" alt="图片加载失败">
        """
        body.attributedText = nil
        bodyHeight.constant = 0
        hint.text = "正在读入文章…"
        let style = TextForgeHTMLReadingStyle()
        style.defaultFont = .preferredFont(forTextStyle: .body, compatibleWith: traitCollection)
        style.textColor = UIColor.label.resolvedColor(with: traitCollection)
        style.linkColor = UIColor.link.resolvedColor(with: traitCollection)
        style.maximumImageWidth = width
        style.placeholderSize = CGSize(width: 240, height: 84)
        style.placeholderImage = Self.tile(UIColor(white: 0.35, alpha: 1), title: "图片占位", size: style.placeholderSize)
        var receivedSnapshot = false
        var sawFixedSizeUpdate = false
        var sawResizedUpdate = false
        task = TextForgeHTML.importHTML(html, baseURL: URL(string: "https://example.invalid/trails/"), readingStyle: style,
            imageLoader: { [weak self] url, deliver in
                let name = url.lastPathComponent
                let delay = name == "cover.png" ? 0.55 : name == "view.png" ? 1.2 : 1.7
                let work = DispatchWorkItem {
                    if name == "missing.png" { deliver(nil); return }
                    let color = article == 0 ? UIColor(red: 0.05, green: 0.37, blue: 0.40, alpha: 1) : UIColor.systemIndigo
                    deliver(Self.tile(color, title: name == "cover.png" ? title : "沿途风景", size: CGSize(width: 540, height: 220)))
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
                return {
                    work.cancel()
                    if article == 0 { self?.cancelledInitialLoader = true }
                }
            }, imageUpdate: { [weak self] batch in
                guard let self, self.revision == active else { return }
                receivedSnapshot = true
                let previousHeight = self.bodyHeight.constant
                self.body.attributedText = batch.attributedText
                // 占位先测一次；只换图不换尺寸时沿用旧高度。
                if batch.isInitial || batch.didChangeSize { self.measureBody() }
                if !batch.isInitial && !batch.isFinal {
                    if batch.didChangeSize { sawResizedUpdate = self.bodyHeight.constant != previousHeight }
                    else { sawFixedSizeUpdate = self.bodyHeight.constant == previousHeight }
                }
                if batch.isInitial { self.hint.text = "等待配图…" }
                else if batch.isFinal { self.hint.text = "加载结束 · 失败的图片保留占位" }
                else { self.hint.text = batch.didChangeSize ? "图片尺寸变化，已更新正文高度" : "已更新配图，正文高度不变" }
                if batch.isInitial, Recipe.verifying, !self.verificationStarted {
                    self.verificationStarted = true
                    // 等旧图片请求真的开始，再切换内容。
                    DispatchQueue.main.async { [weak self] in self?.switchArticle() }
                }
            }, completion: { [weak self] text, error in
                guard let self, self.revision == active else { return }
                if let error { self.hint.text = "导入失败：\(error.localizedDescription)" }
                else if !receivedSnapshot { self.body.attributedText = text; self.measureBody() }
                self.task = nil
                if Recipe.verifying, article == 1 {
                    let actual = self.body.attributedText.map(TextForgeAttachment.copyText(for:)) ?? ""
                    var failures: [String] = []
                    if !self.cancelledInitialLoader || !sawFixedSizeUpdate || !sawResizedUpdate || error != nil
                        || !actual.contains(title) || actual.contains("沿海散步") || !actual.contains("图片加载失败") {
                        failures.append("Article: cancelled loader, image height or stale article")
                    }
                    // 通过控件的动作入口验证链接解析与站内路由。
                    self.view.layoutIfNeeded()
                    let action = self.body.accessibilityCustomActions?.first { $0.name == "路线详情" }
                    let opened = action.map { $0.actionHandler?($0) == true } ?? false
                    if !opened || (self.presentedViewController as? UIAlertController)?.title != "路线详情" {
                        failures.append("Article: link did not open the local details")
                    }
                    Recipe.report(failures)
                }
            })
    }

    private func measureBody() {
        bodyHeight.constant = ceil(body.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
    }

    private static func tile(_ color: UIColor, title: String, size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { renderer in
            color.setFill()
            renderer.fill(CGRect(origin: .zero, size: size))
            let attrs: [NSAttributedString.Key: Any] = [.foregroundColor: UIColor.white, .font: UIFont.boldSystemFont(ofSize: 27)]
            let text = NSAttributedString(string: title, attributes: attrs)
            text.draw(at: CGPoint(x: (size.width - text.size().width) / 2, y: (size.height - text.size().height) / 2))
        }
    }
}

// MARK: - 3. 评论输入栏

private final class ComposerRecipe: UIViewController, UITextViewDelegate {
    private let input = TextForgeTextView()
    private let counter = UILabel()
    private let preview = UILabel()
    private let sendButton = UIButton(configuration: .filled())
    private let limit = 80
    private let draftKey = "textforge.example.commentDraft"
    private let pattern = try! NSRegularExpression(pattern: "#[^#\\s]+#|@[\\p{Han}A-Za-z0-9_]+")
    private var checked = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "评论输入栏"
        view.backgroundColor = .systemBackground
        input.font = .preferredFont(forTextStyle: .body)
        input.adjustsFontForContentSizeCategory = true
        input.placeholder = "写一条评论，用 #话题# 或 @提及"
        input.minimumNumberOfLines = 1
        input.maximumNumberOfLines = 4
        input.maximumTextLength = limit
        input.delegate = self
        input.backgroundColor = .secondarySystemBackground
        input.layer.cornerRadius = 10
        input.accessibilityLabel = "评论正文"
        input.onTextChange = { [weak self] in self?.refresh($0) }
        input.onTextLimitReached = { [weak self] in self?.counter.textColor = .systemRed }
        counter.font = .preferredFont(forTextStyle: .footnote)
        counter.adjustsFontForContentSizeCategory = true
        counter.numberOfLines = 0
        preview.font = .preferredFont(forTextStyle: .body)
        preview.adjustsFontForContentSizeCategory = true
        preview.numberOfLines = 0
        preview.text = "试着输入 #周末#，或粘贴一段带换行的文字。发送后的评论会显示在这里。"
        sendButton.setTitle("发送", for: .normal)
        sendButton.addAction(UIAction { [weak self] _ in self?.send() }, for: .touchUpInside)
        sendButton.setContentHuggingPriority(.required, for: .horizontal)
        sendButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        let footer = UIStackView(arrangedSubviews: [counter, sendButton])
        footer.alignment = .center
        footer.spacing = 8
        let bar = UIStackView(arrangedSubviews: [input, footer])
        bar.axis = .vertical
        bar.spacing = 8
        for item in [preview, bar] {
            item.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(item)
        }
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: safe.topAnchor, constant: 20),
            preview.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            preview.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
            preview.bottomAnchor.constraint(lessThanOrEqualTo: bar.topAnchor, constant: -12),
            bar.leadingAnchor.constraint(equalTo: preview.leadingAnchor), bar.trailingAnchor.constraint(equalTo: preview.trailingAnchor),
            bar.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor, constant: -8)
        ])
        // 程序预填不触发 onTextChange，手动刷新计数和高亮。
        let draft = Recipe.verifying ? nil : UserDefaults.standard.string(forKey: draftKey)
        input.text = draft ?? "#周末# "
        refresh(input.text)
        colorTopics()
    }

    func textViewDidChange(_ textView: UITextView) { colorTopics() }

    private func colorTopics() {
        input.updateTextAttributes { text in
            let all = NSRange(location: 0, length: text.length)
            text.addAttribute(.foregroundColor, value: UIColor.label, range: all)
            for match in pattern.matches(in: text.string, range: all) {
                text.addAttribute(.foregroundColor, value: UIColor.link, range: match.range)
            }
        }
    }

    private func refresh(_ text: String) {
        counter.text = "\((text as NSString).length) / \(limit) · UTF-16"
        counter.textColor = .secondaryLabel
        sendButton.isEnabled = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if !Recipe.verifying { UserDefaults.standard.set(text, forKey: draftKey) }
    }

    private func send() {
        guard input.markedTextRange == nil, sendButton.isEnabled else { return }
        preview.text = "已发送\n\(input.text ?? "")"
        input.text = ""
        refresh("")
        input.resignFirstResponder()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard Recipe.verifying, !checked else { return }
        checked = true
        input.text = ""
        _ = input.becomeFirstResponder()
        input.insertText("#试试#\n" + String(repeating: "评论\n", count: 40))
        view.layoutIfNeeded()
        input.layoutIfNeeded()
        let tall = input.preferredHeight
        let filled = (input.text as NSString).length == limit && input.isScrollEnabled && tall > 0
            && counter.text?.hasPrefix("80 / 80") == true && sendButton.isEnabled
        input.selectedRange = NSRange(location: 0, length: limit)
        let short = "#话题# 👩🏽‍💻"
        input.insertText(short)
        view.layoutIfNeeded()
        input.layoutIfNeeded()
        let color = input.textStorage.length > 0 ? input.textStorage.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? UIColor : nil
        let shrunk = input.text == short && !input.isScrollEnabled && input.preferredHeight < tall
            && counter.text?.hasPrefix("\(short.utf16.count) / 80") == true && color == UIColor.link
        send()
        Recipe.report(filled && shrunk && input.text.isEmpty && !sendButton.isEnabled && preview.text?.hasSuffix(short) == true
                      ? [] : ["Composer: limit, selection replacement, height, highlighting or sending"])
    }
}
