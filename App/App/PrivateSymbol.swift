import Foundation

/// Looks up a private function at runtime, so a macOS update that removes one cannot keep Halo
/// from launching.
enum PrivateSymbol {
    /// `RTLD_DEFAULT`, which Swift does not import.
    private static var everyImage: UnsafeMutableRawPointer? {
        UnsafeMutableRawPointer(bitPattern: -2)
    }

    static func load<Function>(_ name: String, as _: Function.Type) -> Function? {
        guard let symbol = dlsym(everyImage, name) else {
            Log.app.error(
                "private function \(name, privacy: .public) is missing; what needs it is off")
            return nil
        }
        return unsafeBitCast(symbol, to: Function.self)
    }
}
