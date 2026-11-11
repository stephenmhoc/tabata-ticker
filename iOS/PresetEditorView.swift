import SwiftUI

struct PresetEditorView: View {
    // The same ranges the stored presets are clamped to, so the editor cannot offer a value that
    // the catalog would quietly rewrite.
    private static let workRange = TabataConfig.workSecondsRange
    private static let restRange = TabataConfig.restSecondsRange
    private static let roundsRange = TabataConfig.roundsRange

    let existingPresetID: String?
    let canCreatePreset: Bool
    let onSave: (TabataConfig, String?) -> Bool
    private let initialConfig: TabataConfig
    private let initialName: String

    @State private var name: String
    @State private var workSeconds: Int
    @State private var restSeconds: Int
    @State private var rounds: Int
    @State private var showsSaveError = false
    @FocusState private var isNamingPreset: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    init(
        initialConfig: TabataConfig,
        initialName: String?,
        existingPresetID: String?,
        canCreatePreset: Bool,
        onSave: @escaping (TabataConfig, String?) -> Bool
    ) {
        self.existingPresetID = existingPresetID
        self.canCreatePreset = canCreatePreset
        self.onSave = onSave
        _name = State(initialValue: initialName ?? "")
        _workSeconds = State(initialValue: Self.clamped(initialConfig.workSeconds, to: Self.workRange))
        _restSeconds = State(initialValue: Self.clamped(initialConfig.restSeconds, to: Self.restRange))
        _rounds = State(initialValue: Self.clamped(initialConfig.rounds, to: Self.roundsRange))
        self.initialName = initialName ?? ""
        // Clamped to the same ranges as the controls, so an untouched preset compares unchanged.
        self.initialConfig = initialConfig.clamped
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    // Empty means the preset keeps showing its timings, so the field is optional rather
                    // than something to fill in before saving.
                    TextField("Name (optional)", text: $name)
                        .font(.system(.title, design: .rounded).weight(.black))
                        .textInputAutocapitalization(.words)
                        .submitLabel(.done)
                        .focused($isNamingPreset)
                        .onSubmit {
                            isNamingPreset = false
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .accessibilityLabel("Preset name")

                    Text("\(config.presetName) · \(TabataClock.text(seconds: Int(config.totalDuration.rounded()))) total")
                        .font(.headline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(secondaryOpacity))
                }
                .foregroundStyle(.white)

                VStack(spacing: 16) {
                    PresetValueControl(
                        title: "Work Time",
                        value: "\(workSeconds) sec",
                        decrementDisabled: workSeconds <= Self.workRange.lowerBound,
                        incrementDisabled: workSeconds >= Self.workRange.upperBound,
                        onDecrement: {
                            adjustWork(by: -5)
                        },
                        onIncrement: {
                            adjustWork(by: 5)
                        }
                    )

                    PresetValueControl(
                        title: "Rest Time",
                        value: "\(restSeconds) sec",
                        decrementDisabled: restSeconds <= Self.restRange.lowerBound,
                        incrementDisabled: restSeconds >= Self.restRange.upperBound,
                        onDecrement: {
                            adjustRest(by: -5)
                        },
                        onIncrement: {
                            adjustRest(by: 5)
                        }
                    )

                    PresetValueControl(
                        title: "Rounds",
                        value: "\(rounds) \(rounds == 1 ? "round" : "rounds")",
                        decrementDisabled: rounds <= Self.roundsRange.lowerBound,
                        incrementDisabled: rounds >= Self.roundsRange.upperBound,
                        onDecrement: {
                            adjustRounds(by: -1)
                        },
                        onIncrement: {
                            adjustRounds(by: 1)
                        }
                    )
                }

                if let validationText {
                    Text(validationText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white.opacity(secondaryOpacity))
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        // A swipe down would otherwise throw edits away without asking; Cancel still does.
        .interactiveDismissDisabled(hasChanges)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    showsSaveError = !onSave(config, TabataPreset.sanitizedName(name))
                }
                .disabled(!canSave)
            }
        }
    }

    private var config: TabataConfig {
        TabataConfig.preset(workSeconds: workSeconds, restSeconds: restSeconds, rounds: rounds)
    }

    private var hasChanges: Bool {
        config != initialConfig || name != initialName
    }

    private var secondaryOpacity: Double {
        colorSchemeContrast == .increased ? 1 : 0.85
    }

    private var canSave: Bool {
        existingPresetID != nil || canCreatePreset
    }

    private var validationText: String? {
        if existingPresetID == nil, !canCreatePreset {
            return "Preset limit reached"
        }
        if showsSaveError {
            return "Unable to save preset"
        }
        return nil
    }

    private func adjustWork(by amount: Int) {
        workSeconds = Self.clamped(workSeconds + amount, to: Self.workRange)
        showsSaveError = false
    }

    private func adjustRest(by amount: Int) {
        restSeconds = Self.clamped(restSeconds + amount, to: Self.restRange)
        showsSaveError = false
    }

    private func adjustRounds(by amount: Int) {
        rounds = Self.clamped(rounds + amount, to: Self.roundsRange)
        showsSaveError = false
    }

    private static func clamped(_ value: Int, to range: ClosedRange<Int>) -> Int {
        min(max(value, range.lowerBound), range.upperBound)
    }
}

private struct PresetValueControl: View {
    let title: String
    let value: String
    let decrementDisabled: Bool
    let incrementDisabled: Bool
    let onDecrement: () -> Void
    let onIncrement: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline.weight(.semibold))

                Text(value)
                    .font(.system(.title, design: .rounded).weight(.black))
                    .monospacedDigit()
            }
            .foregroundStyle(.white)

            Spacer(minLength: 10)

            HStack(spacing: 8) {
                Button(action: onDecrement) {
                    Image(systemName: "minus")
                        .font(.headline.weight(.black))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .foregroundStyle(glassControlForeground)
                .disabled(decrementDisabled)
                .buttonRepeatBehavior(.enabled)
                .accessibilityLabel("Decrease \(title)")

                Button(action: onIncrement) {
                    Image(systemName: "plus")
                        .font(.headline.weight(.black))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.glass)
                .foregroundStyle(glassControlForeground)
                .disabled(incrementDisabled)
                .buttonRepeatBehavior(.enabled)
                .accessibilityLabel("Increase \(title)")
            }
        }
        // VoiceOver hears one control that says its value and changes it with a swipe up or down,
        // rather than two buttons that never say what they changed it to.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment where !incrementDisabled:
                onIncrement()
            case .decrement where !decrementDisabled:
                onDecrement()
            default:
                break
            }
        }
    }
}
