import SwiftUI
import UIKit

struct SettingsView: View {
    @Binding var soundsEnabled: Bool
    @Binding var hapticsEnabled: Bool
    @Binding var startCountdownEnabled: Bool
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    let presets: [TabataPreset]
    let canManageCustomPresets: Bool
    let onEditPreset: (TabataPreset) -> Void
    let onDeletePreset: (TabataPreset) -> Void

    // An iPad has no haptic engine and can't pair an Apple Watch, so the switch would do nothing there.
    private let showsHaptics = UIDevice.current.userInterfaceIdiom == .phone

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                Toggle(isOn: $soundsEnabled) {
                    Text("Sounds")
                        .font(.headline)
                }
                .tint(.green)
                .foregroundStyle(.white)

                if showsHaptics {
                    Toggle(isOn: $hapticsEnabled) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Haptics")
                                .font(.headline)

                            Text("iPhone and Apple Watch")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(secondaryOpacity))
                        }
                    }
                    .tint(.green)
                    .foregroundStyle(.white)
                }

                Toggle(isOn: $startCountdownEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Start Countdown")
                            .font(.headline)

                        Text("5 seconds before the first round")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(secondaryOpacity))
                    }
                }
                .tint(.green)
                .foregroundStyle(.white)

                PresetSettingsSection(
                    presets: presets,
                    canManageCustomPresets: canManageCustomPresets,
                    onEditPreset: onEditPreset,
                    onDeletePreset: onDeletePreset
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var secondaryOpacity: Double {
        colorSchemeContrast == .increased ? 1 : 0.85
    }
}

private struct PresetSettingsSection: View {
    let presets: [TabataPreset]
    let canManageCustomPresets: Bool
    let onEditPreset: (TabataPreset) -> Void
    let onDeletePreset: (TabataPreset) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "timer")
                    .font(.headline.weight(.black))
                    .frame(width: 34, height: 34)
                    .background(.white.opacity(0.14), in: Circle())

                Text("Presets")
                    .font(.title2.weight(.black))
            }
            .foregroundStyle(.white)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            VStack(spacing: 0) {
                ForEach(Array(presets.enumerated()), id: \.element.id) { index, preset in
                    PresetSettingsRow(
                        preset: preset,
                        canManageCustomPresets: canManageCustomPresets,
                        onEdit: {
                            onEditPreset(preset)
                        },
                        onDelete: {
                            onDeletePreset(preset)
                        }
                    )
                    .padding(.vertical, 10)

                    if index < presets.count - 1 {
                        Divider()
                            .overlay(.white.opacity(0.18))
                    }
                }
            }
        }
        .padding(18)
        .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(.white.opacity(0.18), lineWidth: 1)
        }
    }
}

private struct PresetSettingsRow: View {
    let preset: TabataPreset
    let canManageCustomPresets: Bool
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var isConfirmingDelete = false
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(preset.name)
                    .font(.title3.weight(.black))
                    .monospacedDigit()

                Text(statusText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(colorSchemeContrast == .increased ? 1 : 0.85))
            }

            Spacer(minLength: 12)

            if preset.isDefault {
                Image(systemName: "lock.fill")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Default preset")
            } else if canManageCustomPresets {
                HStack(spacing: 8) {
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                            .font(.headline.weight(.bold))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(glassControlForeground)
                    .accessibilityLabel("Edit \(preset.name)")

                    Button(role: .destructive) {
                        isConfirmingDelete = true
                    } label: {
                        Image(systemName: "trash")
                            .font(.headline.weight(.bold))
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.glass)
                    .foregroundStyle(glassControlForeground)
                    .accessibilityLabel("Delete \(preset.name)")
                    .confirmationDialog("Delete preset?", isPresented: $isConfirmingDelete) {
                        Button("Delete \(preset.name)", role: .destructive, action: onDelete)
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("\(preset.name) will be removed permanently.")
                    }
                }
            } else {
                Image(systemName: "lock.fill")
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.7))
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Preset changes unavailable during workout")
            }
        }
        .foregroundStyle(.white)
    }

    // A named preset shows its timings underneath, since the name alone no longer says what it runs.
    private var statusText: String {
        let kind = preset.isDefault ? "Default" : "Custom"
        return preset.hasCustomName ? "\(preset.timingText) · \(kind)" : kind
    }
}
