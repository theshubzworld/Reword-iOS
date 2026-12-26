import UIKit
import RewordCore

/// The session owns its input, so keep the UIKit controller reference weak.
@MainActor
final class LiveKeyboardInput: KeyboardInput {
    private weak var controller: KeyboardViewController?
    init(_ controller: KeyboardViewController) { self.controller = controller }

    private var proxy: UITextDocumentProxy? { controller?.textDocumentProxy }
    var documentIdentifier: UUID { proxy?.documentIdentifier ?? UUID() }
    var documentContextBeforeInput: String? { proxy?.documentContextBeforeInput }
    var documentContextAfterInput: String? { proxy?.documentContextAfterInput }
    var selectedText: String? { proxy?.selectedText }
    var hasText: Bool { proxy?.hasText ?? true }
    var keyboardType: UIKeyboardType? { proxy?.keyboardType }
    var returnKeyType: UIReturnKeyType? { proxy?.returnKeyType }
    var autocapitalizationType: UITextAutocapitalizationType? { proxy?.autocapitalizationType }
    var autocorrectionType: UITextAutocorrectionType? { proxy?.autocorrectionType }
    var hasFullAccess: Bool { controller?.hasFullAccess == true }
    var needsInputModeSwitchKey: Bool { controller?.needsInputModeSwitchKey == true }

    func insertText(_ text: String) { proxy?.insertText(text) }
    func deleteBackward() { proxy?.deleteBackward() }
    func move(_ offset: Int) { proxy?.adjustTextPosition(byCharacterOffset: offset) }
    func nextKeyboard() { controller?.advanceToNextInputMode() }
    func hide() { controller?.dismissKeyboard() }
}
