import AVFoundation
import CoreGraphics

/// The shared native decode boundary for both arm64 and x86_64 builds.
/// AVFoundation chooses the decoder supported by the actual codec and Mac;
/// architecture is not a reason to lower resolution or relax exact seeking.
enum MediaImageGenerator {
    static func make(
        asset: AVAsset,
        maximumEdge: CGFloat,
        tolerance: CMTime = .zero
    ) -> AVAssetImageGenerator {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maximumEdge, height: maximumEdge)
        generator.requestedTimeToleranceBefore = tolerance
        generator.requestedTimeToleranceAfter = tolerance
        return generator
    }

    /// Prove the unscaled display size only for a single, fixed-size video
    /// track with square pixels, a full aperture and an orthogonal transform.
    /// Other layouts keep their exact final decode.
    static func unscaledSize(for asset: AVAsset) async -> CGSize? {
        guard let tracks = try? await asset.loadTracks(withMediaType: .video),
              tracks.count == 1, let track = tracks.first,
              let (naturalSize, transform, descriptions) = try? await track.load(.naturalSize, .preferredTransform, .formatDescriptions),
              descriptions.count == 1, let description = descriptions.first else { return nil }
        let encoded = CMVideoFormatDescriptionGetDimensions(description)
        let size = CGSize(width: Int(encoded.width), height: Int(encoded.height))
        guard size.width > 0, size.height > 0, naturalSize == size,
              CMVideoFormatDescriptionGetPresentationDimensions(description, usePixelAspectRatio: true, useCleanAperture: true) == size
        else { return nil }

        let keepsAxes = abs(transform.a) == 1 && abs(transform.d) == 1 && transform.b == 0 && transform.c == 0
        let swapsAxes = transform.a == 0 && transform.d == 0 && abs(transform.b) == 1 && abs(transform.c) == 1
        guard keepsAxes || swapsAxes else { return nil }
        return swapsAxes ? CGSize(width: size.height, height: size.width) : size
    }
}
