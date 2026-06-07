import SwiftUI

struct MonitoringBannerView: View {
    @ObservedObject var monitoringVM: MonitoringViewModel
    @State private var isPulsing = false

    var body: some View {
        if monitoringVM.isMonitoring {
            HStack(spacing: 12) {
                if monitoringVM.isRecordingTrack {
                    recordingIndicator
                } else {
                    monitoringIndicator
                }

                if monitoringVM.isRecordingTrack {
                    recordingInfo
                } else {
                    monitoringInfo
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
    }

    private var monitoringIndicator: some View {
        Image(systemName: "antenna.radiowaves.left.and.right")
            .font(.title3)
            .foregroundStyle(.green)
            .opacity(isPulsing ? 1 : 0.3)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
    }

    private var recordingIndicator: some View {
        Image(systemName: "record.circle.fill")
            .font(.title3)
            .foregroundStyle(.red)
            .opacity(isPulsing ? 1 : 0.3)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                    isPulsing = true
                }
            }
    }

    private var monitoringInfo: some View {
        HStack(spacing: 6) {
            Text("Listening for music...")
                .font(.callout)
                .foregroundStyle(.secondary)

            Spacer()

            if let info = monitoringVM.displayInfo, let title = info.title {
                Text("Detected: \(title)")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
    }

    private var recordingInfo: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Recording:")
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    if let title = monitoringVM.currentTitle {
                        Text(title)
                            .font(.callout)
                            .fontWeight(.medium)
                            .lineLimit(1)
                    } else {
                        Text("Unknown Track")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                if let fileName = monitoringVM.currentFileName {
                    Text(fileName)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }

            Spacer()

            Text(formatDuration(monitoringVM.elapsedTime))
                .font(.system(.callout, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(.red)
                .contentTransition(.numericText())
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%02d:%02d", mins, secs)
    }
}
