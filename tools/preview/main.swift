// Xem thử tranh nền + na bằng đúng code vẽ của app, chạy trên Mac:
//   tools/preview/run.sh   → tools/preview/out-dark.png, out-light.png
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let root = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let W = 393.0, H = 852.0, k: CGFloat = 3
let L = Layout.make(width: W, height: H, insetTop: 59, insetBottom: 34)
let sit = try! Sheet.decode(name: "vsit", data: Data(contentsOf: root.appendingPathComponent("web/seq/vsit.json")))

func render(dark: Bool, name: String) {
    let theme = Theme(dark: dark), s = CGFloat(L.s)
    let pw = Int(W * Double(k)), ph = Int(H * Double(k))
    let g = CGContext(data: nil, width: pw, height: ph, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    g.translateBy(x: 0, y: CGFloat(ph)); g.scaleBy(x: k, y: -k)
    g.setFillColor(theme.bgCG); g.fill(CGRect(x: 0, y: 0, width: W, height: H))
    g.scaleBy(x: s, y: s); g.setLineCap(.round); g.setLineJoin(.round)
    let art = Art(theme: theme, lw: 0.5 / s), (lx, ly) = L.lamp
    // ánh đèn
    let sp = CGColorSpace(name: CGColorSpace.sRGB)!
    let warm = CGColor(srgbRed: 1, green: 0.77, blue: 0.47, alpha: dark ? 0.13 : 0.06)
    let gr = CGGradient(colorsSpace: sp, colors: [warm, warm.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
    g.drawRadialGradient(gr, startCenter: CGPoint(x: lx, y: ly + 6), startRadius: 0, endCenter: CGPoint(x: lx, y: ly + 6), endRadius: 950, options: [])
    art.lamp(g, x: CGFloat(lx), y: CGFloat(ly))
    g.setFillColor(theme.warm); g.fillEllipse(in: CGRect(x: lx - 22, y: ly - 16, width: 44, height: 44))
    // đồng hồ + dây đèn
    let cc = CGPoint(x: L.WW * 0.8, y: max(ly + 260, (L.surf.last?.y ?? 2000) - 820))
    art.clockFace(g, c: cc, rad: 95)
    for (a, len, w) in [(-0.9, 50.0, 6.0), (0.35, 72.0, 4.0)] { g.setStrokeColor(theme.ink(0.95)); g.setLineWidth(w); g.move(to: cc); g.addLine(to: CGPoint(x: cc.x + sin(a) * len, y: cc.y - cos(a) * len)); g.strokePath() }
    art.lightWire(g, L)
    for p in Art.lightString(L).bulbs {
        let glow = CGGradient(colorsSpace: sp, colors: [CGColor(srgbRed: 1, green: 0.8, blue: 0.5, alpha: dark ? 0.35 : 0.15), CGColor(srgbRed: 1, green: 0.8, blue: 0.5, alpha: 0)] as CFArray, locations: [0, 1])!
        g.drawRadialGradient(glow, startCenter: CGPoint(x: p.x, y: p.y + 18), startRadius: 0, endCenter: CGPoint(x: p.x, y: p.y + 18), endRadius: 60, options: [])
        g.setFillColor(theme.warm); g.fillEllipse(in: CGRect(x: p.x - 9, y: p.y + 6, width: 18, height: 24))
    }
    var rng = Seeded(s: 20261205)
    for S in L.surf { if S.side == .floor { art.floor(g, S, worldWidth: CGFloat(L.WW), r: &rng) } else { art.shelf(g, S, r: &rng) } }
    // na ngồi trên tầng 2
    let S = L.surf[min(2, L.surf.count - 1)], sh = sit.frames[0]
    g.saveGState(); g.translateBy(x: CGFloat((S.lo + S.hi) / 2), y: CGFloat(S.y)); if S.side == .right { g.scaleBy(x: -1, y: 1) }
    CatPaths(sh, blink: 0).draw(in: g, theme: theme, px: s); g.restoreGState()
    let img = g.makeImage()!
    let url = root.appendingPathComponent("tools/preview/\(name).png")
    let d = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(d, img, nil); CGImageDestinationFinalize(d)
    print("wrote", url.path)
}
render(dark: true, name: "out-dark")
render(dark: false, name: "out-light")
