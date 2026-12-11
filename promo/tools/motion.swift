// Prints the times (seconds) where the jar area starts moving: each pour.
// Usage: swift tools/motion.swift clip.mov [cropTopFraction] [cropBottomFraction]
import AVFoundation
import CoreImage

let path = CommandLine.arguments[1]
let top = Double(CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "0.30")!
let bottom = Double(CommandLine.arguments.count > 3 ? CommandLine.arguments[3] : "0.83")!
let asset = AVURLAsset(url: URL(fileURLWithPath: path))
let gen = AVAssetImageGenerator(asset: asset)
gen.requestedTimeToleranceBefore = .zero
gen.requestedTimeToleranceAfter = .zero
gen.maximumSize = CGSize(width: 80, height: 174)

let duration = CMTimeGetSeconds(asset.duration)
let step = 0.05
var prev: [UInt8]? = nil
var diffs: [(Double, Double)] = []
var t = 0.0
while t < duration {
  let time = CMTime(seconds: t, preferredTimescale: 600)
  if let img = try? gen.copyCGImage(at: time, actualTime: nil) {
    let w = img.width, h = img.height
    var buf = [UInt8](repeating: 0, count: w * h)
    let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8,
                        bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                        bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    // CG origin is bottom-left: rows near the end of buf are the top.
    let y0 = Int(Double(h) * (1 - bottom)), y1 = Int(Double(h) * (1 - top))
    var cur = [UInt8]()
    for y in y0..<y1 { cur.append(contentsOf: buf[(y * w)..<(y * w + w)]) }
    if let p = prev {
      var s = 0
      for i in 0..<cur.count { s += abs(Int(cur[i]) - Int(p[i])) }
      diffs.append((t, Double(s) / Double(cur.count)))
    }
    prev = cur
  }
  t += step
}
var on = false
var events: [String] = []
var peaks: [Double] = []
for (t, d) in diffs {
  if d > 3.0 && !on { events.append(String(format: "%.2f", t)); peaks.append(d); on = true }
  if on { peaks[peaks.count - 1] = max(peaks[peaks.count - 1], d) }
  if d < 1.2 { on = false }
}
print(events.joined(separator: " "))
print("peaks", peaks.map { String(format: "%.1f", $0) }.joined(separator: " "))
print("duration", String(format: "%.2f", duration))
let biggest = diffs.sorted { $0.1 > $1.1 }.prefix(5).map { String(format: "%.2f:%.1f", $0.0, $0.1) }
print("top", biggest.joined(separator: " "))
