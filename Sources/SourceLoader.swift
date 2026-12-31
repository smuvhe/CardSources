import Foundation
import SwiftUI

/// Loads and decodes AltStore / SideStore source JSON (same format the
/// built-in source manager understands).
enum SourceLoader {
    static func load(from url: URL) async throws -> (SourceFeed, Data) {
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 20
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(domain: "CardSources", code: http.statusCode, userInfo: [
                NSLocalizedDescriptionKey: "HTTP \(http.statusCode)"
            ])
        }
        return (try decode(from: data, baseURL: url), data)
    }

    static func decode(from data: Data, baseURL: URL) throws -> SourceFeed {
        let response: SourceResponse
        do {
            response = try JSONDecoder().decode(SourceResponse.self, from: data)
        } catch {
            throw NSError(domain: "CardSources", code: 1, userInfo: [
                NSLocalizedDescriptionKey: L10n.t("源文件不是有效的 JSON 格式", "Not a valid source JSON file")
            ])
        }
        guard let name = response.name?.nilIfEmpty else {
            throw NSError(domain: "CardSources", code: 2, userInfo: [
                NSLocalizedDescriptionKey: L10n.t("源文件缺少 name 字段", "Source file is missing the name field")
            ])
        }
        let apps = (response.apps ?? []).compactMap { item -> SourceApp? in
            buildApp(from: item, baseURL: baseURL, fallbackTint: response.tintColor)
        }
        return SourceFeed(
            name: name,
            identifier: response.identifier,
            subtitle: response.subtitle,
            details: response.description,
            iconURL: resolve(response.iconURL, baseURL: baseURL),
            headerURL: resolve(response.headerURL, baseURL: baseURL),
            tintColor: color(from: response.tintColor),
            website: resolve(response.website, baseURL: baseURL),
            apps: apps
        )
    }

    // MARK: - Building

    private static func buildApp(from item: AppResponse, baseURL: URL, fallbackTint: String?) -> SourceApp? {
        guard let name = item.name?.nilIfEmpty, let bundleIdentifier = item.bundleIdentifier?.nilIfEmpty else {
            return nil
        }
        let versions = (item.versions ?? []).compactMap { entry -> SourceVersion? in
            guard let version = entry.version?.nilIfEmpty,
                  let downloadURL = resolve(entry.downloadURL, baseURL: baseURL) else { return nil }
            return SourceVersion(
                version: version,
                buildVersion: entry.buildNumber,
                releaseDate: SourceFormat.parseDate(entry.date),
                localizedDescription: entry.localizedDescription,
                downloadURL: downloadURL,
                size: entry.size
            )
        }
        var latest = versions.first
        if latest == nil,
           let version = item.version?.nilIfEmpty,
           let downloadURL = resolve(item.downloadURL, baseURL: baseURL) {
            latest = SourceVersion(
                version: version,
                buildVersion: nil,
                releaseDate: SourceFormat.parseDate(item.versionDate),
                localizedDescription: item.versionDescription ?? item.localizedDescription,
                downloadURL: downloadURL,
                size: item.size
            )
        }
        return SourceApp(
            name: name,
            bundleIdentifier: bundleIdentifier,
            developerName: item.developerName,
            subtitle: item.subtitle,
            details: item.localizedDescription ?? item.versionDescription,
            iconURL: resolve(item.iconURL, baseURL: baseURL),
            tintColor: color(from: item.tintColor ?? fallbackTint),
            screenshots: (item.screenshotURLs ?? []).compactMap { resolve($0, baseURL: baseURL) },
            versions: versions,
            latestVersion: latest,
            isBeta: item.beta ?? false
        )
    }

    private static func resolve(_ string: String?, baseURL: URL) -> URL? {
        guard let string = string?.nilIfEmpty else { return nil }
        if let absolute = URL(string: string), absolute.scheme != nil {
            return absolute
        }
        return URL(string: string, relativeTo: baseURL)?.absoluteURL
    }

    private static func color(from hex: String?) -> Color? {
        guard let hex = hex?.nilIfEmpty else { return nil }
        return Color(hexString: hex)
    }

    // MARK: - Raw JSON

    private struct SourceResponse: Decodable {
        let name: String?
        let identifier: String?
        let subtitle: String?
        let description: String?
        let iconURL: String?
        let headerURL: String?
        let tintColor: String?
        let website: String?
        let apps: [AppResponse]?
    }

    private struct AppResponse: Decodable {
        let beta: Bool?
        let name: String?
        let bundleIdentifier: String?
        let developerName: String?
        let subtitle: String?
        let localizedDescription: String?
        let version: String?
        let versionDate: String?
        let versionDescription: String?
        let downloadURL: String?
        let size: Int64?
        let iconURL: String?
        let tintColor: String?
        let screenshotURLs: [String]?
        let versions: [VersionResponse]?
    }

    private struct VersionResponse: Decodable {
        let version: String?
        let buildNumber: String?
        let date: String?
        let localizedDescription: String?
        let downloadURL: String?
        let size: Int64?
    }
}
