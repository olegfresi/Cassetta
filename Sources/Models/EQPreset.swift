import Foundation

/// Built-in equalizer curves for a 10-band graphic EQ (gains in dB).
enum EQPreset: String, CaseIterable, Identifiable {
    case flat, bassBoost, trebleBoost, vocal, rock, electronic, acoustic, custom

    var id: String { rawValue }

    /// Center frequencies (Hz) of the 10 bands.
    static let frequencies: [Float] = [32, 64, 125, 250, 500, 1_000, 2_000, 4_000, 8_000, 16_000]

    /// Human readable name.
    var title: String {
        switch self {
        case .flat: "Piatto"
        case .bassBoost: "Bassi"
        case .trebleBoost: "Alti"
        case .vocal: "Voce"
        case .rock: "Rock"
        case .electronic: "Elettronica"
        case .acoustic: "Acustica"
        case .custom: "Personalizzato"
        }
    }

    /// Gains for each band. `.custom` has no curve of its own and returns a flat one.
    var gains: [Float] {
        switch self {
        case .flat, .custom: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        case .bassBoost: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0]
        case .trebleBoost: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6]
        case .vocal: [-2, -2, -1, 1, 3, 4, 3, 1, 0, -1]
        case .rock: [5, 4, 2, -1, -2, -1, 2, 4, 5, 5]
        case .electronic: [5, 4, 1, 0, -2, 2, 1, 2, 4, 5]
        case .acoustic: [4, 4, 3, 1, 2, 2, 3, 3, 3, 2]
        }
    }

    /// Label shown under each slider.
    static func label(forBand index: Int) -> String {
        let f = frequencies[index]
        return f >= 1_000 ? "\(Int(f / 1_000))k" : "\(Int(f))"
    }
}
