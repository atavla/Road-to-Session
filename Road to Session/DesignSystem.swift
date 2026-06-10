import SwiftUI

enum AppTheme {
    static let background = Color(red: 0.105, green: 0.137, blue: 0.19)
    static let surface = Color(red: 0.18, green: 0.22, blue: 0.29)
    static let field = Color(red: 0.12, green: 0.19, blue: 0.31)
    static let yellow = Color(red: 1, green: 0.81, blue: 0.25)
    static let green = Color(red: 0.30, green: 0.84, blue: 0.34)
    static let red = Color(red: 1, green: 0.34, blue: 0.37)
    static let secondary = Color(red: 0.70, green: 0.74, blue: 0.81)
}

struct AppCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(20)
            .background(AppTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.2), radius: 10, y: 8)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .background(AppTheme.yellow.opacity(configuration.isPressed ? 0.75 : 1))
            .clipShape(Capsule())
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .background(Color.black.opacity(configuration.isPressed ? 0.4 : 0.25))
            .overlay(Capsule().stroke(.white.opacity(0.12)))
            .clipShape(Capsule())
    }
}

struct ScreenTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.largeTitle.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

struct LabeledField<Content: View>: View {
    let title: String
    var icon: String?
    var iconColor: Color = AppTheme.yellow
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let icon {
                    Image(systemName: icon).foregroundStyle(iconColor)
                }
                Text(title).font(.subheadline.weight(.medium))
            }
            content
                .padding(.horizontal, 14)
                .frame(minHeight: 46)
                .background(AppTheme.field)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }
}

struct LabeledControl<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.medium))
            content
                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        }
    }
}

extension View {
    func appScreen() -> some View {
        foregroundStyle(.white)
            .background(AppTheme.background.ignoresSafeArea())
    }

    func keyboardDismissToolbar() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil,
                        from: nil,
                        for: nil
                    )
                }
            }
        }
    }

    func appModalPresentation() -> some View {
        presentationDetents([.large])
            .presentationDragIndicator(.hidden)
            .presentationBackground(AppTheme.background)
    }
}

extension Double {
    var usd: String {
        let amount = abs(self).formatted(
            .number
                .locale(Locale(identifier: "en_US"))
                .grouping(.automatic)
                .precision(.fractionLength(0...2))
        )
        return self < 0 ? "-$\(amount)" : "$\(amount)"
    }
}

enum AvatarPhotoStore {
    private static var directory: URL? {
        let fileManager = FileManager.default
        guard let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        let directory = base.appendingPathComponent("ProfilePhotos", isDirectory: true)
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    static func save(_ data: Data, replacing oldFilename: String?) throws -> String {
        guard let directory else {
            throw CocoaError(.fileNoSuchFile)
        }
        if let oldFilename {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(oldFilename))
        }
        let filename = "avatar-\(UUID().uuidString).jpg"
        try data.write(to: directory.appendingPathComponent(filename), options: .atomic)
        return filename
    }

    static func image(filename: String?) -> UIImage? {
        guard let filename, let directory else { return nil }
        return UIImage(contentsOfFile: directory.appendingPathComponent(filename).path)
    }

    static func remove(filename: String?) {
        guard let filename, let directory else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(filename))
    }
}

struct ProfileAvatarView: View {
    let profile: Profile
    var size: CGFloat = 82

    var body: some View {
        ZStack {
            Circle().fill(AppTheme.yellow.opacity(0.12))
            if let image = AvatarPhotoStore.image(filename: profile.avatarPhotoFilename) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Text(profile.avatar).font(.system(size: size * 0.46))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(AppTheme.yellow, lineWidth: 4))
        .accessibilityLabel(profile.avatarPhotoFilename == nil ? "Default car avatar" : "Profile photo")
    }
}
