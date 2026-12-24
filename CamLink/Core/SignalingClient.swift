// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation

/// WebSocket link to the CamLink signaling relay.
///
/// The relay only exchanges SDP / ICE messages — the video and the sound
/// travel directly between the two phones (or through coturn when a NAT
/// blocks a direct path).
final class SignalingClient: NSObject {

    // MARK: - Listener

    protocol Listener: AnyObject {
        /// Room created — this phone is the broadcaster.
        func onRoomCreated(room: String, ice: [[String: Any]])
        /// Joined an existing room — this phone is a viewer.
        func onJoined(room: String, viewerId: String, ice: [[String: Any]])
        /// A viewer arrived (broadcaster side).
        func onViewerJoined(viewerId: String)
        /// A viewer left (broadcaster side).
        func onViewerLeft(viewerId: String)
        /// Signaling payload from the other side.
        func onSignal(from: String, data: [String: Any])
        /// The broadcaster closed the room (viewer side).
        func onRoomClosed(reason: String)
        /// Server refused the request.
        func onError(reason: String)
        /// Socket state changed.
        func onDisconnected()
    }

    private let serverURL: String
    private weak var listener: Listener?

    private var task: URLSessionWebSocketTask?
    private var session: URLSession?
    private var isClosedByUser = false
    private var isOpen = false

    /// Requests made before the socket opened are sent on connect.
    private var pending: [[String: Any]] = []

    /// What to do again after a reconnect: create a room or join one.
    private var resumeAction: [String: Any]?

    private let queue = DispatchQueue(label: "camlink.signaling")

    init(serverURL: String, listener: Listener) {
        self.serverURL = serverURL
        self.listener = listener
        super.init()
    }

    // MARK: - Connection

    func connect() {
        isClosedByUser = false

        guard let url = URL(string: serverURL) else {
            report { $0.onError(reason: "bad-server") }
            return
        }

        // a previous socket may still be alive — close it so it does not
        // deliver stale messages or keep the connection open
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        session?.invalidateAndCancel()
        session = nil
        isOpen = false

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.waitsForConnectivity = true

        let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
        self.session = session

        let task = session.webSocketTask(with: url)
        self.task = task
        task.resume()

        receiveLoop(task)
    }

    private func receiveLoop(_ current: URLSessionWebSocketTask) {
        current.receive { [weak self] result in
            guard let self else { return }
            // a stale socket must not touch the state of the new one
            guard self.task === current else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    self.handle(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) { self.handle(text) }
                @unknown default:
                    break
                }
                self.receiveLoop(current)
            case .failure(let error):
                print("CamLink: socket failure \(error.localizedDescription)")
                self.isOpen = false
                if !self.isClosedByUser {
                    self.report { $0.onDisconnected() }
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["t"] as? String else { return }

        switch type {
        case "created":
            let room = json["name"] as? String ?? ""
            let ice = parseIce(json["ice"])
            report { $0.onRoomCreated(room: room, ice: ice) }

        case "joined":
            let room = json["name"] as? String ?? ""
            let id = json["id"] as? String ?? ""
            let ice = parseIce(json["ice"])
            report { $0.onJoined(room: room, viewerId: id, ice: ice) }

        case "viewer":
            let id = json["id"] as? String ?? ""
            report { $0.onViewerJoined(viewerId: id) }

        case "bye":
            let id = json["id"] as? String ?? ""
            report { $0.onViewerLeft(viewerId: id) }

        case "signal":
            let from = json["from"] as? String ?? ""
            let payload = json["data"] as? [String: Any] ?? [:]
            report { $0.onSignal(from: from, data: payload) }

        case "closed":
            let reason = json["reason"] as? String ?? ""
            report { $0.onRoomClosed(reason: reason) }

        case "error":
            let reason = json["reason"] as? String ?? ""
            report { $0.onError(reason: reason) }

        default:
            break
        }
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    private func parseIce(_ value: Any?) -> [[String: Any]] {
        guard let array = value as? [[String: Any]] else { return [] }
        return array
    }

    private func report(_ block: @escaping (Listener) -> Void) {
        DispatchQueue.main.async { [weak self] in
            guard let listener = self?.listener else { return }
            block(listener)
        }
    }

    // MARK: - Requests

    func createRoom(name: String, pass: String) {
        let action: [String: Any] = ["t": "create", "name": name, "pass": pass]
        resumeAction = action
        send(action)
    }

    func joinRoom(name: String, pass: String) {
        let action: [String: Any] = ["t": "join", "name": name, "pass": pass]
        resumeAction = action
        send(action)
    }

    func sendSignal(to: String?, data: [String: Any]) {
        var message: [String: Any] = ["t": "signal", "data": data]
        if let to { message["to"] = to }
        send(message)
    }

    private func send(_ object: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: object),
              let text = String(data: data, encoding: .utf8) else { return }

        queue.async { [weak self] in
            guard let self else { return }
            guard self.isOpen, let task = self.task else {
                // the socket is still connecting: keep the request for onOpen
                self.pending.append(object)
                return
            }
            task.send(.string(text)) { error in
                if let error {
                    print("CamLink: send failed \(error.localizedDescription)")
                }
            }
        }
    }

    private func flushPending() {
        queue.async { [weak self] in
            guard let self, let task = self.task else { return }
            let items = self.pending
            self.pending.removeAll()
            for object in items {
                guard let data = try? JSONSerialization.data(withJSONObject: object),
                      let text = String(data: data, encoding: .utf8) else { continue }
                task.send(.string(text)) { _ in }
            }
        }
    }

    /// Reconnect after a network drop and repeat the last room request.
    func reconnect() {
        guard !isClosedByUser, let action = resumeAction else { return }
        print("CamLink: reconnecting to \(serverURL)")
        // the old socket is dead — drop anything queued for it
        queue.async { [weak self] in
            self?.pending.removeAll()
        }
        connect()
        send(action)
    }

    func close() {
        isClosedByUser = true
        isOpen = false
        queue.async { [weak self] in
            self?.pending.removeAll()
        }
        if let data = try? JSONSerialization.data(withJSONObject: ["t": "leave"]),
           let text = String(data: data, encoding: .utf8) {
            task?.send(.string(text)) { _ in }
        }
        task?.cancel(with: .normalClosure, reason: nil)
        task = nil
        session?.invalidateAndCancel()
        session = nil
    }
}

// MARK: - URLSessionWebSocketDelegate

extension SignalingClient: URLSessionWebSocketDelegate {

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didOpenWithProtocol protocol: String?
    ) {
        // a stale socket must not mark the new one as open
        guard self.task === webSocketTask else { return }
        print("CamLink: connected to \(serverURL)")
        isOpen = true
        flushPending()
    }

    func urlSession(
        _ session: URLSession,
        webSocketTask: URLSessionWebSocketTask,
        didCloseWith closeCode: URLSessionWebSocketTask.CloseCode,
        reason: Data?
    ) {
        guard self.task === webSocketTask else { return }
        print("CamLink: socket closed \(closeCode.rawValue)")
        isOpen = false
        if !isClosedByUser {
            report { $0.onDisconnected() }
        }
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
