import SwiftUI

extension View {
    /// A settings tab's fixed width and fitted height, over the window's Liquid Glass.
    func glassWindowBackground() -> some View {
        scrollContentBackground(.hidden)
            .frame(width: 480)
            .fixedSize(horizontal: false, vertical: true)
            .background { WindowGlass().ignoresSafeArea() }
    }
}
