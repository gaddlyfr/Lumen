import Foundation

struct WallpaperLibrary {
    let directory: URL

    init(directory: URL = URL.applicationSupportDirectory.appending(path: "Lumen/Media")) {
        self.directory = directory
    }

    var files: [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: keys,
                                                               options: .skipsHiddenFiles)) ?? []
        return urls.filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    func importMedia(_ source: URL) async throws -> URL {
        let manager = FileManager.default
        if source.deletingLastPathComponent().standardizedFileURL == directory.standardizedFileURL {
            guard try await VideoWallpaperView.canPlay(source) else { throw LibraryError.invalidMedia }
            return source
        }
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let staged = directory.appending(path: ".\(UUID().uuidString)").appendingPathExtension(source.pathExtension)
        defer { try? manager.removeItem(at: staged) }
        try manager.copyItem(at: source, to: staged)
        guard try await VideoWallpaperView.canPlay(staged) else { throw LibraryError.invalidMedia }

        let name = source.deletingPathExtension().lastPathComponent
        for number in 1...999 {
            let suffix = number == 1 ? "" : " (\(number))"
            let target = directory.appending(path: name + suffix).appendingPathExtension(source.pathExtension)
            do {
                try manager.moveItem(at: staged, to: target)
                return target
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
                continue
            }
        }
        throw CocoaError(.fileWriteFileExists)
    }

    static func readProfile(_ url: URL) throws -> WallpaperProfile {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let data = try handle.read(upToCount: 65_537), data.count <= 65_536 else {
            throw LibraryError.invalidProfile
        }
        var profile = try JSONDecoder().decode(WallpaperProfile.self, from: data)
        guard profile.isPortable else { throw LibraryError.invalidProfile }
        profile.id = UUID()
        return profile
    }

    enum LibraryError: LocalizedError {
        case invalidMedia, invalidProfile

        var errorDescription: String? {
            switch self {
            case .invalidMedia: String(localized: "Wybierz działające wideo lub plik GIF.")
            case .invalidProfile: String(localized: "Plik nie zawiera prawidłowego profilu Lumena.")
            }
        }
    }
}
