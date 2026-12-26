import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import QuartzCore

// MARK: - ChronoPreviewFilters

/// Core Image equivalents of the optical `DisplayList` effects, so in-app previews match the archive host.
///
/// Images use a bottom-left origin and are measured in pixels. Colors stay in sRGB, as `CAFilter` treats them.
enum ChronoPreviewFilters {
    private static let context = CIContext(options: [.workingColorSpace: NSNull()])

    static func render(_ image: CIImage, in rect: CGRect) -> CGImage? {
        context.createCGImage(
            image,
            from: rect,
            format: .RGBA8,
            colorSpace: CGColorSpace(name: CGColorSpace.sRGB)
        )
    }

    static func blur(_ image: CIImage, radius: CGFloat) -> CIImage {
        image.applyingGaussianBlur(sigma: radius)
    }

    static func variableBlur(_ image: CIImage, mask: CIImage, radius: CGFloat) -> CIImage {
        let filter = CIFilter.maskedVariableBlur()
        filter.inputImage = image
        // The archive mask stores strength in alpha, while Core Image reads luminance.
        filter.mask = mask.composited(over: CIImage(color: .black).cropped(to: mask.extent))
        filter.radius = Float(radius)
        return filter.outputImage ?? image
    }

    static func alphaThreshold(_ image: CIImage, threshold: CGFloat, color: ChronoRGBA) -> CIImage {
        let steepness: CGFloat = 24
        let coverage = image
            .applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: steepness),
                "inputBiasVector": CIVector(x: 0, y: 0, z: 0, w: 0.5 - threshold * steepness),
            ])
            .applyingFilter("CIColorClamp")
        return coverage
            .applyingFilter("CIColorMatrix", parameters: [
                "inputAVector": CIVector(x: 0, y: 0, z: 0, w: color.a),
                "inputBiasVector": CIVector(x: color.r, y: color.g, z: color.b, w: 0),
            ])
            .cropped(to: image.extent)
    }

    static func saturate(_ image: CIImage, amount: CGFloat) -> CIImage {
        image.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: amount])
    }

    /// Projects `image` around `anchor` with the same `m34` perspective the archive encodes.
    static func rotate3D(
        _ image: CIImage,
        spec: ChronoNode.Rotation3DSpec,
        anchor: CGPoint,
        perspectiveDistance: CGFloat
    ) -> CIImage {
        var transform = CATransform3DIdentity
        transform.m34 = -1 / perspectiveDistance
        transform = CATransform3DRotate(
            transform,
            spec.angleDegrees * .pi / 180,
            spec.axisX,
            spec.axisY,
            spec.axisZ
        )
        func project(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            let dx = x - anchor.x
            let dy = anchor.y - y
            let w = max(0.01, dx * transform.m14 + dy * transform.m24 + 1)
            return CGPoint(
                x: anchor.x + (dx * transform.m11 + dy * transform.m21) / w,
                y: anchor.y - (dx * transform.m12 + dy * transform.m22) / w
            )
        }
        let extent = image.extent
        let filter = CIFilter.perspectiveTransform()
        filter.inputImage = image
        filter.topLeft = project(extent.minX, extent.maxY)
        filter.topRight = project(extent.maxX, extent.maxY)
        filter.bottomLeft = project(extent.minX, extent.minY)
        filter.bottomRight = project(extent.maxX, extent.minY)
        return filter.outputImage ?? image
    }
}
