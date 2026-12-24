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

    /// The planned reconnect. Only one may wait at a time: a single drop is
    /// reported by both the socket and the peer connection.
    private var reconnectWork: DispatchWorkItem?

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

        applyAudio()

        let client = SignalingClient(serverURL: Config.server, listener: self)
        signaling = client
        client.connect()
        client.joinRoom(name: roomCode, pass: password)
    }

    func stop() {
        cancelReconnect()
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
    }

    func toggleSpeaker() {
        speakerOn.toggle()
        applyAudio()
    }

    func toggleTorch() {
        let next = !torchOn
        if sendCommand(["cmd": "torch", "on": next]) {
            torchOn = next
        }
    }

    func switchCamera() {
        // switching the lens turns the torch off on the camera phone
        if sendCommand(["cmd": "switch"]) {
            torchOn = false
        }
    }

    private func sendCommand(_ command: [String: Any]) -> Bool {
        let ok = session?.sendControl(command) ?? false
        if !ok {
            status = "Ждём видео…"
        }
        return ok
    }

    /// Loudspeaker or earpiece. Muting is done on the WebRTC audio track,
    /// not on the audio session.
    private func applyAudio() {
        Rtc.configureAudio(mode: .voiceChat, speaker: speakerOn)
    }

    private func scheduleReconnect() {
        guard reconnectWork == nil else { return }
        reconnectAttempts += 1
        // keep trying forever: the camera phone may be rebooting or the
        // network may come back later
        let delay = min(2.0 * Double(reconnectAttempts), 15.0)
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.reconnectWork = nil
            self.status = "Подключаемся…"
            self.signaling?.reconnect()
        }
        reconnectWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    private func cancelReconnect() {
        reconnectWork?.cancel()
        reconnectWork = nil
        reconnectAttempts = 0
    }
}

// MARK: - SignalingClient.Listener

extension ViewerModel: SignalingClient.Listener {

    func onRoomCreated(room: String, ice: [[String: Any]]) {
        // the viewer never creates rooms
    }

    func onJoined(room: String, viewerId: String, ice: [[String: Any]]) {
        reconnectAttempts = 0

        // the password is right — remember this camera so the app opens it
        // again by itself
        Config.setWatch(name: roomCode, pass: password)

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
        case "wrong-pass":
            status = "Неверный пароль"
            // do not open this camera by itself with a password that fails
            if Config.watchName == roomCode { Config.clearWatch() }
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
            // a replaced session must not trigger a reconnect
            guard let self, self.session === session else { return }
            switch state {
            case .connected, .completed:
                self.isWaiting = false
                self.isLive = true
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
            guard let self, self.session === session else { return }
            self.remoteTrack = track
            self.isWaiting = false
            if let view = self.videoView {
                track.add(view)
            }
        }
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
