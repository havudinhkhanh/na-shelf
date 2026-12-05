import AVFoundation
import CoreMedia
import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

/// Ghép các khung JPEG thành 1 Live Photo (ảnh tĩnh + video .mov có cùng mã nhận dạng) rồi lưu vào Ảnh.
/// Ảnh tĩnh = khung đầu → đặt làm hình nền màn hình khoá, chạm giữ / mở khoá là na cử động.
final class LivePhotoMaker {
    let width: Int, height: Int, fps: Int
    private let dir: URL
    private var count = 0

    enum Fail: LocalizedError {
        case noFrames, writer(String), denied
        var errorDescription: String? {
            switch self {
            case .noFrames: return "Chưa có khung hình nào"
            case .writer(let s): return "Không ghép được video: \(s)"
            case .denied: return "Chưa cho phép na lưu vào Ảnh – vào Cài đặt › na › Ảnh để bật"
            }
        }
    }

    init(width: Int, height: Int, fps: Int) throws {
        self.width = width & ~1; self.height = height & ~1; self.fps = max(1, fps)
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("live-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: dir) }

    private func frameURL(_ i: Int) -> URL { dir.appendingPathComponent(String(format: "%04d.jpg", i)) }

    func add(jpeg: Data) throws {
        try jpeg.write(to: frameURL(count))
        count += 1
    }

    func saveToPhotos() async throws {
        guard count > 0 else { throw Fail.noFrames }
        let id = UUID().uuidString
        let mov = dir.appendingPathComponent("na.mov"), still = dir.appendingPathComponent("na.jpg")
        try writeStill(to: still, id: id)
        try await writeVideo(to: mov, id: id)

        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw Fail.denied }
        try await PHPhotoLibrary.shared().performChanges {
            let req = PHAssetCreationRequest.forAsset()
            let opt = PHAssetResourceCreationOptions()
            req.addResource(with: .photo, fileURL: still, options: opt)
            req.addResource(with: .pairedVideo, fileURL: mov, options: opt)
        }
    }

    // ảnh tĩnh: khung đầu + mã nhận dạng trong MakerApple (khoá "17")
    private func writeStill(to url: URL, id: String) throws {
        guard let src = CGImageSourceCreateWithURL(frameURL(0) as CFURL, nil),
              let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { throw Fail.writer("ảnh tĩnh") }
        var props = (CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [String: Any]) ?? [:]
        props[kCGImagePropertyMakerAppleDictionary as String] = ["17": id]
        props[kCGImageDestinationLossyCompressionQuality as String] = 0.95
        CGImageDestinationAddImageFromSource(dest, src, 0, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw Fail.writer("ảnh tĩnh") }
    }

    private func writeVideo(to url: URL, id: String) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let idItem = AVMutableMetadataItem()
        idItem.key = "com.apple.quicktime.content.identifier" as NSString
        idItem.keySpace = .quickTimeMetadata
        idItem.value = id as NSString
        idItem.dataType = "com.apple.metadata.datatype.UTF-8"
        writer.metadata = [idItem]

        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 14_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
        ])
        video.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        ])

        // dấu "ảnh tĩnh nằm ở thời điểm 0" – iOS cần để nhận ra đây là Live Photo
        let spec: [String: Any] = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as String: "mdta/com.apple.quicktime.still-image-time",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as String: "com.apple.metadata.datatype.int8",
        ]
        var desc: CMFormatDescription?
        CMMetadataFormatDescriptionCreateWithMetadataSpecifications(allocator: kCFAllocatorDefault, metadataType: kCMMetadataFormatType_Boxed,
                                                                    metadataSpecifications: [spec] as CFArray, formatDescriptionOut: &desc)
        let meta = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: desc)
        let metaAdaptor = AVAssetWriterInputMetadataAdaptor(assetWriterInput: meta)

        guard writer.canAdd(video), writer.canAdd(meta) else { throw Fail.writer("không thêm được luồng") }
        writer.add(video); writer.add(meta)
        guard writer.startWriting() else { throw Fail.writer(writer.error?.localizedDescription ?? "bắt đầu") }
        writer.startSession(atSourceTime: .zero)

        let stillItem = AVMutableMetadataItem()
        stillItem.key = "com.apple.quicktime.still-image-time" as NSString
        stillItem.keySpace = .quickTimeMetadata
        stillItem.value = 0 as NSNumber
        stillItem.dataType = "com.apple.metadata.datatype.int8"
        let frame = CMTime(value: 1, timescale: CMTimeScale(fps))
        while !meta.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
        metaAdaptor.append(AVTimedMetadataGroup(items: [stillItem], timeRange: CMTimeRange(start: .zero, duration: frame)))
        meta.markAsFinished()

        for i in 0..<count {
            while !video.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            let pb = try pixelBuffer(frame: i, pool: adaptor.pixelBufferPool)
            if !adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: CMTimeScale(fps))) {
                throw Fail.writer(writer.error?.localizedDescription ?? "khung \(i)")
            }
        }
        video.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw Fail.writer(writer.error?.localizedDescription ?? "kết thúc") }
    }

    private func pixelBuffer(frame i: Int, pool: CVPixelBufferPool?) throws -> CVPixelBuffer {
        guard let img = UIImage(contentsOfFile: frameURL(i).path)?.cgImage else { throw Fail.writer("đọc khung \(i)") }
        var pbOut: CVPixelBuffer?
        if let pool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOut) }
        if pbOut == nil {
            CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA,
                                [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &pbOut)
        }
        guard let pb = pbOut else { throw Fail.writer("bộ đệm") }
        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: width, height: height, bitsPerComponent: 8,
                                  bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { throw Fail.writer("vẽ khung") }
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: width, height: height))
        return pb
    }
}
