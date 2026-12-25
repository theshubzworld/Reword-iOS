import UIKit
import SwiftUI
import RewordCore

// Let UIKit honor the user's keyboard sound and silent-mode preferences.
private final class RewordInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

@objc(RewordKeyboardViewController)
public final class KeyboardViewController: UIInputViewController {
    private lazy var model = KeyboardSession(input: LiveKeyboardInput(self))
    private var height: NSLayoutConstraint?
    public override func loadView() {
        view = RewordInputView(frame: .zero, inputViewStyle: .keyboard)
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: KeyboardRootView(model: model, resize: { [weak self] in self?.resize() }))
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        host.didMove(toParent: self)
        let constraint = view.heightAnchor.constraint(equalToConstant: model.height)
        constraint.priority = UILayoutPriority(999)
        height = constraint
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor), constraint
        ])
    }
    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        model.appear()
        resize()
    }
    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        resize()
    }
    func resize() {
        let wide = traitCollection.verticalSizeClass == .compact || view.bounds.width > 600
        model.setWide(wide)
        let size = model.height
        if height?.constant != size { height?.constant = size }
    }
    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        model.disappear()
    }
    public override func textDidChange(_ textInput: (any UITextInput)?) {
        super.textDidChange(textInput)
        model.queueRefresh()
    }
    public override func selectionDidChange(_ textInput: (any UITextInput)?) {
        super.selectionDidChange(textInput)
        model.queueRefresh()
    }
}
