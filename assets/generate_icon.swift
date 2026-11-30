import AppKit
import Foundation

// Génère l'icône Flat Design mTHEATER (Fond Velours Pastel, rideaux charbon, écran sable et Play central) en PNG 1024x1024.
let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "assets/AppIcon-1024.png"
let size: CGFloat = 1024
let scale: CGFloat = size / 256.0

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size),
    pixelsHigh: Int(size),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
let cg = ctx.cgContext
cg.scaleBy(x: scale, y: scale)
cg.translateBy(x: 0, y: 256)
cg.scaleBy(x: 1, y: -1)

func color(_ hex: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 255) / 255,
        green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255,
        alpha: 1
    )
}

func fillRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ hex: UInt32) {
    let path = CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
    cg.setFillColor(color(hex).cgColor)
    cg.addPath(path)
    cg.fillPath()
}

func fillCircle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ hex: UInt32) {
    cg.setFillColor(color(hex).cgColor)
    cg.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
}

let velvet: UInt32 = 0x9C5358
let velvetDeep: UInt32 = 0x7E3E43
let charcoal: UInt32 = 0x26231E
let sand: UInt32 = 0xF7F1E3
let sandMuted: UInt32 = 0xE1D6BD

// Squircle plat de 824 px sur 1024 (règle Socle « Icônes d'applis ») : 206 unités sur 256.
fillRect(25, 25, 206, 206, 46.4, velvet)
// Motif réduit dans la même proportion que le carré.
cg.translateBy(x: 128, y: 128)
cg.scaleBy(x: 206.0 / 228.0, y: 206.0 / 228.0)
cg.translateBy(x: -128, y: -128)

// Cadre scène sombre légèrement arrondi
fillRect(46, 56, 164, 144, 18, charcoal)

// Écran central sable
fillRect(74, 70, 108, 92, 10, sand)

// Drapés latéraux (rideaux Flat Design)
fillRect(52, 64, 18, 128, 6, velvetDeep)
fillRect(186, 64, 18, 128, 6, velvetDeep)

// Triangle Play central Velours Pastel
cg.setFillColor(color(velvet).cgColor)
cg.move(to: CGPoint(x: 115, y: 97))
cg.addLine(to: CGPoint(x: 115, y: 135))
cg.addLine(to: CGPoint(x: 147, y: 116))
cg.closePath()
cg.fillPath()

// Barre de sièges / progression en bas de scène
fillCircle(104, 178, 5.5, sandMuted)
fillCircle(128, 178, 5.5, sand)
fillCircle(152, 178, 5.5, sandMuted)

NSGraphicsContext.restoreGraphicsState()

let pngData = rep.representation(using: .png, properties: [:])!
try pngData.write(to: URL(fileURLWithPath: outPath))
print("Icon PNG written:", outPath)
