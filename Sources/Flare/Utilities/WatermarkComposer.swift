import AppKit
import CoreImage
import CoreVideo

/// 截图 / 录屏高级水印：清晰半透明玻璃底 + 锐利字标 / Logo，透明度可调。
enum ScreenshotWatermark {
    static let gold = NSColor(calibratedRed: 0.92, green: 0.78, blue: 0.48, alpha: 1)
    static let goldSoft = NSColor(calibratedRed: 0.92, green: 0.78, blue: 0.48, alpha: 0.72)

    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    static func applyIfNeeded(_ image: NSImage) -> NSImage {
        guard AppSettings.shared.watermarkEnabled else { return image }
        return stamped(image)
    }

    static func stamped(_ image: NSImage, date: Date = Date()) -> NSImage {
        let size = image.size
        guard size.width >= 72, size.height >= 72 else { return image }

        let pixelW: Int
        let pixelH: Int
        if let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) {
            pixelW = max(cg.width, 1)
            pixelH = max(cg.height, 1)
        } else {
            let scale = NSScreen.main?.backingScaleFactor ?? 2
            pixelW = max(Int((size.width * scale).rounded()), 1)
            pixelH = max(Int((size.height * scale).rounded()), 1)
        }
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelW,
            pixelsHigh: pixelH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return image }
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            NSGraphicsContext.restoreGraphicsState()
            return image
        }
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        ctx.shouldAntialias = true
        ctx.cgContext.setShouldSmoothFonts(true)
        let bounds = CGRect(origin: .zero, size: size)
        image.draw(in: bounds, from: bounds, operation: .copy, fraction: 1)
        drawChrome(in: bounds, date: date)
        NSGraphicsContext.restoreGraphicsState()
        let out = NSImage(size: size)
        out.addRepresentation(rep)
        return out
    }

    /// 在当前图形上下文里画预览（选区 / 编辑器画布），坐标原点左下。
    static func drawPreview(in rect: CGRect, source: NSImage?) {
        guard AppSettings.shared.watermarkEnabled else { return }
        drawConfigured(in: rect, source: source, date: Date())
    }

    static func drawPreview(in rect: CGRect, sourceCG: CGImage, viewBounds: CGRect) {
        guard AppSettings.shared.watermarkEnabled else { return }
        drawConfigured(in: rect, source: nil, date: Date())
    }

    /// 设置页预览：不看开关，直接按当前样式绘制。
    static func drawConfigured(
        in rect: CGRect,
        source: NSImage?,
        sourceFrame: CGRect? = nil,
        date: Date = Date(),
        frosted: Bool = false
    ) {
        _ = source
        _ = sourceFrame
        _ = frosted
        guard rect.width >= 72, rect.height >= 72 else { return }
        drawChrome(in: rect, date: date)
    }

    /// 录屏用：透明底只含水印徽章的覆盖层（尺寸 = 视频像素尺寸）
    static func overlayImage(pixelWidth: Int, pixelHeight: Int, date: Date) -> CGImage? {
        guard AppSettings.shared.watermarkRecordEnabled else { return nil }
        guard pixelWidth >= 160, pixelHeight >= 120 else { return nil }
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixelWidth,
            pixelsHigh: pixelHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }
        let size = NSSize(width: pixelWidth, height: pixelHeight)
        rep.size = size
        NSGraphicsContext.saveGraphicsState()
        guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
            NSGraphicsContext.restoreGraphicsState()
            return nil
        }
        NSGraphicsContext.current = ctx
        ctx.imageInterpolation = .high
        ctx.shouldAntialias = true
        ctx.cgContext.setShouldSmoothFonts(true)
        let bounds = CGRect(origin: .zero, size: size)
        NSColor.clear.setFill()
        NSBezierPath(rect: bounds).fill()
        drawChrome(in: bounds, date: date)
        NSGraphicsContext.restoreGraphicsState()
        return rep.cgImage
    }

    /// 把预渲染的水印叠到像素缓冲（尽量用 adaptor 的 pool）
    static func stamp(pixelBuffer: CVPixelBuffer, overlay: CGImage, pool: CVPixelBufferPool?) -> CVPixelBuffer? {
        var out: CVPixelBuffer?
        if let pool {
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &out)
        }
        if out == nil {
            let w = CVPixelBufferGetWidth(pixelBuffer)
            let h = CVPixelBufferGetHeight(pixelBuffer)
            let attrs: [CFString: Any] = [
                kCVPixelBufferPixelFormatTypeKey: Int(kCVPixelFormatType_32BGRA),
                kCVPixelBufferWidthKey: w,
                kCVPixelBufferHeightKey: h,
                kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary
            ]
            CVPixelBufferCreate(nil, w, h, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &out)
        }
        guard let dest = out else { return nil }
        CVPixelBufferLockBaseAddress(dest, [])
        defer { CVPixelBufferUnlockBaseAddress(dest, []) }
        guard let base = CVPixelBufferGetBaseAddress(dest) else { return nil }
        let width = CVPixelBufferGetWidth(dest)
        let height = CVPixelBufferGetHeight(dest)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(dest)
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: base,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
              ) else { return nil }
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        let ci = CIImage(cvPixelBuffer: pixelBuffer)
        if let frame = ciContext.createCGImage(ci, from: ci.extent) {
            ctx.draw(frame, in: rect)
        }
        ctx.interpolationQuality = .high
        ctx.setShouldAntialias(true)
        ctx.draw(overlay, in: rect)
        return dest
    }

    // MARK: - Layout

    private static func badgeRect(in rect: CGRect) -> CGRect? {
        let settings = AppSettings.shared
        let minSide = min(rect.width, rect.height)
        guard minSide >= 72 else { return nil }
        let scale = CGFloat(settings.watermarkScale)
        let pad = max(10, minSide * 0.022)
        // 略增高，字更清楚
        let height = min(52, max(28, minSide * 0.062)) * scale
        let text = settings.watermarkText
        let showLogo = settings.watermarkShowLogo
        let showDate = settings.watermarkShowDate
        let hasText = !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        guard showLogo || hasText || showDate else { return nil }

        var width = height * (showLogo ? 1.05 : 0.28)
        if hasText {
            let wordSize = max(10, height * 0.34)
            let wordFont = roundedFont(size: wordSize, weight: .semibold)
            let wordW = (text as NSString).size(withAttributes: [.font: wordFont]).width
            width += wordW + height * 0.62
        }
        if showDate && !hasText {
            width += height * 2.6
        } else if showDate {
            width += height * 0.12
        }
        width = min(rect.width - pad * 2, max(height * (showLogo && !hasText ? 1.25 : 2.8), width))

        let x: CGFloat
        let y: CGFloat
        switch settings.watermarkPosition {
        case .bottomRight:
            x = rect.maxX - pad - width
            y = rect.minY + pad
        case .bottomLeft:
            x = rect.minX + pad
            y = rect.minY + pad
        case .topRight:
            x = rect.maxX - pad - width
            y = rect.maxY - pad - height
        case .topLeft:
            x = rect.minX + pad
            y = rect.maxY - pad - height
        }
        return CGRect(x: x, y: y, width: width, height: height).integral
    }

    private static func drawChrome(in rect: CGRect, date: Date) {
        guard let badge = badgeRect(in: rect) else { return }
        drawBadge(badge, date: date)
    }

    private static func drawBadge(_ badge: CGRect, date: Date) {
        let settings = AppSettings.shared
        // 透明度主要作用在底板；字 / Logo 保持更清晰
        let plateAlpha = CGFloat(settings.watermarkOpacity)
        let contentAlpha = min(1, plateAlpha * 0.55 + 0.45)
        let radius = badge.height * 0.36
        let path = NSBezierPath(roundedRect: badge, xRadius: radius, yRadius: radius)

        // 轻阴影，不糊边
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.22 * plateAlpha)
        shadow.shadowBlurRadius = max(4, badge.height * 0.12)
        shadow.shadowOffset = NSSize(width: 0, height: -1)
        shadow.set()
        NSColor.black.withAlphaComponent(0.02).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()

        // 清晰半透明玻璃底（不做磨砂模糊）
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        NSColor.black.withAlphaComponent(0.42 * plateAlpha).setFill()
        path.fill()
        NSColor.white.withAlphaComponent(0.10 * plateAlpha).setFill()
        path.fill()
        let shine = NSGradient(colorsAndLocations:
            (NSColor.white.withAlphaComponent(0.28 * plateAlpha), 0),
            (NSColor.white.withAlphaComponent(0.06 * plateAlpha), 0.42),
            (NSColor.clear, 1)
        )
        let shineRect = CGRect(x: badge.minX, y: badge.midY, width: badge.width, height: badge.height * 0.58)
        shine?.draw(in: shineRect, angle: 270)
        gold.withAlphaComponent(0.08 * plateAlpha).setFill()
        path.fill()
        NSGraphicsContext.restoreGraphicsState()

        // 细金边 + 内亮边，提升锐度
        gold.withAlphaComponent(0.55 * contentAlpha).setStroke()
        path.lineWidth = max(0.8, badge.height * 0.018)
        path.stroke()
        let inner = badge.insetBy(dx: 0.6, dy: 0.6)
        let innerPath = NSBezierPath(roundedRect: inner, xRadius: radius - 0.4, yRadius: radius - 0.4)
        NSColor.white.withAlphaComponent(0.18 * contentAlpha).setStroke()
        innerPath.lineWidth = 0.6
        innerPath.stroke()

        let inset = badge.height * 0.14
        var cursorX = badge.minX + inset * 1.1
        let showLogo = settings.watermarkShowLogo
        let text = settings.watermarkText.trimmingCharacters(in: .whitespacesAndNewlines)
        let showDate = settings.watermarkShowDate

        if showLogo {
            let logoSide = badge.height - inset * 2
            let logoRect = CGRect(
                x: cursorX,
                y: badge.minY + inset,
                width: logoSide,
                height: logoSide
            ).integral
            drawLogo(in: logoRect, alpha: contentAlpha)
            cursorX = logoRect.maxX + inset * 0.55
            if !text.isEmpty || showDate {
                gold.withAlphaComponent(0.45 * contentAlpha).setStroke()
                let divider = NSBezierPath()
                divider.move(to: CGPoint(x: cursorX, y: badge.minY + badge.height * 0.24))
                divider.line(to: CGPoint(x: cursorX, y: badge.maxY - badge.height * 0.24))
                divider.lineWidth = max(0.7, badge.height * 0.016)
                divider.stroke()
                cursorX += inset * 0.7
            }
        }

        let textWidth = max(8, badge.maxX - inset - cursorX)
        let wordSize = max(10, badge.height * 0.34)
        let wordFont = roundedFont(size: wordSize, weight: .semibold)
        let word = text.isEmpty ? nil : crispText(
            text,
            font: wordFont,
            color: NSColor.white.withAlphaComponent(0.96 * contentAlpha),
            kern: max(0.5, wordSize * 0.07)
        )
        let wordHeight = word?.size().height ?? 0
        let subSize = max(7.5, badge.height * 0.20)
        let subFont = roundedFont(size: subSize, weight: .medium)
        let sub = showDate ? crispText(
            stampDate(date),
            font: subFont,
            color: gold.withAlphaComponent(0.88 * contentAlpha),
            kern: 0.55
        ) : nil
        let subHeight = sub?.size().height ?? 0

        if let word, let sub {
            let stack = wordHeight + 2 + subHeight
            let textY = badge.midY - stack / 2
            drawCrisp(word, in: CGRect(x: cursorX, y: textY + subHeight + 2, width: textWidth, height: wordHeight))
            drawCrisp(sub, in: CGRect(x: cursorX, y: textY, width: textWidth, height: subHeight))
        } else if let word {
            let textY = badge.midY - wordHeight / 2
            drawCrisp(word, in: CGRect(x: cursorX, y: textY, width: textWidth, height: wordHeight))
        } else if let sub {
            let textY = badge.midY - subHeight / 2
            drawCrisp(sub, in: CGRect(x: cursorX, y: textY, width: textWidth, height: subHeight))
        }
    }

    private static func crispText(
        _ string: String,
        font: NSFont,
        color: NSColor,
        kern: CGFloat
    ) -> NSAttributedString {
        // 浅黑描边，亮底暗底都清楚
        let stroke = NSMutableParagraphStyle()
        stroke.lineBreakMode = .byClipping
        return NSAttributedString(string: string, attributes: [
            .font: font,
            .foregroundColor: color,
            .kern: kern,
            .strokeColor: NSColor.black.withAlphaComponent(0.35),
            .strokeWidth: -2.0,
            .paragraphStyle: stroke
        ])
    }

    private static func drawCrisp(_ text: NSAttributedString, in rect: CGRect) {
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 1.2
        shadow.shadowOffset = NSSize(width: 0, height: -0.6)
        shadow.set()
        text.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()
    }

    private static func drawLogo(in rect: CGRect, alpha: CGFloat) {
        let aligned = rect.integral
        let radius = aligned.height * 0.30
        let clip = NSBezierPath(roundedRect: aligned, xRadius: radius, yRadius: radius)

        // Logo 底座：略深，保证透明板上也清晰
        NSGraphicsContext.saveGraphicsState()
        clip.addClip()
        NSColor.black.withAlphaComponent(0.35 * alpha).setFill()
        clip.fill()
        if let ctx = NSGraphicsContext.current {
            ctx.imageInterpolation = .high
            ctx.shouldAntialias = true
        }
        if let logo = FlareBrand.appMarkImage() {
            // 用像素尺寸重采样，避免糊
            let pixel = max(Int(aligned.width * (NSScreen.main?.backingScaleFactor ?? 2)), Int(aligned.width))
            let sharp = rasterize(logo, pixels: pixel)
            sharp.draw(
                in: aligned,
                from: CGRect(origin: .zero, size: sharp.size),
                operation: .sourceOver,
                fraction: alpha,
                respectFlipped: true,
                hints: [.interpolation: NSImageInterpolation.high]
            )
        } else {
            gold.withAlphaComponent(0.85 * alpha).setFill()
            let inner = aligned.insetBy(dx: aligned.width * 0.22, dy: aligned.height * 0.22)
            NSBezierPath(ovalIn: inner).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        gold.withAlphaComponent(0.50 * alpha).setStroke()
        clip.lineWidth = max(0.7, aligned.height * 0.03)
        clip.stroke()
    }

    private static func rasterize(_ image: NSImage, pixels: Int) -> NSImage {
        let side = max(pixels, 32)
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: side,
            pixelsHigh: side,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return image }
        rep.size = NSSize(width: side, height: side)
        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            ctx.imageInterpolation = .high
            ctx.shouldAntialias = true
            let bounds = CGRect(x: 0, y: 0, width: side, height: side)
            NSColor.clear.setFill()
            NSBezierPath(rect: bounds).fill()
            image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1)
        }
        NSGraphicsContext.restoreGraphicsState()
        let out = NSImage(size: NSSize(width: side, height: side))
        out.addRepresentation(rep)
        return out
    }

    private static func roundedFont(size: CGFloat, weight: NSFont.Weight) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        if let descriptor = base.fontDescriptor.withDesign(.rounded) {
            return NSFont(descriptor: descriptor, size: size) ?? base
        }
        return base
    }

    private static func stampDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy.MM.dd  HH:mm"
        return formatter.string(from: date)
    }
}
