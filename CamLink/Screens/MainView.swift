// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI

/// Start screen: pick a role (broadcast the camera or watch a room).
struct MainView: View {

    @State private var code = ""
    @State private var showSettings = false
    @State private var goBroadcast = false
    @State private var goViewer = false
    @State private var errorText: String?

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        header
                        broadcastCard
                        viewerCard
                        securityNote
                        footer
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }

                // hidden navigation links driven by the buttons
                NavigationLink(isActive: $goBroadcast) {
                    BroadcastView()
                } label: { EmptyView() }
                .hidden()

                NavigationLink(isActive: $goViewer) {
                    ViewerScreen(roomCode: code)
                } label: { EmptyView() }
                .hidden()
            }
            .navigationBarHidden(true)
            .sheet(isPresented: $showSettings) {
                ServerSettingsView()
            }
            .alert("Ошибка", isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )) {
                Button("OK") { errorText = nil }
            } message: {
                Text(errorText ?? "")
            }
        }
        .navigationViewStyle(.stack)
        .tint(Theme.accent)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.surface2.opacity(0.8))
                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                Image(systemName: "camera.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text("iDevicePro CamLink")
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text("Камера и звук с другого телефона")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Theme.textDim)
            }

            Spacer(minLength: 0)

            Button {
                showSettings = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.textDim)
                    .frame(width: 44, height: 44)
            }
        }
        .padding(.top, 8)
    }

    // MARK: - Broadcast card

    private var broadcastCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            pill(icon: "dot.radiowaves.left.and.right", tint: Theme.err, text: "КАМЕРА")

            Text("Передавать камеру")
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.top, 16)

            Text("Этот телефон станет камерой. Покажет код комнаты — введите его на втором телефоне.")
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(3)
                .padding(.top, 8)

            Button {
                goBroadcast = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "camera.fill")
                    Text("Включить камеру")
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Theme.accentGradient)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.32), radius: 9, y: 6)
            }
            .padding(.top, 20)
        }
        .padding(22)
        .background(Theme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 26)
    }

    // MARK: - Viewer card

    private var viewerCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            pill(icon: "eye.fill", tint: Theme.accent, text: "ПРОСМОТР")

            Text("Смотреть")
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.top, 16)

            Text("Введите код комнаты с телефона-камеры и смотрите видео со звуком.")
                .font(.system(size: 13.5))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(3)
                .padding(.top, 8)

            TextField("000000", text: $code)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .font(.system(size: 24, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.text)
                .tracking(8)
                .frame(height: 58)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
                .padding(.top, 18)
                .onChange(of: code) { newValue in
                    let digits = newValue.filter(\.isNumber)
                    let clean = String(digits.prefix(6))
                    if clean != newValue { code = clean }
                }

            Button {
                if code.count == 6 {
                    goViewer = true
                } else {
                    errorText = "Введите 6 цифр кода"
                }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.rectangle.fill")
                    Text("Смотреть")
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(Theme.accentGradient)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.32), radius: 9, y: 6)
            }
            .padding(.top, 14)
        }
        .padding(22)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 16)
    }

    // MARK: - Note & footer

    private var securityNote: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 17))
                .foregroundStyle(Theme.ok)
            Text("Соединение защищено. Видео идёт напрямую между телефонами, сервер только знакомит их.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(3)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 18)
    }

    private var footer: some View {
        Text("iDevicePro TEAM · SHERZOD99")
            .font(.system(size: 11))
            .tracking(0.4)
            .foregroundStyle(Theme.textFaint)
            .padding(.top, 22)
    }

    // MARK: - Helpers

    private func pill(icon: String, tint: Color, text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
            Text(text)
                .font(.system(size: 10.5, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(Theme.text)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 6)
        .background(Theme.surface2.opacity(0.55))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
    }
}

// MARK: - Server settings

struct ServerSettingsView: View {

    @Environment(\.dismiss) private var dismiss
    @State private var server = Config.server

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("wss://адрес:порт", text: $server)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Сервер связи")
                } footer: {
                    Text("По умолчанию используется сервер iDevicePro.")
                }

                Section {
                    Button("Сбросить на стандартный") {
                        Config.resetServer()
                        server = Config.server
                    }
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        if server.hasPrefix("ws://") || server.hasPrefix("wss://") {
                            Config.server = server
                        }
                        dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
