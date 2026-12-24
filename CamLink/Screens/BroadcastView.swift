// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI
import WebRTC

/// The camera phone screen: preview, room code and the controls.
struct BroadcastView: View {

    @StateObject private var model = BroadcastModel()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            CameraPreviewView { view in
                model.previewView = view
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                Spacer()
                bottomBar
            }
        }
        .navigationBarBackButtonHidden(true)
        .statusBarHidden(false)
        .onAppear {
            // iOS stops the camera when the screen locks
            UIApplication.shared.isIdleTimerDisabled = true
            model.start()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            model.stop()
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(model.status)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Text("Смотрят: \(model.viewerCount)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(Theme.surface2.opacity(0.6))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
            }

            // room code
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("КОД КОМНАТЫ")
                        .font(.system(size: 10.5))
                        .kerning(1)
                        .foregroundStyle(Theme.textDim)
                    Text(model.roomCode.isEmpty ? "------" : model.roomCode)
                        .font(.system(size: 30, weight: .bold, design: .monospaced))
                        .kerning(6)
                        .foregroundStyle(Theme.text)
                }

                Spacer()

                Button {
                    UIPasteboard.general.string = model.roomCode
                } label: {
                    Image(systemName: "doc.on.doc.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 42, height: 42)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Theme.surface2)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.accentSoft, lineWidth: 1)
            )

            Text("Введите этот код на втором телефоне")
                .font(.system(size: 11.5))
                .foregroundStyle(Theme.textDim)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 26)
        .background(
            LinearGradient(
                colors: [Theme.bgDeep.opacity(0.96), Theme.bgDeep.opacity(0.9), .clear],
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
        HStack(spacing: 6) {
            controlButton(
                icon: "arrow.triangle.2.circlepath.camera",
                label: "Камера",
                tint: Theme.text
            ) {
                model.switchCamera()
            }

            controlButton(
                icon: "bolt.fill",
                label: "Фонарик",
                tint: model.isTorchOn ? Theme.warn : Theme.text,
                dim: !model.isTorchOn
            ) {
                model.toggleTorch()
            }

            controlButton(
                icon: model.isMicOn ? "mic.fill" : "mic.slash.fill",
                label: "Микрофон",
                tint: Theme.text,
                dim: !model.isMicOn
            ) {
                model.toggleMic()
            }

            controlButton(
                icon: "stop.fill",
                label: "Стоп",
                tint: Theme.err
            ) {
                model.stop()
                dismiss()
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 8)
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
        .padding(.horizontal, 14)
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
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(tint)
                }
                .frame(width: 54, height: 54)
                .opacity(dim ? 0.55 : 1)

                Text(label)
                    .font(.system(size: 10.5))
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Camera preview wrapper

/// Wraps RTCCameraPreviewView so SwiftUI can show the live camera.
/// The created view is handed back to the model, which assigns the
/// capture session to it.
struct CameraPreviewView: UIViewRepresentable {

    let onReady: (RTCCameraPreviewView) -> Void

    func makeUIView(context: Context) -> RTCCameraPreviewView {
        let view = RTCCameraPreviewView()
        view.clipsToBounds = true
        onReady(view)
        return view
    }

    func updateUIView(_ uiView: RTCCameraPreviewView, context: Context) {}
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
