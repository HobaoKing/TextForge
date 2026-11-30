# 跑三个完整页面

[返回 README](../README.md) · [功能速查](../README.md#功能速查)

如果你想知道 TextForge 放进自己的页面后用起来是什么感觉，可以先跑这里的示例。挑一个接近你正在做的页面，亲手滚一滚、点一下，或写一条评论。Swift 和 Objective-C 都提供同样的三个页面，不需要账号或服务器。

## 运行方法

任选一个 Xcode 工程，选 iOS 模拟器或设备，按 **⌘R**。App 打开后，从菜单进入想试的页面。

- **Swift**：[Xcode 工程](../Examples/Swift/TextForgeSwiftExample.xcodeproj) · [场景源码](../Examples/Swift/Recipes.swift)
- **Objective-C**：[Xcode 工程](../Examples/ObjectiveC/TextForgeObjectiveCExample.xcodeproj) · [场景源码](../Examples/ObjectiveC/Recipes.m)

也可以在 Xcode 的 **Edit Scheme → Run → Arguments Passed On Launch** 添加 `--recipe-feed`、`--recipe-article` 或 `--recipe-composer`（只选一个），直接打开该页。

## 1. 信息流：滚动、复用与展开

**先试试。** 点第一条末尾的「展开全文」，再点「收起全文」，看看行高怎么变。然后展开一条，快速滚走再回来：看到的仍然是这一条的正文，展开状态也还在。第三条的「详情」是个行内按钮，也能点。改成横屏或调大系统字号，可以观察同一条内容怎样重新换行。

**接入时怎么做？**

1. 等列表拿到宽度，以扣除 Cell 左右留白后的宽度建立 `TextForgeListItem`。预取、测高和显示共用同一份内容、宽度和字号环境。尺寸环境变了就取消旧任务、重建条目并刷新列表。
2. `heightForRowAt` 先查缓存；没有结果时，用同样的 `TextForgeContainer` 同步测高，再加上 Cell 的上下留白。否则首屏可能有零高或空白行。
3. 重新绑定就取消旧任务、清掉旧布局。未命中时先显示当前正文，后台结果回来后再校验绑定令牌和宽度。预取任务由列表单独持有，UIKit 取消预取时移除对应任务即可。
4. 展开状态放在条目上，不存在 Cell 上。示例数据顺序固定，所以可用行号；实际列表能插入、删除时，请改用稳定的条目 ID。

**从哪里读代码？** 在 Swift 的 `FeedRecipe` 或 Objective-C 的 `TFRecipeFeed` 中，先看测高，再看 `bind` 和预取回调。相关用法：[异步预排版](../README.md#51-异步预排版) · [列表缓存](../README.md#52-列表缓存) · [行内视图](../README.md#22-视图附件)。

## 2. HTML 文章：配图与取消

**先试试。** 打开文章，正文先出现，封面和风景图稍后填进来。最后一张是故意加载失败的：它仍是占位图，但不耽误阅读。趁图片没到齐点「换一篇」，看看新文章里会不会混进旧图。再点「路线详情」或长按复制一段文字；在 iOS 16+ 上，还可以从菜单选「引用」。

**接入时怎么做？**

1. 传 `baseURL` 解析相对链接；点击后先验证地址，再执行导航。这里把一个允许的链接路由到本地详情，不发网络请求。
2. `imageLoader` 把成功的图片或失败的 `nil` 交还 TextForge，同时返回取消函数。首次 `imageUpdate` 显示占位并测高；之后始终更新快照，但只有 `didChangeSize` 为真时才重测正文。封面声明宽高，只换图不换尺寸；风景图只声明宽度，加载后会改变高度。
3. `completion` 处理导入错误，或补上没有走 `imageUpdate` 的结果，**不重复应用最后一批快照**。换文、换栏宽或外观变化时取消并重新导入；回调另用版本令牌防止旧内容写回。

**从哪里读代码？** 找 Swift `ArticleRecipe` 或 Objective-C `TFRecipeArticle` 的 `loadArticle`。相关用法：[HTML 链接](../README.md#61-html-片段) · [阅读样式与图片](../README.md#62-阅读样式与图片)。

## 3. 评论输入栏：随内容增高

**先试试。** 写一句带 `#周末#` 或 `@小明` 的评论，看看哪几个字变了颜色。在没到长度上限时，选中一个汉字，换成 `👩🏽‍💻`：看起来仍是一个字符，UTF-16 计数却变了。再粘贴几行文字，输入栏长到四行后会在框内滚动，删短又缩回来。没写完可以离开页面，再回来草稿还在；点「发送」只会在上方预览，不会发到服务器。

**接入时怎么做？**

1. 用**一个** `onTextChange` 更新计数、发送状态和本地草稿。程序恢复草稿或清空输入框时不会触发这个回调，需要主动刷新状态。
2. 用 `UITextViewDelegate` 调 `updateTextAttributes`，只改颜色、不改正文或选区。拼音候选还没上屏时不能改样式，也不应发送；可用系统拼音键盘手动检查候选和上屏。
3. 约束输入栏宽度，让输入框自行提供高度；底栏锚到 `keyboardLayoutGuide.topAnchor`。不必为每次高度变化设置一个新的高度约束。

**从哪里读代码？** 找 Swift `ComposerRecipe` 或 Objective-C `TFRecipeComposer`。相关用法：[占位与高亮](../README.md#71-占位与就地高亮) · [UTF-16 长度上限](../README.md#72-字数上限) · [高度自适应](../README.md#73-高度自适应)。

## 自动检查与人工试用

在已经启动的 iOS 模拟器上运行（同时启动多台时，用目标模拟器的 UDID 替换 `booted`）：

```bash
bash scripts/verify-ios.sh booted
```

脚本会编译并启动两种语言的 App。新场景的断言覆盖了缓存未命中测高、取消预取、重新绑定和展开收起；换文时取消图片加载、等高与变高的图片批次、打开站内详情；以及输入达到上限、替换选区后缩回和更新发送状态。

**自动检查不能代替实机操作。** 接入时请额外试：iOS 15 的系统复制菜单、VoiceOver「链接」转子和附件朗读、系统拼音候选与实际粘贴手势，以及 iPad 分屏或转屏后的宽度变化。
