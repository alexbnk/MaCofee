import AppKit

/// The controls shown inside the menu: on/off switch, duration and display options.
public final class PanelView: NSView, NSTextFieldDelegate {
    private static let width: CGFloat = 300
    private static let inset: CGFloat = 16

    private let controller: AwakeController
    private let toggle = NSSwitch()
    private let statusLabel = NSTextField(labelWithString: "")
    private let durationValue = NSTextField(labelWithString: "")
    private let durationSlider = NSSlider()
    private var modeButtons: [NSButton] = []
    private let wakeSlider = NSSlider()
    private let keepAliveCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let keepAliveField = NSTextField()
    private let keepAliveSlider = NSSlider()
    private let keepAliveStatus = NSTextField(labelWithString: "")

    public init(controller: AwakeController) {
        self.controller = controller
        super.init(frame: .zero)
        build()
        refresh()
        layoutSubtreeIfNeeded()
        setFrameSize(fittingSize)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    public func refresh() {
        let s = controller.settings
        toggle.state = controller.isActive ? .on : .off
        statusLabel.stringValue = controller.statusText
        durationSlider.integerValue = s.durationIndex
        durationValue.stringValue = DurationScale.label(at: s.durationIndex)
        for button in modeButtons {
            button.state = button.tag == s.displayMode.rawValue ? .on : .off
        }
        modeButtons[DisplayMode.wakePeriodically.rawValue].title =
            "Turn displays on every \(WakeIntervalScale.label(at: s.wakeIndex))"
        wakeSlider.integerValue = s.wakeIndex
        wakeSlider.isEnabled = s.displayMode == .wakePeriodically

        keepAliveCheck.state = s.keepAliveEnabled ? .on : .off
        keepAliveCheck.title = "Keep VPN alive every \(KeepAliveScale.label(at: s.keepAliveIndex))"
        if keepAliveField.stringValue != s.keepAliveURL { keepAliveField.stringValue = s.keepAliveURL }
        keepAliveField.isEnabled = s.keepAliveEnabled
        keepAliveSlider.integerValue = s.keepAliveIndex
        keepAliveSlider.isEnabled = s.keepAliveEnabled
        keepAliveStatus.stringValue = controller.keepAliveStatus
    }

    // MARK: Actions

    @objc private func toggleChanged() {
        if toggle.state == .on { controller.start() } else { controller.stop() }
    }

    @objc private func durationChanged() {
        controller.settings.durationIndex = Int(durationSlider.doubleValue.rounded())
    }

    @objc private func modeChanged(_ sender: NSButton) {
        controller.settings.displayMode = DisplayMode(rawValue: sender.tag) ?? .keepOn
    }

    @objc private func wakeChanged() {
        controller.settings.wakeIndex = Int(wakeSlider.doubleValue.rounded())
    }

    @objc private func keepAliveToggled() {
        controller.settings.keepAliveEnabled = keepAliveCheck.state == .on
    }

    @objc private func keepAliveIntervalChanged() {
        controller.settings.keepAliveIndex = Int(keepAliveSlider.doubleValue.rounded())
    }

    public func controlTextDidChange(_ notification: Notification) {
        controller.settings.keepAliveURL = keepAliveField.stringValue
    }

    // MARK: Layout

    private func build() {
        let title = NSTextField(labelWithString: "Keep Mac Awake")
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.textColor = .secondaryLabelColor
        let titles = NSStackView(views: [title, statusLabel])
        titles.orientation = .vertical
        titles.alignment = .leading
        titles.spacing = 2
        toggle.target = self
        toggle.action = #selector(toggleChanged)

        durationValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        durationValue.textColor = .secondaryLabelColor
        configure(durationSlider, max: DurationScale.infiniteIndex, action: #selector(durationChanged))

        let titlesByMode: [DisplayMode: String] = [
            .keepOn: "Keep displays on",
            .allowSleep: "Let displays sleep",
            .wakePeriodically: "",
        ]
        modeButtons = DisplayMode.allCases.map { mode in
            let button = NSButton(radioButtonWithTitle: titlesByMode[mode] ?? "", target: self, action: #selector(modeChanged))
            button.tag = mode.rawValue
            return button
        }
        configure(wakeSlider, max: WakeIntervalScale.minutes.count - 1, action: #selector(wakeChanged))
        let wakeRow = NSStackView(views: [wakeSlider])
        wakeRow.edgeInsets = NSEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)

        keepAliveCheck.target = self
        keepAliveCheck.action = #selector(keepAliveToggled)
        keepAliveField.placeholderString = "https://host-inside-vpn/ or 10.0.0.1"
        keepAliveField.font = .systemFont(ofSize: 12)
        keepAliveField.usesSingleLineMode = true
        keepAliveField.cell?.isScrollable = true
        keepAliveField.delegate = self
        configure(keepAliveSlider, max: KeepAliveScale.seconds.count - 1, action: #selector(keepAliveIntervalChanged))
        keepAliveStatus.font = .systemFont(ofSize: 10)
        keepAliveStatus.textColor = .secondaryLabelColor
        keepAliveStatus.lineBreakMode = .byTruncatingTail
        let keepAliveRows = NSStackView(views: [keepAliveField, keepAliveSlider, keepAliveStatus])
        keepAliveRows.orientation = .vertical
        keepAliveRows.alignment = .leading
        keepAliveRows.spacing = 6
        keepAliveRows.edgeInsets = NSEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
        for view in keepAliveRows.arrangedSubviews {
            view.widthAnchor.constraint(equalTo: keepAliveRows.widthAnchor, constant: -20).isActive = true
        }

        let rows: [NSView] = [
            row(titles, toggle),
            separator(),
            row(sectionLabel("Duration"), durationValue),
            durationSlider,
            row(hint(DurationScale.label(at: 0)), hint("24 h   ∞")),
            separator(),
            sectionLabel("Displays"),
        ] + modeButtons + [wakeRow, separator(), keepAliveCheck, keepAliveRows]

        let stack = NSStackView(views: rows)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 10, left: Self.inset, bottom: 12, right: Self.inset)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        var constraints = [
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.widthAnchor.constraint(equalToConstant: Self.width),
        ]
        constraints += rows.map {
            $0.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -2 * Self.inset)
        }
        NSLayoutConstraint.activate(constraints)
    }

    private func configure(_ slider: NSSlider, max: Int, action: Selector) {
        slider.minValue = 0
        slider.maxValue = Double(max)
        slider.isContinuous = true
        slider.target = self
        slider.action = action
    }

    private func row(_ left: NSView, _ right: NSView) -> NSStackView {
        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.addView(left, in: .leading)
        stack.addView(right, in: .trailing)
        return stack
    }

    private func sectionLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12, weight: .medium)
        return label
    }

    private func hint(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 10)
        label.textColor = .tertiaryLabelColor
        return label
    }

    private func separator() -> NSBox {
        let box = NSBox()
        box.boxType = .separator
        return box
    }
}
