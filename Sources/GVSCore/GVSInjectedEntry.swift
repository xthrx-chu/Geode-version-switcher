#if canImport(UIKit) && canImport(ObjectiveC)
import UIKit
import ObjectiveC.runtime

private final class GVSGeodeRuntimeBridge: GVSNativeRuntimeBridge, @unchecked Sendable {
    private let host: NSObject

    init?() {
        guard let type = NSClassFromString("GVSGeodeHostRuntime") as? NSObject.Type else { return nil }
        host = type.init()
    }

    @MainActor
    func documentsDirectoryURL() -> URL? {
        object("documentsDirectoryURL") as? URL
    }

    @MainActor
    func saveDirectoryURL() -> URL? {
        object("saveDirectoryURL") as? URL
    }

    @MainActor
    func isRuntimeAvailableNow() -> Bool {
        number("isRuntimeAvailable")?.boolValue ?? false
    }

    func isRuntimeAvailable() async -> Bool {
        await MainActor.run { isRuntimeAvailableNow() }
    }

    func selectPreinstalledGame(bundleIdentifier: String, version: String, installationID: UUID) async throws {
        let folderName = GVSApplicationStore.applicationDirectoryName(version: version, installationID: installationID)
        let outcome = await withCheckedContinuation { (continuation: CheckedContinuation<(Bool, String?), Never>) in
            let selector = NSSelectorFromString("prepareVersion:completion:")
            guard let method = class_getInstanceMethod(type(of: host), selector) else {
                continuation.resume(returning: (false, "The Geode preparation method is unavailable."))
                return
            }
            typealias Completion = @convention(block) (Bool, NSString?) -> Void
            typealias PrepareFunction = @convention(c) (AnyObject, Selector, NSString, Completion) -> Void
            let function = unsafeBitCast(method_getImplementation(method), to: PrepareFunction.self)
            function(host, selector, folderName as NSString) { success, message in
                continuation.resume(returning: (success, message as String?))
            }
        }
        guard outcome.0 else {
            throw GVSAdapterError.hostRuntimeError(outcome.1 ?? "The Geode launcher could not prepare this version.")
        }
    }

    func launchSelectedGame() async throws {
        let result = await MainActor.run {
            number("launchSelectedGame")?.boolValue ?? false
        }
        guard result else {
            let message = await MainActor.run { object("lastErrorMessage") as? String }
            throw GVSAdapterError.hostRuntimeError(message ?? "The Geode launcher rejected the launch request.")
        }
    }

    @MainActor
    private func object(_ selectorName: String, argument: AnyObject? = nil) -> AnyObject? {
        let selector = NSSelectorFromString(selectorName)
        let result = argument == nil
            ? host.perform(selector)
            : host.perform(selector, with: argument)
        return result?.takeUnretainedValue()
    }

    @MainActor
    private func number(_ selectorName: String, argument: AnyObject? = nil) -> NSNumber? {
        object(selectorName, argument: argument) as? NSNumber
    }
}

@objc(GVSInjectedEntry)
@MainActor
public final class GVSInjectedEntry: NSObject {
    @objc(presentFrom:)
    public static func present(from host: UIViewController) {
        guard let runtime = GVSGeodeRuntimeBridge(),
              let documentsURL = runtime.documentsDirectoryURL() else {
            showError(from: host, message: "The Geode launcher runtime is unavailable.")
            return
        }

        do {
            let supportBase = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
            let supportURL = supportBase.appendingPathComponent("GeodeVersionSwitcher", isDirectory: true)
            let manager = try GVSVersionManager(rootURL: supportURL)
            let applicationStore = GVSApplicationStore(geodeDirectoryURL: documentsURL)
            let adapter = GVSNativeTweakLaunchAdapter(bridge: runtime, applicationStore: applicationStore)
            let runtimeAvailable = runtime.isRuntimeAvailableNow()
            let launchHandler: GVSVersionManagerViewController.LaunchHandler? = runtimeAvailable
                ? { installation in
                    let sourceIPA = try await manager.sourceIPA(for: installation.id)
                    try await adapter.prepareAndLaunch(installation, sourceIPA: sourceIPA)
                }
                : nil
            let saveDirectoryURL = runtime.saveDirectoryURL()
            let saveSwapper = saveDirectoryURL == nil ? nil : GVSSaveSwapper(rootURL: supportURL)
            let controller = GVSVersionManagerViewController(
                manager: manager,
                launchHandler: launchHandler,
                applicationStore: applicationStore,
                saveSwapper: saveSwapper,
                saveDirectoryURL: saveDirectoryURL
            )
            host.present(UINavigationController(rootViewController: controller), animated: true)
        } catch {
            showError(from: host, message: error.localizedDescription)
        }
    }

    private static func showError(from host: UIViewController, message: String) {
        let alert = UIAlertController(title: "Geode Version Switcher", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        host.present(alert, animated: true)
    }
}
#endif