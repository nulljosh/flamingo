import SwiftUI

// Liquid Glass on iOS 26 and macOS 26; a material with a bright rim and a soft shadow on earlier systems.
extension View {
    @ViewBuilder func glass<S: Shape>(_ shape: S, interactive: Bool = true) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26, macOS 26, *) {
            self.glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            fallbackGlass(shape)
        }
        #else
        fallbackGlass(shape)
        #endif
    }
    func fallbackGlass<S: Shape>(_ shape: S) -> some View {
        #if os(macOS)
        self.background(Color.mode("#ffffff", "#2b2f35"), in: shape)
            .overlay(shape.stroke(Color.primary.opacity(0.08), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.14), radius: 10, y: 3)
        #else
        self.background(.regularMaterial, in: shape)
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0.08)], startPoint: .top, endPoint: .bottom), lineWidth: 0.75))
            .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        #endif
    }
}

// Lists on iPad and Mac: a readable column (about 680 pt), centred on the grouped background.
extension View {
    func readableColumn() -> some View {
        self.formStyle(.grouped).scrollContentBackground(.hidden).frame(maxWidth: 720).frame(maxWidth: .infinity).background(Color.page.ignoresSafeArea())
    }
}
