import SwiftUI
import RewordCore

struct KeyboardRootView: View {
    @ObservedObject var model: KeyboardSession
    let resize: () -> Void

    var body: some View {
        KeyboardWorkspace(model: model)
            .onChange(of: model.height) { _, _ in resize() }
    }
}
