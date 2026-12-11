// Saves a contact sheet of frames from a clip, for checking recordings.
// Usage: swift tools/frames.swift clip.mov out.png t1 t2 t3 ...
import AVFoundation
import AppKit

let args = CommandLine.arguments
let asset = AVURLAsset(url: URL(fileURLWithPath: args[1]))
let out = args[2]
let times = args.dropFirst(3).compactMap(Double.init)
let gen = AVAssetImageGenerator(asset: asset)
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
gen.maximumSize = CGSize(width: 300, height: 652)
let w = 300, h = 652
let sheet = NSImage(size: NSSize(width: w * times.count + 10 * (times.count - 1), height: h))
sheet.lockFocus()
for (i, t) in times.enumerated() {
  if let img = try? gen.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 600), actualTime: nil) {
    NSImage(cgImage: img, size: NSSize(width: w, height: h))
      .draw(in: NSRect(x: i * (w + 10), y: 0, width: w, height: h))
  }
}
sheet.unlockFocus()
let rep = NSBitmapImageRep(data: sheet.tiffRepresentation!)!
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
