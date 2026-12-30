import SwiftUI

struct DockFolderIconView: View {
    var item: DockItem
    var size: CGFloat

    var body: some View {
        ZStack(alignment: .center) {
            // Inset like an application icon so folders and apps read at the same visual size.
            RoundedRectangle(cornerRadius: size * 0.19, style: .continuous)
                .fill(color.gradient)
                .frame(width: size * 0.84, height: size * 0.84)
            Image(systemName: "folder.fill")
                .font(.system(size: size * 0.46, weight: .medium))
                .foregroundStyle(.white.opacity(0.95))
            if let letter = item.folderIconLetter, !letter.isEmpty {
                Text(letter)
                    .font(.system(size: size * 0.22, weight: .heavy, design: .rounded))
                    .foregroundStyle(color)
                    .offset(y: size * 0.04)
            }
            if let number = item.folderIconNumber, !number.isEmpty {
                Text(number)
                    .font(.system(size: size * 0.18, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(color)
                    .padding(size * 0.06)
                    .background(.white, in: Circle())
                    .overlay(Circle().stroke(color.opacity(0.25), lineWidth: 0.5))
                    .offset(x: size * 0.30, y: size * 0.27)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(accessibilityLabel)
    }

    private var color: Color { (item.folderIconColor ?? .blue).displayColor }

    private var accessibilityLabel: String {
        var parts = [item.displayName, "folder"]
        if let letter = item.folderIconLetter, !letter.isEmpty { parts.append("letter \(letter)") }
        if let number = item.folderIconNumber, !number.isEmpty { parts.append("number \(number)") }
        return parts.joined(separator: ", ")
    }
}
