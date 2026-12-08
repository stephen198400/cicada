import AppKit

@MainActor
enum DockIcon {
    private(set) static var live = false
    private static var shownLive: Bool?
    private static var cachedPlain: NSImage?
    private static var cachedLive: NSImage?
    private static var imageView: NSImageView?

    static func show(live: Bool) {
        self.live = live
        let tile = NSApp.dockTile
        if shownLive == live, tile.contentView != nil { return }
        shownLive = live
        let view = imageView ?? {
            let v = NSImageView(frame: NSRect(origin: .zero, size: tile.size))
            v.imageScaling = .scaleProportionallyUpOrDown
            imageView = v
            return v
        }()
        if view.frame.size != tile.size { view.frame = NSRect(origin: .zero, size: tile.size) }
        view.image = image(live: live)
        if tile.contentView !== view { tile.contentView = view }
        tile.display()
    }

    private static func image(live: Bool) -> NSImage {
        if live, let img = cachedLive { return img }
        if !live, let img = cachedPlain { return img }
        let icon = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
        let size = NSSize(width: 256, height: 256)
        let rendered = NSImage(size: size, flipped: false) { rect in
            icon.draw(in: rect)
            guard live else { return true }
            let d = rect.width * 0.22
            let dot = NSRect(x: rect.maxX - rect.width * 0.1 - d * 0.8, y: rect.maxY - rect.height * 0.1 - d * 0.8,
                             width: d, height: d)
            NSColor.white.setFill()
            NSBezierPath(ovalIn: dot.insetBy(dx: -d * 0.1, dy: -d * 0.1)).fill()
            NSColor(srgbRed: 0.91, green: 0.33, blue: 0.17, alpha: 1).setFill()
            NSBezierPath(ovalIn: dot).fill()
            return true
        }
        if live { cachedLive = rendered } else { cachedPlain = rendered }
        return rendered
    }
}
