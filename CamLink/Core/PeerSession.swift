// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import WebRTC

/// A single peer connection.
///
/// The viewer is the offerer (it asks for video and audio and opens the
/// control channel). The broadcaster answers with its camera tracks.
final class PeerSession: NSObject {

    // MARK: - Listener

    protocol Listener: AnyObject {
        func onLocalDescription(session: PeerSession, sdp: [String: Any])
        func onLocalCandidate(session: PeerSession, candidate: [String: Any])
        func onConnectionState(session: PeerSession, state: RTCIceConnectionState)
        func onControl(session: PeerSession, message: [String: Any])
        func onRemoteVideo(session: PeerSession, track: RTCVideoTrack)
    }

    private static let streamId = "camlink-stream"
    private static let controlChannel = "control"

    let tag: String
    private let isBroadcaster: Bool
    private weak var listener: Listener?

    private var peerConnection: RTCPeerConnection?
    private var dataChannel: RTCDataChannel?
    private var pendingCandidates: [RTCIceCandidate] = []

    private(set) var remoteVideoTrack: RTCVideoTrack?
    private(set) var remoteAudioTrack: RTCAudioTrack?

    private var remoteAudioEnabled = true

    init(
        tag: String,
        servers: [RTCIceServer],
        isBroadcaster: Bool,
        listener: Listener
    ) {
        self.tag = tag
        self.isBroadcaster = isBroadcaster
        self.listener = listener
        super.init()

        let constraints = RTCMediaConstraints(
            mandatoryConstraints: nil,
            optionalConstraints: nil
        )

        let config = Rtc.configuration(servers)
        peerConnection = Rtc.peerFactory.peerConnection(
            with: config,
            constraints: constraints,
            delegate: self
        )
    }

    // MARK: - Negotiation

    /// Viewer side: ask for video + audio and open the control channel.
    func createOffer() {
        guard let pc = peerConnection else { return }

        // the viewer owns the control channel, so it is part of the offer
        let config = RTCDataChannelConfiguration()
        config.isOrdered = true
        if let channel = pc.dataChannel(forLabel: Self.controlChannel, configuration: config) {
            dataChannel = channel
            channel.delegate = self
        }

        // Unified Plan: ask for one receive-only video and one receive-only
        // audio transceiver. The legacy OfferToReceiveVideo constraint is
        // ignored by newer libwebrtc builds, so the m-lines are added here.
        let videoInit = RTCRtpTransceiverInit()
        videoInit.direction = .recvOnly
        _ = pc.addTransceiver(of: .video, init: videoInit)

        let audioInit = RTCRtpTransceiverInit()
        audioInit.direction = .recvOnly
        _ = pc.addTransceiver(of: .audio, init: audioInit)

        let constraints = RTCMediaConstraints(
            mandatoryConstraints: nil,
            optionalConstraints: nil
        )

        pc.offer(for: constraints) { [weak self] sdp, error in
            guard let self, let sdp else {
                print("CamLink: offer failed \(error?.localizedDescription ?? "")")
                return
            }
            pc.setLocalDescription(sdp) { _ in }
            self.listener?.onLocalDescription(
                session: self,
                sdp: ["type": "offer", "sdp": sdp.sdp]
            )
        }
    }

    /// Broadcaster side: take the viewer's offer, attach the camera tracks,
    /// then answer. The remote description must be set before the tracks are
    /// added so the transceivers line up.
    func acceptOffer(_ data: [String: Any], video: RTCVideoTrack?, audio: RTCAudioTrack?) {
        guard let pc = peerConnection,
              let description = Rtc.description(from: data) else { return }

        pc.setRemoteDescription(description) { [weak self] error in
            guard let self else { return }
            if let error {
                print("CamLink: setRemoteDescription failed \(error.localizedDescription)")
                return
            }
            self.flushCandidates()

            if let video {
                pc.add(video, streamIds: [Self.streamId])
            }
            if let audio {
                pc.add(audio, streamIds: [Self.streamId])
            }

            let constraints = RTCMediaConstraints(
                mandatoryConstraints: nil,
                optionalConstraints: nil
            )

            pc.answer(for: constraints) { sdp, error in
                guard let sdp else {
                    print("CamLink: answer failed \(error?.localizedDescription ?? "")")
                    return
                }
                pc.setLocalDescription(sdp) { _ in }
                self.listener?.onLocalDescription(
                    session: self,
                    sdp: ["type": "answer", "sdp": sdp.sdp]
                )
            }
        }
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    /// Viewer side: take the broadcaster's answer.
    func acceptAnswer(_ data: [String: Any]) {
        guard let pc = peerConnection,
              let description = Rtc.description(from: data) else { return }

        pc.setRemoteDescription(description) { [weak self] error in
            if let error {
                print("CamLink: setRemoteDescription failed \(error.localizedDescription)")
                return
            }
            self?.flushCandidates()
            self?.adoptRemoteTracks()
        }
    }

    /// Pick up the tracks that the negotiated transceivers already carry.
    /// Some libwebrtc builds deliver the track before the delegate callback
    /// fires, so the transceivers are swept once the answer is applied.
    private func adoptRemoteTracks() {
        guard let pc = peerConnection else { return }
        for transceiver in pc.transceivers {
            if let track = transceiver.receiver.track {
                handleRemoteTrack(track)
            }
        }
    }

    private func handleRemoteTrack(_ track: RTCMediaStreamTrack) {
        if let video = track as? RTCVideoTrack {
            guard remoteVideoTrack !== video else { return }
            print("CamLink[\(tag)]: remote video track")
            remoteVideoTrack = video
            listener?.onRemoteVideo(session: self, track: video)
        } else if let audio = track as? RTCAudioTrack {
            guard remoteAudioTrack !== audio else { return }
            print("CamLink[\(tag)]: remote audio track")
            remoteAudioTrack = audio
            audio.isEnabled = remoteAudioEnabled
        }
    }

    func addCandidate(_ data: [String: Any]) {
        guard let pc = peerConnection, let candidate = Rtc.candidate(from: data) else { return }
        if pc.remoteDescription == nil {
            pendingCandidates.append(candidate)
        } else {
            pc.add(candidate)
        }
    }

    private func flushCandidates() {
        guard let pc = peerConnection else { return }
        for candidate in pendingCandidates {
            pc.add(candidate)
        }
        pendingCandidates.removeAll()
    }

    // MARK: - Controls

    func setRemoteAudioEnabled(_ enabled: Bool) {
        remoteAudioEnabled = enabled
        remoteAudioTrack?.isEnabled = enabled
    }

    func sendControl(_ message: [String: Any]) -> Bool {
        guard let channel = dataChannel,
              let data = try? JSONSerialization.data(withJSONObject: message) else {
            return false
        }
        return channel.sendData(RTCDataBuffer(data: data, isBinary: false))
    }

    func close() {
        // closing reports a "closed" state; it must not look like a lost link
        listener = nil
        dataChannel?.close()
        dataChannel = nil
        peerConnection?.close()
        peerConnection = nil
        pendingCandidates.removeAll()
    }
}

// MARK: - RTCPeerConnectionDelegate

extension PeerSession: RTCPeerConnectionDelegate {

    func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {
        print("CamLink[\(tag)]: signaling \(stateChanged.rawValue)")
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {
        print("CamLink[\(tag)]: stream added")
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {}

    func peerConnectionShouldNegotiate(_ peerConnection: RTCPeerConnection) {}

    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        print("CamLink[\(tag)]: ice \(newState.rawValue)")
        listener?.onConnectionState(session: self, state: newState)
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {}

    func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        listener?.onLocalCandidate(
            session: self,
            candidate: [
                "type": "candidate",
                "candidate": candidate.sdp,
                "sdpMid": candidate.sdpMid ?? "",
                "sdpMLineIndex": candidate.sdpMLineIndex
            ]
        )
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {}

    func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {
        print("CamLink[\(tag)]: data channel \(dataChannel.label)")
        self.dataChannel = dataChannel
        dataChannel.delegate = self
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd rtpReceiver: RTCRtpReceiver, streams: [RTCMediaStream]) {
        guard let track = rtpReceiver.track else { return }
        handleRemoteTrack(track)
    }

    func peerConnection(_ peerConnection: RTCPeerConnection, didStartReceivingOn transceiver: RTCRtpTransceiver) {
        guard let track = transceiver.receiver.track else { return }
        handleRemoteTrack(track)
    }
}

// MARK: - RTCDataChannelDelegate

extension PeerSession: RTCDataChannelDelegate {

    func dataChannelDidChangeState(_ dataChannel: RTCDataChannel) {
        print("CamLink[\(tag)]: channel state \(dataChannel.readyState.rawValue)")
    }

    func dataChannel(_ dataChannel: RTCDataChannel, didReceiveMessageWith buffer: RTCDataBuffer) {
        guard let json = try? JSONSerialization.jsonObject(with: buffer.data) as? [String: Any] else {
            return
        }
        listener?.onControl(session: self, message: json)
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
