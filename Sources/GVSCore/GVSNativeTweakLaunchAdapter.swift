import Foundation
import ObjectiveC.runtime

public struct GVSNativeTweakLaunchAdapter: GVSLaunchAdapter {
    public let identifier = "native-tweak"
    private let bridge: any GVSNativeRuntimeBridge

    public init(bridge: any GVSNativeRuntimeBridge) {
        self.bridge = bridge
    }

    public func prepareAndLaunch(_ installation: GVSInstallation, sourceIPA: URL) async throws {
        guard installation.bundleIdentifier == "com.robtop.geometryjump" else {
            throw GVSAdapterError.unsupportedBundleIdentifier(installation.bundleIdentifier)
        }
        guard await bridge.isRuntimeAvailable() else {
            throw GVSAdapterError.nativeRuntimeUnavailable
        }
        try await bridge.selectPreinstalledGame(
            bundleIdentifier: installation.bundleIdentifier,
            version: installation.gameVersion
        )
        try await bridge.launchSelectedGame()
    }
}

public enum GVSGeodeLauncherError: Error, LocalizedError {
    case unsupportedHost
    case hostAPIUnavailable(String)
    case invalidApplicationsDirectory
    case invalidStagedApplication
    case signingFailed(String)
    case launchRejected

    public var errorDescription: String? {
        switch self {
        case .unsupportedHost:
            return "This standalone tweak requires the sandboxed Geode LiveContainer host."
        case .hostAPIUnavailable(let name):
            return "The Geode launcher host API is unavailable: \(name)."
        case .invalidApplicationsDirectory:
            return "The host did not provide a writable Applications directory."
        case .invalidStagedApplication:
            return "The staged application does not match the selected Geometry Dash version."
        case .signingFailed(let reason):
            return "The host could not prepare or sign the selected app: \(reason)"
        case .launchRejected:
            return "The Geode launcher rejected the selected version launch request."
        }
    }
}

public protocol GVSGeodeLauncherBridge: Sendable {
    func applicationsDirectoryURL() async throws -> URL
    func saveDirectoryURL() async throws -> URL?
    func prepareApplication(at appURL: URL, installation: GVSInstallation) async throws
    func launchApplication(at appURL: URL) async throws
}

public struct GVSGeodeLauncherAdapter: GVSLaunchAdapter {
    public let identifier = "geode-livecontainer-standalone"
    private let bridge: any GVSGeodeLauncherBridge

    public init(bridge: any GVSGeodeLauncherBridge) {
        self.bridge = bridge
    }

    public func prepareAndLaunch(_ installation: GVSInstallation, sourceIPA: URL) async throws {
        guard installation.bundleIdentifier == "com.robtop.geometryjump" else {
            throw GVSAdapterError.unsupportedBundleIdentifier(installation.bundleIdentifier)
        }

        let applicationsURL = try await bridge.applicationsDirectoryURL()
        let store = GVSApplicationStore(geodeDirectoryURL: applicationsURL.deletingLastPathComponent())
        let appURL = store.applicationURL(version: installation.gameVersion, installationID: installation.id)

        if !FileManager.default.fileExists(atPath: appURL.path) {
            _ = try store.stageApplication(
                from: sourceIPA,
                version: installation.gameVersion,
                installationID: installation.id
            )
        }

        try Self.validateStagedApplication(at: appURL, installation: installation)
        try await bridge.prepareApplication(at: appURL, installation: installation)
        try await bridge.launchApplication(at: appURL)
    }

    private static func validateStagedApplication(at url: URL, installation: GVSInstallation) throws {
        guard let data = try? Data(contentsOf: url.appendingPathComponent("Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              info["CFBundleIdentifier"] as? String == installation.bundleIdentifier,
              info["CFBundleShortVersionString"] as? String == installation.gameVersion else {
            throw GVSGeodeLauncherError.invalidStagedApplication
        }
    }
}

public struct GVSGeodeLauncherRuntimeBridge: GVSGeodeLauncherBridge, Sendable {
    public init() {}

    public static var isSupportedHost: Bool {
        guard let utils = NSClassFromString("Utils"),
              let path = NSClassFromString("LCPath"),
              let launcher = NSClassFromString("LCUtils"),
              NSClassFromString("LCSharedUtils") != nil else {
            return false
        }
        return classBool(utils, selectorName: "isSandboxed")
            && classMethodExists(path, selectorName: "bundlePath")
            && classMethodExists(path, selectorName: "dataPath")
            && classMethodExists(launcher, selectorName: "launchToGuestApp")
    }

    public func applicationsDirectoryURL() async throws -> URL {
        try await MainActor.run {
            guard Self.isSupportedHost else { throw GVSGeodeLauncherError.unsupportedHost }
            guard let value = Self.classObject("LCPath", selectorName: "bundlePath"),
                  let url = value as? URL ?? (value as? NSURL).map({ $0 as URL }) else {
                throw GVSGeodeLauncherError.invalidApplicationsDirectory
            }
            var isDirectory: ObjCBool = false
            guard url.isFileURL,
                  FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                throw GVSGeodeLauncherError.invalidApplicationsDirectory
            }
            return url
        }
    }

    public func saveDirectoryURL() async throws -> URL? {
        try await MainActor.run {
            guard Self.isSupportedHost,
                  let value = Self.classObject("LCPath", selectorName: "dataPath"),
                  let url = value as? URL ?? (value as? NSURL).map({ $0 as URL }) else {
                return nil
            }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory),
                  isDirectory.boolValue else {
                return nil
            }
            return url
        }
    }

    public func prepareApplication(at appURL: URL, installation: GVSInstallation) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            Task { @MainActor in
                do {
                    guard Self.isSupportedHost else { throw GVSGeodeLauncherError.unsupportedHost }
                    guard let appInfoClass = NSClassFromString("LCAppInfo"),
                          let appInfo = Self.makeAppInfo(appInfoClass, path: appURL.path) else {
                        throw GVSGeodeLauncherError.hostAPIUnavailable("LCAppInfo.initWithBundlePath:")
                    }

                    guard let prefs = Self.hostPreferences() else {
                        throw GVSGeodeLauncherError.hostAPIUnavailable("Utils.getPrefs")
                    }
                    let sharedUUID = prefs.string(forKey: "GVS_SHARED_GEODE_DATA_UUID") ?? UUID().uuidString.lowercased()
                    prefs.set(sharedUUID, forKey: "GVS_SHARED_GEODE_DATA_UUID")
                    appInfo.setValue(appURL.lastPathComponent, forKey: "relativeBundlePath")
                    appInfo.setValue(sharedUUID, forKey: "dataUUID")
                    appInfo.perform(NSSelectorFromString("save"))

                    let selector = NSSelectorFromString("patchExecAndSignIfNeedWithCompletionHandler:progressHandler:forceSign:blockMainThread:")
                    guard let method = class_getInstanceMethod(appInfoClass, selector) else {
                        throw GVSGeodeLauncherError.hostAPIUnavailable("LCAppInfo.patchExecAndSignIfNeedWithCompletionHandler:")
                    }
                    typealias Completion = @convention(block) (Bool, NSString?) -> Void
                    typealias ProgressHandler = @convention(block) (Progress?) -> Void
                    typealias PatchFunction = @convention(c) (AnyObject, Selector, AnyObject, AnyObject, Int8, Int8) -> Void
                    let completion: Completion = { success, message in
                        if success {
                            continuation.resume(returning: ())
                        } else {
                            continuation.resume(throwing: GVSGeodeLauncherError.signingFailed(message as String? ?? "Unknown signing error"))
                        }
                    }
                    let progress: ProgressHandler = { _ in }
                    let function = unsafeBitCast(method_getImplementation(method), to: PatchFunction.self)
                    function(appInfo, selector, completion as AnyObject, progress as AnyObject, 0, 1)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    public func launchApplication(at appURL: URL) async throws {
        try await MainActor.run {
            guard Self.isSupportedHost, let prefs = Self.hostPreferences() else {
                throw GVSGeodeLauncherError.unsupportedHost
            }
            prefs.set(appURL.lastPathComponent, forKey: "selected")
            prefs.set("GeometryDash", forKey: "selectedContainer")
            prefs.set(false, forKey: "safemode")

            guard let launcherClass = NSClassFromString("LCUtils") else {
                throw GVSGeodeLauncherError.hostAPIUnavailable("LCUtils")
            }
            let selector = NSSelectorFromString("launchToGuestApp")
            guard let method = class_getClassMethod(launcherClass, selector) else {
                throw GVSGeodeLauncherError.hostAPIUnavailable("LCUtils.launchToGuestApp")
            }
            typealias LaunchFunction = @convention(c) (AnyObject, Selector) -> Int8
            let function = unsafeBitCast(method_getImplementation(method), to: LaunchFunction.self)
            guard function(launcherClass as AnyObject, selector) != 0 else {
                throw GVSGeodeLauncherError.launchRejected
            }
        }
    }

    @MainActor
    private static func makeAppInfo(_ type: AnyClass, path: String) -> NSObject? {
        let selector = NSSelectorFromString("initWithBundlePath:")
        guard let method = class_getInstanceMethod(type, selector) else { return nil }
        let allocated = class_createInstance(type, 0) as AnyObject
        typealias Initializer = @convention(c) (AnyObject, Selector, NSString) -> Unmanaged<AnyObject>?
        let initializer = unsafeBitCast(method_getImplementation(method), to: Initializer.self)
        return initializer(allocated, selector, path as NSString)?.takeRetainedValue() as? NSObject
    }

    private static func classMethodExists(_ type: AnyClass, selectorName: String) -> Bool {
        class_getClassMethod(type, NSSelectorFromString(selectorName)) != nil
    }

    private static func classBool(_ type: AnyClass, selectorName: String) -> Bool {
        let selector = NSSelectorFromString(selectorName)
        guard let method = class_getClassMethod(type, selector) else { return false }
        typealias BooleanFunction = @convention(c) (AnyObject, Selector) -> Int8
        let function = unsafeBitCast(method_getImplementation(method), to: BooleanFunction.self)
        return function(type as AnyObject, selector) != 0
    }

    @MainActor
    private static func classObject(_ className: String, selectorName: String) -> AnyObject? {
        guard let type = NSClassFromString(className) else { return nil }
        let selector = NSSelectorFromString(selectorName)
        guard let method = class_getClassMethod(type, selector) else { return nil }
        typealias ObjectFunction = @convention(c) (AnyObject, Selector) -> Unmanaged<AnyObject>?
        let function = unsafeBitCast(method_getImplementation(method), to: ObjectFunction.self)
        return function(type as AnyObject, selector)?.takeUnretainedValue()
    }

    @MainActor
    private static func hostPreferences() -> UserDefaults? {
        classObject("Utils", selectorName: "getPrefs") as? UserDefaults
    }
}

#if canImport(UIKit)
import UIKit

private var gvsLauncherTargetKey: UInt8 = 0

@MainActor
private final class GVSLauncherButtonTarget: NSObject {
    weak var presenter: UIViewController?

    init(presenter: UIViewController) {
        self.presenter = presenter
    }

    @objc func openVersions() {
        guard let presenter else { return }
        do {
            let manager = try GVSVersionManager()
            let bridge = GVSGeodeLauncherRuntimeBridge()
            Task { @MainActor in
                do {
                    let applicationsURL = try await bridge.applicationsDirectoryURL()
                    let store = GVSApplicationStore(geodeDirectoryURL: applicationsURL.deletingLastPathComponent())
                    let adapter = GVSGeodeLauncherAdapter(bridge: bridge)
                    let saveDirectory = try await bridge.saveDirectoryURL()
                    let saveSwapper = GVSSaveSwapper(rootURL: manager.rootURL)
                    let screen = GVSVersionManagerViewController(
                        manager: manager,
                        launchHandler: { installation in
                            let ipaURL = try await manager.sourceIPA(for: installation.id)
                            try await adapter.prepareAndLaunch(installation, sourceIPA: ipaURL)
                        },
                        applicationStore: store,
                        saveSwapper: saveDirectory == nil ? nil : saveSwapper,
                        saveDirectoryURL: saveDirectory
                    )
                    presenter.present(UINavigationController(rootViewController: screen), animated: true)
                } catch {
                    Self.showError(error, from: presenter)
                }
            }
        } catch {
            Self.showError(error, from: presenter)
        }
    }

    private static func showError(_ error: Error, from presenter: UIViewController) {
        let alert = UIAlertController(title: "Geode Version Switcher", message: error.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        presenter.present(alert, animated: true)
    }
}

@MainActor
private enum GVSStandaloneBootstrap {
    private static var installed = false

    static func install() {
        guard !installed, GVSGeodeLauncherRuntimeBridge.isSupportedHost,
              let rootClass = NSClassFromString("RootViewController") else {
            return
        }
        installed = true
        let selector = NSSelectorFromString("viewDidLoad")
        var methodCount: UInt32 = 0
        guard let methods = class_copyMethodList(rootClass, &methodCount) else { return }
        defer { free(methods) }
        var ownMethod: Method?
        for index in 0..<Int(methodCount) where method_getName(methods[index]) == selector {
            ownMethod = methods[index]
            break
        }
        guard let method = ownMethod else { return }
        let original = method_getImplementation(method)
        let block: @convention(block) (AnyObject) -> Void = { instance in
            typealias ViewDidLoad = @convention(c) (AnyObject, Selector) -> Void
            unsafeBitCast(original, to: ViewDidLoad.self)(instance, selector)
            DispatchQueue.main.async {
                guard let controller = instance as? UIViewController else { return }
                attachButton(to: controller)
            }
        }
        method_setImplementation(method, imp_implementationWithBlock(block))
        attachExistingRootControllers()
    }

    private static func attachExistingRootControllers() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if let root = window.rootViewController,
                   NSStringFromClass(type(of: root)).contains("RootViewController") {
                    attachButton(to: root)
                }
            }
        }
    }

    private static func attachButton(to controller: UIViewController) {
        guard objc_getAssociatedObject(controller, &gvsLauncherTargetKey) == nil else { return }
        let target = GVSLauncherButtonTarget(presenter: controller)
        let button = UIButton(type: .system)
        var configuration = UIButton.Configuration.filled()
        configuration.title = "GD Versions"
        configuration.image = UIImage(systemName: "square.stack.3d.up")
        configuration.cornerStyle = .capsule
        button.configuration = configuration
        button.accessibilityIdentifier = "gvs.version-switcher"
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(target, action: #selector(GVSLauncherButtonTarget.openVersions), for: .touchUpInside)
        controller.view.addSubview(button)
        NSLayoutConstraint.activate([
            button.trailingAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            button.bottomAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
        ])
        objc_setAssociatedObject(controller, &gvsLauncherTargetKey, target, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }
}

@_cdecl("GVSInstallStandaloneTweak")
public func GVSInstallStandaloneTweak() {
    DispatchQueue.main.async {
        GVSStandaloneBootstrap.install()
    }
}
#endif
