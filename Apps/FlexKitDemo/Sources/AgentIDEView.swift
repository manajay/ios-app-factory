import SwiftUI
import AgentRuntime
import CodeWorkspace
import PreviewEngine

#if canImport(UIKit)
import UIKit
#endif

/// The main AgentIDE view for AI-powered development.
struct AgentIDEView: View {
    @StateObject private var viewModel = AgentIDEViewModel()

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                // Requirement input
                requirementInputSection

                // Agent progress
                if viewModel.isProcessing {
                    progressSection
                }

                // Preview area
                previewSection

                // Feedback buttons
                if viewModel.hasResult {
                    feedbackSection
                }

                Spacer()
            }
            .padding()
            .navigationTitle("AgentIDE")
            .alert("Error", isPresented: $viewModel.showError) {
                Button("OK") { viewModel.showError = false }
            } message: {
                Text(viewModel.errorMessage)
            }
        }
    }

    private var requirementInputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What would you like to build?")
                .font(.headline)

            TextEditor(text: $viewModel.requirement)
                .font(.body)
                .frame(minHeight: 80)
                .padding(8)
                .background(Color(.systemGray6))
                .cornerRadius(8)

            HStack {
                // Quick examples
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ExampleChip(title: "Weather Widget") {
                            viewModel.requirement = "Create a weather widget showing temperature and weather icon"
                        }
                        ExampleChip(title: "User Card") {
                            viewModel.requirement = "Create a user profile card with avatar, name, and bio"
                        }
                        ExampleChip(title: "Login Form") {
                            viewModel.requirement = "Create a login form with email and password fields"
                        }
                    }
                }
            }

            Button(action: { Task { await viewModel.startDevelopment() } }) {
                HStack {
                    if viewModel.isProcessing {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle())
                    }
                    Text(viewModel.isProcessing ? "Processing..." : "Start Development")
                        .fontWeight(.semibold)
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(viewModel.isProcessing || viewModel.requirement.isEmpty ? Color.gray : Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
            .disabled(viewModel.isProcessing || viewModel.requirement.isEmpty)
        }
    }

    private var progressSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Agent Progress")
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(viewModel.progressSteps.indices, id: \.self) { index in
                    HStack {
                        Image(systemName: viewModel.progressSteps[index].completed ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(viewModel.progressSteps[index].completed ? .green : .gray)
                        Text(viewModel.progressSteps[index].title)
                            .foregroundColor(viewModel.progressSteps[index].completed ? .primary : .secondary)
                    }
                }
            }
            .padding()
            .background(Color(.systemGray6))
            .cornerRadius(8)
        }
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Preview")
                .font(.headline)

            Group {
                if let config = viewModel.previewConfig {
                    PreviewContainer(config: config)
                        .frame(minHeight: 200)
                } else {
                    VStack {
                        Image(systemName: "rectangle.dashed")
                            .font(.largeTitle)
                            .foregroundColor(.gray)
                        Text("Preview will appear here")
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                }
            }
            .background(Color(.systemGray6))
            .cornerRadius(8)
        }
    }

    private var feedbackSection: some View {
        HStack(spacing: 16) {
            Button(action: { viewModel.satisfied() }) {
                HStack {
                    Image(systemName: "hand.thumbsup.fill")
                    Text("Looks Good!")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.green)
                .foregroundColor(.white)
                .cornerRadius(10)
            }

            Button(action: { viewModel.requestChanges() }) {
                HStack {
                    Image(systemName: "pencil")
                    Text("Need Changes")
                }
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.orange)
                .foregroundColor(.white)
                .cornerRadius(10)
            }
        }
    }
}

/// View model for the AgentIDE.
class AgentIDEViewModel: ObservableObject {
    @Published var requirement: String = ""
    @Published var isProcessing: Bool = false
    @Published var progressSteps: [ProgressStep] = []
    @Published var previewConfig: ComponentConfig?
    @Published var hasResult: Bool = false
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""

    private let agentRuntime = AgentRuntime.shared
    private var workspace: CodeWorkspace?

    struct ProgressStep: Identifiable {
        let id = UUID()
        let title: String
        var completed: Bool
    }

    init() {
        // Configure with a placeholder API key for demo
        // In production, this would come from user settings
        agentRuntime.configure(apiKey: "demo-key")
    }

    func startDevelopment() async {
        isProcessing = true
        hasResult = false
        previewConfig = nil

        progressSteps = [
            ProgressStep(title: "Understanding requirement...", completed: false),
            ProgressStep(title: "Generating component...", completed: false),
            ProgressStep(title: "Executing code...", completed: false),
            ProgressStep(title: "Rendering preview...", completed: false)
        ]

        do {
            // Step 1: Understand requirement
            let requirementObj = try await agentRuntime.understandRequirement(requirement)
            await MainActor.run {
                progressSteps[0].completed = true
            }

            // Step 2: Generate code
            let generatedCode = try await agentRuntime.generateCode(requirement: requirementObj)
            await MainActor.run {
                progressSteps[1].completed = true
            }

            // Step 3: Execute code
            let result = try await agentRuntime.executeCode(generatedCode)
            await MainActor.run {
                progressSteps[2].completed = true
            }

            guard result.success else {
                throw AgentRuntimeError.executionError(result.errorMessage ?? "Unknown error")
            }

            // Step 4: Render preview
            if let config = ComponentConfig(from: generatedCode.componentConfig.mapValues { $0.value }) {
                await MainActor.run {
                    previewConfig = config
                    progressSteps[3].completed = true
                    hasResult = true
                    isProcessing = false
                }
            } else {
                throw AgentRuntimeError.parseError("Failed to parse component config")
            }

        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
                showError = true
                isProcessing = false
            }
        }
    }

    func satisfied() {
        // Save to workspace
        hasResult = false
        requirement = ""
        previewConfig = nil
    }

    func requestChanges() {
        // Allow user to modify requirement
        hasResult = false
    }
}

/// Container for rendering preview components.
struct PreviewContainer: View {
    let config: ComponentConfig

    var body: some View {
        #if canImport(UIKit)
        UIViewRepresentableWrapper(config: config)
        #else
        Text("Preview not available on this platform")
            .foregroundColor(.secondary)
        #endif
    }
}

#if canImport(UIKit)
/// Wrapper for UIKit views in SwiftUI.
struct UIViewRepresentableWrapper: UIViewRepresentable {
    let config: ComponentConfig

    func makeUIView(context: Context) -> UIView {
        let engine = PreviewEngine.shared
        do {
            return try engine.render(component: config)
        } catch {
            let label = UILabel()
            label.text = "Render error: \(error.localizedDescription)"
            label.textColor = .red
            return label
        }
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        let engine = PreviewEngine.shared
        try? engine.hotReload(view: uiView, component: config)
    }
}
#endif

/// A chip button for quick examples.
struct ExampleChip: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.blue.opacity(0.1))
                .foregroundColor(.blue)
                .cornerRadius(16)
        }
    }
}

#Preview {
    AgentIDEView()
}
