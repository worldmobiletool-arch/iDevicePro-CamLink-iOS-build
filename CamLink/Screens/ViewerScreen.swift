// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI
import WebRTC

/// The watching phone screen: remote video plus remote controls.
struct ViewerScreen: View {

    @StateObject private var model: ViewerModel
    @Environment(\.dismiss) private var dismiss

    init(roomCode: String, password: String) {
        _model = StateObject(wrappedValue: ViewerModel(roomCode: roomCode, password: password))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            RemoteVideoView { view in
                model.videoView = view
            }
            .ignoresSafeArea()

            if model.isWaiting {
                waitingOverlay
            }

            VStack(spacing: 0) {
                topBar
                Spacer()
                bottomBar
            }
        }
        .navigationBarBackButtonHidden(true)
        .onAppear {
            // the video must not stop because the screen locked
            UIApplication.shared.isIdleTimerDisabled = true
            model.start()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            model.stop()
        }
    }

    // MARK: - Waiting

    private var waitingOverlay: some View {
        VStack(spacing: 18) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(Theme.accent)
                .scaleEffect(1.4)
            Text(model.status)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textDim)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bgDeep.opacity(0.55))
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 7) {
                Circle()
                    .fill(model.isLive ? Theme.err : Theme.textFaint)
                    .frame(width: 7, height: 7)
                Text(model.isLive ? "В эфире" : "Ожидание")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Theme.text)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Theme.surface2.opacity(0.6))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))

            Text(model.roomCode)
                .font(.system(size: 15, weight: .bold, design: .monospaced))
                .kerning(3)
                .foregroundStyle(Theme.textDim)

            Spacer()

            Button {
                model.stopByUser()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: 42, height: 42)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 26)
        .background(
            LinearGradient(
                colors: [Theme.bgDeep.opacity(0.94), Theme.bgDeep.opacity(0.7), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    // MARK: - Bottom bar

    private var bottomBar: some View {
        HStack(spacing: 4) {
            controlButton(icon: "arrow.triangle.2.circlepath.camera", label: "Камера", tint: Theme.text) {
                model.switchCamera()
            }

            controlButton(
                icon: "bolt.fill",
                label: "Фонарик",
                tint: model.torchOn ? Theme.warn : Theme.text,
                dim: !model.torchOn
            ) {
                model.toggleTorch()
            }

            controlButton(
                icon: model.soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                label: "Звук",
                tint: Theme.text,
                dim: !model.soundOn
            ) {
                model.toggleSound()
            }

            controlButton(
                icon: "hifispeaker.fill",
                label: "Динамик",
                tint: Theme.text,
                dim: !model.speakerOn
            ) {
                model.toggleSpeaker()
            }

            controlButton(icon: "stop.fill", label: "Выйти", tint: Theme.err) {
                model.stopByUser()
                dismiss()
            }
        }
        .padding(.vertical, 15)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Theme.surface.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
        )
        .padding(.horizontal, 12)
        .padding(.bottom, 20)
    }

    private func controlButton(
        icon: String,
        label: String,
        tint: Color,
        dim: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                ZStack {
                    Circle()
                        .fill(Theme.surface2.opacity(0.9))
                        .overlay(Circle().stroke(Color.white.opacity(0.14), lineWidth: 1))
                    Image(systemName: icon)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(tint)
                }
                .frame(width: 50, height: 50)
                .opacity(dim ? 0.55 : 1)

                Text(label)
                    .font(.system(size: 9.5))
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Remote video wrapper

/// Wraps RTCMTLVideoView so SwiftUI can show the incoming video.
/// The created view is handed back to the model, which attaches the
/// remote track to it (the track keeps only a weak link to the renderer).
struct RemoteVideoView: UIViewRepresentable {

    let onReady: (RTCMTLVideoView) -> Void

    func makeUIView(context: Context) -> RTCMTLVideoView {
        let renderer = RTCMTLVideoView()
        renderer.videoContentMode = .scaleAspectFill
        renderer.clipsToBounds = true
        onReady(renderer)
        return renderer
    }

    func updateUIView(_ uiView: RTCMTLVideoView, context: Context) {}
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
