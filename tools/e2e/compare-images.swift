// Checks that a backing shows the right part of the wallpaper: finds the shift (within ±4 px)
// at which `backing` best matches `wallpaper` placed at the offset, up to a brightness factor
// (the backing may be dimmed). A good match is shift 0,0 with an rms of a few units.
//
// Capture both with `screencapture -x -o -l<window id> file.png`: the backing (from
// check-stack.swift) and the wallpaper window ("Wallpaper", owned by WindowManager, at the
// desktop level; `CGWindowListCopyWindowInfo` with `.optionAll` lists it). The offset is the
// backing's position on its screen in pixels (points times the screen's scale).
//
// Usage: swift tools/e2e/compare-images.swift <backing.png> <wallpaper.png> <x> <y>
import AppKit

let arguments = CommandLine.arguments
guard arguments.count == 5, let offsetX = Int(arguments[3]), let offsetY = Int(arguments[4])
else {
    print("usage: compare-images.swift <backing.png> <wallpaper.png> <x> <y>")
    exit(1)
}
func load(_ path: String) -> NSBitmapImageRep {
    NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: path)))!
}
let backing = load(arguments[1])
let wallpaper = load(arguments[2])
func brightness(_ image: NSBitmapImageRep, _ x: Int, _ y: Int) -> Double {
    var pixel = [Int](repeating: 0, count: 4)
    image.getPixel(&pixel, atX: x, y: y)
    return Double(pixel[0] + pixel[1] + pixel[2])
}

var best = (dx: 0, dy: 0, rms: Double.infinity)
for dy in -4...4 {
    for dx in -4...4 {
        var a: [Double] = []
        var b: [Double] = []
        for y in stride(from: 40, to: backing.pixelsHigh - 40, by: 7) {
            for x in stride(from: 40, to: backing.pixelsWide - 40, by: 7) {
                a.append(brightness(backing, x, y))
                b.append(brightness(wallpaper, x + offsetX + dx, y + offsetY + dy))
            }
        }
        let factor = zip(a, b).map(*).reduce(0, +) / b.map { $0 * $0 }.reduce(0, +)
        let error = zip(a, b).map { ($0 - factor * $1) * ($0 - factor * $1) }.reduce(0, +)
        let rms = (error / Double(a.count)).squareRoot()
        if rms < best.rms { best = (dx, dy, rms) }
    }
}
print("best shift \(best.dx),\(best.dy), rms \(String(format: "%.1f", best.rms))")
