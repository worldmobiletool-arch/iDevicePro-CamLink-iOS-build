// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import SwiftUI

/// Main screen — simple and clear:
///  1. "Моя камера": set a username + password and start streaming.
///  2. "Смотреть чужую камеру": opens the connect screen.
struct MainView: View {

    @State private var name = Config.username
    @State private var pass = Config.password
    @State private var goBroadcast = false
    @State private var goConnect = false
    @State private var goAutoWatch = false
    @State private var showSettings = false
    @State private var errorText: String?

    var body: some View {
        NavigationView {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        header
                        myCameraCard
                        watchCard
                        securityNote
                        footer
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 26)
                }

                // hidden navigation links driven by the buttons
                NavigationLink(isActive: $goBroadcast) {
                    BroadcastView()
                } label: { EmptyView() }
                .hidden()

                NavigationLink(isActive: $goConnect) {
                    ConnectView()
                } label: { EmptyView() }
                .hidden()

                // the camera that was being watched opens by itself
                NavigationLink(isActive: $goAutoWatch) {
                    ViewerScreen(roomCode: Config.watchName, password: Config.watchPass)
                } label: { EmptyView() }
                .hidden()
            }
            .onAppear {
                // the camera was on — restore it by itself
                if Config.isStreaming && !Config.username.isEmpty && !Config.password.isEmpty {
                    goBroadcast = true
                } else if Config.isAutoWatch && !Config.watchName.isEmpty && !Config.watchPass.isEmpty {
                    goAutoWatch = true
                }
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
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textDim)
                    .lineLimit(1)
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

    // MARK: - My camera card

    private var myCameraCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            pill(icon: "dot.radiowaves.left.and.right", tint: Theme.err, text: "МОЯ КАМЕРА")

            Text("Моя камера")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.top, 12)

            Text("Включите — и этот телефон станет камерой. Смотрите его с другого телефона по имени и паролю.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(2)
                .padding(.top, 6)

            fieldLabel("ИМЯ (USERNAME)")
            TextField("username", text: $name)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 16)
                .frame(height: 46)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
                .onChange(of: name) { newValue in
                    let clean = String(newValue.lowercased().filter {
                        ($0.isLetter || $0.isNumber) && $0.unicodeScalars.first!.value < 128
                            || $0 == "_" || $0 == "." || $0 == "-"
                    }.prefix(24))
                    if clean != newValue { name = clean }
                }

            fieldLabel("ПАРОЛЬ")
            SecureField("пароль", text: $pass)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 16)
                .frame(height: 46)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            Button {
                startBroadcast()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "camera.fill")
                    Text("Включить камеру")
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Theme.accentGradient)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.32), radius: 9, y: 6)
            }
            .padding(.top, 14)
        }
        .padding(16)
        .background(Theme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 14)
    }

    // MARK: - Watch card

    private var watchCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            pill(icon: "eye.fill", tint: Theme.accent, text: "ПРОСМОТР")

            Text("Смотреть чужую камеру")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.top, 12)

            Text("Введите имя и пароль телефона-камеры — увидите видео и услышите звук.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(2)
                .padding(.top, 6)

            Button {
                goConnect = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "link")
                    Text("Подключиться к телефону")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
            }
            .padding(.top, 14)
        }
        .padding(16)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 12)
    }

    // MARK: - Note & footer

    private var securityNote: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 17))
                .foregroundStyle(Theme.ok)
            Text("Соединение защищено. Видео идёт напрямую между телефонами, сервер только знакомит их.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(2)
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 12)
    }

    private var footer: some View {
        Text("iDevicePro TEAM · SHERZOD99")
            .font(.system(size: 11))
            .foregroundStyle(Theme.textFaint)
            .padding(.top, 16)
    }

    // MARK: - Helpers

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(Theme.textDim)
            .padding(.top, 12)
            .padding(.bottom, 5)
    }

    private func pill(icon: String, tint: Color, text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint)
            Text(text)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundStyle(Theme.text)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 6)
        .background(Theme.surface2.opacity(0.55))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
    }

    // MARK: - Actions

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    private func startBroadcast() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard Config.isValidName(cleanName) else {
            errorText = "Имя: 3–24 символа, латиница, цифры, _ . -"
            return
        }
        guard Config.isValidPass(pass) else {
            errorText = "Пароль: 4–32 символа"
            return
        }

        Config.username = cleanName
        Config.password = pass
        // this phone is the camera now — it must not auto-open the viewer
        Config.clearWatch()
        goBroadcast = true
    }
}

// MARK: - Connect screen

/// Second screen: connect to another phone's camera.
struct ConnectView: View {

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var pass = ""
    @State private var goViewer = false
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    topBar
                    hero
                    form
                    howItWorks
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 26)
            }

            NavigationLink(isActive: $goViewer) {
                ViewerScreen(roomCode: name, password: pass)
            } label: { EmptyView() }
            .hidden()
        }
        .navigationBarHidden(true)
        .alert("Ошибка", isPresented: Binding(
            get: { errorText != nil },
            set: { if !$0 { errorText = nil } }
        )) {
            Button("OK") { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
        .onAppear {
            // the last watched camera; keep what the user already typed
            if name.isEmpty { name = Config.watchName }
        }
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: 44, height: 44)
            }
            Text("Подключение")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Theme.text)
            Spacer()
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Circle()
                    .fill(Theme.surface2.opacity(0.8))
                    .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
                Image(systemName: "link")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 46, height: 46)

            Text("Смотреть камеру")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.top, 12)

            Text("Введите имя и пароль телефона, на котором включена камера.")
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(2)
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Theme.heroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 8)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("ИМЯ (USERNAME)")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.textDim)

            TextField("username", text: $name)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
                .padding(.top, 5)
                .onChange(of: name) { newValue in
                    let clean = String(newValue.lowercased().filter {
                        ($0.isLetter || $0.isNumber) && $0.unicodeScalars.first!.value < 128
                            || $0 == "_" || $0 == "." || $0 == "-"
                    }.prefix(24))
                    if clean != newValue { name = clean }
                }

            Text("ПАРОЛЬ")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.textDim)
                .padding(.top, 12)

            SecureField("пароль", text: $pass)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 16)
                .frame(height: 48)
                .background(Theme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
                .padding(.top, 5)

            Button {
                connect()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.rectangle.fill")
                    Text("Смотреть")
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Theme.accentGradient)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Theme.accent.opacity(0.32), radius: 9, y: 6)
            }
            .padding(.top, 14)
        }
        .padding(16)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 10)
    }

    private var howItWorks: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("КАК ЭТО РАБОТАЕТ")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(Theme.textDim)

            step(1, "На первом телефоне нажмите «Включить камеру» и задайте имя с паролем.")
            step(2, "На этом телефоне введите то же имя и пароль.")
            step(3, "Смотрите видео, слышите звук, переключаете камеру и фонарик.")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .padding(.top, 10)
    }

    private func step(_ number: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            Text("\(number)")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.accent)
                .frame(width: 24, height: 24)
                .background(Theme.surface2.opacity(0.8))
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))

            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Theme.textDim)
                .lineSpacing(2)
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
    }

    private var footer: some View {
        Text("iDevicePro TEAM · SHERZOD99")
            .font(.system(size: 11))
            .foregroundStyle(Theme.textFaint)
            .padding(.top, 16)
    }

    private func connect() {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard Config.isValidName(cleanName) else {
            errorText = "Имя: 3–24 символа, латиница, цифры, _ . -"
            return
        }
        guard Config.isValidPass(pass) else {
            errorText = "Пароль: 4–32 символа"
            return
        }
        name = cleanName
        goViewer = true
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
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
