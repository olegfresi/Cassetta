import SwiftUI

/// Shared colors and small helpers for the dark, green-accented look.
enum Theme {
    static let accent = Color(red: 0.12, green: 0.78, blue: 0.40)
    static let background = Color(red: 0.07, green: 0.07, blue: 0.07)
    static let surface = Color(white: 0.16)
}

/// Formats seconds as `m:ss`.
func formatTime(_ seconds: TimeInterval) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let total = Int(seconds)
    return String(format: "%d:%02d", total / 60, total % 60)
}

/// Square cover art with a placeholder.
struct ArtworkView: View {
    let image: UIImage?
    let size: CGFloat
    var cornerRadius: CGFloat = 6

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Theme.surface
                    Image(systemName: "music.note").foregroundStyle(.secondary)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    }
}
