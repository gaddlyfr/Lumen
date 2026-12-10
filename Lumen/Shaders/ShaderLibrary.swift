import Foundation
import Observation

/// Własny shader zapisany w ~/Library/Application Support/Lumen/Shaders/<id>.json.
struct UserShader: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var name: String
    var author: String?
    var code: String
    var fromGallery = false
    var updatedAt = Date()

    /// Nazwa funkcji fragmentu, którą musi zawierać każdy własny shader.
    static let entryPoint = "lumenFragment"

    var source: String { NebulaShader.customSource(code) }

    static let template = """
    // Własny shader Lumen. Dostępne: u.size (piksele), u.time (sekundy × prędkość),
    // u.density (0…1), u.primary i u.secondary (kolory palety), hash21, valueNoise, fbm.
    fragment float4 lumenFragment(VertexOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
        float2 uv = in.position.xy / u.size;
        float t = u.time * 0.3;
        float n = fbm(uv * 3.0 + float2(t, -t * 0.5));
        float rings = 0.5 + 0.5 * sin(length(uv - 0.5) * 30.0 - u.time * 2.0);
        float3 col = mix(u.secondary.rgb, u.primary.rgb, n) * (0.3 + 0.7 * rings * n);
        return float4(col * (0.6 + u.density), 1.0);
    }
    """
}

/// Wpis w galerii stylów społeczności (plik `Gallery/index.json` w repozytorium Lumen).
struct GalleryEntry: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let author: String
    let description: String?
    let file: String
}

@Observable
@MainActor
final class ShaderLibrary {
    private(set) var shaders: [UserShader] = []
    private(set) var lastError: String?
    let directory: URL

    nonisolated static var defaultDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appending(path: "Library/Application Support")
        return base.appending(path: "Lumen/Shaders", directoryHint: .isDirectory)
    }

    init(directory: URL = ShaderLibrary.defaultDirectory) {
        self.directory = directory
        load()
    }

    func load() {
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        shaders = files.filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(UserShader.self, from: Data(contentsOf: $0)) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func shader(id: String?) -> UserShader? {
        guard let id else { return nil }
        return shaders.first { $0.id == id }
    }

    @discardableResult
    func save(_ shader: UserShader) -> Bool {
        var shader = shader
        shader.updatedAt = Date()
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(shader).write(to: fileURL(shader.id), options: .atomic)
            lastError = nil
            load()
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    func delete(_ shader: UserShader) {
        try? FileManager.default.removeItem(at: fileURL(shader.id))
        load()
    }

    private func fileURL(_ id: String) -> URL {
        // Id z galerii może zawierać dowolne znaki — w nazwie pliku zostawiamy tylko bezpieczne.
        let safe = id.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || $0 == "-" ? Character($0) : "_" }
        return directory.appending(path: String(safe) + ".json")
    }

    // MARK: Galeria

    static let galleryBase = URL(string: "https://raw.githubusercontent.com/gaddlyfr/Lumen/main/Gallery/")!

    static func fetchGallery() async throws -> [GalleryEntry] {
        var request = URLRequest(url: galleryBase.appending(path: "index.json"), timeoutInterval: 15)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode([GalleryEntry].self, from: data)
    }

    static func fetchCode(_ entry: GalleryEntry) async throws -> String {
        // Tylko pliki .metal z katalogu galerii (bez „..” i adresów zewnętrznych).
        guard entry.file.hasSuffix(".metal"), !entry.file.contains(".."), !entry.file.contains("/") else {
            throw URLError(.badURL)
        }
        let (data, response) = try await URLSession.shared.data(from: galleryBase.appending(path: entry.file))
        guard (response as? HTTPURLResponse)?.statusCode == 200, data.count < 64_000 else { throw URLError(.badServerResponse) }
        return String(decoding: data, as: UTF8.self)
    }

    /// Pobiera shader z galerii, sprawdza, czy się kompiluje, i zapisuje w bibliotece.
    func install(_ entry: GalleryEntry) async -> String? {
        do {
            let code = try await Self.fetchCode(entry)
            let shader = UserShader(id: "gallery-" + entry.id, name: entry.name, author: entry.author, code: code, fromGallery: true)
            if let error = NebulaRenderer.compileError(source: shader.source, fragment: UserShader.entryPoint) {
                return String(localized: "Shader się nie kompiluje: \(error)")
            }
            return save(shader) ? nil : lastError
        } catch {
            return String(localized: "Nie udało się pobrać shadera.")
        }
    }
}
