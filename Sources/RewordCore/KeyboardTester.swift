import SwiftUI
import UIKit

/// Test input never becomes the system first responder or uses a real text field.
@MainActor
private final class PracticeInput: ObservableObject, KeyboardInput {
    @Published var buffer = PracticeBuffer()
    @Published var visible = true
    var documentIdentifier = UUID()
    var documentContextBeforeInput: String? { buffer.left }
    var documentContextAfterInput: String? { buffer.right }
    var selectedText: String? { nil }
    var hasText: Bool { !buffer.left.isEmpty || !buffer.right.isEmpty }
    var keyboardType: UIKeyboardType? { .default }
    var returnKeyType: UIReturnKeyType? { .default }
    var autocapitalizationType: UITextAutocapitalizationType? { .sentences }
    var autocorrectionType: UITextAutocorrectionType? { .default }
    let hasFullAccess = true
    let needsInputModeSwitchKey = false

    func insertText(_ text: String) { buffer.insert(text) }
    func deleteBackward() { buffer.delete() }
    func move(_ offset: Int) { buffer.move(offset) }
    func nextKeyboard() {}
    func hide() { visible = false }
    func clear() {
        documentIdentifier = UUID()
        buffer = PracticeBuffer()
    }
}

@MainActor
private final class PracticeController: ObservableObject {
    let input: PracticeInput
    let session: KeyboardSession
    init() {
        let input = PracticeInput()
        self.input = input
        session = KeyboardSession(input:input, testing:true)
    }
}

public struct KeyboardTester: View {
    let preferences: Preferences
    @StateObject private var controller = PracticeController()
    public init(_ preferences: Preferences) { self.preferences = preferences }
    public var body: some View {
        PracticeSurface(input:controller.input, model:controller.session)
            .onChange(of: preferences, initial:true) { _, value in
                controller.session.prefs = value
                controller.session.globe = false
                controller.session.refresh()
            }
            .onDisappear {
                controller.session.disappear()
                controller.input.clear()
            }
    }
}

private struct PracticeSurface: View {
    @ObservedObject var input: PracticeInput
    @ObservedObject var model: KeyboardSession
    @Environment(\.colorScheme) private var scheme
    private var colors: ThemePalette { model.prefs.palette(scheme) }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                if input.visible {
                    Group {
                        if input.buffer.left.isEmpty && input.buffer.right.isEmpty {
                            Text("Type on the keys below").foregroundStyle(.secondary)
                        } else {
                            // Keep the insertion point visible even for a long draft.
                            let left = String(input.buffer.left.suffix(32)).replacingOccurrences(of:"\n",with:"↵")
                            let right = String(input.buffer.right.prefix(8)).replacingOccurrences(of:"\n",with:"↵")
                            HStack(spacing:1) {
                                Text(left).truncationMode(.head)
                                Capsule().fill(colors.accent).frame(width:2,height:21)
                                Text(right).truncationMode(.tail)
                            }.lineLimit(1)
                        }
                    }.font(.body).frame(maxWidth:.infinity,alignment:.leading)
                    Button {
                        model.haptic()
                    } label: {
                        Image(systemName:"iphone.radiowaves.left.and.right").frame(width:34,height:38)
                    }.disabled(model.prefs.feedback == 0).accessibilityLabel("Test haptic feedback")
                    Button("Clear") {
                        input.clear()
                        model.disappear()
                        model.page = .letters
                        model.locked = false
                        model.refresh()
                    }.font(.subheadline.weight(.medium))
                } else {
                    Button {
                        input.visible = true
                        model.refresh()
                    } label: {
                        Label("Test keyboard",systemImage:"keyboard").frame(maxWidth:.infinity,minHeight:38)
                    }
                }
            }
            .padding(.horizontal,14).frame(height:44)
            if input.visible {
                KeyboardWorkspace(model:model)
                    .frame(height:model.height)
                    .clipped()
            }
        }
    }
}
