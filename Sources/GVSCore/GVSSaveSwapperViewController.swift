#if canImport(UIKit)
import UIKit
import UniformTypeIdentifiers

@MainActor
public final class GVSSaveSwapperViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIDocumentPickerDelegate {
    private let swapper: GVSSaveSwapper
    private let saveDirectoryURL: URL?
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let statusLabel = UILabel()
    private var profiles: [GVSSaveProfile] = []
    private var backups: [GVSSaveBackup] = []
    private var isEnabled = false

    public init(swapper: GVSSaveSwapper, saveDirectoryURL: URL?) {
        self.swapper = swapper
        self.saveDirectoryURL = saveDirectoryURL
        super.init(nibName: nil, bundle: nil)
        title = "Geode Save Switcher"
    }

    required init?(coder: NSCoder) {
        fatalError("Use init(swapper:saveDirectoryURL:) with the host save directory.")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Add", style: .done, target: self, action: #selector(addAction))
        statusLabel.numberOfLines = 0
        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            statusLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 6),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        reload()
    }

    private func reload() {
        do {
            let settings = try swapper.settings()
            isEnabled = settings.isEnabled
            profiles = try swapper.profiles()
            backups = try swapper.backups()
            let locationStatus = saveDirectoryURL == nil
                ? " Geometry Dash save files were not detected. Close the game, launch it once, and reopen this screen."
                : ""
            statusLabel.text = (isEnabled
                ? "Enabled. Close Geometry Dash before switching or restoring saves. Each operation backs up the current save first."
                : "Disabled. Enable Save Switcher to activate profiles or restore backups. Version switching never changes save data.") + locationStatus
            tableView.reloadData()
        } catch { statusLabel.text = error.localizedDescription }
    }

    @objc private func addAction() {
        let alert = UIAlertController(title: "Save Switcher", message: nil, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: "Create Profile from Current Save", style: .default) { [weak self] _ in self?.createProfile() })
        alert.addAction(UIAlertAction(title: "Import Profile (.zip)", style: .default) { [weak self] _ in self?.importProfile() })
        alert.addAction(UIAlertAction(title: "Back Up Current Save", style: .default) { [weak self] _ in self?.createBackup() })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        if let popover = alert.popoverPresentationController { popover.barButtonItem = navigationItem.rightBarButtonItem }
        present(alert, animated: true)
    }

    public func numberOfSections(in tableView: UITableView) -> Int { 3 }

    public func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        ["Save Switcher", "Save Profiles", "Backups"][section]
    }

    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return 1
        case 1: return profiles.isEmpty ? 1 : profiles.count
        case 2: return backups.isEmpty ? 1 : backups.count
        default: return 0
        }
    }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        switch indexPath.section {
        case 0:
            cell.textLabel?.text = "Enable Save Switcher"
            cell.detailTextLabel?.text = "Independent from game-version selection"
            let toggle = UISwitch()
            toggle.isOn = isEnabled
            toggle.addTarget(self, action: #selector(toggleEnabled(_:)), for: .valueChanged)
            cell.accessoryView = toggle
        case 1 where profiles.isEmpty:
            cell.textLabel?.text = "No save profiles"
            cell.detailTextLabel?.text = "Create one from the current Geometry Dash save."
            cell.selectionStyle = .none
        case 1:
            let profile = profiles[indexPath.row]
            cell.textLabel?.text = profile.name
            cell.detailTextLabel?.text = "Created \(DateFormatter.localizedString(from: profile.createdAt, dateStyle: .medium, timeStyle: .short))"
            cell.accessoryType = (try? swapper.settings().activeProfileID) == profile.id ? .checkmark : .disclosureIndicator
        case 2 where backups.isEmpty:
            cell.textLabel?.text = "No backups yet"
            cell.detailTextLabel?.text = "Backups are created automatically before every switch."
            cell.selectionStyle = .none
        case 2:
            let backup = backups[indexPath.row]
            cell.textLabel?.text = DateFormatter.localizedString(from: backup.createdAt, dateStyle: .medium, timeStyle: .short)
            cell.detailTextLabel?.text = "Restore the two Geometry Dash save files"
            cell.accessoryType = .disclosureIndicator
        default: break
        }
        return cell
    }

    @objc private func toggleEnabled(_ sender: UISwitch) {
        do { try swapper.setEnabled(sender.isOn); reload() }
        catch { sender.setOn(!sender.isOn, animated: true); showError(error) }
    }

    private func createProfile() {
        guard let saveDirectoryURL else { showMessage("Save files not detected", message: "Launch Geometry Dash once so both save files are created, then reopen Save Switcher."); return }
        let alert = UIAlertController(title: "Create Save Profile", message: "Copies only CCGameManager.dat and CCLocalLevels.dat. Close Geometry Dash first.", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Profile name"; $0.autocapitalizationType = .words }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Create", style: .default) { [weak self, weak alert] _ in
            guard let self, let name = alert?.textFields?.first?.text else { return }
            do { _ = try self.swapper.createProfile(named: name, copyingCurrentSaveFrom: saveDirectoryURL); self.reload() }
            catch { self.showError(error) }
        })
        present(alert, animated: true)
    }

    private func importProfile() {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.zip], asCopy: true)
        picker.delegate = self
        picker.allowsMultipleSelection = false
        present(picker, animated: true)
    }

    public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let alert = UIAlertController(title: "Import Save Profile", message: "Choose a name for this profile.", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Profile name"; $0.text = url.deletingPathExtension().lastPathComponent }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Import", style: .default) { [weak self, weak alert] _ in
            guard let self, let name = alert?.textFields?.first?.text else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do { _ = try self.swapper.importProfile(from: url, named: name); self.reload() }
            catch { self.showError(error) }
        })
        present(alert, animated: true)
    }

    private func createBackup() {
        guard let saveDirectoryURL else { showMessage("Save files not detected", message: "Launch Geometry Dash once so both save files are created, then reopen Save Switcher."); return }
        do { _ = try swapper.createBackup(from: saveDirectoryURL); reload() }
        catch { showError(error) }
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1, !profiles.isEmpty {
            guard let saveDirectoryURL else { showMessage("Save files not detected", message: "Launch Geometry Dash once so both save files are created, then reopen Save Switcher."); return }
            let profile = profiles[indexPath.row]
            let alert = UIAlertController(title: "Switch to \(profile.name)?", message: "Close Geometry Dash first. The current save is backed up, then only CCGameManager.dat and CCLocalLevels.dat are replaced. The selected game version and unrelated files are unchanged.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            alert.addAction(UIAlertAction(title: "Back Up and Switch", style: .destructive) { [weak self] _ in
                guard let self else { return }
                do { try self.swapper.activateProfile(profile.id, at: saveDirectoryURL); self.reload() }
                catch { self.showError(error) }
            })
            present(alert, animated: true)
        } else if indexPath.section == 2, !backups.isEmpty {
            guard let saveDirectoryURL else { showMessage("Save files not detected", message: "Launch Geometry Dash once so both save files are created, then reopen Save Switcher."); return }
            let backup = backups[indexPath.row]
            let alert = UIAlertController(title: "Restore Backup?", message: "The current save will first be backed up. Only the two Geometry Dash save files will be replaced.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
            alert.addAction(UIAlertAction(title: "Back Up and Restore", style: .destructive) { [weak self] _ in
                guard let self else { return }
                do { try self.swapper.restoreBackup(backup.id, at: saveDirectoryURL); self.reload() }
                catch { self.showError(error) }
            })
            present(alert, animated: true)
        }
    }

    public func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        guard indexPath.section == 1, !profiles.isEmpty else { return nil }
        let profile = profiles[indexPath.row]
        let rename = UIContextualAction(style: .normal, title: "Rename") { [weak self] _, _, completion in
            guard let self else { completion(false); return }
            self.rename(profile, completion: completion)
        }
        let export = UIContextualAction(style: .normal, title: "Export") { [weak self] _, _, completion in
            guard let self else { completion(false); return }
            do {
                let url = FileManager.default.temporaryDirectory.appendingPathComponent("GVS-\(profile.id.uuidString)-\(UUID().uuidString).zip")
                try self.swapper.exportProfile(profile.id, to: url)
                let share = UIActivityViewController(activityItems: [url], applicationActivities: nil)
                if let popover = share.popoverPresentationController { popover.barButtonItem = self.navigationItem.rightBarButtonItem }
                self.present(share, animated: true)
                completion(true)
            } catch { self.showError(error); completion(false) }
        }
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            guard let self else { completion(false); return }
            let alert = UIAlertController(title: "Delete \(profile.name)?", message: "This permanently removes this saved profile. It does not change the current Geometry Dash save.", preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completion(false) })
            alert.addAction(UIAlertAction(title: "Delete Profile", style: .destructive) { _ in
                do { try self.swapper.deleteProfile(profile.id); self.reload(); completion(true) }
                catch { self.showError(error); completion(false) }
            })
            self.present(alert, animated: true)
        }
        return UISwipeActionsConfiguration(actions: [delete, export, rename])
    }

    private func rename(_ profile: GVSSaveProfile, completion: @escaping (Bool) -> Void) {
        let alert = UIAlertController(title: "Rename Profile", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.text = profile.name }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel) { _ in completion(false) })
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            guard let self, let name = alert?.textFields?.first?.text else { completion(false); return }
            do { try self.swapper.renameProfile(profile.id, to: name); self.reload(); completion(true) }
            catch { self.showError(error); completion(false) }
        })
        present(alert, animated: true)
    }

    private func showError(_ error: Error) {
        showMessage("Save Switcher", message: error.localizedDescription)
    }

    private func showMessage(_ title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
#endif
