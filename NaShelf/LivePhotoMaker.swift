import AVFoundation
import CoreMedia
import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

/// Dựng Live Photo: vẽ thẳng từng khung vào bộ đệm video (không qua ảnh JPEG trung gian),
/// ảnh tĩnh = khung đầu, cả hai mang chung 1 mã nhận dạng → iOS nhận là Live Photo.
@MainActor
final class LivePhotoMaker {
    let width: Int, height: Int, fps: Int
    private let dir: URL
    private let mov: URL, still: URL

    enum Fail: LocalizedError {
        case writer(String), denied
        var errorDescription: String? {
            switch self {
            case .writer(let s): return "Không ghép được video: \(s)"
            case .denied: return "Chưa cho phép na lưu vào Ảnh – vào Cài đặt › na › Ảnh để bật"
            }
        }
    }

    init(width: Int, height: Int, fps: Int) throws {
        self.width = width & ~1; self.height = height & ~1; self.fps = max(1, fps)
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("live-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        mov = dir.appendingPathComponent("na.mov"); still = dir.appendingPathComponent("na.jpg")
    }

    deinit { try? FileManager.default.removeItem(at: dir) }

    /// draw(ctx, i): vẽ khung thứ i – ctx đã lật sẵn theo kiểu UIKit (y hướng xuống), đơn vị = điểm ảnh
    func make(frames n: Int, progress: (Double) -> Void, draw: (CGContext, Int) -> Void) async throws {
        let id = UUID().uuidString
        let writer = try AVAssetWriter(outputURL: mov, fileType: .mov)
        let idItem = AVMutableMetadataItem()
        idItem.key = "com.apple.quicktime.content.identifier" as NSString
        idItem.keySpace = .quickTimeMetadata
        idItem.value = id as NSString
        idItem.dataType = "com.apple.metadata.datatype.UTF-8"
        writer.metadata = [idItem]

        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 16_000_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
        ])
        video.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width, kCVPixelBufferHeightKey as String: height,
        ])

        // dấu "ảnh tĩnh nằm ở thời điểm 0"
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
        let one = CMTime(value: 1, timescale: CMTimeScale(fps))
        while !meta.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
        metaAdaptor.append(AVTimedMetadataGroup(items: [stillItem], timeRange: CMTimeRange(start: .zero, duration: one)))
        meta.markAsFinished()

        let space = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        for i in 0..<n {
            while !video.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            var pbOut: CVPixelBuffer?
            if let pool = adaptor.pixelBufferPool { CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOut) }
            if pbOut == nil {
                CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_32BGRA,
                                    [kCVPixelBufferCGImageCompatibilityKey: true, kCVPixelBufferCGBitmapContextCompatibilityKey: true] as CFDictionary, &pbOut)
            }
            guard let pb = pbOut else { throw Fail.writer("bộ đệm") }
            CVPixelBufferLockBaseAddress(pb, [])
            guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else {
                CVPixelBufferUnlockBaseAddress(pb, []); throw Fail.writer("vẽ khung")
            }
            ctx.translateBy(x: 0, y: CGFloat(height)); ctx.scaleBy(x: 1, y: -1)
            draw(ctx, i)
            if i == 0, let img = ctx.makeImage() { try writeStill(img, id: id) }
            CVPixelBufferUnlockBaseAddress(pb, [])
            if !adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: CMTimeScale(fps))) {
                throw Fail.writer(writer.error?.localizedDescription ?? "khung \(i)")
            }
            progress(Double(i + 1) / Double(n))
            if i % 6 == 5 { await Task.yield() }
        }
        video.markAsFinished()
        await writer.finishWriting()
        guard writer.status == .completed else { throw Fail.writer(writer.error?.localizedDescription ?? "kết thúc") }
    }

    // ảnh tĩnh: khung đầu + mã nhận dạng trong MakerApple (khoá "17")
    private func writeStill(_ img: CGImage, id: String) throws {
        guard let dest = CGImageDestinationCreateWithURL(still as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { throw Fail.writer("ảnh tĩnh") }
        let props: [String: Any] = [
            kCGImagePropertyMakerAppleDictionary as String: ["17": id],
            kCGImageDestinationLossyCompressionQuality as String: 0.95,
        ]
        CGImageDestinationAddImage(dest, img, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { throw Fail.writer("ảnh tĩnh") }
    }

    func saveToPhotos() async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw Fail.denied }
        let still = self.still, mov = self.mov
        try await PHPhotoLibrary.shared().performChanges {
            let req = PHAssetCreationRequest.forAsset()
            let opt = PHAssetResourceCreationOptions()
            req.addResource(with: .photo, fileURL: still, options: opt)
            req.addResource(with: .pairedVideo, fileURL: mov, options: opt)
        }
    }
}
