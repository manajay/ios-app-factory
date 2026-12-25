#if canImport(UIKit)
import Foundation
import AVFoundation
import Combine
import UIKit

/// Manages camera capture session for video recording.
@available(iOS 15.0, *)
public final class CameraManager: @unchecked Sendable {

    // MARK: - Properties

    public let captureSession = AVCaptureSession()

    private let lock = NSLock()
    private let stateSubject = CurrentValueSubject<CameraState, Never>(.inactive)

    private var videoDeviceInput: AVCaptureDeviceInput?
    private var audioDeviceInput: AVCaptureDeviceInput?
    private var videoOutput: AVCaptureVideoDataOutput?
    private var audioOutput: AVCaptureAudioDataOutput?
    private var sessionQueue = DispatchQueue(label: "com.appfactory.cameramanager.session")

    // MARK: - Publishers

    /// Camera state publisher.
    public var statePublisher: AnyPublisher<CameraState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    /// Current camera state.
    public var state: CameraState {
        stateSubject.value
    }

    /// Current camera position.
    public var position: AVCaptureDevice.Position {
        videoDeviceInput?.device.position ?? .unspecified
    }

    // MARK: - Initialization

    public init() {}

    deinit {
        stopSession()
    }

    // MARK: - Public API

    /// Configure the capture session.
    public func configure(configuration: RecorderConfiguration) throws {
        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        // Set preset
        if captureSession.canSetSessionPreset(configuration.preset.sessionPreset) {
            captureSession.sessionPreset = configuration.preset.sessionPreset
        }

        // Add video input
        let videoDevice = try selectVideoDevice(position: configuration.preferredPosition)
        let videoInput = try AVCaptureDeviceInput(device: videoDevice)

        if captureSession.canAddInput(videoInput) {
            captureSession.addInput(videoInput)
            videoDeviceInput = videoInput
        } else {
            throw CameraError.cannotAddInput
        }

        // Add audio input if needed
        if configuration.recordAudio {
            if let audioDevice = AVCaptureDevice.default(for: .audio) {
                let audioInput = try AVCaptureDeviceInput(device: audioDevice)
                if captureSession.canAddInput(audioInput) {
                    captureSession.addInput(audioInput)
                    audioDeviceInput = audioInput
                }
            }
        }

        // Add video output
        let videoOutput = AVCaptureVideoDataOutput()
        videoOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoOutput.alwaysDiscardsLateVideoFrames = true

        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
            self.videoOutput = videoOutput
        } else {
            throw CameraError.cannotAddOutput
        }

        // Add audio output if needed
        if configuration.recordAudio {
            let audioOutput = AVCaptureAudioDataOutput()
            if captureSession.canAddOutput(audioOutput) {
                captureSession.addOutput(audioOutput)
                self.audioOutput = audioOutput
            }
        }

        // Configure video device
        try configureVideoDevice(videoDevice, configuration: configuration)
    }

    /// Start the capture session.
    public func startSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            if !self.captureSession.isRunning {
                self.captureSession.startRunning()
                DispatchQueue.main.async {
                    self.stateSubject.send(.active)
                }
            }
        }
    }

    /// Stop the capture session.
    public func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            if self.captureSession.isRunning {
                self.captureSession.stopRunning()
                DispatchQueue.main.async {
                    self.stateSubject.send(.inactive)
                }
            }
        }
    }

    /// Switch between front and back camera.
    public func switchCamera() throws {
        guard let currentInput = videoDeviceInput else {
            throw CameraError.noInputDevice
        }

        let newPosition: AVCaptureDevice.Position = currentInput.device.position == .front ? .back : .front
        let newDevice = try selectVideoDevice(position: newPosition)
        let newInput = try AVCaptureDeviceInput(device: newDevice)

        captureSession.beginConfiguration()
        defer { captureSession.commitConfiguration() }

        captureSession.removeInput(currentInput)

        if captureSession.canAddInput(newInput) {
            captureSession.addInput(newInput)
            videoDeviceInput = newInput
        } else {
            // Revert
            captureSession.addInput(currentInput)
            throw CameraError.cannotAddInput
        }
    }

    /// Set zoom factor (1.0 = no zoom).
    public func setZoom(factor: CGFloat) throws {
        guard let device = videoDeviceInput?.device else {
            throw CameraError.noInputDevice
        }

        let minZoom: CGFloat = 1.0
        let maxZoom = min(device.activeFormat.videoMaxZoomFactor, 10.0)
        let clampedZoom = max(minZoom, min(factor, maxZoom))

        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = clampedZoom
            device.unlockForConfiguration()
        } catch {
            throw CameraError.configurationFailed(error.localizedDescription)
        }
    }

    /// Set focus point.
    public func setFocus(at point: CGPoint) throws {
        guard let device = videoDeviceInput?.device else {
            throw CameraError.noInputDevice
        }

        guard device.isFocusPointOfInterestSupported else { return }

        do {
            try device.lockForConfiguration()
            device.focusPointOfInterest = point
            device.focusMode = .autoFocus
            device.unlockForConfiguration()
        } catch {
            throw CameraError.configurationFailed(error.localizedDescription)
        }
    }

    /// Set exposure point.
    public func setExposure(at point: CGPoint) throws {
        guard let device = videoDeviceInput?.device else {
            throw CameraError.noInputDevice
        }

        guard device.isExposurePointOfInterestSupported else { return }

        do {
            try device.lockForConfiguration()
            device.exposurePointOfInterest = point
            device.exposureMode = .autoExpose
            device.unlockForConfiguration()
        } catch {
            throw CameraError.configurationFailed(error.localizedDescription)
        }
    }

    /// Get preview layer for display.
    public func previewLayer() -> AVCaptureVideoPreviewLayer {
        let layer = AVCaptureVideoPreviewLayer(session: captureSession)
        layer.videoGravity = .resizeAspectFill
        return layer
    }

    // MARK: - Private

    private func selectVideoDevice(position: AVCaptureDevice.Position) throws -> AVCaptureDevice {
        let device: AVCaptureDevice

        if position == .unspecified {
            device = AVCaptureDevice.default(for: .video) ?? {
                fatalError("No video device available")
            }()
        } else {
            guard let found = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
                // Fallback to any available video device
                guard let fallback = AVCaptureDevice.default(for: .video) else {
                    throw CameraError.noDeviceAvailable
                }
                return fallback
            }
            device = found
        }

        return device
    }

    private func configureVideoDevice(_ device: AVCaptureDevice, configuration: RecorderConfiguration) throws {
        do {
            try device.lockForConfiguration()

            // Set frame rate
            let desiredFrameRate = configuration.frameRate
            for format in device.formats {
                let ranges = format.videoSupportedFrameRateRanges
                if ranges.contains(where: { $0.maxFrameRate >= Double(desiredFrameRate) }) {
                    device.activeFormat = format
                    device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: CMTimeScale(desiredFrameRate))
                    device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: CMTimeScale(desiredFrameRate))
                    break
                }
            }

            // Enable auto focus if supported
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }

            // Enable auto exposure
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }

            device.unlockForConfiguration()
        } catch {
            throw CameraError.configurationFailed(error.localizedDescription)
        }
    }
}

// MARK: - CameraState

/// Camera state.
@available(iOS 15.0, *)
public enum CameraState: Sendable {
    case inactive
    case active
    case error(String)
}

// MARK: - CameraError

/// Camera errors.
public enum CameraError: Error, Equatable {
    case noDeviceAvailable
    case noInputDevice
    case cannotAddInput
    case cannotAddOutput
    case configurationFailed(String)
    case recordingFailed(String)
    case permissionDenied
}

#endif
