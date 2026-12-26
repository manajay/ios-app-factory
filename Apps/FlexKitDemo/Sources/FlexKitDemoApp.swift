import SwiftUI
import FlexRuntime
import FlexBridge

@main
struct FlexKitDemoApp: App {
    @StateObject private var appState = AppState()

    init() {
        // Initialize FlexRuntime
        FlexRuntime.shared.start()

        // Register all bridges
        do {
            let registry = FlexBridgeRegistry(runtime: FlexRuntime.shared)
            try registry.registerAll()
            AppState.shared.registry = registry
        } catch {
            print("Failed to register bridges: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(appState)
        }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            ContentView()
                .tabItem {
                    Label("Runtime", systemImage: "play.circle")
                }

            AgentIDEView()
                .tabItem {
                    Label("AgentIDE", systemImage: "wand.and.stars")
                }
        }
    }
}

class AppState: ObservableObject {
    static let shared = AppState()
    var registry: FlexBridgeRegistry?
}

struct ContentView: View {
    @State private var code = """
    // Try some JavaScript!
    var result = 1 + 1;
    FlexKit.System.log('Result: ' + result);
    result;
    """
    @State private var result = ""
    @State private var isExecuting = false

    var body: some View {
        NavigationView {
            VStack(spacing: 16) {
                // Code editor
                VStack(alignment: .leading, spacing: 8) {
                    Text("JavaScript Code")
                        .font(.headline)

                    TextEditor(text: $code)
                        .font(.system(.body, design: .monospaced))
                        .frame(minHeight: 200)
                        .padding(8)
                        .background(Color(.systemGray6))
                        .cornerRadius(8)
                }

                // Execute button
                Button(action: executeCode) {
                    HStack {
                        if isExecuting {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle())
                        }
                        Text(isExecuting ? "Executing..." : "Execute")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(isExecuting ? Color.gray : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(isExecuting)

                // Result display
                VStack(alignment: .leading, spacing: 8) {
                    Text("Result")
                        .font(.headline)

                    ScrollView {
                        Text(result.isEmpty ? "No result yet" : result)
                            .font(.system(.body, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(Color(.systemGray6))
                            .cornerRadius(8)
                    }
                    .frame(minHeight: 100)
                }

                // Quick examples
                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Examples")
                        .font(.headline)

                    HStack(spacing: 8) {
                        ExampleButton(title: "Math") {
                            code = "Math.sqrt(144)"
                        }
                        ExampleButton(title: "Log") {
                            code = "FlexKit.System.log('Hello from JS!')"
                        }
                        ExampleButton(title: "Device") {
                            code = "JSON.stringify(FlexKit.System.getDeviceInfo(), null, 2)"
                        }
                    }
                }

                Spacer()
            }
            .padding()
            .navigationTitle("FlexKit Demo")
        }
    }

    private func executeCode() {
        isExecuting = true
        result = ""

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let value = try FlexRuntime.shared.evaluate(script: code)

                DispatchQueue.main.async {
                    if value.isUndefined {
                        result = "undefined"
                    } else if value.isNull {
                        result = "null"
                    } else if value.isString {
                        result = value.toString()
                    } else if value.isNumber {
                        result = String(value.toDouble())
                    } else if value.isObject {
                        if let dict = value.toSwiftDictionary() {
                            if let data = try? JSONSerialization.data(withJSONObject: dict, options: .prettyPrinted),
                               let json = String(data: data, encoding: .utf8) {
                                result = json
                            } else {
                                result = String(describing: dict)
                            }
                        } else {
                            result = value.toString()
                        }
                    } else {
                        result = value.toString()
                    }
                    isExecuting = false
                }
            } catch {
                DispatchQueue.main.async {
                    result = "Error: \(error.localizedDescription)"
                    isExecuting = false
                }
            }
        }
    }
}

struct ExampleButton: View {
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
                .cornerRadius(6)
        }
    }
}

#Preview {
    ContentView()
}
