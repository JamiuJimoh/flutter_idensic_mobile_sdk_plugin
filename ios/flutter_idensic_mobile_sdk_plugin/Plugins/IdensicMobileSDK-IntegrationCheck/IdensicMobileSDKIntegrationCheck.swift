import Foundation
import PackagePlugin

/// With CocoaPods, IDENSIC_WITH_<MODULE> in the app's Podfile added an SDK module. Swift Package Manager does not
/// read the Podfile, so an app moved to it would silently lose those modules: report the packages to add instead.
@main
struct IdensicMobileSDKIntegrationCheck: BuildToolPlugin {

    static let modulePackages = [
        "EID": "flutter_idensic_mobile_sdk_eid",
        "FISHERMAN": "flutter_idensic_mobile_sdk_fisherman",
        "MRTDREADER": "flutter_idensic_mobile_sdk_nfc",
        "VIDEOIDENT": "flutter_idensic_mobile_sdk_videoident",
    ]

    static let compatModules: Set = ["MRTDREADER", "VIDEOIDENT"]

    static let migrationGuide = "https://docs.sumsub.com/docs/flutter-plugin-modules-migration"

    func createBuildCommands(context: PluginContext, target: Target) throws -> [Command] {
        
        guard let app = appRoot(above: context.package.directory.string),
              let podfile = try? String(contentsOf: app.appendingPathComponent("ios/Podfile"), encoding: .utf8)
        else {
            return []
        }

        let compat = Self.modulePackages.filter { module, _ in
            Self.compatModules.contains(module) && Self.enables(podfile, "IDENSIC_WITH_\(module)_COMPAT")
        }

        if !compat.isEmpty {
            Diagnostics.error("""
                ios/Podfile enables \(Self.flags(compat, suffix: "_COMPAT")), the compat variants that only CocoaPods \
                provides, but the app builds with Swift Package Manager, which does not read the Podfile. \
                To keep them, build the app with CocoaPods: set enable-swift-package-manager: false under flutter: config: \
                in pubspec.yaml. To move to the current variants, run: flutter pub add \
                \(compat.values.sorted().joined(separator: " ")) and remove the IDENSIC_WITH_* lines from ios/Podfile. \
                See \(Self.migrationGuide)
                """
            )
        }
        
        let enabled = Self.modulePackages.filter { module, _ in
            compat[module] == nil && Self.enables(podfile, "IDENSIC_WITH_\(module)")
        }
        
        guard !enabled.isEmpty, let packages = resolvedPackages(app: app) else {
            return []
        }
        
        let missing = enabled.filter { !packages.contains($0.value) }
        
        if !missing.isEmpty {
            Diagnostics.error("""
                ios/Podfile enables \(Self.flags(missing)), but with Swift Package \
                Manager the Podfile no longer adds SDK modules, and the app would be built without them. \
                Run: flutter pub add \(missing.values.sorted().joined(separator: " ")) \
                and remove the IDENSIC_WITH_* lines from ios/Podfile. \
                See \(Self.migrationGuide)
                """
            )
        }
        
        return []
    }

    static func enables(_ podfile: String, _ flag: String) -> Bool {
        podfile.range(of: #"(?m)^\s*ENV\[['"]\#(flag)['"]\]\s*="#, options: .regularExpression) != nil
    }

    static func flags(_ modules: [String: String], suffix: String = "") -> String {
        modules.keys.sorted().map { "IDENSIC_WITH_\($0)\(suffix)" }.joined(separator: ", ")
    }

    private func resolvedPackages(app: URL) -> Set<String>? {
        guard let data = try? Data(contentsOf: app.appendingPathComponent(".dart_tool/package_config.json")),
              let config = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let packages = config["packages"] as? [[String: Any]]
        else {
            return nil
        }
        
        return Set(packages.compactMap { $0["name"] as? String })
    }

    /// The package directory is Flutter's symlink to the plugin inside the app, also in Xcode.app, so the app is above
    /// it. A plugin has a pubspec and ios/ too, but never an Xcode project there.
    private func appRoot(above start: String) -> URL? {
        let fileManager = FileManager.default
        var dir = URL(fileURLWithPath: start).standardizedFileURL
        
        while dir.path != "/" {
            let ios = dir.appendingPathComponent("ios")
        
            if fileManager.fileExists(atPath: dir.appendingPathComponent("pubspec.yaml").path),
               let entries = try? fileManager.contentsOfDirectory(atPath: ios.path),
               entries.contains(where: { $0.hasSuffix(".xcodeproj") }) {
               
                return dir
            }
        
            dir = dir.deletingLastPathComponent()
        }
        
        return nil
    }

}
