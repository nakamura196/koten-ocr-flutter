import Flutter
import UIKit
#if canImport(FoundationModels)
import FoundationModels
#endif

/// MethodChannel plugin to expose Apple Foundation Models to Flutter.
class LocalAIPlugin: NSObject, FlutterPlugin {
    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.nakamura196.kotenocr/local_ai",
            binaryMessenger: registrar.messenger()
        )
        let instance = LocalAIPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "isAvailable":
            result(isLocalAIAvailable())
        case "translate":
            guard let args = call.arguments as? [String: Any],
                  let text = args["text"] as? String,
                  let systemPrompt = args["systemPrompt"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing text or systemPrompt", details: nil))
                return
            }
            Task {
                do {
                    let translated = try await translateWithLocalAI(text: text, systemPrompt: systemPrompt)
                    DispatchQueue.main.async {
                        result(translated)
                    }
                } catch {
                    DispatchQueue.main.async {
                        result(FlutterError(code: "LOCAL_AI_ERROR", message: error.localizedDescription, details: nil))
                    }
                }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func isLocalAIAvailable() -> Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26, *) {
            return SystemLanguageModel.default.availability == .available
        }
        #endif
        return false
    }

    private func translateWithLocalAI(text: String, systemPrompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26, *) {
            let model = SystemLanguageModel.default
            guard model.availability == .available else {
                throw NSError(domain: "LocalAI", code: -1, userInfo: [NSLocalizedDescriptionKey: "Local AI is not available on this device."])
            }
            let session = LanguageModelSession(instructions: systemPrompt)
            let response = try await session.respond(to: text)
            return response.content
        }
        #endif
        throw NSError(domain: "LocalAI", code: -2, userInfo: [NSLocalizedDescriptionKey: "Local AI requires iOS 26 or later."])
    }
}
