import Flutter
import UIKit
import IdensicMobileSDK
#if canImport(flutter_idensic_mobile_sdk_plugin_objc)
import flutter_idensic_mobile_sdk_plugin_objc
#endif


public class IdensicMobileSdkPlugin: NSObject, FlutterPlugin {

    var channel: FlutterMethodChannel
    weak var sdk: SNSMobileSDK?

    public static func register(with registrar: FlutterPluginRegistrar) {

        let channel = FlutterMethodChannel(name: "sumsub.com/flutter_idensic_mobile_sdk_plugin",
                                           binaryMessenger: registrar.messenger())

        let instance = IdensicMobileSdkPlugin(channel: channel)
        registrar.addMethodCallDelegate(instance, channel: channel)
    }

    init(channel: FlutterMethodChannel) {
        self.channel = channel
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {

        if call.method == "dismiss" {
            self.sdk?.dismiss()
            return
        }

        if call.method != "onLaunchSDK" {
            result(FlutterMethodNotImplemented)
            return
        }

        let channel = self.channel

        let args = call.arguments as? Dictionary<String, Any>
        let baseUrl = args?["apiUrl"] as? String ?? ""
        let accessToken = args?["accessToken"] as? String ?? ""
        let locale = args?["languageCode"] as? String ?? ""
        let isDebug = args?["isDebug"] as? Bool ?? false
        let isAnalyticsEnabled = args?["isAnalyticsEnabled"] as? Bool ?? true
        let hasOnStatusChanged = args?["hasOnStatusChanged"] as? Bool ?? false
        let hasOnEvent = args?["hasOnEvent"] as? Bool ?? false
        let hasOnLog = args?["hasOnLog"] as? Bool ?? false
        let applicantConf = args?["applicantConf"] as? Dictionary<String, String>
        let strings = args?["strings"] as? Dictionary<String, String>
        let settings = args?["settings"] as? Dictionary<String, Any>
        let preferredDocumentDefinitions = args?["preferredDocumentDefinitions"] as? Dictionary<String, Any>
        let autoCloseOnApprove = args?["autoCloseOnApprove"] as? TimeInterval

        let environment = !baseUrl.isEmpty ? SNSEnvironment(baseUrl) : SNSEnvironment.production;

        let sdk = SNSMobileSDK(
            accessToken: accessToken,
            environment: environment
        )

        if !locale.isEmpty {
            sdk.locale = locale
        }

        guard sdk.isReady else {
            result(sdk.pluginResult)
            return
        }

        self.sdk = sdk

        if isDebug {
            sdk.logLevel = .debug
        }

        if !isAnalyticsEnabled {
            sdk.isAnalyticsEnabled = false
        }

        if let autoCloseOnApprove = autoCloseOnApprove {
            sdk.setOnApproveDismissalTimeInterval(autoCloseOnApprove)
        }

        if let strings = strings {
            sdk.strings = strings
        }

        if let settings = settings {
            sdk.settings = settings
        }

        if let email = applicantConf?["email"] {
            sdk.initialEmail = email
        }
        if let phone = applicantConf?["phone"] {
            sdk.initialPhone = phone
        }

        if let preferredDocumentDefinitions = preferredDocumentDefinitions {
            sdk.setPreferredDocumentDefinitions(json: preferredDocumentDefinitions)
        }

        // The SDK may call back after the Flutter engine is torn down (e.g. `msdk:dismiss` fired
        // from the SDK navigation controller's dealloc), so every message to Dart goes through
        // `IdensicMobileSdkPluginChannel`, which survives an engine that is no longer running.
        sdk.tokenExpirationHandler { (onComplete) in
            IdensicMobileSdkPluginChannel.invokeMethod("onTokenExpiration", arguments: nil, on: channel) { (newToken) in
                onComplete(newToken as? String)
            }
        }

        if hasOnStatusChanged {
            sdk.onStatusDidChange { (sdk, prevStatus) in
                IdensicMobileSdkPluginChannel.invokeMethod("onStatusChanged", arguments: [
                    sdk.description(for: sdk.status),
                    sdk.description(for: prevStatus)
                ], on: channel, result: nil)
            }
        }

        if hasOnEvent {
            sdk.onEvent { (sdk, event) in
                IdensicMobileSdkPluginChannel.invokeMethod("onEvent", arguments: [event.asDict], on: channel, result: nil)
            }
        }

       if hasOnLog {
            sdk.logHandler { (level, message) in
                guard let logLevel = level.asPluginLogLevel else {
                    return
                }

                IdensicMobileSdkPluginChannel.invokeMethod("onLog", arguments: [
                    "level": logLevel,
                    "message": message,
                ], on: channel, result: nil)
            }
        }

        sdk.onDidDismiss { (sdk) in
            IdensicMobileSdkPluginChannel.reply(result, with: sdk.pluginResult)
        }

        if let theme = args?["theme"] as? [String:Any] {
            sdk.theme = SNSTheme(
                fromJSON: theme,
                assetsPath: FlutterDartProject.lookupKey(forAsset: ""),
                assetNameHandler: { assetName in
                    return assetName.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
                }
            )
        }

        applyCustomizationIfAny()

        sdk.present()
    }
}

private extension SNSLogLevel {

    var asPluginLogLevel: String? {
        switch self {
        case .off:
            return nil
        case .error:
            return "Error"
        case .warning:
            return "Warning"
        case .info:
            return "Info"
        case .debug:
            return "Debug"
        case .trace:
            return "Verbose"
        @unknown default:
            return nil
        }
    }
}

extension IdensicMobileSdkPlugin {

    /**
     * Usage:
     *
     * Add a class named `IdensicMobileSDKCustomization` into the main project
     * and define a static method named `apply:` that will take an instance of `SNSMobileSDK`
     *
     * For example, in Swift:
     *
     * import IdensicMobileSDK
     *
     * class IdensicMobileSDKCustomization: NSObject {
     *   @objc static func apply(_ sdk: SNSMobileSDK) {
     *   }
     * }
     *
     */

    func applyCustomizationIfAny() {

        let className = "IdensicMobileSDKCustomization"
        let selector = Selector(("apply:"))

        var customization: AnyClass? = Bundle.main.classNamed(className)
        if customization == nil {
            if let classPrefix = Bundle.main.object(forInfoDictionaryKey: kCFBundleExecutableKey as String) {
                customization = Bundle.main.classNamed("\(classPrefix).\(className)")
            }
        }

        if let customization = customization as? NSObject.Type, customization.responds(to: selector) {
            customization.perform(selector, with: sdk)
        }
    }
}

typealias Dict = [String:Any]

extension SNSMobileSDK {

    var pluginResult: Dict {

        var result = Dict()

        result["success"] = status != .failed
        result["status"] = description(for: status)

        if (status == .failed) {
            result["errorType"] = description(for: failReason)
            result["errorMsg"] = verboseStatus
        }

        return result
    }
}

extension SNSEvent {

    var asDict: Dict {

        var result = Dict()

        result["eventType"] = description(for: eventType)
        result["payload"] = payload

        return result
    }
}
