// Builds the app's Icon Composer document from the icon's SVG source: one layer per top-level
// group of the SVG (`scene`, `back`, `front`, `content`), so macOS can light and tint them
// apart, and the icon.json that stacks them. Run it again after changing the SVG; the document
// can also be opened in Icon Composer, but changes made there are lost on the next run.
//
// The SVG's view box is the icon's whole square: macOS cuts the rounded shape and adds the
// margin. Icon Composer renders SVG like AppKit, which skips filters: draw without them.
//
// Usage: swift scripts/render-icon.swift Resources/AppIcon.svg App/Resources/AppIcon.icon
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    FileHandle.standardError.write("usage: render-icon.swift <svg> <icon>\n".data(using: .utf8)!)
    exit(1)
}
let source = try XMLDocument(contentsOf: URL(fileURLWithPath: arguments[1]))
let icon = URL(fileURLWithPath: arguments[2])
let assets = icon.appendingPathComponent("Assets")
try? FileManager.default.removeItem(at: icon)
try FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)

/// The source with only the group `id` left, besides the definitions.
func layer(_ id: String) throws -> Data {
    let document = source.copy() as! XMLDocument
    for case let group as XMLElement in try document.nodes(forXPath: "/*/*[local-name()='g']")
    where group.attribute(forName: "id")?.stringValue != id {
        group.detach()
    }
    return document.xmlData(options: [.nodePrettyPrint])
}

for id in ["scene", "back", "front", "content"] {
    try layer(id).write(to: assets.appendingPathComponent("\(id).svg"))
}

/// Layers front to back, as icon.json lists them. The focused window and its glow are lit and
/// shadowed as glass; the night behind and the dimmed windows beside it are flat.
func group(_ files: [String], lit: Bool) -> [String: Any] {
    [
        "layers": files.map {
            ["glass": false, "image-name": $0, "name": String($0.split(separator: ".")[0])]
        },
        "shadow": ["kind": lit ? "neutral" : "none", "opacity": 0.5],
        "specular": lit,
        "translucency": ["enabled": false, "value": 0.5],
    ]
}
let document: [String: Any] = [
    "fill": ["solid": "srgb:0.07059,0.07843,0.12157,1.00000"],
    "groups": [
        group(["content.svg", "front.svg"], lit: true), group(["back.svg"], lit: false),
        group(["scene.svg"], lit: false),
    ],
    "supported-platforms": ["squares": ["macOS"]],
]
try JSONSerialization.data(withJSONObject: document, options: [.prettyPrinted, .sortedKeys])
    .write(to: icon.appendingPathComponent("icon.json"))
