import Foundation
import SwiftUI
import UIKit

// MARK: - Models

struct SourceVersion: Identifiable, Hashable {
    let id = UUID()
    let version: String
    let buildVersion: String?
    let releaseDate: Date?
    let localizedDescription: String?
    let downloadURL: URL
    let size: Int64?

    var versionLabel: String {
        if let buildVersion, !buildVersion.isEmpty, buildVersion != version {
            return "\(version) (\(buildVersion))"
        }
        return version
    }

    var dateLabel: String? {
        releaseDate.map { SourceFormat.date.string(from: $0) }
    }

    var sizeLabel: String? {
        guard let size, size > 0 else { return nil }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }
}

struct SourceApp: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let bundleIdentifier: String
    let developerName: String?
    let subtitle: String?
    let details: String?
    let iconURL: URL?
    let tintColor: Color?
    let screenshots: [URL]
    let versions: [SourceVersion]
    let latestVersion: SourceVersion?
    let isBeta: Bool

    var latestDate: Date? {
        latestVersion?.releaseDate ?? versions.compactMap { $0.releaseDate }.max()
    }

    var versionLine: String {
        guard let latestVersion else { return bundleIdentifier }
        return "v\(latestVersion.versionLabel) · \(bundleIdentifier)"
    }

    var subline: String? {
        if let subtitle = subtitle?.nilIfEmpty { return subtitle }
        if let developerName = developerName?.nilIfEmpty { return developerName }
        return nil
    }

    var primaryDownloadURL: URL? {
        latestVersion?.downloadURL ?? versions.first?.downloadURL
    }
}

/// An app together with the source it came from, used by the aggregate views.
struct SourcedApp: Identifiable, Hashable {
    let app: SourceApp
    let sourceURL: URL
    let sourceName: String
    let sourceTint: Color?

    var id: String { sourceURL.absoluteString + "|" + app.id.uuidString }
}

/// What the app detail sheet needs to render.
struct AppSelection: Identifiable, Hashable {
    let app: SourceApp
    let sourceTint: Color?
    var id: String { app.id.uuidString }
}

struct SourceFeed: Hashable {
    let name: String
    let identifier: String?
    let subtitle: String?
    let details: String?
    let iconURL: URL?
    let headerURL: URL?
    let tintColor: Color?
    let website: URL?
    let apps: [SourceApp]
}

// MARK: - Formatting

enum SourceFormat {
    static let date: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static let relative: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    static func relativeString(for date: Date?) -> String? {
        guard let date else { return nil }
        return relative.localizedString(for: date, relativeTo: Date())
    }

    static func parseDate(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        if let isoDate = iso.date(from: value) {
            return isoDate
        }
        let posix = DateFormatter()
        posix.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd'T'HH:mm:ssXXXXX", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"] {
            posix.dateFormat = format
            if let shortDate = posix.date(from: value) {
                return shortDate
            }
        }
        return nil
    }
}

// MARK: - Color helpers

extension Color {
    init?(hexString: String) {
        var cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        cleaned = cleaned.replacingOccurrences(of: "#", with: "")
        if cleaned.count == 3 {
            cleaned = cleaned.map { "\($0)\($0)" }.joined()
        }
        if cleaned.count == 6 {
            cleaned.append("FF")
        }
        guard cleaned.count == 8, let value = UInt64(cleaned, radix: 16) else {
            return nil
        }
        let red = Double((value & 0xFF00_0000) >> 24) / 255.0
        let green = Double((value & 0x00FF_0000) >> 16) / 255.0
        let blue = Double((value & 0x0000_FF00) >> 8) / 255.0
        let alpha = Double(value & 0x0000_00FF) / 255.0
        self = Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }

    /// Text colour with good contrast on top of `self.opacity(0.45)` over the
    /// system background. Mirrors the tinted-card look of the old Apps banners.
    func readableTextColor() -> Color {
        let traits = UITraitCollection.current
        var bgR: CGFloat = 1, bgG: CGFloat = 1, bgB: CGFloat = 1, bgA: CGFloat = 1
        UIColor.systemBackground.resolvedColor(with: traits)
            .getRed(&bgR, green: &bgG, blue: &bgB, alpha: &bgA)

        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 1
        if !UIColor(self).resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a) {
            // Dynamic / pattern colours (e.g. .accentColor): fall back to label.
            return Color(uiColor: .label)
        }
        r = 0.5 * r + 0.5 * bgR
        g = 0.5 * g + 0.5 * bgG
        b = 0.5 * b + 0.5 * bgB
        let brightness = 0.2126 * r + 0.7152 * g + 0.0722 * b
        let offset: CGFloat = brightness < 0.5 ? 0.4 : -0.4
        return Color(red: Double(min(max(r + offset, 0), 1)),
                     green: Double(min(max(g + offset, 0), 1)),
                     blue: Double(min(max(b + offset, 0), 1)))
    }
}
