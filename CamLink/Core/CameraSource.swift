// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================

import Foundation
import AVFoundation
import CoreMedia
import WebRTC

/// Owns the camera and the microphone. One instance is shared by every
/// viewer connection, so the camera is opened only once.
final class CameraSource: NSObject {

    private let factory: RTCPeerConnectionFactory

    private var videoSource: RTCVideoSource?
    private var capturer: RTCCameraVideoCapturer?
    private var audioSource: RTCAudioSource?
    private var currentDevice: AVCaptureDevice?

    private(set) var videoTrack: RTCVideoTrack?
    private(set) var audioTrack: RTCAudioTrack?

    private(set) var isFrontCamera = false
    private(set) var isMicEnabled = true

    /// True once the camera is capturing (the offer is answered only then).
    private(set) var isStarted = false

    /// The capture session that feeds the local preview view.
    var captureSession: AVCaptureSession? { capturer?.captureSession }

    /// Ask for camera + microphone access. Must be granted before capture.
    static func requestPermissions(_ completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .video) { videoOK in
            AVCaptureDevice.requestAccess(for: .audio) { audioOK in
                DispatchQueue.main.async {
                    completion(videoOK && audioOK)
                }
            }
        }
    }

    init(factory: RTCPeerConnectionFactory) {
        self.factory = factory
        super.init()
    }

    // MARK: - Start

    func start() -> Bool {
        if isStarted { return true }

        // ---- video ----
        let source = factory.videoSource()
        videoSource = source

        let capturer = RTCCameraVideoCapturer(delegate: source)
        self.capturer = capturer

        guard let device = Self.device(front: false) else {
            print("CamLink: no camera available")
            stop()
            return false
        }

        guard let format = Self.bestFormat(for: device) else {
            print("CamLink: no suitable camera format")
            stop()
            return false
        }

        capturer.startCapture(with: device, format: format, fps: 30)
        currentDevice = device

        let track = factory.videoTrack(with: source, trackId: "camlink-video")
        track.isEnabled = true
        videoTrack = track

        // ---- audio ----
        let audioSource = factory.audioSource(with: Self.audioConstraints())
        self.audioSource = audioSource

        let audioTrack = factory.audioTrack(with: audioSource, trackId: "camlink-audio")
        audioTrack.isEnabled = true
        self.audioTrack = audioTrack

        isStarted = true
        return true
    }

    private static func audioConstraints() -> RTCMediaConstraints {
        RTCMediaConstraints(
            mandatoryConstraints: [
                "googEchoCancellation": "true",
                "googNoiseSuppression": "true",
                "googAutoGainControl": "true",
                "googHighpassFilter": "true"
            ],
            optionalConstraints: nil
        )
    }

    // ============================================================
    // iDevicePro TEAM
    // DEVELOPER: SHERZOD99
    // ============================================================

    // MARK: - Devices

    private static func device(front: Bool) -> AVCaptureDevice? {
        let position: AVCaptureDevice.Position = front ? .front : .back
        let devices = RTCCameraVideoCapturer.captureDevices()
        return devices.first { $0.position == position } ?? devices.first
    }

    /// Pick a 720p format when the device offers one, otherwise the largest.
    private static func bestFormat(for device: AVCaptureDevice) -> AVCaptureDevice.Format? {
        let formats = RTCCameraVideoCapturer.supportedFormats(for: device)
        guard !formats.isEmpty else { return nil }

        let target = CGSize(width: 1280, height: 720)
        var best: AVCaptureDevice.Format?
        var bestScore = Double.greatestFiniteMagnitude

        for format in formats {
            let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            let width = Double(size.width)
            let height = Double(size.height)
            // prefer 16:9 and a size close to 720p
            let ratioPenalty = abs(width / height - 16.0 / 9.0) * 1000
            let sizePenalty = abs(width - Double(target.width)) + abs(height - Double(target.height))
            let score = ratioPenalty + sizePenalty
            if score < bestScore {
                bestScore = score
                best = format
            }
        }
        return best ?? formats.last
    }

    // MARK: - Controls

    func switchCamera() {
        guard let capturer else { return }

        let next = !isFrontCamera
        guard let device = Self.device(front: next), let format = Self.bestFormat(for: device) else {
            return
        }

        // the torch belongs to the lens that is being closed
        _ = setTorch(false)

        capturer.stopCapture()
        capturer.startCapture(with: device, format: format, fps: 30)
        currentDevice = device
        isFrontCamera = next
    }

    /// Turn the torch of the active lens on or off.
    /// Returns the real torch state (false when the lens has no torch).
    func setTorch(_ on: Bool) -> Bool {
        guard let device = currentDevice, device.hasTorch, device.isTorchAvailable else {
            return false
        }
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }
            device.torchMode = on ? .on : .off
            return on
        } catch {
            print("CamLink: torch \(error.localizedDescription)")
            return device.torchMode == .on
        }
    }

    func setMicEnabled(_ enabled: Bool) {
        isMicEnabled = enabled
        audioTrack?.isEnabled = enabled
    }

    func stop() {
        isStarted = false
        _ = setTorch(false)
        currentDevice = nil
        capturer?.stopCapture()
        capturer = nil
        videoTrack = nil
        audioTrack = nil
        videoSource = nil
        audioSource = nil
    }
}

// ============================================================
// iDevicePro TEAM
// DEVELOPER: SHERZOD99
// ============================================================
