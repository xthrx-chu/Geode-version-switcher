#if canImport(UIKit)
import UIKit
import Dispatch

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
        let success = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = self.host.perform(
                    NSSelectorFromString("prepareVersionSynchronously:"),
                    with: folderName as NSString
                )?.takeUnretainedValue() as? NSNumber
                continuation.resume(returning: result?.boolValue ?? false)
            }
        }
        guard success else {
            let message = await MainActor.run { object("lastErrorMessage") as? String }
            throw GVSAdapterError.hostRuntimeError(message ?? "The Geode launcher could not prepare this version.")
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
            let supportURL = documentsURL.appendingPathComponent("GeodeVersionSwitcher", isDirectory: true)
            let manager = try GVSVersionManager(rootURL: supportURL)
            let applicationStore = GVSApplicationStore(geodeDirectoryURL: documentsURL)
            let adapter = GVSNativeTweakLaunchAdapter(bridge: runtime, applicationStore: applicationStore)
            let runtimeAvailable = runtime.isRuntimeAvailableNow()
            let launchHandler: GVSVersionManagerViewController.LaunchHandler?
            if runtimeAvailable {
                launchHandler = { (installation: GVSInstallation) async throws -> Void in
                    let sourceIPA = try await manager.sourceIPA(for: installation.id)
                    try await adapter.prepareAndLaunch(installation, sourceIPA: sourceIPA)
                }
            } else {
                launchHandler = nil
            }
            let controller = GVSVersionManagerViewController(
                manager: manager,
                launchHandler: launchHandler,
                applicationStore: applicationStore
            )
            host.present(UINavigationController(rootViewController: controller), animated: true)
        } catch {
            showError(from: host, message: error.localizedDescription)
        }
    }

    @objc(presentSaveSwitcherFrom:)
    public static func presentSaveSwitcher(from host: UIViewController) {
        guard let runtime = GVSGeodeRuntimeBridge(),
              let documentsURL = runtime.documentsDirectoryURL(),
              let saveDirectoryURL = runtime.saveDirectoryURL() else {
            showError(from: host, message: "The Geometry Dash save directory is unavailable. Both expected save files must exist before Save Switcher can open.")
            return
        }
        let supportURL = documentsURL.appendingPathComponent("GeodeVersionSwitcher", isDirectory: true)
        let swapper = GVSSaveSwapper(rootURL: supportURL)
        let controller = GVSSaveSwapperViewController(swapper: swapper, saveDirectoryURL: saveDirectoryURL)
        host.present(UINavigationController(rootViewController: controller), animated: true)
    }

    private static func showError(from host: UIViewController, message: String) {
        let alert = UIAlertController(title: "Geode Version Switcher", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        host.present(alert, animated: true)
    }
}
#endif