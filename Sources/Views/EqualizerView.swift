import SwiftUI

/// 10-band graphic equalizer with presets and an on/off switch.
struct EqualizerView: View {
    @EnvironmentObject private var player: PlayerService

    var body: some View {
        VStack(spacing: 24) {
            Toggle("Equalizzatore attivo", isOn: $player.isEqualizerEnabled)
                .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(EQPreset.allCases.filter { $0 != .custom }) { preset in
                        Button(preset.title) { player.apply(preset: preset) }
                            .buttonStyle(.bordered)
                            .tint(player.selectedPreset == preset ? Theme.accent : .gray)
                    }
                }
                .padding(.horizontal)
            }

            HStack(alignment: .center, spacing: 4) {
                ForEach(0..<10, id: \.self) { band in
                    VStack(spacing: 8) {
                        Text(String(format: "%+.0f", player.bandGains[band]))
                            .font(.caption2).monospacedDigit().foregroundStyle(.secondary)
                        // A horizontal slider rotated to behave as a vertical fader.
                        Slider(
                            value: Binding(get: { Double(player.bandGains[band]) },
                                           set: { player.setGain(Float($0), forBand: band) }),
                            in: -12...12, step: 1
                        )
                        .frame(width: 180)
                        .rotationEffect(.degrees(-90))
                        .frame(width: 30, height: 180)
                        Text(EQPreset.label(forBand: band)).font(.caption2).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)
            .disabled(!player.isEqualizerEnabled)
            .opacity(player.isEqualizerEnabled ? 1 : 0.4)

            if player.selectedPreset == .custom {
                Text("Curva personalizzata").font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.top)
    }
}
