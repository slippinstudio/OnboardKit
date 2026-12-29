import AppKit
import QuartzCore

enum OnboardIntroHostHelpers {
    static func extractIconCGImage(from image: NSImage) -> CGImage? {
        // Request enough pixels for Retina rendering and brief scale overshoot.
        var rect = CGRect(x: 0, y: 0, width: 512, height: 512)
        return image.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    static func applyGlideToHero(
        layer: CALayer,
        iconSize: CGFloat,
        bounds: CGRect,
        targetIconFrame: CGRect?,
        duration: Double
    ) {
        if let target = targetIconFrame {
            let heroCenter = CGPoint(x: target.midX, y: bounds.height - target.midY)
            let targetScale = target.width / iconSize

            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = layer.position
            move.toValue = heroCenter
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.0
            scale.toValue = targetScale

            let group = CAAnimationGroup()
            group.animations = [move, scale]
            group.duration = duration
            group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.position = heroCenter
            layer.transform = CATransform3DMakeScale(targetScale, targetScale, 1)
            layer.opacity = 1
            CATransaction.commit()
            layer.add(group, forKey: "glideHero")
        } else {
            let heroCenter = CGPoint(x: bounds.width / 2, y: bounds.height - 98)
            let targetScale = 80.0 / iconSize
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = layer.position
            move.toValue = heroCenter
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.0
            scale.toValue = targetScale
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 1.0
            fade.toValue = 0.0

            let group = CAAnimationGroup()
            group.animations = [move, scale, fade]
            group.duration = duration
            group.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer.position = heroCenter
            layer.transform = CATransform3DMakeScale(targetScale, targetScale, 1)
            layer.opacity = 0
            CATransaction.commit()
            layer.add(group, forKey: "glideHero")
        }
    }
}
