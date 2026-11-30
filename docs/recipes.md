# 跑三个完整页面

[返回 README](../README.md) · [完整图文指南](guide.md)

如果你想直观感受 TextForge 放进真实页面后的交互与布局联动，可以直接运行仓库里的独立示例工程。Swift 和 Objective-C 提供了完全对等的三个业务页面，不需要账号或服务器。

## 运行方法

任选一个 Xcode 工程，选择 iOS 模拟器或真机按 **⌘R** 运行，从首页菜单进入场景：

- **Swift**：[Xcode 工程](../Examples/Swift/TextForgeSwiftExample.xcodeproj) · [场景源码](../Examples/Swift/Recipes.swift)
- **Objective-C**：[Xcode 工程](../Examples/ObjectiveC/TextForgeObjectiveCExample.xcodeproj) · [场景源码](../Examples/ObjectiveC/Recipes.m)

也可以在 Xcode 的 **Edit Scheme → Run → Arguments Passed On Launch** 添加 `--recipe-feed`、`--recipe-article` 或 `--recipe-composer`（三选一）直接启动目标页面。

## 1. 信息流：滚动、复用与展开

**页面效果：** 点第一条末尾的「展开全文」，再点「收起全文」，观察列表行高变化；展开一条后快速滚出屏幕再滚回，内容与展开状态不丢失；第三条行内的「详情」按钮可独立响应点击；旋转横屏或调大系统动态字号后，整表按新约束重新排版。

**接入要点：**

1. 拿到列表实际宽度后，以扣除 Cell 左右留白的宽度创建 `TextForgeListItem`，让预取、测高和绑定复用同一套内容、宽度与字体环境。宽度或动态字号变化时取消旧任务、重建条目并刷新列表。
2. `heightForRowAt` 先查缓存；未命中时使用相同的 `TextForgeContainer` 同步测高并加上 Cell 上下边距，防止首屏出现零高度行。
3. Cell 重新绑定时立即取消旧任务并清空旧 `textLayout`；异步结果返回时核对绑定令牌与宽度，避免滚动错位。
4. 展开状态保存在数据模型（如条目 ID 集合）中，不要保存在可复用的 Cell 上。

**源码入口：** Swift 的 `FeedRecipe` / Objective-C 的 `TFRecipeFeed`。相关章节：[列表多级缓存](guide.md#52-列表多级缓存预取测高与显示共用) · [异步预排版](guide.md#51-后台异步预排版与取消) · [尾部截断与展开全文](guide.md#22-尾部截断与展开全文) · [行内视图附件](guide.md#42-行内嵌入真实按钮与惰性加载)。

## 2. HTML 文章：配图与取消

**页面效果：** 打开文章先显示正文与图片占位，封面（固定宽高）与风景图（仅指定宽度）分批加载进来；最后一张故意加载失败保留占位，不影响阅读和点链接；图片未加载完时点击「换一篇」，旧文章的下载请求会被立即取消，不会串入新文章。长按段落可拖选复制，iOS 16+ 菜单里带自定义「引用」操作。

**接入要点：**

1. 传入 `baseURL` 解析相对路径；点击链接时先校验协议与白名单再决定跳转。
2. `imageLoader` 把下载结果（或失败时的 `nil`）回传给 TextForge 并返回取消闭包；`imageUpdate` 仅在 `didChangeSize` 为 `true` 时通知外层重算容器高度。
3. `completion` 处理导入失败或补发无图片时的最终文案（避免重复覆写最后一批快照）；切换文章或外观变化时取消旧任务并递增版本号。

**源码入口：** Swift 的 `ArticleRecipe` / Objective-C 的 `TFRecipeArticle`。相关章节：[轻量 HTML 片段](guide.md#61-轻量-html-片段异步转换) · [阅读样式与图片](guide.md#62-阅读样式与宿主接管图片加载) · [长按选区与菜单](guide.md#23-长按选区复制与自定义菜单)。

## 3. 评论输入栏：随内容增高

**页面效果：** 输入 `#周末#` 或 `@小明` 实时变蓝但光标不跳；中文拼音候选未上屏时，`onTextChange` 不会提前触发；在接近长度上限时把一个汉字替换成组合表情 `👩🏽‍💻`，会按 UTF-16 安全拦截；粘贴多行后输入栏增高到 4 行即停，超出改为框内滚动，删减后缩回。

**接入要点：**

1. 在**唯一一个** `onTextChange` 回调里统一更新字数、发送按钮和草稿存储；程序主动恢复草稿时不会触发 `onTextChange`，需主动同步界面状态。
2. 在 `UITextViewDelegate.textViewDidChange` 中调用 `updateTextAttributes`，仅修改颜色属性而不改字符串内容或选区。
3. 用 Auto Layout 约束输入栏宽度但不设固定高度，底栏锚定到 `keyboardLayoutGuide.topAnchor`，让 `intrinsicContentSize` 自动驱动高度变化。

**源码入口：** Swift 的 `ComposerRecipe` / Objective-C 的 `TFRecipeComposer`。相关章节：[占位与就地高亮](guide.md#31-占位文案与不挪光标的就地高亮) · [UTF-16 字数上限](guide.md#32-按-utf-16-安全限制字数) · [高度自适应](guide.md#33-随内容自适应增高)。

## 自动化验证

在已启动的 iOS 模拟器上运行双语言独立 App 的端到端自检：

```bash
bash scripts/verify-ios.sh booted
```

**人工实机建议：** 上线前可额外验证 iOS 15 系统的复制菜单、VoiceOver「链接」转子与附件朗读、实体中文拼音键盘候选上屏手势，以及 iPad 分屏/横竖屏切换后的宽度自适应。
