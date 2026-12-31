import AppKit
import Foundation

enum SocialPreviewError: Error {
    case invalidArguments
    case unreadableImage(String)
    case unableToCreateBitmap
    case unableToWrite(String)
}

private let canvas = NSSize(width: 1280, height: 640)

private func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(calibratedRed: red, green: green, blue: blue, alpha: alpha)
}

private func fill(_ rect: NSRect, color fillColor: NSColor, radius: CGFloat = 0) {
    let path = radius > 0
        ? NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        : NSBezierPath(rect: rect)
    fillColor.setFill()
    path.fill()
}

private func stroke(_ rect: NSRect, color strokeColor: NSColor, width: CGFloat = 1, radius: CGFloat = 0) {
    let path = radius > 0
        ? NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        : NSBezierPath(rect: rect)
    strokeColor.setStroke()
    path.lineWidth = width
    path.stroke()
}

private func drawText(
    _ value: String,
    in rect: NSRect,
    size: CGFloat,
    weight: NSFont.Weight,
    color textColor: NSColor,
    alignment: NSTextAlignment = .left
) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = alignment
    paragraph.lineBreakMode = .byTruncatingTail
    NSAttributedString(
        string: value,
        attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: textColor,
            .paragraphStyle: paragraph
        ]
    ).draw(in: rect)
}

private func drawImage(_ image: NSImage, in rect: NSRect) {
    let size = image.size
    guard size.width > 0, size.height > 0 else { return }
    let scale = min(rect.width / size.width, rect.height / size.height)
    let rendered = NSSize(width: size.width * scale, height: size.height * scale)
    image.draw(
        in: NSRect(
            x: rect.midX - rendered.width / 2,
            y: rect.midY - rendered.height / 2,
            width: rendered.width,
            height: rendered.height
        ),
        from: .zero,
        operation: .sourceOver,
        fraction: 1,
        respectFlipped: false,
        hints: [.interpolation: NSImageInterpolation.high]
    )
}

private func render(caseStudy: NSImage) throws -> Data {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(canvas.width), pixelsHigh: Int(canvas.height),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw SocialPreviewError.unableToCreateBitmap
    }
    bitmap.size = canvas
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    graphics.imageInterpolation = .high
    defer { NSGraphicsContext.restoreGraphicsState() }

    color(0.95, 0.97, 0.99).setFill()
    NSBezierPath(rect: NSRect(origin: .zero, size: canvas)).fill()
    let navy = color(20 / 255, 37 / 255, 61 / 255)
    let blue = color(18 / 255, 102 / 255, 232 / 255)
    let muted = color(0.36, 0.43, 0.53)
    let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    guard let brand = NSImage(contentsOf: project.appendingPathComponent("website/assets/app-icon.png")) else {
        throw SocialPreviewError.unreadableImage("app-icon.png")
    }
    drawImage(brand, in: NSRect(x: 43, y: 527, width: 72, height: 72))
    drawText("ClipArray", in: NSRect(x: 127, y: 558, width: 285, height: 45), size: 37,
             weight: .bold, color: navy)
    drawText("formerly ShotMap", in: NSRect(x: 129, y: 532, width: 275, height: 24),
             size: 18, weight: .medium, color: muted)
    drawText("Your videos,\neasier to find.", in: NSRect(x: 48, y: 368, width: 365, height: 115),
             size: 42, weight: .bold, color: navy)
    drawText("Turn a video into one storyboard.\nChoose frames. Save locally.",
             in: NSRect(x: 48, y: 282, width: 365, height: 65),
             size: 19, weight: .regular, color: muted)
    drawText("macOS 13+ · Apple Silicon & Intel", in: NSRect(x: 48, y: 184, width: 365, height: 24),
             size: 14, weight: .medium, color: muted)
    drawText("Free & open source · 7 languages", in: NSRect(x: 48, y: 151, width: 365, height: 24),
             size: 14, weight: .medium, color: muted)
    drawText("ixiehao.github.io/ClipArray", in: NSRect(x: 48, y: 64, width: 365, height: 25),
             size: 16, weight: .semibold, color: blue)

    let caseRect = NSRect(x: 438, y: 115, width: 798, height: 500)
    fill(caseRect, color: .white, radius: 17)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: caseRect, xRadius: 17, yRadius: 17).addClip()
    drawImage(caseStudy, in: NSRect(x: 438, y: 180, width: 798, height: 370))
    drawText("Tears of Steel", in: NSRect(x: 462, y: 570, width: 350, height: 25),
             size: 20, weight: .bold, color: navy)
    drawText("9 selected frames", in: NSRect(x: 830, y: 570, width: 381, height: 25),
             size: 17, weight: .semibold, color: muted, alignment: .right)
    drawText("Video contact sheet", in: NSRect(x: 462, y: 133, width: 350, height: 25),
             size: 18, weight: .semibold, color: blue)
    drawText("Timecodes included", in: NSRect(x: 830, y: 133, width: 381, height: 25),
             size: 17, weight: .medium, color: muted, alignment: .right)
    NSGraphicsContext.restoreGraphicsState()
    stroke(caseRect, color: color(0.84, 0.88, 0.93), radius: 17)
    drawText("Demo: Tears of Steel (2012) · © Blender Foundation / Blender Institute · CC BY 3.0",
             in: NSRect(x: 438, y: 70, width: 798, height: 22),
             size: 11, weight: .regular, color: muted)

    guard let jpeg = bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.9]) else {
        throw SocialPreviewError.unableToWrite("preview")
    }
    return jpeg
}

private func renderWebsite(caseStudy: NSImage) throws -> Data {
    let size = NSSize(width: 1200, height: 630)
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw SocialPreviewError.unableToCreateBitmap
    }
    bitmap.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    graphics.imageInterpolation = .high
    defer { NSGraphicsContext.restoreGraphicsState() }

    fill(NSRect(origin: .zero, size: size), color: color(0.94, 0.96, 0.99))
    let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    guard let brand = NSImage(contentsOf: project.appendingPathComponent("website/assets/app-icon.png")) else {
        throw SocialPreviewError.unreadableImage("app-icon.png")
    }
    drawImage(brand, in: NSRect(x: 54, y: 549, width: 58, height: 58))
    drawText("ClipArray", in: NSRect(x: 127, y: 554, width: 225, height: 50), size: 40,
             weight: .bold, color: color(0.08, 0.15, 0.24))
    drawText("formerly ShotMap", in: NSRect(x: 357, y: 568, width: 250, height: 26),
             size: 20, weight: .medium, color: color(0.36, 0.43, 0.53))
    drawImage(caseStudy, in: NSRect(x: 54, y: 47, width: 1092, height: 490))
    drawText("Tears of Steel (2012) · © Blender Foundation / Blender Institute · CC BY 3.0",
             in: NSRect(x: 54, y: 15, width: 1092, height: 23),
             size: 16, weight: .medium, color: color(0.27, 0.33, 0.41))

    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        throw SocialPreviewError.unableToWrite("website preview")
    }
    return png
}

private struct ShareCopy {
    let language: String
    let formerName: String
    let headline: String
    let highlight: String
    let explanation: String
    let free: String
    let selected: String
    let sheet: String
    let timecodes: String
}

private let shareCopies = [
    ShareCopy(language: "en", formerName: "formerly ShotMap", headline: "Find the clip", highlight: "by its highlights.", explanation: "Choose key frames and save\none storyboard per video.", free: "Free & open source for macOS", selected: "9 selected frames", sheet: "Video contact sheet", timecodes: "Timecodes included"),
    ShareCopy(language: "zh", formerName: "原名 ShotMap", headline: "看精华帧", highlight: "快速找到视频", explanation: "选择关键画面，每部视频保存一张分镜图。", free: "免费开源 · 适用于 macOS", selected: "已选 9 帧", sheet: "视频分镜图", timecodes: "附带时间码"),
    ShareCopy(language: "fr", formerName: "anciennement ShotMap", headline: "Retrouvez vos vidéos", highlight: "par leurs temps forts.", explanation: "Choisissez les images clés et\ncréez une planche par vidéo.", free: "Gratuit et open source pour macOS", selected: "9 images choisies", sheet: "Planche vidéo", timecodes: "Avec timecodes"),
    ShareCopy(language: "ru", formerName: "ранее ShotMap", headline: "Найдите видео", highlight: "по ярким кадрам.", explanation: "Выберите ключевые кадры и\nсохраните одну раскадровку на видео.", free: "Бесплатно, открытый код · macOS", selected: "9 выбранных кадров", sheet: "Раскадровка видео", timecodes: "С таймкодами"),
    ShareCopy(language: "es", formerName: "antes ShotMap", headline: "Encuentra vídeos", highlight: "por sus mejores tomas.", explanation: "Elige fotogramas clave y guarda\nuna hoja de contacto por vídeo.", free: "Gratis y de código abierto para macOS", selected: "9 fotogramas elegidos", sheet: "Hoja de contacto", timecodes: "Con códigos de tiempo"),
    ShareCopy(language: "ja", formerName: "旧称 ShotMap", headline: "見どころから", highlight: "動画をすぐ発見", explanation: "見どころを選び、\n動画ごとに1枚の一覧画像に。", free: "macOS 向け · 無料・オープンソース", selected: "選択した9コマ", sheet: "動画コンタクトシート", timecodes: "タイムコード付き"),
    ShareCopy(language: "ko", formerName: "이전 이름 ShotMap", headline: "하이라이트를 보고", highlight: "영상 빠르게 찾기", explanation: "핵심 장면을 골라 영상마다\n한 장의 스토리보드로 저장하세요.", free: "macOS용 무료 오픈 소스", selected: "선택한 9개 프레임", sheet: "영상 스토리보드", timecodes: "타임코드 포함"),
]

private func renderLocalizedShare(storyboard: NSImage, copy: ShareCopy) throws -> Data {
    let size = NSSize(width: 1200, height: 630)
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    ), let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
        throw SocialPreviewError.unableToCreateBitmap
    }
    bitmap.size = size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    graphics.imageInterpolation = .high
    defer { NSGraphicsContext.restoreGraphicsState() }

    let navy = color(0.08, 0.15, 0.24)
    let blue = color(0.08, 0.33, 0.70)
    let muted = color(0.27, 0.35, 0.46)
    let background = NSGradient(starting: color(0.95, 0.97, 0.99), ending: color(0.86, 0.90, 0.97))
    background?.draw(in: NSRect(origin: .zero, size: size), angle: -30)
    let project = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    guard let brand = NSImage(contentsOf: project.appendingPathComponent("website/assets/app-icon.png")) else {
        throw SocialPreviewError.unreadableImage("app-icon.png")
    }
    drawImage(brand, in: NSRect(x: 66, y: 512, width: 52, height: 52))
    drawText("ClipArray", in: NSRect(x: 131, y: 539, width: 375, height: 35),
             size: 29, weight: .bold, color: navy)
    drawText(copy.formerName, in: NSRect(x: 132, y: 513, width: 375, height: 25),
             size: 17, weight: .medium, color: muted)

    let titleSize: CGFloat = ["fr", "es", "ru"].contains(copy.language) ? 37 : 44
    drawText(copy.headline, in: NSRect(x: 67, y: 391, width: 450, height: 58),
             size: titleSize, weight: .bold, color: navy)
    drawText(copy.highlight, in: NSRect(x: 67, y: 332, width: 450, height: 58),
             size: titleSize, weight: .bold, color: blue)
    drawText(copy.explanation, in: NSRect(x: 67, y: 237, width: 449, height: 73),
             size: 21, weight: .medium, color: muted)
    drawText(copy.free, in: NSRect(x: 67, y: 62, width: 450, height: 26),
             size: 17, weight: .semibold, color: blue)

    let card = NSRect(x: 540, y: 123, width: 598, height: 394)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = 30
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.shadowColor = color(0.15, 0.25, 0.45, 0.16)
    shadow.set()
    fill(card, color: .white, radius: 18)
    NSGraphicsContext.restoreGraphicsState()
    stroke(card, color: color(0.76, 0.82, 0.92), radius: 18)
    drawText("Tears of Steel", in: NSRect(x: 559, y: 478, width: 270, height: 24),
             size: 16, weight: .bold, color: navy)
    drawText(copy.selected, in: NSRect(x: 830, y: 478, width: 288, height: 24),
             size: 15, weight: .semibold, color: muted, alignment: .right)
    fill(NSRect(x: 541, y: 180, width: 596, height: 281), color: color(0.93, 0.92, 0.89))
    drawImage(storyboard, in: NSRect(x: 553, y: 191, width: 572, height: 258))
    drawText(copy.sheet, in: NSRect(x: 559, y: 138, width: 275, height: 24),
             size: 16, weight: .semibold, color: blue)
    drawText(copy.timecodes, in: NSRect(x: 835, y: 138, width: 283, height: 24),
             size: 15, weight: .semibold, color: muted, alignment: .right)
    drawText("Tears of Steel (2012) · © Blender Foundation / Blender Institute · CC BY 3.0",
             in: NSRect(x: 540, y: 92, width: 598, height: 22), size: 12, weight: .regular, color: muted)
    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        throw SocialPreviewError.unableToWrite(copy.language)
    }
    return png
}

guard CommandLine.arguments.count == 4 else {
    fputs("""
    Usage: create_social_preview.swift <real-case-image> <social-preview.jpg> <social-preview-v2.jpg>
           create_social_preview.swift <real-case-image> --website <shotmap-share.png>
           create_social_preview.swift <real-storyboard> --localized <website-assets-directory>
    \n
    """, stderr)
    throw SocialPreviewError.invalidArguments
}

let caseURL = URL(fileURLWithPath: CommandLine.arguments[1])
guard let caseStudy = NSImage(contentsOf: caseURL) else {
    throw SocialPreviewError.unreadableImage(caseURL.path)
}
let destination = URL(fileURLWithPath: CommandLine.arguments[3])
if CommandLine.arguments[2] == "--website" {
    try renderWebsite(caseStudy: caseStudy).write(to: destination, options: .atomic)
} else if CommandLine.arguments[2] == "--localized" {
    for copy in shareCopies {
        let card = try renderLocalizedShare(storyboard: caseStudy, copy: copy)
        try card.write(to: destination.appendingPathComponent("share-highlights-\(copy.language).png"), options: .atomic)
    }
} else {
    let preview = try render(caseStudy: caseStudy)
    try preview.write(to: URL(fileURLWithPath: CommandLine.arguments[2]), options: .atomic)
    try preview.write(to: destination, options: .atomic)
}
