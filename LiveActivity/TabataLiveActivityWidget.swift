import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct TabataLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TabataLiveActivityAttributes.self) { context in
            TabataLiveActivityLockScreenView(state: context.state, isStale: context.isStale)
                .activityBackgroundTint(context.isStale ? .black.opacity(0.88) : context.state.cardTint)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    TabataLiveActivityExpandedView(state: context.state, isStale: context.isStale)
                }
            } compactLeading: {
                TabataLiveActivityPhaseIcon(state: context.state, size: 17, iconSize: 9)
                    .accessibilityLabel(context.state.title)
            } compactTrailing: {
                TabataLiveActivityTimerText(state: context.state)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 42)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
            } minimal: {
                TabataLiveActivityPhaseIcon(state: context.state, size: 14, iconSize: 8)
                    .accessibilityLabel(context.state.title)
            }
            .keylineTint(context.state.tint)
            .contentMargins(.horizontal, 24, for: .expanded)
            .contentMargins(.vertical, 11, for: .expanded)
        }
    }
}

// The countdown and the progress bar are the system's own timer views: they redraw every second
// inside the widget process, while everything else here only changes when the app sends an update.
private struct TabataLiveActivityTimerText: View {
    let state: TabataLiveActivityAttributes.ContentState

    var body: some View {
        Text(
            timerInterval: state.timerRange,
            pauseTime: state.pausedAt,
            countsDown: true,
            showsHours: false
        )
        .monospacedDigit()
    }
}

// Shown once the app has stopped sending updates, or when the workout has finished, in place of a
// countdown that would otherwise sit at zero with buttons that look live.
private struct TabataLiveActivityMessage: View {
    let state: TabataLiveActivityAttributes.ContentState
    let isStale: Bool
    var font: Font = .system(size: 22, weight: .black, design: .rounded)

    var body: some View {
        Text(state.summaryText ?? "Open Tabata Ticker to continue")
            .font(font)
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

private struct TabataLiveActivityLockScreenView: View {
    let state: TabataLiveActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if isStale || state.summaryText != nil {
            VStack(alignment: .leading, spacing: 8) {
                TabataLiveActivityPhaseLabel(state: state, dotSize: 7, font: Self.titleFont)
                TabataLiveActivityMessage(state: state, isStale: isStale, font: .system(.title2, design: .rounded, weight: .black))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
            .padding(.horizontal, 18)
        } else {
            liveContent
        }
    }

    private var liveContent: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: 10) {
                TabataLiveActivityPhaseLabel(state: state, dotSize: 7, font: Self.titleFont)

                Spacer(minLength: 10)

                Text(state.roundText)
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.10), in: Capsule())
            }

            HStack(alignment: .center, spacing: 12) {
                TabataLiveActivityTimerText(state: state)
                    .font(.system(size: 50, weight: .black, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)

                Spacer(minLength: 12)

                TabataLiveActivityControls(state: state, height: 44)
            }

            TabataLiveActivityProgressBar(state: state, height: 6, tint: .white)

            if let nextText = state.nextText {
                Text(nextText)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
            }
        }
        .foregroundStyle(.white)
        .padding(.vertical, 14)
        .padding(.horizontal, 18)
    }

    // The card has a fixed height, so the countdown keeps its size and only the labels follow the
    // reader's text size.
    private static let titleFont = Font.system(.subheadline, design: .rounded, weight: .black)
}

private struct TabataLiveActivityExpandedView: View {
    let state: TabataLiveActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if isStale || state.summaryText != nil {
            VStack(alignment: .leading, spacing: 8) {
                TabataLiveActivityPhaseLabel(state: state, dotSize: 6)
                TabataLiveActivityMessage(state: state, isStale: isStale)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            liveContent
        }
    }

    private var liveContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                TabataLiveActivityPhaseLabel(state: state, dotSize: 6)

                Spacer(minLength: 10)

                Text(state.roundText)
                    .font(.caption.monospacedDigit().weight(.bold))
                    .foregroundStyle(.white.opacity(0.88))
                    .lineLimit(1)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.10), in: Capsule())
            }

            HStack(alignment: .center, spacing: 10) {
                TabataLiveActivityTimerText(state: state)
                    .font(.system(size: 43, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)

                Spacer(minLength: 8)

                TabataLiveActivityControls(state: state, height: 44)
            }

            TabataLiveActivityProgressBar(state: state, height: 5, tint: state.tint)
        }
        .frame(maxWidth: .infinity)
    }
}

// Tapping these runs the intent in the app process and the app pushes fresh content back, so the
// button reflects the new state without the widget doing anything itself.
private struct TabataLiveActivityControls: View {
    let state: TabataLiveActivityAttributes.ContentState
    let height: CGFloat

    // Mirrors the app: the countdown can only be cancelled, a running phase only paused, and the
    // workout only ended once it is paused, so a stray tap mid-set can't throw it away.
    var body: some View {
        HStack(spacing: 8) {
            if state.isCountdown != true {
                Button(intent: ToggleWorkoutIntent()) {
                    Image(systemName: state.isRunning ? "pause.fill" : "play.fill")
                        .font(.system(size: height * 0.38, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: height * 1.35, height: height)
                        .background(.white.opacity(0.18), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.isRunning ? "Pause workout" : "Resume workout")
            }

            if !state.isRunning || state.isCountdown == true {
                endButton
            }
        }
    }

    private var endButton: some View {
        Button(intent: EndWorkoutIntent()) {
            Image(systemName: "xmark")
                .font(.system(size: height * 0.34, weight: .black))
                .foregroundStyle(.white.opacity(0.9))
                .frame(width: height, height: height)
                .background(.white.opacity(0.10), in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(state.isCountdown == true ? "Cancel workout" : "End workout")
    }
}

private struct TabataLiveActivityPhaseLabel: View {
    let state: TabataLiveActivityAttributes.ContentState
    let dotSize: CGFloat
    var font: Font = .system(size: 15, weight: .black, design: .rounded)

    var body: some View {
        HStack(spacing: 8) {
            // The title beside it already says this.
            TabataLiveActivityPhaseIcon(state: state, size: dotSize + 11, iconSize: max(8, dotSize))
                .accessibilityHidden(true)

            Text(state.title)
                .font(font)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.86)
        }
    }
}

private struct TabataLiveActivityPhaseIcon: View {
    let state: TabataLiveActivityAttributes.ContentState
    let size: CGFloat
    let iconSize: CGFloat

    var body: some View {
        Image(systemName: state.phaseIconName)
            .font(.system(size: iconSize, weight: .black))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(state.tint, in: Circle())
    }
}

private struct TabataLiveActivityProgressBar: View {
    let state: TabataLiveActivityAttributes.ContentState
    let height: CGFloat
    let tint: Color

    var body: some View {
        if state.isRunning {
            ProgressView(timerInterval: state.timerRange, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(tint)
        } else {
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.22))

                GeometryReader { proxy in
                    Capsule()
                        .fill(tint)
                        .frame(width: proxy.size.width * state.pausedFraction)
                }
            }
            .frame(height: height)
            .clipShape(Capsule())
        }
    }
}

private extension TabataLiveActivityAttributes.ContentState {
    var tint: Color {
        Color(red: tintRed, green: tintGreen, blue: tintBlue)
    }

    // The whole card takes the phase's colour, dark enough to keep white text readable, so WORK and
    // REST can be told apart from across the room.
    var cardTint: Color {
        Color(red: tintRed * 0.72, green: tintGreen * 0.72, blue: tintBlue * 0.72)
    }
}
