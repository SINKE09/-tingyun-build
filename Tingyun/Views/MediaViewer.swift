import SwiftUI
import AVKit
import AVFoundation
import UIKit

struct MediaViewer: View {
    @Environment(\.dismiss) private var dismiss
    let item: ClipItem

    private var mediaURL: URL {
        MediaStore.url(for: item.content)
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            content

            GlassCircleButton(systemName: "xmark", size: 42) {
                dismiss()
            }
            .padding(.top, 8)
            .padding(.trailing, 16)
        }
        .statusBarHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        if item.clipKind == .video {
            VideoPlayerView(url: mediaURL)
                .ignoresSafeArea()
        } else if let image = UIImage(contentsOfFile: mediaURL.path) {
            ZoomableImageView(image: image)
                .ignoresSafeArea()
        } else {
            missingView
        }
    }

    private var missingView: some View {
        VStack(spacing: 12) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.55))
            Text("媒体文件不存在或已损坏")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 可缩放图片

struct ZoomableImageView: View {
    let image: UIImage

    @State private var scale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var dragOffset: CGSize = .zero
    @GestureState private var magnification: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: geo.size.width, height: geo.size.height)
                .scaleEffect(min(max(scale * magnification, 1), 6))
                .offset(
                    x: offset.width + dragOffset.width,
                    y: offset.height + dragOffset.height
                )
                .contentShape(Rectangle())
                .gesture(
                    MagnifyGesture()
                        .updating($magnification) { value, state, _ in
                            state = value.magnification
                        }
                        .onEnded { value in
                            withAnimation(.snappy(duration: 0.22)) {
                                scale = min(max(scale * value.magnification, 1), 6)
                                if scale <= 1.01 {
                                    scale = 1
                                    offset = .zero
                                    dragOffset = .zero
                                }
                            }
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1 else { return }
                            dragOffset = value.translation
                        }
                        .onEnded { value in
                            guard scale > 1 else {
                                dragOffset = .zero
                                return
                            }
                            offset.width += value.translation.width
                            offset.height += value.translation.height
                            dragOffset = .zero
                        }
                )
                .onTapGesture(count: 2) {
                    withAnimation(.snappy(duration: 0.25)) {
                        if scale > 1 {
                            scale = 1
                            offset = .zero
                            dragOffset = .zero
                        } else {
                            scale = 2.2
                        }
                    }
                }
        }
        .background(Color.black)
    }
}

// MARK: - 视频播放

struct VideoPlayerView: View {
    let url: URL

    @State private var player: AVPlayer?

    private var fileExists: Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    var body: some View {
        Group {
            if fileExists {
                VideoPlayer(player: player)
                    .onAppear {
                        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
                        try? AVAudioSession.sharedInstance().setActive(true)
                        if player == nil {
                            player = AVPlayer(url: url)
                        }
                        player?.play()
                    }
                    .onDisappear {
                        player?.pause()
                    }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 46, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.55))
                    Text("视频文件不存在或已损坏")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.7))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color.black)
    }
}
