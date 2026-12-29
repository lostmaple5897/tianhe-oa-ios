import UIKit

final class NotificationsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let onOpenURL: (String) -> Void
    private var items: [[String: Any]] = []
    private let tableView = UITableView()
    private let emptyLabel = UILabel()

    init(onOpenURL: @escaping (String) -> Void) {
        self.onOpenURL = onOpenURL
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "提醒历史"
        view.backgroundColor = UIColor(hex: 0xF3F6FB)
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "返回", style: .plain,
                                                           target: self, action: #selector(back))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "清空", style: .plain,
                                                            target: self, action: #selector(clear))
        tableView.dataSource = self
        tableView.delegate = self
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "notify")
        tableView.backgroundColor = .clear
        tableView.tableFooterView = UIView()
        view.addSubview(tableView)
        tableView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        emptyLabel.text = "暂无提醒记录"
        emptyLabel.textColor = UIColor(hex: 0x71839B)
        emptyLabel.font = .systemFont(ofSize: 14)
        emptyLabel.textAlignment = .center
        view.addSubview(emptyLabel)
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
        load()
    }

    @objc private func back() { dismiss(animated: true) }

    @objc private func clear() {
        Prefs.shared.clearHistory()
        NotifyService.shared.clearApprovalNotifications()
        load()
    }

    private func load() {
        items = Array(Prefs.shared.history.reversed())
        emptyLabel.isHidden = !items.isEmpty
        tableView.reloadData()
    }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { items.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "notify", for: indexPath)
        let item = items[indexPath.row]
        let from = OAUtils.str(item, "from")
        let time = OAUtils.str(item, "time")
        let shortTime = time.count > 16 ? String(time.prefix(16)) : time
        cell.textLabel?.text = OAUtils.str(item, "title")
        cell.textLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        cell.textLabel?.textColor = UIColor(hex: 0x1B2A41)
        cell.detailTextLabel?.text = (from.isEmpty ? "新待办审批" : "来自 " + from)
            + (shortTime.isEmpty ? "" : " · " + shortTime)
        cell.detailTextLabel?.font = .systemFont(ofSize: 12)
        cell.detailTextLabel?.textColor = UIColor(hex: 0x71839B)
        cell.backgroundColor = .white
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let url = OAUtils.str(items[indexPath.row], "url")
        if !url.isEmpty {
            dismiss(animated: true) { [weak self] in self?.onOpenURL(url) }
        }
    }
}
