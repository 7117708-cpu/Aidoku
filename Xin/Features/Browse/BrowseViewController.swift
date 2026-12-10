//
//  BrowseViewController.swift
//  Aidoku (iOS)
//
//  Created by Skitty on 1/23/22.
//

import AidokuRunner
import SafariServices
import SwiftUI

class BrowseViewController: BaseTableViewController {
    let viewModel = BrowseViewModel()

    private lazy var dataSource = makeDataSource()

    private lazy var refreshControl = UIRefreshControl()
    private lazy var emptyStackView = EmptyPageStackView()

    private var hasAppliedInitialSnapshot = false

    // Yomu 风格固定顶栏：左上“编辑”药丸、右上 + / … 药丸、大标题、常驻搜索框。
    // Yomu 本页没有系统导航栏，顶栏是固定在列表上方的自定义视图。
    private let headerView = UIView()
    private let editPillButton = UIButton()
    private let actionsPillView = UIView()
    private let addButton = UIButton()
    private let actionsDividerView = UIView()
    private let moreButton = UIButton()
    private let browseTitleLabel = UILabel()
    private let searchContainerView = UIView()
    private let searchIconView = UIImageView()
    private let searchTextField = UITextField()

    override var tableViewStyle: UITableView.Style {
        .grouped
    }

    override func configure() {
        super.configure()

        title = NSLocalizedString("BROWSE")

        view.backgroundColor = YomuTheme.groupedBackgroundUIColor

        // Yomu 固定顶栏（代替系统导航栏 + 导航栏搜索框）
        configureHeader()

        // toolbar buttons
        let deleteButton = UIBarButtonItem(
            title: nil,
            style: .plain,
            target: self,
            action: #selector(deleteSelected)
        )
        deleteButton.image = UIImage(systemName: "trash")
        if #unavailable(iOS 26.0) {
            deleteButton.tintColor = .systemRed
        }
        toolbarItems = [
            deleteButton,
            UIBarButtonItem(systemItem: .flexibleSpace)
        ]

        updateNavbar()
        updateToolbar()

        // configure table view
        tableView.dataSource = dataSource
        tableView.register(
            SourceTableViewCell.self,
            forCellReuseIdentifier: String(describing: SourceTableViewCell.self)
        )
        tableView.register(
            UITableViewHeaderFooterView.self,
            forHeaderFooterViewReuseIdentifier: String(describing: UITableViewHeaderFooterView.self)
        )
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 116
        tableView.sectionFooterHeight = 8
        tableView.separatorStyle = .none
        tableView.backgroundColor = YomuTheme.groupedBackgroundUIColor
        tableView.keyboardDismissMode = .onDrag
        tableView.allowsMultipleSelectionDuringEditing = true

        refreshControl.addTarget(self, action: #selector(refreshSourceLists(_:)), for: .valueChanged)
        tableView.refreshControl = refreshControl

        // empty text
        emptyStackView.imageSystemName = "globe"
        emptyStackView.title = NSLocalizedString("BROWSE_NO_SOURCES")
        emptyStackView.text = NSLocalizedString("BROWSE_NO_SOURCES_TEXT_NEW")
        emptyStackView.buttonText = NSLocalizedString("ADDING_SOURCES_GUIDE_BUTTON")
        emptyStackView.addButtonTarget(self, action: #selector(openGuidePage))
        emptyStackView.showsButton = true
        emptyStackView.isHidden = true
        emptyStackView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyStackView)

        // load data
        Task {
            await viewModel.loadInstalledSources()
            await viewModel.loadPinnedSources()
            updateDataSource()

            Task {
                await viewModel.loadExternalSources()
                viewModel.loadUpdates()
                updateDataSource()
            }

            if viewModel.hasLegacySourceList && !AppSettings.flags.showedLegacySourceListNotice.get() {
                showLegacySourceListNotice()
                AppSettings.flags.showedLegacySourceListNotice.set(true)
            }
        }
    }

    override func constrain() {
        // 不调 super.constrain()：基类会把 tableView 钉满整个 view，
        // 而 Yomu 顶栏要固定在列表上方，所以这里把列表钉在顶栏下面。
        constrainHeader()
        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: headerView.bottomAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            emptyStackView.centerXAnchor.constraint(equalTo: tableView.centerXAnchor),
            emptyStackView.centerYAnchor.constraint(equalTo: tableView.centerYAnchor)
        ])
    }

    override func observe() {
        // source installed/imported/pinned
        addObserver(forName: .updateSourceList) { [weak self] _ in
            guard let self = self else { return }
            Task { @MainActor in
                await self.viewModel.loadInstalledSources()
                await self.viewModel.loadPinnedSources()
                self.viewModel.loadUpdates()
                if let query = self.searchTextField.text, !query.isEmpty {
                    self.viewModel.search(query: query)
                }
                self.updateDataSource()
            }
        }
        // source lists added/removed
        addObserver(forName: .updateSourceLists) { [weak self] _ in
            guard let self = self else { return }
            Task {
                await self.viewModel.loadExternalSources()
                self.viewModel.loadUpdates()
                self.updateDataSource()
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        dataSource.onReorder = { [weak self] snapshot in
            guard let self = self else { return }
            let sourceList = snapshot.itemIdentifiers(inSection: .pinned).map { $0.info.sourceId }
            AppSettings.browse.pinnedList.set(sourceList)

            if sourceList.isEmpty { self.stopEditing() }
            Task { @MainActor in
                await self.viewModel.loadInstalledSources()
                await self.viewModel.loadPinnedSources()
                self.updateDataSource()
            }
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Yomu 本页没有系统导航栏：顶栏是自定义固定视图。
        // 浏览页独占一个 NavigationController，不影响其他 tab。
        navigationController?.setNavigationBarHidden(true, animated: animated)
        navigationController?.isToolbarHidden = true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        // push 出去的页面（图源详情等）要恢复导航栏。
        navigationController?.setNavigationBarHidden(false, animated: animated)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)

        // fix refresh control snapping height
        refreshControl.didMoveToSuperview()
    }

    override func setEditing(_ editing: Bool, animated: Bool) {
        super.setEditing(editing, animated: animated)
        tableView.setEditing(editing, animated: animated)
        updateNavbar()
        updateToolbar()
    }
}

extension BrowseViewController {
    func uninstall(sourceKeys: [String]) {
        let containsLocalSource = sourceKeys.contains(where: { $0 == LocalSourceRunner.sourceKey })

        func commit() {
            Task {
                for key in sourceKeys {
                    await SourceManager.shared.remove(sourceKey: key, skipUpdateNotification: true)
                }
                await self.viewModel.loadInstalledSources()
                await self.viewModel.loadPinnedSources()
                self.viewModel.loadUpdates()
                self.updateDataSource()
                self.setEditing(false, animated: true)
            }
        }

        if containsLocalSource {
            self.presentAlert(
                title: NSLocalizedString("REMOVE_LOCAL_SOURCE"),
                message: NSLocalizedString("REMOVE_LOCAL_SOURCE_TEXT"),
                actions: [
                    UIAlertAction(title: NSLocalizedString("CANCEL"), style: .cancel),
                    UIAlertAction(title: NSLocalizedString("OK"), style: .default) { _ in
                        Task {
                            await LocalFileManager.shared.removeAllLocalFiles()
                        }
                        commit()
                    }
                ]
            )
        } else {
            commit()
        }
    }

    // store update count and display badge
    func checkUpdateCount() {
        let updateCount = viewModel.updatesSources.count
        AppSettings.browse.updateCount.set(updateCount)
        let tabBarItem = tabBarController?.tabBar.items?.first(
            where: { $0.title == NSLocalizedString("BROWSE") }
        )
        tabBarItem?.badgeValue = updateCount > 0 ? String(updateCount) : nil
    }

    func showLegacySourceListNotice() {
        let alert = UIAlertController(
            title: NSLocalizedString("LEGACY_SOURCE_LIST_WARNING"),
            message: NSLocalizedString("LEGACY_SOURCE_LIST_WARNING_INFO"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK"), style: .cancel) { _ in })
        present(alert, animated: true)
    }

    @objc func refreshSourceLists(_ refreshControl: UIRefreshControl? = nil) {
        Task {
            await viewModel.loadExternalSources(reload: true)
            self.viewModel.loadUpdates()
            updateExternalSources()
            refreshControl?.endRefreshing()
        }
    }

    @objc func openGuidePage() {
        let safariViewController = SFSafariViewController(
            url: URL(string: "https://aidoku.app/help/guides/getting-started/#installing-a-source")!
        )
        present(safariViewController, animated: true)
    }

    @objc func openMigrateSourcePage() {
        let viewController = SwiftUINavigationViewController(rootView: MigrateSourcesView())
        if #available(iOS 26.0, *) {
            viewController.preferredTransition = .zoom { _ in
                self.moreButton
            }
        }
        viewController.modalPresentationStyle = .pageSheet
        present(viewController, animated: true)
    }

    @objc func openAddSourcePage() {
        let path = NavigationCoordinator(rootViewController: self)
        let hostingController = UIHostingController(
            rootView: AddSourceView(externalSources: viewModel.unfilteredExternalSources)
                .ignoresSafeArea() // fixes some weird keyboard clipping stuff
                .environmentObject(path)
        )
        path.rootViewController = hostingController
        if #available(iOS 26.0, *) {
            hostingController.preferredTransition = .zoom { _ in
                self.addButton
            }
        }
        hostingController.modalPresentationStyle = .pageSheet
        present(hostingController, animated: true)
    }

    @objc func stopEditing() {
        setEditing(false, animated: true)
    }

    @objc func deleteSelected() {
        confirmAction(
            continueActionName: NSLocalizedString("UNINSTALL"),
            sourceItem: toolbarItems?.first
        ) {
            let sourceKeys = self.tableView.indexPathsForSelectedRows?.compactMap { (path: IndexPath) -> String? in
                guard let item = self.dataSource.itemIdentifier(for: path) else { return nil }
                return item.info.sourceId
            } ?? []
            self.uninstall(sourceKeys: sourceKeys)
        }
    }
}

// MARK: - Table View Delegate
extension BrowseViewController {
    // support two finger drag to select
    func tableView(_ tableView: UITableView, shouldBeginMultipleSelectionInteractionAt indexPath: IndexPath) -> Bool {
        true
    }

    func tableView(_ tableView: UITableView, didBeginMultipleSelectionInteractionAt indexPath: IndexPath) {
        setEditing(true, animated: true)
    }

    func tableView(_ tableView: UITableView, didHighlightRowAt indexPath: IndexPath) {
        guard let cell = tableView.cellForRow(at: indexPath) else { return }
        if isEditing {
            // fix double selection animation when editing
            cell.setHighlighted(false, animated: false)
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        let sectionId = dataSource.sectionIdentifier(for: indexPath.section)
        guard !isEditing else {
            if sectionId != .pinned && sectionId != .installed {
                tableView.deselectRow(at: indexPath, animated: false)
            } else {
                updateToolbar()
            }
            return
        }
        if
            sectionId == .installed || sectionId == .pinned,
            let item = dataSource.itemIdentifier(for: indexPath),
            !item.info.disabled,
            let source = SourceManager.shared.store.source(for: item.info.sourceId)
        {
            let vc: UIViewController = if let legacySource = source.legacySource {
                SourceViewController(source: legacySource)
            } else {
                NewSourceViewController(source: source)
            }
            navigationController?.pushViewController(vc, animated: true)
        }
        tableView.deselectRow(at: indexPath, animated: true)
    }

    func tableView(_ tableView: UITableView, didDeselectRowAt indexPath: IndexPath) {
        if isEditing {
            updateToolbar()
        }
    }

    func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        guard
            let cell = tableView.dequeueReusableHeaderFooterView(
                withIdentifier: String(describing: UITableViewHeaderFooterView.self)
            ),
            let currentSection = dataSource.sectionIdentifier(for: section)
        else {
            return nil
        }
        var config = SmallSectionHeaderConfiguration()
        switch currentSection {
            case .updates:
                config.title = NSLocalizedString("UPDATES")
            case .pinned:
                config.title = NSLocalizedString("PINNED")
            case .installed:
                // Yomu：“已安装 N 个”。Localizable.strings 里没有带数量的 key，
                // 且 strings 文件不在本次改动范围，所以用已有的 INSTALLED 拼接数量。
                let count = dataSource.snapshot().itemIdentifiers(inSection: .installed).count
                config.title = "\(NSLocalizedString("INSTALLED")) \(count) 个"
            case .external:
                config.title = NSLocalizedString("EXTERNAL")
        }
        cell.contentConfiguration = config
        return cell
    }

    func tableView(
        _ tableView: UITableView,
        contextMenuConfigurationForRowAt indexPath: IndexPath,
        point: CGPoint
    ) -> UIContextMenuConfiguration? {
        guard
            !tableView.isEditing, // do not allow context menu when the sources are being edited
            case let section = dataSource.sectionIdentifier(for: indexPath.section),
            section == .installed || section == .pinned,
            let item = dataSource.itemIdentifier(for: indexPath)
        else {
            return nil
        }
        let info = item.info
        return UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { _ -> UIMenu? in
            let editAction = UIMenu(title: "", options: .displayInline, children: [
                UIAction(
                    title: section == .pinned ? NSLocalizedString("REORDER") : NSLocalizedString("EDIT_SOURCES"),
                    image: UIImage(systemName: section == .pinned ? "shuffle" : "minus.circle")
                ) { _ in
                    self.setEditing(true, animated: true)
                }
            ])

            let pinAction = UIAction(
                title: section == .pinned ? NSLocalizedString("UNPIN") : NSLocalizedString("PIN"),
                image: UIImage(systemName: section == .pinned ? "pin.slash" : "pin")
            ) { _ in
                if section == .pinned {
                    SourceManager.shared.unpin(sourceKey: info.sourceId)
                } else {
                    SourceManager.shared.pin(sourceKey: info.sourceId)
                }
            }

            let disableAction = UIAction(
                title: info.disabled ? NSLocalizedString("ENABLE") : NSLocalizedString("DISABLE"),
                image: UIImage(systemName: info.disabled ? "play" : "pause")
            ) { _ in
                Task {
                    if info.disabled {
                        await SourceManager.shared.enable(sourceKey: info.sourceId)
                    } else {
                        await SourceManager.shared.disable(sourceKey: info.sourceId)
                    }
                }
            }

            let uninstallAction = UIAction(
                title: NSLocalizedString("UNINSTALL"),
                image: UIImage(systemName: "trash"),
                attributes: .destructive
            ) { _ in
                self.uninstall(sourceKeys: [info.sourceId])
            }

            return UIMenu(title: "", children: [
                editAction,
                pinAction,
                disableAction,
                uninstallAction
            ])
        }
    }
}

// MARK: - Data Source
extension BrowseViewController {
    enum Section: Int {
        case pinned
        case updates
        case installed
        case external
    }

    struct SourceItem: Hashable {
        let section: Section
        let info: SourceInfo

        static func == (lhs: SourceItem, rhs: SourceItem) -> Bool {
            lhs.section == rhs.section && lhs.info.sourceId == rhs.info.sourceId
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(section)
            hasher.combine(info.sourceId)
        }
    }

    private func sourceItems(_ sources: [SourceInfo], in section: Section) -> [SourceItem] {
        var seenSourceIds = Set<String>()
        return sources.compactMap { info in
            guard seenSourceIds.insert(info.sourceId).inserted else { return nil }
            return SourceItem(section: section, info: info)
        }
    }

    // Ability to edit tableview for a diffable data source.
    // Changing data in a diffable data source requires its seperate tableview override which can't be done with the view's tableview delegate.
    class SourceCellDataSource: UITableViewDiffableDataSource<Section, SourceItem> {
        // Used for callback when cells are reordered in the pinned section.
        var onReorder: ((NSDiffableDataSourceSnapshot<Section, SourceItem>) -> Void)?
        // Let the rows in the Pinned section be reordered (used for reordering sources)
        override func tableView(_ tableView: UITableView, canMoveRowAt indexPath: IndexPath) -> Bool {
            sectionIdentifier(for: indexPath.section) == .pinned
        }

        // Move a selected source row from pinned section to a destination index.
        override func tableView(_ tableView: UITableView, moveRowAt sourceIndexPath: IndexPath, to destinationIndexPath: IndexPath) {
            guard
                let sourceItem = itemIdentifier(for: sourceIndexPath),
                sourceIndexPath != destinationIndexPath
            else { return }

            let destinationItem = itemIdentifier(for: destinationIndexPath)

            var snapshot = self.snapshot()

            if
                let destinationItem = destinationItem,
                let sourceIndex = snapshot.indexOfItem(sourceItem),
                let destinationIndex = snapshot.indexOfItem(destinationItem)
            {
                snapshot.deleteItems([sourceItem])

                if destinationIndex > sourceIndex {
                    snapshot.insertItems([sourceItem], afterItem: destinationItem)
                } else {
                    snapshot.insertItems([sourceItem], beforeItem: destinationItem)
                }
            }
            // Save the order and notify the observer to reload table.
            apply(snapshot, animatingDifferences: false)
            onReorder?(snapshot)
        }

        override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
            let identifier = sectionIdentifier(for: indexPath.section)
            return identifier == .pinned || identifier == .installed
        }
    }

    private func makeDataSource() -> SourceCellDataSource {
        // Use subclass of UITableViewDiffableDataSource to add tableview overrides.
        SourceCellDataSource(tableView: tableView) { [weak self] tableView, indexPath, item in
            guard
                let self = self,
                let cell = tableView.dequeueReusableCell(
                    withIdentifier: String(describing: SourceTableViewCell.self)
                ) as? SourceTableViewCell,
                let section = self.dataSource.sectionIdentifier(for: indexPath.section)
            else {
                return UITableViewCell()
            }

            cell.delegate = self
            cell.setSourceInfo(
                item.info,
                section: section,
                sourceListName: viewModel.sourceListNames[item.info.sourceId]
            )

            return cell
        }
    }

    func updateDataSource() {
        var snapshot = NSDiffableDataSourceSnapshot<Section, SourceItem>()

        if !viewModel.updatesSources.isEmpty {
            snapshot.appendSections([.updates])
            snapshot.appendItems(sourceItems(viewModel.updatesSources, in: .updates), toSection: .updates)
        }
        if !viewModel.pinnedSources.isEmpty {
            snapshot.appendSections([.pinned])
            snapshot.appendItems(sourceItems(viewModel.pinnedSources, in: .pinned), toSection: .pinned)
        }
        if !viewModel.installedSources.isEmpty {
            snapshot.appendSections([.installed])
            snapshot.appendItems(sourceItems(viewModel.installedSources, in: .installed), toSection: .installed)
        }
//        if !viewModel.externalSources.isEmpty {
//            snapshot.appendSections([.external])
//            snapshot.appendItems(viewModel.externalSources, toSection: .external)
//        }

        let isInitialSnapshot = !hasAppliedInitialSnapshot
        hasAppliedInitialSnapshot = true

        if isInitialSnapshot {
            // fade in animation for initial load to avoid jumpy default animation
            tableView.alpha = 0

            dataSource.apply(snapshot, animatingDifferences: false) { [weak self] in
                guard let self else { return }

                self.tableView.layoutIfNeeded()

                UIView.animate(withDuration: 0.2, delay: 0, options: [.curveEaseOut]) {
                    self.tableView.alpha = 1
                }
            }
        } else {
            let previousItems = dataSource.snapshot().itemIdentifiers
            let changedItems = snapshot.itemIdentifiers.filter { item in
                guard let previous = previousItems.first(where: { $0 == item }) else {
                    return false
                }
                return previous.info != item.info
            }
            snapshot.reconfigureItems(changedItems)

            dataSource.apply(snapshot)
        }

        let isNotSearching = searchTextField.text?.isEmpty ?? true
        if isNotSearching {
            emptyStackView.isHidden = !snapshot.itemIdentifiers.isEmpty
        } else {
            emptyStackView.isHidden = true
        }
        checkUpdateCount()
    }

    func updateExternalSources() {
        var snapshot = dataSource.snapshot()

        snapshot.deleteSections([.updates, .external])
        if !viewModel.updatesSources.isEmpty {
            if snapshot.indexOfSection(.pinned) != nil {
                snapshot.insertSections([.updates], beforeSection: .pinned)
            } else if snapshot.indexOfSection(.installed) != nil {
                snapshot.insertSections([.updates], beforeSection: .installed)
            } else {
                snapshot.appendSections([.updates])
            }
            snapshot.appendItems(sourceItems(viewModel.updatesSources, in: .updates), toSection: .updates)
        }
//        if !viewModel.externalSources.isEmpty {
//            snapshot.appendSections([.external])
//            snapshot.appendItems(viewModel.externalSources, toSection: .external)
//        }

        // prevents jumpiness from pull to refresh
        dataSource.apply(snapshot)

        let isNotSearching = searchTextField.text?.isEmpty ?? true
        if isNotSearching {
            emptyStackView.isHidden = !snapshot.itemIdentifiers.isEmpty
        } else {
            emptyStackView.isHidden = true
        }
        checkUpdateCount()
    }
}

// MARK: - Search (Yomu 常驻搜索框，不再用导航栏 UISearchController)
extension BrowseViewController: UITextFieldDelegate {
    @objc func searchTextChanged() {
        viewModel.search(query: searchTextField.text)
        if hasAppliedInitialSnapshot {
            // only refresh if sources have already loaded
            // fixes the "no sources" view from showing incorrectly
            updateDataSource()
        }
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }
}

extension BrowseViewController {
    func updateNavbar(isEditing: Bool? = nil) {
        // 系统导航栏已隐藏：左上“编辑”药丸就是编辑入口，
        // 编辑中时同一药丸变成“完成”；+ / … 药丸一直可见。
        let isEditing = isEditing ?? self.isEditing
        if var config = editPillButton.configuration {
            config.title = isEditing ? NSLocalizedString("DONE") : NSLocalizedString("EDIT")
            editPillButton.configuration = config
        }
    }

    func updateToolbar(isEditing: Bool? = nil) {
        let isEditing = isEditing ?? self.isEditing
        if isEditing {
            // show toolbar
            if navigationController?.isToolbarHidden ?? false {
                UIView.animate(withDuration: CATransaction.animationDuration()) {
                    self.navigationController?.isToolbarHidden = false
                    self.navigationController?.toolbar.alpha = 1
                    if #available(iOS 26.0, *) {
                        // hide tab bar on iOS 26 (it covers the toolbar)
                        self.tabBarController?.isTabBarHidden = true
                    }
                }
            }
            // enable items
            let hasSelectedItems = !(tableView.indexPathsForSelectedRows?.isEmpty ?? true)
            toolbarItems?.first?.isEnabled = hasSelectedItems
        } else if !(self.navigationController?.isToolbarHidden ?? true) {
            // fade out toolbar
            UIView.animate(withDuration: CATransaction.animationDuration()) {
                self.navigationController?.toolbar.alpha = 0
                if #available(iOS 26.0, *) {
                    // reshow tab bar on iOS 26
                    self.tabBarController?.isTabBarHidden = false
                }
            } completion: { _ in
                self.navigationController?.isToolbarHidden = true
            }
        }
    }
}

// MARK: - Yomu Fixed Header
extension BrowseViewController {
    private func configureHeader() {
        headerView.backgroundColor = YomuTheme.groupedBackgroundUIColor
        headerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(headerView)

        // 左上白色药丸：编辑 / 完成
        var editConfig = UIButton.Configuration.plain()
        editConfig.title = NSLocalizedString("EDIT")
        editConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = .systemFont(ofSize: 17, weight: .semibold)
            return outgoing
        }
        editConfig.baseForegroundColor = .label
        editConfig.background.backgroundColor = YomuTheme.cardBackgroundUIColor
        editConfig.background.cornerRadius = YomuTheme.headerPillHeight / 2
        editConfig.background.strokeColor = .separator
        editConfig.background.strokeWidth = 1
        editConfig.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20)
        editPillButton.configuration = editConfig
        editPillButton.addTarget(self, action: #selector(toggleEditing), for: .touchUpInside)
        editPillButton.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(editPillButton)

        // 右上白色药丸：+（添加源）/ …（更多，含迁移源）
        actionsPillView.backgroundColor = YomuTheme.cardBackgroundUIColor
        actionsPillView.layer.cornerRadius = YomuTheme.headerPillHeight / 2
        actionsPillView.layer.cornerCurve = .continuous
        actionsPillView.layer.borderColor = UIColor.separator.cgColor
        actionsPillView.layer.borderWidth = 1
        actionsPillView.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(actionsPillView)

        let plusConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        addButton.setImage(UIImage(systemName: "plus", withConfiguration: plusConfig), for: .normal)
        addButton.tintColor = .label
        addButton.accessibilityLabel = NSLocalizedString("ADD_SOURCE")
        addButton.addTarget(self, action: #selector(openAddSourcePage), for: .touchUpInside)
        addButton.translatesAutoresizingMaskIntoConstraints = false
        actionsPillView.addSubview(addButton)

        // Yomu：+ 与 … 在同一个白色胶囊里，中间一条竖分隔线。
        actionsDividerView.backgroundColor = .separator
        actionsDividerView.translatesAutoresizingMaskIntoConstraints = false
        actionsPillView.addSubview(actionsDividerView)

        let moreConfig = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        moreButton.setImage(UIImage(systemName: "ellipsis", withConfiguration: moreConfig), for: .normal)
        moreButton.tintColor = .label
        moreButton.accessibilityLabel = NSLocalizedString("MIGRATE_SOURCES")
        moreButton.menu = UIMenu(title: "", children: [
            UIAction(
                title: NSLocalizedString("MIGRATE_SOURCES"),
                image: UIImage(systemName: "arrow.left.arrow.right")
            ) { [weak self] _ in
                self?.openMigrateSourcePage()
            }
        ])
        moreButton.showsMenuAsPrimaryAction = true
        moreButton.translatesAutoresizingMaskIntoConstraints = false
        actionsPillView.addSubview(moreButton)

        // 大标题
        browseTitleLabel.text = NSLocalizedString("BROWSE")
        browseTitleLabel.font = .systemFont(ofSize: 34, weight: .bold)
        browseTitleLabel.textColor = .label
        browseTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(browseTitleLabel)

        // 常驻灰色圆角搜索框（不随滚动收起）
        searchContainerView.backgroundColor = .systemGray5
        searchContainerView.layer.cornerRadius = YomuTheme.searchBarHeight / 2
        searchContainerView.layer.cornerCurve = .continuous
        searchContainerView.translatesAutoresizingMaskIntoConstraints = false
        headerView.addSubview(searchContainerView)

        let searchIconConfig = UIImage.SymbolConfiguration(pointSize: 17, weight: .semibold)
        searchIconView.image = UIImage(systemName: "magnifyingglass", withConfiguration: searchIconConfig)
        searchIconView.tintColor = .label
        searchIconView.contentMode = .scaleAspectFit
        searchIconView.translatesAutoresizingMaskIntoConstraints = false
        searchContainerView.addSubview(searchIconView)

        // “搜索源”没有对应的 Localizable.strings key，且 strings 文件不在本次改动范围，
        // 先用中文直写；如需多语言，后续在 strings 文件里加 SEARCH_SOURCES 再替换。
        searchTextField.placeholder = "搜索源"
        searchTextField.font = .systemFont(ofSize: 17)
        searchTextField.textColor = .label
        searchTextField.clearButtonMode = .whileEditing
        searchTextField.returnKeyType = .search
        searchTextField.autocorrectionType = .no
        searchTextField.autocapitalizationType = .none
        searchTextField.delegate = self
        searchTextField.addTarget(self, action: #selector(searchTextChanged), for: .editingChanged)
        searchTextField.translatesAutoresizingMaskIntoConstraints = false
        searchContainerView.addSubview(searchTextField)
    }

    private func constrainHeader() {
        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 4),
            headerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            editPillButton.topAnchor.constraint(equalTo: headerView.topAnchor),
            editPillButton.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 20),
            editPillButton.heightAnchor.constraint(equalToConstant: YomuTheme.headerPillHeight),

            actionsPillView.topAnchor.constraint(equalTo: headerView.topAnchor),
            actionsPillView.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -20),
            actionsPillView.heightAnchor.constraint(equalToConstant: YomuTheme.headerPillHeight),

            addButton.leadingAnchor.constraint(equalTo: actionsPillView.leadingAnchor, constant: 12),
            addButton.centerYAnchor.constraint(equalTo: actionsPillView.centerYAnchor),
            addButton.widthAnchor.constraint(equalToConstant: 28),
            addButton.heightAnchor.constraint(equalToConstant: YomuTheme.headerPillHeight),

            actionsDividerView.leadingAnchor.constraint(equalTo: addButton.trailingAnchor, constant: 8),
            actionsDividerView.centerYAnchor.constraint(equalTo: actionsPillView.centerYAnchor),
            actionsDividerView.widthAnchor.constraint(equalToConstant: 1),
            actionsDividerView.heightAnchor.constraint(equalToConstant: 20),

            moreButton.leadingAnchor.constraint(equalTo: actionsDividerView.trailingAnchor, constant: 8),
            moreButton.trailingAnchor.constraint(equalTo: actionsPillView.trailingAnchor, constant: -12),
            moreButton.centerYAnchor.constraint(equalTo: actionsPillView.centerYAnchor),
            moreButton.widthAnchor.constraint(equalToConstant: 28),
            moreButton.heightAnchor.constraint(equalToConstant: YomuTheme.headerPillHeight),

            browseTitleLabel.topAnchor.constraint(equalTo: editPillButton.bottomAnchor, constant: 20),
            browseTitleLabel.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 20),
            browseTitleLabel.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -20),

            searchContainerView.topAnchor.constraint(equalTo: browseTitleLabel.bottomAnchor, constant: 16),
            searchContainerView.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 20),
            searchContainerView.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -20),
            searchContainerView.heightAnchor.constraint(equalToConstant: YomuTheme.searchBarHeight),
            searchContainerView.bottomAnchor.constraint(equalTo: headerView.bottomAnchor, constant: -12),

            searchIconView.leadingAnchor.constraint(equalTo: searchContainerView.leadingAnchor, constant: 16),
            searchIconView.centerYAnchor.constraint(equalTo: searchContainerView.centerYAnchor),
            searchIconView.widthAnchor.constraint(equalToConstant: 20),
            searchIconView.heightAnchor.constraint(equalToConstant: 20),

            searchTextField.leadingAnchor.constraint(equalTo: searchIconView.trailingAnchor, constant: 8),
            searchTextField.trailingAnchor.constraint(equalTo: searchContainerView.trailingAnchor, constant: -16),
            searchTextField.centerYAnchor.constraint(equalTo: searchContainerView.centerYAnchor)
        ])
    }

    @objc func toggleEditing() {
        setEditing(!isEditing, animated: true)
    }
}

extension BrowseViewController: @MainActor SourceCellDelegate {
    func getButtonPressed(cell: SourceTableViewCell) {
        guard
            let externalInfo = cell.info?.externalInfo,
            let url = externalInfo.fileURL
        else {
            cell.getButton.buttonState = .fail
            return
        }
        cell.getButton.buttonState = .downloading
        Task {
            let installedSource = await SourceManager.shared.importSource(from: url)
            cell.getButton.buttonState = installedSource == nil ? .fail : .get
        }
    }

    func warningButtonPressed(cell: SourceTableViewCell) {
        let alert = UIAlertController(
            title: NSLocalizedString("MISSING_SOURCE_LIST"),
            message: NSLocalizedString("MISSING_SOURCE_LIST_INFO"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK"), style: .cancel) { _ in })
        present(alert, animated: true)
    }
}
