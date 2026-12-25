#if canImport(UIKit)
import Foundation
import AVFoundation
import Combine
import UIKit

/// Video recorder with segment recording and speed control support.
///
/// Usage:
/// ```swift
/// let recorder = VideoRecorder(configuration: config)
///
/// // Start recording
/// recorder.startRecording()
///
/// // Stop current segment
/// recorder.stopCurrentSegment()
///
/// // Switch camera
/// try recorder.switchCamera()
///
/// // Undo last segment
/// recorder.undoLastSegment()
/// ```
@available(iOS 15.0, *)
public final class VideoRecorder: @unchecked Sendable {

    // MARK: - Properties

    public let configuration: RecorderConfiguration
    public let cameraManager: CameraManager

    private let lock = NSLock()
    private let stateSubject = CurrentValueSubject<RecorderState, Never>(.idle)
    private let segmentsSubject = CurrentValueSubject<VideoSegmentCollection, Never>(VideoSegmentCollection())

    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor?

    private var recordingStartTime: Date?
    private var currentSegmentURL: URL?
    private var segmentIndex: Int = 0
    private var currentSpeed: Double = 1.0
    private var session: VideoSegmentCollection = VideoSegmentCollection()

    // MARK: - Publishers

    /// Recorder state publisher.
    public var statePublisher: AnyPublisher<RecorderState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    /// Segments publisher.
    public var segmentsPublisher: AnyPublisher<VideoSegmentCollection, Never> {
        segmentsSubject.eraseToAnyPublisher()
    }

    /// Current recorder state.
    public var state: RecorderState {
        stateSubject.value
    }

    /// Current segments.
    public var segments: VideoSegmentCollection {
        segmentsSubject.value
    }

    /// Current recording speed.
    public var speed: Double {
        get { currentSpeed }
        set { setSpeed(newValue) }
    }

    /// Whether currently recording.
    public var isRecording: Bool {
        if case .recording = state { return true }
        return false
    }

    // MARK: - Initialization

    public init(configuration: RecorderConfiguration) {
        self.configuration = configuration
        self.cameraManager = CameraManager()
    }

    deinit {
        cancelRecording()
    }

    // MARK: - Public API

    /// Prepare the recorder for recording.
    public func prepare() throws {
        try cameraManager.configure(configuration: configuration)
        stateSubject.send(.ready)
    }

    /// Start recording a new segment.
    public func startRecording() throws {
        lock.lock()
        defer { lock.unlock() }

        guard state != .recording else { return }

        // Create segment file
        let segmentURL = configuration.outputDirectory
            .appendingPathComponent("segment_\(segmentIndex)_\(UUID().uuidString).mp4")

        try prepareSegmentWriter(url: segmentURL)

        recordingStartTime = Date()
        currentSegmentURL = segmentURL

        stateSubject.send(.recording)
    }

    /// Stop the current segment.
    public func stopCurrentSegment() {
        lock.lock()
        defer { lock.unlock() }

        guard case .recording = stateSubject.value,
              let writer = assetWriter,
              let startTime = recordingStartTime,
              let url = currentSegmentURL else {
            return
        }

        writer.finishWriting { [weak self] in
            guard let self = self else { return }

            let duration = Date().timeIntervalSince(startTime)
            let segment = VideoSegment(
                url: url,
                duration: duration,
                startTime: startTime,
                isDeleted: false,
                index: self.segmentIndex
            )

            DispatchQueue.main.async {
                self.lock.lock()
                self.session.add(segment)
                self.segmentsSubject.send(self.session)
                self.segmentIndex += 1
                self.assetWriter = nil
                self.videoInput = nil
                self.audioInput = nil
                self.pixelBufferAdaptor = nil
                self.recordingStartTime = nil
                self.currentSegmentURL = nil
                self.stateSubject.send(.ready)
                self.lock.unlock()
            }
        }
    }

    /// Cancel the current recording (discard current segment).
    public func cancelRecording() {
        lock.lock()
        defer { lock.unlock() }

        assetWriter?.cancelWriting()
        assetWriter = nil
        videoInput = nil
        audioInput = nil
        pixelBufferAdaptor = nil
        recordingStartTime = nil

        if let url = currentSegmentURL {
            try? FileManager.default.removeItem(at: url)
        }
        currentSegmentURL = nil

        if case .recording = stateSubject.value {
            stateSubject.send(.ready)
        }
    }

    /// Undo the last recorded segment.
    @discardableResult
    public func undoLastSegment() -> VideoSegment? {
        lock.lock()
        defer { lock.unlock() }

        guard let removed = session.removeLast() else { return nil }

        // Delete the file
        try? FileManager.default.removeItem(at: removed.url)

        DispatchQueue.main.async { [weak self] in
            self?.segmentsSubject.send(self?.session ?? VideoSegmentCollection())
        }

        return removed
    }

    /// Delete a specific segment.
    public func deleteSegment(id: String) {
        lock.lock()
        defer { lock.unlock() }

        guard let segment = session.segment(id: id) else { return }
        session.remove(id: id)
        try? FileManager.default.removeItem(at: segment.url)

        DispatchQueue.main.async { [weak self] in
            self?.segmentsSubject.send(self?.session ?? VideoSegmentCollection())
        }
    }

    /// Clear all segments.
    public func clearSegments() {
        lock.lock()
        defer { lock.unlock() }

        for segment in session.segments {
            try? FileManager.default.removeItem(at: segment.url)
        }
        session.clear()
        segmentIndex = 0

        DispatchQueue.main.async { [weak self] in
            self?.segmentsSubject.send(VideoSegmentCollection())
        }
    }

    /// Switch between front and back camera.
    public func switchCamera() throws {
        try cameraManager.switchCamera()
    }

    /// Set recording speed (0.3x to 3.0x).
    public func setSpeed(_ speed: Double) {
        let clamped = max(0.3, min(3.0, speed))
        currentSpeed = clamped
    }

    /// Get a preview layer for display.
    public func previewLayer() -> AVCaptureVideoPreviewLayer {
        cameraManager.previewLayer()
    }

    /// Merge all segments into a single video file.
    public func mergeSegments(to outputURL: URL) async throws {
        let activeSegments = segments.activeSegments
        guard !activeSegments.isEmpty else {
            throw RecorderError.noSegments
        }

        let composition = AVMutableComposition()
        var currentTime = CMTime.zero

        for segment in activeSegments {
            let asset = AVURLAsset(url: segment.url)
            let assetDuration = try await asset.load(.duration)
            let timeRange = CMTimeRange(start: .zero, duration: assetDuration)

            guard let videoTrack = try await asset.loadTracks(withMediaType: .video).first,
                  let compositionVideoTrack = composition.addMutableTrack(
                    withMediaType: .video,
                    preferredTrackID: kCMPersistentTrackID_Invalid
                  ) else {
                continue
            }

            try compositionVideoTrack.insertTimeRange(timeRange, of: videoTrack, at: currentTime)
            currentTime = CMTimeAdd(currentTime, assetDuration)
        }

        guard let exportSession = AVAssetExportSession(
            asset: composition,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw RecorderError.exportFailed
        }

        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4

        await exportSession.export()

        guard exportSession.status == .completed else {
            throw RecorderError.exportFailed
        }
    }

    // MARK: - Private

    private func prepareSegmentWriter(url: URL) throws {
        // Ensure output directory exists
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        // Remove existing file
        try? FileManager.default.removeItem(at: url)

        // Create asset writer
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else {
            throw RecorderError.cannotCreateWriter
        }

        // Video settings
        let dimensions = configuration.preset.dimensions
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: configuration.codec,
            AVVideoWidthKey: dimensions.width,
            AVVideoHeightKey: dimensions.height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: configuration.videoBitrate,
                AVVideoExpectedSourceFrameRateKey: configuration.frameRate
            ]
        ]

        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = true

        let sourcePixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: dimensions.width,
            kCVPixelBufferHeightKey as String: dimensions.height
        ]

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: sourcePixelBufferAttributes
        )

        if writer.canAdd(videoInput) {
            writer.add(videoInput)
        }

        // Audio settings
        if configuration.recordAudio {
            let audioSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVNumberOfChannelsKey: 2,
                AVSampleRateKey: 44100,
                AVEncoderBitRateKey: configuration.audioBitrate
            ]

            let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
            audioInput.expectsMediaDataInRealTime = true

            if writer.canAdd(audioInput) {
                writer.add(audioInput)
            }

            self.audioInput = audioInput
        }

        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        self.assetWriter = writer
        self.videoInput = videoInput
        self.pixelBufferAdaptor = adaptor
    }
}

// MARK: - RecorderState

/// Recorder state.
@available(iOS 15.0, *)
public enum RecorderState: Sendable, Equatable {
    case idle
    case ready
    case recording
    case processing
    case error(String)
}

// MARK: - RecorderError

/// Recorder errors.
public enum RecorderError: Error, Equatable {
    case notPrepared
    case cannotCreateWriter
    case noSegments
    case exportFailed
    case recordingFailed(String)
}

#endif
