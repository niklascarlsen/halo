import Foundation
import Testing

@testable import HaloCore

struct WallpaperStoreTests {
    func desktop(style: String?) throws -> [String: Any] {
        var values: [String: Any] = ["placement": ["picker": ["_0": ["id": "Crop"]]]]
        if let style { values["style"] = ["picker": ["_0": ["id": style]]] }
        let encoded = try PropertyListSerialization.data(
            fromPropertyList: ["values": values], format: .binary, options: 0)
        return ["Desktop": ["Content": ["EncodedOptionValues": encoded]]]
    }

    @Test func readsTheDisplaysStyle() throws {
        let store: [String: Any] = [
            "Displays": ["LAPTOP": try desktop(style: "light")],
            "AllSpacesAndDisplays": try desktop(style: "dark"),
        ]
        #expect(WallpaperStore.styleID(in: store, display: "LAPTOP") == "light")
    }

    @Test func fallsBackToAllDisplays() throws {
        let store: [String: Any] = ["AllSpacesAndDisplays": try desktop(style: "dark")]
        #expect(WallpaperStore.styleID(in: store, display: "LAPTOP") == "dark")
    }

    @Test func noStyleIsNil() throws {
        let store: [String: Any] = ["Displays": ["LAPTOP": try desktop(style: nil)]]
        #expect(WallpaperStore.styleID(in: store, display: "LAPTOP") == nil)
        #expect(WallpaperStore.styleID(in: [:], display: "LAPTOP") == nil)
    }
}
