import SwiftUI

/// Edytor shaderów na żywo: kod po lewej, podgląd po prawej, kompilacja po każdej zmianie (z opóźnieniem).
struct ShaderEditorView: View {
    @Environment(AppController.self) private var controller
    @State private var selectedID: String?
    @State private var name = String(localized: "Mój shader")
    @State private var code = UserShader.template
    @State private var compiledSource: String?
    @State private var error: String?
    @State private var compileTask: Task<Void, Never>?
    @State private var savedMessage: String?
    @State private var confirmDelete = false

    private var settings: GlowSettings { controller.store.settings }

    var body: some View {
        HSplitView {
            sidebar
                .frame(minWidth: 180, idealWidth: 200, maxWidth: 260)
            VStack(spacing: 0) {
                toolbar
                HSplitView {
                    VStack(alignment: .leading, spacing: 0) {
                        TextEditor(text: $code)
                            .font(.system(size: 12, design: .monospaced))
                            .scrollContentBackground(.hidden)
                            .background(Theme.Colors.surface)
                            .autocorrectionDisabled()
                        errorBar
                    }
                    .frame(minWidth: 360)
                    preview
                        .frame(minWidth: 320)
                }
            }
        }
        .frame(minWidth: 980, minHeight: 600)
        .background(Theme.Colors.background)
        .onAppear {
            if let id = settings.customShaderID, let shader = controller.shaders.shader(id: id) { open(shader) } else { scheduleCompile(immediately: true) }
        }
        .onChange(of: code) { _, _ in scheduleCompile() }
        .alert("Usunąć shader?", isPresented: $confirmDelete) {
            Button("Usuń", role: .destructive) { deleteSelected() }
            Button("Anuluj", role: .cancel) {}
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Moje shadery").font(.headline).foregroundStyle(Theme.Colors.textPrimary)
            List(selection: Binding(get: { selectedID }, set: { id in
                if let shader = controller.shaders.shader(id: id) { open(shader) }
            })) {
                ForEach(controller.shaders.shaders) { shader in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(shader.name)
                        if let author = shader.author {
                            Text(author).font(.caption).foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    .tag(shader.id)
                }
            }
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            Button {
                selectedID = nil
                name = String(localized: "Mój shader")
                code = UserShader.template
            } label: {
                Label("Nowy shader", systemImage: "plus")
            }
        }
        .padding(Theme.Spacing.m)
        .background(Theme.Colors.surface)
    }

    private var toolbar: some View {
        HStack(spacing: Theme.Spacing.m) {
            TextField("Nazwa", text: $name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)
            Spacer()
            if let savedMessage {
                Text(savedMessage).font(.caption).foregroundStyle(.green)
            }
            if selectedID != nil {
                Button(role: .destructive) { confirmDelete = true } label: { Label("Usuń", systemImage: "trash") }
            }
            Button {
                save(setAsWallpaper: false)
            } label: {
                Label("Zapisz", systemImage: "square.and.arrow.down")
            }
            .keyboardShortcut("s")
            Button {
                save(setAsWallpaper: true)
            } label: {
                Label("Ustaw jako tapetę", systemImage: "sparkles.rectangle.stack")
            }
            .buttonStyle(.borderedProminent)
            .disabled(error != nil)
        }
        .padding(Theme.Spacing.m)
    }

    private var errorBar: some View {
        Group {
            if let error {
                ScrollView {
                    Text(error)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(maxHeight: 120)
            } else {
                Label("Kompiluje się", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(Theme.Spacing.s)
        .background(Theme.Colors.elevated)
    }

    private var preview: some View {
        ZStack {
            if let compiledSource {
                NebulaMetalView(fragment: UserShader.entryPoint, source: compiledSource, palette: settings.wallpaperPalette,
                                speed: settings.speed, density: settings.density, frameRate: 30, isPaused: false)
                    .id(compiledSource.hashValue)
            } else {
                Color.black
            }
        }
        .overlay(alignment: .bottomLeading) {
            Text("Podgląd na żywo · paleta i prędkość z ustawień")
                .font(.caption)
                .padding(6)
                .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
                .padding(8)
        }
    }

    // MARK: Akcje

    private func open(_ shader: UserShader) {
        selectedID = shader.id
        name = shader.name
        code = shader.code
        savedMessage = nil
        scheduleCompile(immediately: true)
    }

    private func scheduleCompile(immediately: Bool = false) {
        compileTask?.cancel()
        let source = NebulaShader.customSource(code)
        compileTask = Task {
            if !immediately { try? await Task.sleep(for: .milliseconds(500)) }
            guard !Task.isCancelled else { return }
            let result = await Task.detached { NebulaRenderer.compileError(source: source, fragment: UserShader.entryPoint) }.value
            guard !Task.isCancelled else { return }
            error = result.map(Self.cleanError)
            if result == nil { compiledSource = source }
        }
    }

    /// Komunikat kompilatora bez długiej ścieżki „program_source:” i z numerami linii kodu użytkownika.
    static func cleanError(_ message: String) -> String {
        let preludeLines = NebulaShader.prelude.components(separatedBy: "\n").count
        return message.components(separatedBy: "\n").map { line -> String in
            guard let range = line.range(of: #"program_source:(\d+):(\d+)"#, options: .regularExpression) else { return line }
            let parts = line[range].split(separator: ":")
            let lineNumber = (Int(parts[1]) ?? 0) - preludeLines
            return String(localized: "Linia \(lineNumber):") + line[range.upperBound...]
        }
        .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        .joined(separator: "\n")
    }

    private func save(setAsWallpaper: Bool) {
        let id = selectedID ?? "user-" + UUID().uuidString.prefix(8).lowercased()
        let existing = controller.shaders.shader(id: id)
        let shader = UserShader(id: id, name: name.isEmpty ? String(localized: "Mój shader") : name,
                                author: existing?.author, code: code, fromGallery: existing?.fromGallery ?? false)
        guard controller.shaders.save(shader) else { savedMessage = controller.shaders.lastError; return }
        selectedID = id
        savedMessage = String(localized: "Zapisano")
        if setAsWallpaper {
            controller.store.settings.customShaderID = id
            controller.store.settings.wallpaperStyle = .customShader
            controller.store.settings.wallpaperEnabled = true
        }
        controller.shadersChanged()
    }

    private func deleteSelected() {
        guard let shader = controller.shaders.shader(id: selectedID) else { return }
        controller.shaders.delete(shader)
        if controller.store.settings.customShaderID == shader.id {
            controller.store.settings.customShaderID = nil
            if controller.store.settings.wallpaperStyle == .customShader { controller.store.settings.wallpaperStyle = .nebula }
        }
        selectedID = nil
        code = UserShader.template
        controller.shadersChanged()
    }
}
