// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import Combine
import AVFoundation
import WebRTC

/// The watching phone: receives the camera video and the sound, and can
/// ask the camera phone to switch the lens, toggle the torch or the mic.
final class ViewerModel: NSObject, ObservableObject {

    // MARK: - Published state

    @Published var status = "Подключаемся…"
    @Published var isLive = false
    @Published var isWaiting = true
    @Published var soundOn = true
    @Published var speakerOn = true
    @Published var torchOn = false

    let roomCode: String
    let password: String

    // MARK: - Internals

    private var signaling: SignalingClient?
    private var session: PeerSession?
    private var iceServers: [RTCIceServer] = []

    private var reconnectAttempts = 0
    private let maxReconnect = 5

    /// The view the remote video renders into. Strong on purpose: the track
    /// keeps only a weak link to its renderer, so the model owns it.
    var videoView: RTCMTLVideoView? {
        didSet {
            if let track = remoteTrack, let view = videoView {
                track.add(view)
            }
        }
    }

    /// The remote video track, kept so it can be attached to a view that
    /// appears after the track has arrived.
    private var remoteTrack: RTCVideoTrack?

    init(roomCode: String, password: String) {
        self.roomCode = roomCode
        self.password = password
        super.init()
    }

    // MARK: - Lifecycle

    func start() {
        Rtc.initialize()
        status = "Подключаемся…"

        // remember this camera so the app opens it again by itself
        if !roomCode.isEmpty && !password.isEmpty {
            Config.setWatch(name: roomCode, pass: password)
        }

        let client = SignalingClient(serverURL: Config.server, listener: self)
        signaling = client
        client.connect()
        client.joinRoom(name: roomCode, pass: password)
    }

    func stop() {
        if let track = remoteTrack, let view = videoView {
            track.remove(view)
        }
        remoteTrack = nil
        signaling?.close()
        signaling = nil
        session?.close()
        session = nil
    }

    /// The user pressed "Выйти" — do not open this camera again by itself.
    func stopByUser() {
        Config.clearWatch()
        stop()
    }

    // MARK: - Controls

    func toggleSound() {
        soundOn.toggle()
        session?.setRemoteAudioEnabled(soundOn)
        applyAudio()
    }

    func toggleSpeaker() {
        speakerOn.toggle()
        applyAudio()
    }

    func toggleTorch() {
        torchOn.toggle()
        sendCommand(["cmd": "torch", "on": torchOn])
    }

    func switchCamera() {
        sendCommand(["cmd": "switch"])
    }

    private func sendCommand(_ command: [String: Any]) {
        let ok = session?.sendControl(command) ?? false
        if !ok {
            status = "Ждём видео…"
        }
    }

    /// The remote sound is played by WebRTC through the playback category.
    /// Muting is done on the WebRTC audio track, not on the audio session.
    private func applyAudio() {
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playback, mode: .default, options: [])
            try audioSession.setActive(true)
        } catch {
            print("CamLink: audio session \(error.localizedDescription)")
        }
    }

    private func scheduleReconnect() {
        reconnectAttempts += 1
        // keep trying forever: the camera phone may be rebooting or the
        // network may come back later
        let delay = min(2.0 * Double(reconnectAttempts), 15.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.status = "Подключаемся…"
            self.signaling?.reconnect()
        }
    }
}

// MARK: - SignalingClient.Listener

extension ViewerModel: SignalingClient.Listener {

    func onRoomCreated(room: String, ice: [[String: Any]]) {
        // the viewer never creates rooms
    }

    func onJoined(room: String, viewerId: String, ice: [[String: Any]]) {
        reconnectAttempts = 0
        iceServers = Rtc.iceServers(from: ice)

        // a reconnect creates a fresh peer — drop the old one first
        if let track = remoteTrack, let view = videoView {
            track.remove(view)
        }
        remoteTrack = nil
        session?.close()

        let session = PeerSession(
            tag: viewerId,
            servers: iceServers,
            isBroadcaster: false,
            listener: self
        )
        self.session = session
        session.setRemoteAudioEnabled(soundOn)
        session.createOffer()

        status = "Ждём видео…"
    }

    func onViewerJoined(viewerId: String) {}

    func onViewerLeft(viewerId: String) {}

    func onSignal(from: String, data: [String: Any]) {
        guard let session else { return }
        switch data["type"] as? String ?? "" {
        case "answer":
            session.acceptAnswer(data)
        case "offer":
            session.acceptOffer(data, video: nil, audio: nil)
        case "candidate":
            session.addCandidate(data)
        default:
            break
        }
    }

    func onRoomClosed(reason: String) {
        isLive = false
        isWaiting = true
        status = "Передача завершена"
        // the camera phone may come back (reboot, network drop) — keep trying
        scheduleReconnect()
    }

    func onError(reason: String) {
        isWaiting = true
        switch reason {
        case "no-such-room":
            status = "Комната не найдена. Проверьте имя."
            scheduleReconnect()
        case "room-full":
            status = "Комната переполнена"
            scheduleReconnect()
        case "wrong-pass": status = "Неверный пароль"
        case "bad-name": status = "Имя: 3–24 символа, латиница, цифры, _ . -"
        default:
            status = "Нет связи с сервером"
            scheduleReconnect()
        }
    }

    func onDisconnected() {
        isWaiting = true
        status = "Нет связи с сервером"
        scheduleReconnect()
    }
}

// MARK: - PeerSession.Listener

extension ViewerModel: PeerSession.Listener {

    func onLocalDescription(session: PeerSession, sdp: [String: Any]) {
        signaling?.sendSignal(to: nil, data: sdp)
    }

    func onLocalCandidate(session: PeerSession, candidate: [String: Any]) {
        signaling?.sendSignal(to: nil, data: candidate)
    }

    func onConnectionState(session: PeerSession, state: RTCIceConnectionState) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch state {
            case .connected, .completed:
                self.isWaiting = false
                self.isLive = true
                self.applyAudio()
            case .disconnected, .failed, .closed:
                self.isLive = false
                self.isWaiting = true
                self.status = "Связь потеряна"
                self.scheduleReconnect()
            default:
                break
            }
        }
    }

    func onControl(session: PeerSession, message: [String: Any]) {}

    func onRemoteVideo(session: PeerSession, track: RTCVideoTrack) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.remoteTrack = track
            self.isWaiting = false
            if let view = self.videoView {
                track.add(view)
            }
        }
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
