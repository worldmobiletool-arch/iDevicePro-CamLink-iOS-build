// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import AVFoundation
import WebRTC

/// Shared WebRTC plumbing: the factory, the ICE servers and the SDP helper.
enum Rtc {

    private static var factory: RTCPeerConnectionFactory?

    /// Must run once before any peer connection is created.
    static func initialize() {
        guard factory == nil else { return }
        RTCInitializeSSL()
        let encoder = RTCDefaultVideoEncoderFactory()
        let decoder = RTCDefaultVideoDecoderFactory()
        factory = RTCPeerConnectionFactory(encoderFactory: encoder, decoderFactory: decoder)
    }

    static var peerFactory: RTCPeerConnectionFactory {
        if factory == nil { initialize() }
        return factory!
    }

    /// Set the audio route through WebRTC's own session, so WebRTC does not
    /// replace it when the call audio starts. Headphones keep priority over
    /// the loudspeaker.
    static func configureAudio(mode: AVAudioSession.Mode, speaker: Bool) {
        let config = RTCAudioSessionConfiguration.webRTC()
        config.category = AVAudioSession.Category.playAndRecord.rawValue
        config.mode = mode.rawValue
        config.categoryOptions = speaker ? [.allowBluetooth, .defaultToSpeaker] : [.allowBluetooth]
        RTCAudioSessionConfiguration.setWebRTC(config)

        let session = RTCAudioSession.sharedInstance()
        session.lockForConfiguration()
        defer { session.unlockForConfiguration() }
        do {
            try session.setConfiguration(config)
        } catch {
            print("CamLink: audio session \(error.localizedDescription)")
        }
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    /// Turn the relay's ICE list into WebRTC servers.
    static func iceServers(from list: [[String: Any]]) -> [RTCIceServer] {
        var servers: [RTCIceServer] = []

        for entry in list {
            guard let urls = entry["urls"] as? [String], !urls.isEmpty else { continue }
            let user = entry["username"] as? String ?? ""
            let credential = entry["credential"] as? String ?? ""

            if !user.isEmpty && !credential.isEmpty {
                servers.append(RTCIceServer(urlStrings: urls, username: user, credential: credential))
            } else {
                servers.append(RTCIceServer(urlStrings: urls))
            }
        }

        if servers.isEmpty {
            servers.append(RTCIceServer(urlStrings: ["stun:stun.l.google.com:19302"]))
        }
        return servers
    }

    static func configuration(_ servers: [RTCIceServer]) -> RTCConfiguration {
        let config = RTCConfiguration()
        config.iceServers = servers
        config.sdpSemantics = .unifiedPlan
        config.bundlePolicy = .maxBundle
        config.rtcpMuxPolicy = .require
        config.iceTransportPolicy = .all
        config.continualGatheringPolicy = .gatherContinually
        config.tcpCandidatePolicy = .enabled
        return config
    }

    /// Build a session description from a signaling payload.
    static func description(from data: [String: Any]) -> RTCSessionDescription? {
        guard let type = data["type"] as? String,
              let sdp = data["sdp"] as? String else { return nil }

        let sdpType: RTCSdpType
        switch type {
        case "offer": sdpType = .offer
        case "answer": sdpType = .answer
        default: return nil
        }
        return RTCSessionDescription(type: sdpType, sdp: sdp)
    }

    /// Build an ICE candidate from a signaling payload.
    static func candidate(from data: [String: Any]) -> RTCIceCandidate? {
        guard let sdp = data["candidate"] as? String, !sdp.isEmpty else { return nil }
        let mid = data["sdpMid"] as? String ?? ""
        let index = data["sdpMLineIndex"] as? Int32 ?? 0
        return RTCIceCandidate(sdp: sdp, sdpMLineIndex: index, sdpMid: mid)
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
