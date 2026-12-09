#if canImport(UIKit)
import UIKit

/// Optional Save Swapper screen. It is separate from version selection and
/// requires an explicit enable toggle plus a confirmation for every activation.
@MainActor
public final class GVSSaveSwapperViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let swapper: GVSSaveSwapper
    private let saveDirectoryURL: URL
    private let tableView = UITableView(frame: .zero, style: .insetGrouped)
    private let enableSwitch = UISwitch()
    private let statusLabel = UILabel()
    private var profiles: [GVSSaveProfile] = []

    public init(swapper: GVSSaveSwapper, saveDirectoryURL: URL) {
        self.swapper = swapper
        self.saveDirectoryURL = saveDirectoryURL
        super.init(nibName: nil, bundle: nil)
        title = "Save Swapper"
    }

    required init?(coder: NSCoder) {
        fatalError("Use init(swapper:saveDirectoryURL:) with a save directory URL owned by the host.")
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Create Profile", style: .done, target: self, action: #selector(createProfile))
        enableSwitch.addTarget(self, action: #selector(toggleEnabled), for: .valueChanged)
        let headerTitle = UILabel()
        headerTitle.text = "Enable save swapping (off by default)"
        headerTitle.numberOfLines = 2
        let header = UIStackView(arrangedSubviews: [headerTitle, enableSwitch])
        header.axis = .horizontal
        header.alignment = .center
        header.distribution = .equalSpacing
        header.isLayoutMarginsRelativeArrangement = true
        header.layoutMargins = UIEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
        statusLabel.numberOfLines = 0
        statusLabel.font = .preferredFont(forTextStyle: .footnote)
        statusLabel.textColor = .secondaryLabel
        tableView.dataSource = self
        tableView.delegate = self
        tableView.tableHeaderView = header
        header.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 56)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(statusLabel)
        view.addSubview(tableView)
        NSLayoutConstraint.activate([
            statusLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            statusLabel.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            statusLabel.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            tableView.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 4),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        reload()
    }

    private func reload() {
        Task {
            do {
                let settings = try swapper.settings()
                profiles = try swapper.profiles()
                enableSwitch.isOn = settings.isEnabled
                statusLabel.text = settings.isEnabled
                    ? "Enabled. Close Geometry Dash before creating or switching profiles. Only the two save files are replaced; unrelated files are preserved and the current saves are backed up."
                    : "Disabled. Game-version switching never changes saves. Enable this separate feature to use save profiles."
                tableView.reloadData()
            } catch { statusLabel.text = error.localizedDescription }
        }
    }

    @objc private func toggleEnabled() {
        do { try swapper.setEnabled(enableSwitch.isOn); reload() }
        catch { enableSwitch.isOn.toggle(); statusLabel.text = error.localizedDescription }
    }

    @objc private func createProfile() {
        let alert = UIAlertController(title: "Create Save Profile", message: "Close Geometry Dash first. Copies only CCGameManager.dat and CCLocalLevels.dat into a new profile. Other files remain untouched.", preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "Profile name"; $0.autocapitalizationType = .words }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Create", style: .default) { [weak self, weak alert] _ in
            guard let self, let name = alert?.textFields?.first?.text else { return }
            do {
                _ = try self.swapper.createProfile(named: name, copyingCurrentSaveFrom: self.saveDirectoryURL)
                self.reload()
            } catch { self.statusLabel.text = error.localizedDescription }
        })
        present(alert, animated: true)
    }

    public func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { profiles.count }

    public func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let profile = profiles[indexPath.row]
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        cell.textLabel?.text = profile.name
        cell.detailTextLabel?.text = "Created \(DateFormatter.localizedString(from: profile.createdAt, dateStyle: .medium, timeStyle: .short))"
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    public func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let profile = profiles[indexPath.row]
        let alert = UIAlertController(
            title: "Switch Save Profile?",
            message: "Close Geometry Dash first. This replaces only CCGameManager.dat and CCLocalLevels.dat with “\(profile.name)”. Both current save files are backed up first. Other files and the selected game version remain unchanged.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Back Up and Switch", style: .destructive) { [weak self] _ in
            guard let self else { return }
            do {
                try self.swapper.activateProfile(profile.id, at: self.saveDirectoryURL)
                self.statusLabel.text = "Save profile “\(profile.name)” activated. A backup of the previous save was created."
            } catch { self.statusLabel.text = error.localizedDescription }
        })
        present(alert, animated: true)
        tableView.deselectRow(at: indexPath, animated: true)
    }
}
#endif
