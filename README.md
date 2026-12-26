# 停云（Tingyun）

> 把想留下的，安静地收藏起来。

纯原生 iOS App：SwiftUI + SwiftData + LinkPresentation + PhotosUI + AVKit，无任何第三方库，无账号、无云同步，数据只存在本机。

- App 名称：停云
- Bundle ID：`com.tingyun.app`
- Share Extension：`com.tingyun.app.share`
- 最低系统：iOS 17.0
- Liquid Glass：iOS 26.0+ 自动启用，低版本回退 `.ultraThinMaterial`
- App Group：`group.com.tingyun.app`

---

## v1.4.0 更新（第五轮迭代）

| 需求 | 实现 |
| --- | --- |
| 从浏览器直接分享网页到停云仍无法添加 | 分享扩展改为多通道转交：① **URL 内嵌载荷** `tingyun://import?d=<base64url(JSON)>`（不依赖 App Group、不触碰剪贴板、无系统粘贴提示，主 App `RootView.onOpenURL` 解码后入库）；② App Group 队列（`SharedInbox.enqueue`）；③ 体积过大且无 App Group 时退回剪贴板 + `tingyun://handoff`。同时支持只给纯文本链接的浏览器（`NSDataDetector` 提取）、为 `loadItem` 增加 6 秒超时保护，激活规则补 `NSExtensionActivationSupportsWebPageWithMaxCount`。主 App `InboxProcessor.consumeImportPayload` 读取 URL 载荷时会清掉同批队列，避免重复入库。 |
| 首次打开欢迎弹窗（动画精美） | 新增 `WelcomeView.swift`：全屏三页引导——极光渐变 + Canvas 星点闪烁背景、旋转锥形光环与环绕星轨、App 图标呼吸光晕；功能卡片按序错峰滑入、结尾「开始使用」渐变发光按钮。用 `Preferences.welcomeSeenKey` 记录只弹一次。 |
| 列表显示时前面的图片残缺 | 重写 `ClipRowThumbnail`：网页改用按行高专门排版的小封面 `MiniCoverView`（渐变底 + 圆形字母标），不再把大尺寸 `DomainCoverView` 塞进 46pt 方框裁切；图片/视频/文件缩略图统一显式 `size×size` 等比填充并居中裁剪。 |
| 网页点击直接打开、长按进详情编辑 | 设置 → 外观与显示新增「点击网页收藏时 → 直接打开原网页」（`Preferences.webTapOpensLinkKey`）。开启后主页（卡片/列表/自定义分类）点击网页收藏直接 `UIApplication.open` 打开链接；长按菜单新增「打开原网页」「查看详情与编辑」，通过 `navigationDestination(isPresented:)` 进入 `ClipDetailView`。 |
| 自由拖动：长按直接拖动排序 | 新增 `ClipDragSupport.swift`（`ClipDragState` + `ClipDropDelegate`），主页卡片与列表行通过 `.onDrag` / `.onDrop` 实现：长按卡片略微移动即可拖动，经过其他项时即时重排并写入 `sortIndex`，置顶项与普通项不交叉；无需先进入整理模式。整理模式保留用于多选批量操作。 |
| 设置新增「更新日志」 | 新增 `Changelog.swift`（1.0.0–1.4.0 版本数据）与 `ChangelogView.swift`（版本胶囊、当前版本标记、新增/改进/修复分类标签）。设置 → 关于组内新增「更新日志」入口。 |
| 详情页直接改标题 | `ClipDetailView` 新增 `titleEditorSection`，所有类型都可直接点击标题修改并自动保存；`ClipItem` 新增可选 `titleEditedAt`，手动改过的网页标题不再被「重新抓取网页预览」或分享抓取覆盖（`refreshPreview` / `InboxProcessor` 判断）。 |
| 联系作者 QQ 206055469 | `AppInfo.contactQQ`；「关于停云」新增「联系作者」卡片（QQ 号 + 一键复制 + 弹窗提示）；设置页底部与隐私政策第十节同步标注。 |

---

## v1.3.0 更新（第四轮迭代）

| 需求 | 实现 |
| --- | --- |
| 拖动更换位置排序 + 多选 | 主页右上角「整理」进入整理模式（长按卡片菜单也有「多选 / 拖动排序」）：列表行右侧拖动柄上下拖动即改顺序（写入 `ClipItem.sortIndex`，置顶始终最前）；点选左侧圆圈多选，底部浮层批量「置顶 / 取消置顶 / 移动 / 删除」，批量移动弹窗 `BatchFolderPickerView` 支持移动或新建文件夹。 |
| 启动后的默认主页 | 设置 → 外观与显示 → 启动后的默认主页：可选全部 / 网页 / 视频图片 / 文字或任意自定义分类，下次启动生效（`Preferences.launchTargetKey`，自定义分类用 `custom:<UUID>`）。 |
| 自行新建大分类并导入任意文件 | 新增 `@Model CustomCategory` 与 `ClipItem.categoryID`；顶部芯片栏末尾「＋新建分类」，长按自定义分类芯片可重命名 / 删除（删除只取消归类）。分类内可导入任意文件（新 `ClipKind.file`）：`UIDocumentPickerViewController` 选任意文件 → `MediaStore.importGenericFile` 原样存入沙盒并用 QuickLook 生成缩略图；详情页用 `QLPreviewController` 全屏预览；导出的备份包含分类与原文件。 |
| 列表 / 大图显示切换 | 设置 →「主页显示方式」：大图卡片（双列，顶部缩略图/封面）或简洁列表（每行标题 + 网址；文字显示摘要，媒体/文件显示类型与时间），新增 `ClipListRow.swift`。 |
| 设置二级菜单 + 开发者/版本/隐私政策 | 设置首页精简为信息卡 + 三组菜单：个性化（外观与显示 / 视频与存储）、数据（备份导出与导入）、关于（关于停云 / 隐私政策）；信息卡与关于页标注开发者「森科」与版本号（读取 Bundle 版本），新增 `AppInfo.swift`、隐私政策页 `PrivacyPolicyView.swift`（本地纯文本，10 节）。 |

> 导入导出格式升级为 v3（`categories`、`sortIndex`、`categoryID` 以及 `file` 类型），仍兼容导入 v1/v2 旧归档。全局导入浮层 `ImportHostView` 挂在根视图，合并/覆盖选择、进度、结果统计与文件来源解耦。
>
> 打包修正：`scripts/make_ipa.sh` 改为从工程根打包 `Payload/` 目录，使 IPA 严格符合 `Payload/Tingyun.app/...` 规范，兼容 AltStore / Sideloadly / 爱思助手等安装工具。

## v1.2.0 更新（第三轮迭代）

| 问题 | 处理 |
| --- | --- |
| 导入时 .tingyun 文件可选但点击无反应 | SwiftUI `.fileImporter` 在部分真机上会出现「文件不变灰但点了没反应、回调不触发」的问题；现改为原生 UIKit `UIDocumentPickerViewController`（`asCopy: true`，从最上层控制器弹出），新增 `Tingyun/Views/Components/DocumentPickerPresenter.swift` |
| 选完文件后无后续反应 | 原来的「合并 / 覆盖」`confirmationDialog` 紧跟文件选择器关闭弹出，容易在弹出动画期间被系统吞掉；现改为页面内直接盖一层玻璃浮层 `ImportModeOverlay`（文件名、现有收藏数、合并 / 覆盖 / 取消），不依赖二次系统弹窗，必定可见 |
| 更多导入入口 | 新增 `ImportCenter`：在「文件」App 里长按 `.tingyun` →「分享」→「停云」，或在「文件」里直接点开该文件，都会切到设置页并弹出导入方式浮层；`RootView` 增加 `onOpenURL` 文件分支与 Tab 选择绑定 |

## v1.1.0 更新（第二轮迭代）

| 问题 / 优化 | 实现 |
| --- | --- |
| 网页缩略图抓不到时卡片观感割裂 | 新增 `DomainCoverView` 统一「站点封面」：按域名稳定哈希生成渐变配色 + 首字母圆标 + 域名；设置页「外观与显示」可在「统一站点封面（默认）」与「网页预览图」间切换；详情页仍展示抓取到的大图 |
| 分类下仍显示无关的添加按钮 | 右下角 + 菜单按当前分类只显示可用操作（网页→收藏网页；文字→写文字；视频图片→相册/文件）；空状态按钮同样按分类显示 |
| 大分类内想要小文件夹 | 新增 `@Model ClipFolder` 与 `ClipItem.folderID`；网页/文字/视频图片各有独立一层文件夹：分类顶部横条「全部 / 各文件夹 / ＋新建文件夹」，长按文件夹可重命名/删除（只取消归类不删收藏）；长按卡片或详情页可「移动到文件夹…」；在文件夹内添加新收藏会自动归类；删除、清空、导入导出都同步处理文件夹 |
| 导入时 .tingyun 选不了 | UTI 改用 bundle 前缀 `com.tingyun.app.archive`；导入文件选择器允许 `[.tingyunArchive, .zip, .data]`，任何文件都可选，非归档文件由导入服务给出明确的格式错误；`CFBundleDocumentTypes` / `UTExportedTypeDeclarations` 同步更新 |
| 设置页图标与桌面图标不一致 | 新增 `AppLogo` 图片资源（与 AppIcon 同一张 1024 图），设置页头部与首次空状态改用真实图标 |
| 导入视频占空间 | 视频导入统一走 `MediaStore.importVideo`：按设置以 `AVAssetExportSession` 重编码（1080p HEVC / 720p H.264 / 原画，默认 1080p），失败或没变小自动保留原文件；设置页「视频与存储」可一键压缩已有视频为 720p（逐个替换并显示节省空间，失败保留原文件） |
| 分享扩展提示签名权限不够 | 扩展优先走 App Group 队列；不可用时自动降级为「剪贴板转交」：把条目与媒体写入自定义剪贴板类型 `com.tingyun.app.handoff.v1`，再通过响应链唤起 `tingyun://handoff`，主 App 读取剪贴板入库并提示结果；未自动唤起时可在「设置 → 导入 → 从剪贴板导入分享内容（备用）」手动补导；媒体单文件 ≤12MB、总计 ≤16MB 走该通道，更大媒体会明确提示回 App 内添加 |
| 其他补充优化 | 主页新增搜索（标题/正文/备注/链接）；卡片长按菜单支持置顶、移动到文件夹、删除（带确认）；手写 `clipType` 上下文空状态（分类空 / 文件夹空 / 搜索无结果 / 首次启动）；`.tingyun` 格式升级到 v2（`folders` + `folderID`，仍兼容导入 v1 旧归档）；版本号 1.1.0 (2) |

> 说明：App Group 仍是分享扩展的首选通道。若使用付费开发者账号签名，请为主 App 与扩展同时配置 `group.com.tingyun.app`，此时大视频分享不经过剪贴板、没有体积限制。

## 目录结构补充（v1.1.0）

```
Tingyun/Models/ClipFolder.swift           小文件夹模型与 FolderScope
Tingyun/Support/Preferences.swift         外观 / 视频压缩偏好枚举
Tingyun/Services/VideoCompressor.swift    AVAssetExportSession 重编码封装
Tingyun/Services/MediaOptimizer.swift     已有视频批量压缩
Tingyun/Views/Components/WebCoverView.swift  站点封面（DomainCoverView / DomainStyle）
Tingyun/Views/Components/FolderBar.swift  分类内文件夹横条
Tingyun/Views/FolderPickerView.swift      移动到文件夹 / 新建文件夹
Tingyun/Assets.xcassets/AppLogo.imageset  设置页与空状态使用的真实图标
```

---

## 一、功能清单

| 模块 | 说明 |
| --- | --- |
| 网页收藏 | 输入/粘贴链接，`LPMetadataProvider` 抓取标题与预览图（10 秒超时、切换取消上一个），压缩后离线保存；失败时用域名 + 渐变占位图兜底 |
| 文字收藏 | 新建标题/正文，详情页直接编辑，停止输入 0.5 秒自动保存 |
| 图片 / 视频 | 从相册（PhotosPicker，最多 5 项）或「文件」导入；图片生成缩略图，视频截帧生成缩略图；点击全屏查看，支持双指缩放/双击放大、视频播放 |
| 主界面 | 顶部「全部 / 网页 / 视频图片 / 文字」分类切换，带数量角标；双列卡片流，卡片顶部预览图/缩略图，下方标题 + 相对时间；置顶优先；有引导空状态 |
| 详情页 | 固定、删除、编辑备注、重新抓取网页预览、打开原网页、全屏查看媒体；文字可改标题和正文 |
| 导出 | 打包为 `.tingyun`（zip：`manifest.json` + `media/thumbnails/` + `media/files/`），后台执行并显示进度，完成后自动弹出系统分享面板 |
| 导入 | `.fileImporter` 选择 `.tingyun`，先选「合并（按 UUID 去重）/ 覆盖（清空后导入）」，完成后显示新增/跳过/失败统计；损坏或格式错误有明确提示 |
| 分享扩展 | Safari 分享 URL、相册分享图片/视频、备忘录分享文字；扩展只写入 App Group 队列，主 App 启动/回到前台时统一消费入库 |
| Liquid Glass | 卡片 `glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))`；分类栏 `GlassEffectContainer(spacing:)`；工具栏/按钮 `.buttonStyle(.glass)` / `.glassProminent`；TabView 与导航栏保持系统材质 |

---

## 二、如何得到可安装的 `Tingyun.ipa`

**本工程是在 Linux 沙箱中完成的，沙箱内没有 macOS、Xcode 或 iOS SDK，因此没有在本机编译 IPA。** 工程自带 GitHub Actions 工作流，会在 GitHub 的 macOS 机器上自动完成：

```
xcodegen generate
xcodebuild ... -sdk iphoneos CODE_SIGNING_ALLOWED=NO ... build
scripts/make_ipa.sh  →  dist/Tingyun.ipa（未签名）
```

### 方式 A：只用 iPhone / 浏览器 + GitHub（推荐）

1. 在 GitHub 新建一个仓库（Private 或 Public 都可以）。
2. 打开仓库页面 → **Add file → Create new file**，文件名填写：
   `.github/workflows/build.yml`
   把本仓库根目录的 `.github/workflows/build.yml`（与随包提供的 `GITHUB_BUILD.yml` 完全相同）全部粘贴进去，Commit。
3. 回到仓库根目录 → **Add file → Upload files**，上传 `Tingyun-source.zip` 到**仓库根目录**，Commit。
4. 打开仓库的 **Actions** 页面 → 左侧 **Build Unsigned IPA** → 右侧 **Run workflow** → 再点绿色的 **Run workflow**。
5. 等待约 3–8 分钟。进入这次运行记录，页面底部 **Artifacts** 里下载 `Tingyun-IPA`（GitHub 会自动再包一层 zip）。
6. 在 iPhone 的「文件」App 中解压下载的 zip，得到 `Tingyun.ipa`。
7. 使用自签工具（轻松签 / ESign、Sideloadly、AltStore 等）签名安装。

> 工作流只用 `workflow_dispatch` 手动触发：先创建 workflow 文件不会自动跑；上传 zip 后再手动运行即可。

### 方式 B：有 Mac 时本地构建

```bash
brew install xcodegen
cd 解压后的工程根目录
xcodegen generate

xcodebuild \
  -project Tingyun.xcodeproj \
  -scheme Tingyun \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build

bash scripts/make_ipa.sh
open dist
```

### 自签注意事项（重要）

- 未签名 IPA 必须自签后才能安装；免费 Apple ID 签名有效期为 7 天，到期重签。
- **App Group**：主 App 与 Share Extension 都声明了 `group.com.tingyun.app`。自签工具需要保留/注入该 entitlement（两个 bundle 都要），并且描述文件包含 App Groups 能力。
  - 如果自签工具去掉了 App Group：主 App 的收藏、导入导出等功能仍然可用；但「分享扩展」会明确提示「无法写入共享存储」，而不是静默失败。
  - 苹果对免费个人团队已开放 App Groups；若你的签名工具不支持注入，请换用支持编辑 entitlements 的工具。
- 输出的是**未签名** IPA，不包含任何证书或描述文件。

---

## 三、目录结构

```
project.yml                     XcodeGen 工程定义（App + Share Extension）
scripts/make_ipa.sh             把 Tingyun.app 打成 Payload/Tingyun.app → dist/Tingyun.ipa
.github/workflows/build.yml     GitHub Actions 云端构建（Xcode 26 / iOS 26 SDK）
Tingyun/
  TingyunApp.swift              @main、ModelContainer、深色主题
  Info.plist                    UTI 声明（com.tingyun.archive）、CFBundleDocumentTypes、文件共享
  Tingyun.entitlements          App Group
  Assets.xcassets/              AppIcon（1024）、AccentColor、LaunchBackground
  Models/
    ClipItem.swift              @Model：id/kind/title/content/previewImageData/linkOriginalURL/createdAt/isPinned/note
    ClipKind.swift              ClipKind + ClipFilter
  Services/
    MediaStore.swift            媒体文件落盘、缩略图（图片/视频截帧）、占用统计
    LinkPreviewFetcher.swift    LPMetadataProvider 成员持有、10 秒超时、切换取消、imageProvider 加载图片
    ZipArchive.swift            纯 Foundation 的 ZIP store 写入/读取（CRC32、路径安全、损坏校验）
    ExportService.swift         导出 .tingyun + 进度 + 清理旧归档（保留 5 份）
    ImportService.swift         导入 .tingyun（合并/覆盖）+ 统计 + 明确错误
    InboxProcessor.swift        消费分享扩展队列
  Views/
    RootView.swift              TabView（收藏 / 设置）+ 前后台触发队列消费
    HomeView.swift              分类切换 + 双列网格 + 悬浮菜单 + 相册/文件导入
    ClipCardView.swift          玻璃卡片
    ClipDetailView.swift        详情：固定/删除/备注/重抓预览/文字编辑
    AddURLView.swift            网页收藏与预览
    AddTextView.swift           新建文字
    SettingsView.swift          统计 + 导出/导入 + 提示
    MediaViewer.swift           全屏图片缩放 / 视频播放
    EmptyStateView.swift        空状态引导
    Components/                 玻璃按钮、背景、分类条、ActivityView
  Support/
    URLSupport.swift            链接规范化、域名显示
    RelativeTime.swift          相对时间 / 绝对时间
    MovieTransferable.swift     相册视频的 FileRepresentation 接收
    UTType+Tingyun.swift        UTType(exportedAs: "com.tingyun.archive", conformingTo: .zip)
TingyunShare/
  ShareViewController.swift     分享扩展：URL / 文本 / 图片 / 视频 → App Group 队列
  Info.plist                    NSExtensionActivationRule
  TingyunShare.entitlements     App Group
Shared/
  SharedInbox.swift             主 App 与扩展共用的队列模型（UserDefaults(suiteName:)）
```

---

## 四、`.tingyun` 归档格式

本质是标准 ZIP（Store 方式，不压缩），可用系统「文件」App 保存、AirDrop 或分享。

```
manifest.json
media/
  thumbnails/<uuid>.jpg
  files/<uuid>.<ext>
```

`manifest.json` 示例：

```json
{
  "app": "Tingyun",
  "exportedAt": "2026-12-26T16:00:00Z",
  "formatVersion": 1,
  "items": [
    {
      "content": "https://www.apple.com/",
      "createdAt": "2026-12-26T15:58:00Z",
      "id": "0F6B4A5E-6C2F-4D4D-9B6E-6A0D3E4B8C11",
      "isPinned": true,
      "kind": "web",
      "linkOriginalURL": "https://www.apple.com/",
      "mediaPath": null,
      "note": "备注",
      "previewImagePath": "media/thumbnails/0F6B4A5E-6C2F-4D4D-9B6E-6A0D3E4B8C11.jpg",
      "title": "Apple"
    }
  ]
}
```

- `content`：网页存 URL；文字存正文；媒体存 App 沙盒内相对路径（`TingyunMedia/<uuid>.<ext>`）。
- 导入时媒体原文件会重新复制进沙盒，`content` 改写为新路径；`previewImageData` 从 `media/thumbnails/` 读取。
- 合并模式按 `id` 去重；覆盖模式先清空现有收藏及媒体文件。
- 限制：仅支持 Store 方式（停云自己导出的文件就是 Store）；单文件/总大小 < 4GB；条目数 < 65535。
- **不要用第三方解压工具重新压缩后再导入**（重新压缩通常会变成 Deflate，导入会提示「归档使用了不支持的压缩方式」）。直接通过「文件」/AirDrop 保存原始 `.tingyun` 即可。

---

## 五、验收对照

| 验收项 | 实现位置 |
| --- | --- |
| 主界面顶部四个分类 + 数量角标 | `HomeView.filterBar` / `FilterBar` / `ClipFilter` |
| 收藏网页后卡片显示预览图 | `AddURLView` → `LinkPreviewFetcher` → `ClipItem.previewImageData` → `ClipCardView.thumbnail` |
| 文字可编辑修改 | `AddTextView`、`ClipDetailView.textEditorSection`（自动保存） |
| 图片视频导入并全屏查看 | `HomeView.importPhotos/importMediaFiles`、`MediaViewer`、`ZoomableImageView`、`VideoPlayerView` |
| 设置页导出 `.tingyun` 并弹系统分享 | `SettingsView.exportCard`、`ExportService`、`ActivityView` |
| 文件选择器导入并恢复 | `SettingsView` `.fileImporter`、`ImportService`、`ZipReader` |
| 明显的液态玻璃质感 | `GlassBackground`、`glassCard`/`glassPanel`、`GlassEffectContainer`、`.buttonStyle(.glass/.glassProminent)` |

---

## 六、已知限制与说明

1. **IPA 未在本环境编译**：需要按第二节用 GitHub Actions 或 Mac 构建。
2. **Liquid Glass 需要 iOS 26**：iOS 17–25 使用 `.ultraThinMaterial` + 描边 + 阴影回退，视觉仍为深色玻璃风格，但不是系统 Liquid Glass。
3. **网页预览**：依赖 LinkPresentation（系统联网服务）；部分站点拒绝抓取、需要登录或为纯 HTTP 时可能拿不到标题/图片，此时卡片用域名占位图，不会空白。详情页可随时「重新抓取网页预览」。
4. **分享扩展**：依赖 App Group entitlement 与签名描述文件；缺失时扩展会显示明确错误。分享进来的网页/文本/媒体会在主 App 启动或回到前台时入库。
5. **媒体存储**：媒体原文件在 `Application Support/TingyunMedia/`，预览缩略图在 SwiftData 中；导出的归档与 `manifest.json` 在「文件」App → 我的 iPhone → 停云 → Exports。
6. **仅 iPhone**：`TARGETED_DEVICE_FAMILY = 1`，支持竖屏与横屏。
7. **无第三方库**：ZIP 读写由 `ZipArchive.swift` 用 Foundation 自行实现（Store + CRC32）；归档结构已用 Python `zipfile` 校验，并测试了损坏、截断、路径穿越、Deflate 归档的错误提示。
