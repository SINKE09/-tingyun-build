import SwiftUI

/// 空状态出现的场景，不同场景给不同的文案和按钮（只显示当前分类能做的事）。
enum EmptyStateContext: Equatable {
    case firstRun                 // 一条收藏都没有
    case category(ClipFilter)     // 某个大分类为空（或「全部」但已有其他分类）
    case folder(FolderScope)      // 某个小文件夹为空
    case search(String)           // 搜索无结果
    case customCategory(String)   // 自定义大分类为空
}

struct EmptyStateView: View {
    let context: EmptyStateContext
    let onAddURL: () -> Void
    let onAddText: () -> Void
    let onAddMedia: () -> Void
    /// 自定义分类里的「导入任意文件」按钮。
    var onImportFile: () -> Void = {}

    var body: some View {
        VStack(spacing: 15) {
            iconView
                .padding(.bottom, 2)

            Text(titleText)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text(messageText)
                .font(.system(size: 13.5))
                .foregroundStyle(.white.opacity(0.62))
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .padding(.horizontal, 8)

            actionButtons
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .glassPanel(cornerRadius: 26)
    }

    // MARK: - 图标

    @ViewBuilder
    private var iconView: some View {
        if context == .firstRun {
            Image("AppLogo")
                .resizable()
                .scaledToFill()
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), lineWidth: 0.8)
                )
                .shadow(color: Color.black.opacity(0.35), radius: 12, x: 0, y: 6)
        } else {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.10, green: 0.64, blue: 0.92).opacity(0.55),
                                Color(red: 0.44, green: 0.28, blue: 0.92).opacity(0.45)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 78, height: 78)
                Image(systemName: symbolName)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
    }

    private var symbolName: String {
        switch context {
        case .firstRun: return "cloud.sun.fill"
        case .category(.all): return "tray.fill"
        case .category(.web): return "globe"
        case .category(.media): return "photo.on.rectangle.angled"
        case .category(.text): return "text.alignleft"
        case .folder: return "folder"
        case .search: return "magnifyingglass"
        case .customCategory: return "tag.fill"
        }
    }

    // MARK: - 文案

    private var titleText: String {
        switch context {
        case .firstRun: return "把想留下的，安静收好"
        case .category(.all): return "这里还是空的"
        case .category(.web): return "还没有网页收藏"
        case .category(.text): return "还没有文字收藏"
        case .category(.media): return "还没有图片或视频"
        case .folder: return "这个文件夹还是空的"
        case .search: return "没有找到匹配的收藏"
        case .customCategory(let name): return "「\(name)」里还没有收藏"
        }
    }

    private var messageText: String {
        switch context {
        case .firstRun:
            return "收藏网页链接、随手记下的文字、喜欢的图片和视频。\n所有内容只保存在这台 iPhone 上，离线也能看。"
        case .category(.all):
            return "点右下角的 + 添加第一条收藏。"
        case .category(.web):
            return "粘贴一个网页链接，停云会自动抓取标题和预览图；主页卡片使用按域名生成的站点封面。"
        case .category(.text):
            return "记下此刻的想法，之后随时回来修改，修改会自动保存。"
        case .category(.media):
            return "从相册选择，或从「文件」导入图片和视频。导入视频时会按设置自动压缩以节省空间。"
        case .folder:
            return "点下面的按钮添加新收藏会自动放进这个文件夹；也可以切到「全部」，长按已有收藏 →「移动到文件夹」。"
        case .search(let query):
            return "没有和「\(query)」相关的标题、正文或备注。换个关键词试试，或清空搜索框。"
        case .customCategory:
            return "这是你自己建的大分类，可以导入任意类型的文件（PDF、文档、压缩包等），也可以收录网页、文字、图片和视频。"
        }
    }

    // MARK: - 按钮

    @ViewBuilder
    private var actionButtons: some View {
        switch context {
        case .firstRun:
            VStack(spacing: 10) {
                GlassProminentButton(action: onAddURL) {
                    primaryLabel("收藏网页", systemImage: "link")
                }
                HStack(spacing: 10) {
                    GlassButton(action: onAddText) {
                        secondaryLabel("写点文字", systemImage: "text.alignleft")
                    }
                    GlassButton(action: onAddMedia) {
                        secondaryLabel("图片 / 视频", systemImage: "photo.on.rectangle.angled")
                    }
                }
            }
            .padding(.top, 8)

        case .category(.web), .folder(.web):
            GlassProminentButton(action: onAddURL) {
                primaryLabel("收藏网页", systemImage: "link")
            }
            .padding(.top, 8)

        case .category(.text), .folder(.text):
            GlassProminentButton(action: onAddText) {
                primaryLabel("写点文字", systemImage: "text.alignleft")
            }
            .padding(.top, 8)

        case .category(.media), .folder(.media):
            GlassProminentButton(action: onAddMedia) {
                primaryLabel("从相册添加图片 / 视频", systemImage: "photo.on.rectangle.angled")
            }
            .padding(.top, 8)

        case .customCategory:
            VStack(spacing: 10) {
                GlassProminentButton(action: onImportFile) {
                    primaryLabel("导入文件（任意类型）", systemImage: "doc.badge.plus")
                }
                HStack(spacing: 10) {
                    GlassButton(action: onAddURL) {
                        secondaryLabel("收藏网页", systemImage: "link")
                    }
                    GlassButton(action: onAddText) {
                        secondaryLabel("写点文字", systemImage: "text.alignleft")
                    }
                }
            }
            .padding(.top, 8)

        case .category(.all), .search:
            EmptyView()
        }
    }

    private func primaryLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 15, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
    }

    private func secondaryLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 14, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
    }
}
