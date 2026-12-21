// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import Combine
import AVFoundation
import WebRTC

/// The camera phone: captures video + sound and streams it to every viewer.
/// One camera source is shared; each viewer gets its own peer connection.
final class BroadcastModel: NSObject, ObservableObject {

    // MARK: - Published state

    @Published var roomCode = ""
    @Published var status = "Подключение к серверу…"
    @Published var viewerCount = 0
    @Published var isTorchOn = false
    @Published var isMicOn = true
    @Published var isFrontCamera = false
    @Published var isReady = false

    // MARK: - Internals

    private var signaling: SignalingClient?
    private var camera: CameraSource?
    private var iceServers: [RTCIceServer] = []

    /// viewer id -> its own peer connection
    private var sessions: [String: PeerSession] = [:]

    /// Offers that arrived before the camera was ready.
    private var pendingOffers: [String: [String: Any]] = [:]

    /// ICE candidates that arrived before the offer was answered.
    private var pendingCandidates: [String: [[String: Any]]] = [:]

    private var reconnectAttempts = 0
    private let maxReconnect = 5

    /// The preview view the camera renders into. Strong on purpose: the
    /// model owns it and feeds it the capture session.
    var previewView: RTCCameraPreviewView? {
        didSet {
            if let session = camera?.captureSession {
                previewView?.captureSession = session
            }
        }
    }

    // MARK: - Lifecycle

    func start() {
        Rtc.initialize()
        status = "Подключение к серверу…"

        // the camera was on — remember it so the app can restore it
        Config.isStreaming = true

        // The camera phone records the microphone and plays the remote sound.
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playAndRecord, mode: .videoChat, options: [.defaultToSpeaker, .allowBluetooth])
            try audioSession.setActive(true)
        } catch {
            print("CamLink: audio session \(error.localizedDescription)")
        }

        let name = Config.username
        let pass = Config.password

        let client = SignalingClient(serverURL: Config.server, listener: self)
        signaling = client
        client.connect()
        client.createRoom(name: name, pass: pass)
    }

    func stop() {
        Config.isStreaming = false
        signaling?.close()
        signaling = nil

        pendingOffers.removeAll()
        pendingCandidates.removeAll()
        for session in sessions.values {
            session.close()
        }
        sessions.removeAll()

        camera?.stop()
        camera = nil
    }

    // MARK: - Controls

    func switchCamera() {
        camera?.switchCamera()
        isFrontCamera = camera?.isFrontCamera ?? false
    }

    func toggleMic() {
        let next = !isMicOn
        isMicOn = next
        camera?.setMicEnabled(next)
    }

    func toggleTorch() {
        // iOS has no public torch API through WebRTC; the button reports it
        isTorchOn.toggle()
    }

    private func scheduleReconnect() {
        reconnectAttempts += 1
        // keep trying forever: the network may come back later
        let delay = min(2.0 * Double(reconnectAttempts), 15.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.status = "Подключение к серверу…"
            self.signaling?.reconnect()
        }
    }
}

// MARK: - SignalingClient.Listener

extension BroadcastModel: SignalingClient.Listener {

    func onRoomCreated(room: String, ice: [[String: Any]]) {
        reconnectAttempts = 0
        roomCode = room
        status = "Ожидание подключения…"

        iceServers = Rtc.iceServers(from: ice)

        // the camera may already be running (room re-created after a reconnect)
        if let existing = camera, existing.isStarted {
            previewView?.captureSession = existing.captureSession
            isReady = true
            flushPendingOffers()
            return
        }

        // a previous, half-opened camera must not stay behind
        camera?.stop()
        camera = nil

        // The camera and the microphone need the user's permission first.
        CameraSource.requestPermissions { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.status = "Нет доступа к камере или микрофону"
                return
            }

            let camera = CameraSource(factory: Rtc.peerFactory)
            self.camera = camera

            guard camera.start() else {
                self.status = "Камера недоступна"
                return
            }

            // Show what is being sent in the local preview.
            self.previewView?.captureSession = camera.captureSession
            self.isReady = true
            self.flushPendingOffers()
        }
    }

    func onJoined(room: String, viewerId: String, ice: [[String: Any]]) {
        // the broadcaster never joins; ignore
    }

    func onViewerJoined(viewerId: String) {
        status = "Готово"
        // the viewer sends its offer as soon as its peer is ready
    }

    func onViewerLeft(viewerId: String) {
        pendingOffers.removeValue(forKey: viewerId)
        pendingCandidates.removeValue(forKey: viewerId)
        sessions.removeValue(forKey: viewerId)?.close()
        viewerCount = sessions.count
        if sessions.isEmpty {
            status = "Ожидание подключения…"
        }
    }

    func onSignal(from: String, data: [String: Any]) {
        let type = data["type"] as? String ?? ""

        switch type {
        case "offer":
            // the camera may still be opening (permission dialog, reconnect) —
            // keep the offer and answer it as soon as the camera is ready
            guard let camera, camera.isStarted else {
                pendingOffers[from] = data
                return
            }
            handleOffer(from: from, data: data, camera: camera)

        case "answer":
            sessions[from]?.acceptAnswer(data)

        case "candidate":
            if let session = sessions[from] {
                session.addCandidate(data)
            } else {
                // the offer is still queued — keep the candidate for later
                pendingCandidates[from, default: []].append(data)
            }

        default:
            break
        }
    }

    private func handleOffer(from: String, data: [String: Any], camera: CameraSource) {
        // a viewer starts a session: build a fresh peer for it
        sessions.removeValue(forKey: from)?.close()

        let session = PeerSession(
            tag: from,
            servers: iceServers,
            isBroadcaster: true,
            listener: self
        )
        sessions[from] = session
        session.acceptOffer(data, video: camera.videoTrack, audio: camera.audioTrack)

        // candidates that arrived while the offer was queued
        if let queued = pendingCandidates.removeValue(forKey: from) {
            for candidate in queued {
                session.addCandidate(candidate)
            }
        }
        viewerCount = sessions.count
    }

    /// Answer the viewers that asked while the camera was still opening.
    private func flushPendingOffers() {
        guard let camera, camera.isStarted, !pendingOffers.isEmpty else { return }
        let offers = pendingOffers
        pendingOffers.removeAll()
        for (from, data) in offers {
            handleOffer(from: from, data: data, camera: camera)
        }
    }

    func onRoomClosed(reason: String) {
        status = "Связь с сервером потеряна"
        // the relay dropped the room — create it again
        scheduleReconnect()
    }

    func onError(reason: String) {
        switch reason {
        case "name-taken":
            status = "Это имя уже занято. Выберите другое."
            // the old session may still be closing — try again shortly
            scheduleReconnect()
        case "bad-name": status = "Имя: 3–24 символа, латиница, цифры, _ . -"
        case "bad-pass": status = "Пароль: 4–32 символа"
        default:
            status = "Нет связи с сервером"
            scheduleReconnect()
        }
    }

    func onDisconnected() {
        status = "Связь с сервером потеряна"
        scheduleReconnect()
    }
}

// MARK: - PeerSession.Listener

extension BroadcastModel: PeerSession.Listener {

    func onLocalDescription(session: PeerSession, sdp: [String: Any]) {
        // address the answer to the viewer that asked
        signaling?.sendSignal(to: session.tag, data: sdp)
    }

    func onLocalCandidate(session: PeerSession, candidate: [String: Any]) {
        signaling?.sendSignal(to: session.tag, data: candidate)
    }

    func onConnectionState(session: PeerSession, state: RTCIceConnectionState) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch state {
            case .connected, .completed:
                self.status = "Готово"
            case .disconnected, .failed, .closed:
                self.sessions.removeValue(forKey: session.tag)?.close()
                self.viewerCount = self.sessions.count
                if self.sessions.isEmpty {
                    self.status = "Ожидание подключения…"
                }
            default:
                break
            }
        }
    }

    func onControl(session: PeerSession, message: [String: Any]) {
        switch message["cmd"] as? String ?? "" {
        case "switch":
            switchCamera()
        case "torch":
            let on = message["on"] as? Bool ?? false
            isTorchOn = on
        case "mic":
            let on = message["on"] as? Bool ?? true
            isMicOn = on
            camera?.setMicEnabled(on)
        default:
            break
        }
    }

    func onRemoteVideo(session: PeerSession, track: RTCVideoTrack) {
        // the broadcaster does not render remote video
    }
}

// ============================================================
// iDevicePro TEAM DEVELOPER (SHERZOD99)
// ============================================================
