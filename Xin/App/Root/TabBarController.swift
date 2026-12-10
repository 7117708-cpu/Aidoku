//
//  TabBarController.swift
//  Aidoku
//
//  Created by Skitty on 7/26/25.
//

import Combine
import SwiftUI
import SwiftUIIntrospect

class TabBarController: UITabBarController {
    private var originalFrame: CGRect = .zero
    private var shrunkFrame: CGRect = .zero
    private var cancellables: [AnyCancellable] = []

    private var settingsPath: NavigationCoordinator?
    private var previousSelectedIndex: Int?

    // 强引用：搜索页不再是 tab，不在 viewControllers/tabs 里，
    // 不强持的话 viewDidLoad 结束就会释放，首页搜索钮点开无反应。
    private var searchNavigationController: UINavigationController?

    private let searchController = SearchViewController()

    private lazy var libraryProgressView = CircularProgressView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))

    private lazy var libraryRefreshAccessory: UIView = {
        let view = UIView()

        let label = UILabel()
        label.text = NSLocalizedString("REFRESHING_LIBRARY")
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)

        libraryProgressView.radius = 12
        libraryProgressView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(libraryProgressView)

        if #unavailable(iOS 26) {
            // add styling for older versions without the bottom accessory view
            let backgroundView = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
            backgroundView.layer.cornerRadius = 48 / 2
            backgroundView.layer.borderColor = UIColor.quaternarySystemFill.cgColor
            backgroundView.layer.borderWidth = 1
            backgroundView.clipsToBounds = true
            backgroundView.translatesAutoresizingMaskIntoConstraints = false
            view.insertSubview(backgroundView, at: 0)

            NSLayoutConstraint.activate([
                backgroundView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                backgroundView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
                backgroundView.topAnchor.constraint(equalTo: view.topAnchor),
                backgroundView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
            ])
        }

        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: libraryProgressView.leadingAnchor, constant: -16),
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.heightAnchor.constraint(equalToConstant: 48),

            libraryProgressView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            libraryProgressView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            libraryProgressView.widthAnchor.constraint(equalToConstant: 20),
            libraryProgressView.heightAnchor.constraint(equalToConstant: 20)
        ])

        return view
    }()

    override func viewDidLoad() {
        super.viewDidLoad()

        delegate = self

        // Yomu-style solid tab bar: card color (#FFFFFF light / #14141C dark), no glass blur.
        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithOpaqueBackground()
        tabBarAppearance.backgroundColor = YomuTheme.cardBackgroundUIColor
        // Yomu 选中态：红图标红字（#FF2D55，YomuTheme.accent），未选中黑/白（.label）；
        // 标题 10pt semibold。只改图标与文字颜色，不动 item 背景——
        // iOS 26 浮动 tab bar 原生自带浅灰选中药丸底（浅色 #E8E8ED / 深色 #2C2C2E），不要手写。
        tabBarAppearance.stackedLayoutAppearance.selected.iconColor = YomuTheme.accentUIColor
        tabBarAppearance.stackedLayoutAppearance.selected.titleTextAttributes = [
            .foregroundColor: YomuTheme.accentUIColor,
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold)
        ]
        tabBarAppearance.stackedLayoutAppearance.normal.iconColor = .label
        tabBarAppearance.stackedLayoutAppearance.normal.titleTextAttributes = [
            .foregroundColor: UIColor.label,
            .font: UIFont.systemFont(ofSize: 10, weight: .semibold)
        ]
        tabBar.standardAppearance = tabBarAppearance
        tabBar.scrollEdgeAppearance = tabBarAppearance
        // 与 appearance 一致的 tint：模板图标（首页/书库/设置）选中红、未选中黑/白。
        // window.tintColor 是 .systemRed（#FF3B30），这里盖掉，选中红以 #FF2D55 为准。
        tabBar.tintColor = YomuTheme.accentUIColor
        tabBar.unselectedItemTintColor = .label

        // Yomu 首页 tab：大标题 + 继续阅读卡片；搜索不在 tab bar 上，改放首页右上角圆钮。
        let homePath = NavigationCoordinator(rootViewController: nil)
        let homeHostingController = UIHostingController(rootView: HomeView(onSearchTap: { [weak self] in
            self?.presentSearch()
        })
            .environmentObject(homePath))
        homePath.rootViewController = homeHostingController
        let homeViewController = NavigationController(rootViewController: homeHostingController)

        let libraryViewController = NavigationController(rootViewController: LibraryViewController())
        let browseViewController = NavigationController(rootViewController: BrowseViewController())
        let searchViewController = NavigationController(rootViewController: searchController)
        searchNavigationController = searchViewController

        let settingsPath = NavigationCoordinator(rootViewController: nil)
        let settingsViewController: UIViewController
        if #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom != .pad {
            settingsViewController = UIHostingController(
                rootView: NavigationStack {
                    SettingsView()
                        .environmentObject(settingsPath)
                }.introspect(.navigationStack, on: .iOS(.v26, .v27)) { entity in
                    settingsPath.rootViewController = entity
                }
            )
        } else {
            // this breaks the zoom transitions from the toolbar buttons in the backups setting page on ios 18 / ipads
            let hosting = UIHostingController(rootView: SettingsView().environmentObject(settingsPath))
            let entity = NavigationController(rootViewController: hosting)
            entity.navigationBar.prefersLargeTitles = true
            settingsPath.rootViewController = entity
            settingsViewController = entity
        }
        self.settingsPath = settingsPath

        homeViewController.navigationBar.prefersLargeTitles = true
        libraryViewController.navigationBar.prefersLargeTitles = true
        browseViewController.navigationBar.prefersLargeTitles = true
        searchViewController.navigationBar.prefersLargeTitles = true

        // Yomu 的 4 个 tab：首页 / 书库 / 浏览 / 设置。
        // 没有历史 tab（HistoryView 文件保留，入口以后由书库页时钟按钮和首页承担），
        // 也没有脱离药丸的圆形搜索按钮（iOS 26 UISearchTab 渲染出来的，Yomu 没有它；搜索在首页右上角）。
        // 首页、书库用字面量：zh-Hans 表里的 HOME = “主页”、LIBRARY = “书架”，与 Yomu 的“首页 / 书库”不一致。
        // 图标约 26–28pt：SF Symbol 用 27pt 配置；浏览图标自绘 28pt 画布。
        // 首页：未选中黑色描边房子（house）、选中红色实心房子（house.fill）。
        // 书库：两态同形，黑色/红色实心三本书（books.vertical.fill）。
        // 设置：两态同形，描边齿轮（gearshape）。
        let tabIconConfig = UIImage.SymbolConfiguration(pointSize: 27)
        let homeImage = UIImage(systemName: "house", withConfiguration: tabIconConfig)
        let homeSelectedImage = UIImage(systemName: "house.fill", withConfiguration: tabIconConfig)
        let libraryImage = UIImage(systemName: "books.vertical.fill", withConfiguration: tabIconConfig)
        let settingsImage = UIImage(systemName: "gear", withConfiguration: tabIconConfig)

        if #available(iOS 26.0, *) {
            let homeTab = UITab(
                title: "首页",
                image: homeImage,
                identifier: "0"
            ) { _ in
                homeViewController
            }
            // 浏览：.alwaysOriginal 双图（黑圆白针 / 红圆白针），针始终纯白。
            let browseTab = UITab(
                title: NSLocalizedString("BROWSE"),
                image: YomuBrowseTabIcon.makeImage(selected: false),
                identifier: "2"
            ) { _ in
                browseViewController
            }
            if #available(iOS 26.1, *) {
                // UITab.selectedImage 是 iOS 26.1 新增：26.1+ 选中态用红圆白针图、首页用实心房子
                homeTab.selectedImage = homeSelectedImage
                browseTab.selectedImage = YomuBrowseTabIcon.makeImage(selected: true)
            } else {
                // 26.0 没有 selectedImage：浏览图标退回模板蒙版，靠 tab bar tint 着色
                //（针镂空透底，是 26.0 独有的已知妥协）；首页选中态显示描边房子
                browseTab.image = YomuBrowseTabIcon.makeTemplateImage()
            }
            let fixedTabs = [
                homeTab,
                UITab(
                    title: "书库",
                    image: libraryImage,
                    identifier: "1"
                ) { _ in
                    libraryViewController
                },
                browseTab,
                UITab(
                    title: NSLocalizedString("SETTINGS"),
                    image: settingsImage,
                    identifier: "3"
                ) { _ in
                    settingsViewController
                }
            ]
            fixedTabs.forEach {
                $0.allowsHiding = false
                $0.preferredPlacement = .fixed
            }
            tabs = fixedTabs
        } else {
            homeViewController.tabBarItem = UITabBarItem(
                title: "首页",
                image: homeImage,
                tag: 0
            )
            homeViewController.tabBarItem.selectedImage = homeSelectedImage
            libraryViewController.tabBarItem = UITabBarItem(
                title: "书库",
                image: libraryImage,
                tag: 1
            )
            browseViewController.tabBarItem = UITabBarItem(
                title: NSLocalizedString("BROWSE"),
                image: YomuBrowseTabIcon.makeImage(selected: false),
                tag: 2
            )
            browseViewController.tabBarItem.selectedImage = YomuBrowseTabIcon.makeImage(selected: true)
            settingsViewController.tabBarItem = UITabBarItem(
                title: NSLocalizedString("SETTINGS"),
                image: settingsImage,
                tag: 3
            )
            viewControllers = [
                homeViewController,
                libraryViewController,
                browseViewController,
                settingsViewController
            ]
        }

        let updateCount = AppSettings.browse.updateCount.get()
        browseViewController.tabBarItem.badgeValue = updateCount > 0 ? String(updateCount) : nil

        NotificationCenter.default.publisher(for: .init(AppSettings.general.incognitoMode.key))
            .sink { [weak self] _ in
                self?.updateFrame(animated: true)
            }
            .store(in: &cancellables)
    }

    func updateFrame(animated: Bool = false) {
        if originalFrame == .zero {
            let bannerHeight = (UIApplication.shared.connectedScenes.first?.delegate as? SceneDelegate)?.totalBannerHeight ?? 0
            originalFrame = view.frame
            shrunkFrame = .init(
                x: originalFrame.origin.x,
                y: originalFrame.origin.y + bannerHeight,
                width: originalFrame.width,
                height: originalFrame.height - bannerHeight
            )
        }
        func commit() {
            if AppSettings.general.incognitoMode.get() {
                view.frame = shrunkFrame
            } else {
                view.frame = originalFrame
            }
        }
        if animated {
            UIView.animate(withDuration: CATransaction.animationDuration()) {
                commit()
            }
        } else {
            commit()
        }
    }
}

extension TabBarController {
    /// 打开全局搜索。搜索页不再是 tab，改为全屏 modal 呈现（左上角有关闭按钮），
    /// 入口是首页右上角的圆形搜索按钮；漫画页的 search(for:) 也走这里。
    func presentSearch() {
        guard
            let searchNavigationController,
            searchNavigationController.presentingViewController == nil
        else { return }
        searchController.navigationItem.leftBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .close,
            target: self,
            action: #selector(dismissSearch)
        )
        searchNavigationController.modalPresentationStyle = .fullScreen
        present(searchNavigationController, animated: true)
    }

    @objc private func dismissSearch() {
        dismiss(animated: true)
    }

    func search(for query: String) {
        presentSearch()

        searchNavigationController?.popToRootViewController(animated: false)
        searchController.search(for: query)
    }

    func showLibraryRefreshView() {
        libraryProgressView.setProgress(value: 0, withAnimation: false)

        if #available(iOS 26.0, *) {
            setBottomAccessory(.init(contentView: libraryRefreshAccessory), animated: true)
        } else {
            libraryRefreshAccessory.layer.opacity = 0
            view.insertSubview(libraryRefreshAccessory, belowSubview: tabBar)
            UIView.animate(withDuration: 0.5) {
                self.libraryRefreshAccessory.layer.opacity = 1
            }
        }
    }

    func setLibraryRefreshProgress(_ progress: Float) {
        libraryProgressView.setProgress(value: progress, withAnimation: true)
    }

    func hideAccessoryView() {
        if #available(iOS 26.0, *) {
            setBottomAccessory(nil, animated: true)
        } else {
            UIView.animate(withDuration: 0.5) {
                self.libraryRefreshAccessory.layer.opacity = 0
            } completion: { _ in
                self.libraryRefreshAccessory.removeFromSuperview()
            }
        }
    }

    override func viewDidLayoutSubviews() {
        if #unavailable(iOS 26.0) {
            let height: CGFloat = 48
            let padding: CGFloat = 16

            libraryRefreshAccessory.frame = CGRect(
                x: tabBar.frame.origin.x + view.safeAreaInsets.left + padding,
                y: tabBar.frame.origin.y - height - padding / 2,
                width: tabBar.frame.width - padding * 2 - view.safeAreaInsets.left - view.safeAreaInsets.right,
                height: height
            )
        }
        updateFrame()
    }

    override func viewWillTransition(to size: CGSize, with coordinator: any UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        originalFrame = .init(origin: self.originalFrame.origin, size: size)
        shrunkFrame = self.originalFrame
        coordinator.animate { _ in
            self.view.setNeedsLayout()
        } completion: { _ in
            let bannerHeight = (UIApplication.shared.connectedScenes.first?.delegate as? SceneDelegate)?.totalBannerHeight ?? 0
            self.shrunkFrame = .init(
                x: self.originalFrame.origin.x,
                y: self.originalFrame.origin.y + bannerHeight,
                width: self.originalFrame.width,
                height: self.originalFrame.height - bannerHeight
            )
            self.updateFrame(animated: true)
        }
    }
}

extension TabBarController: UITabBarControllerDelegate {
    @available(iOS 18.0, *)
    func tabBarController(_ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?) {
        checkForSettingsPop()
    }

    func tabBarController(_ tabBarController: UITabBarController, didSelect viewController: UIViewController) {
        if #unavailable(iOS 18.0) {
            checkForSettingsPop()
        }
    }

    private func checkForSettingsPop() {
        // tab 顺序：0 首页、1 书库、2 浏览、3 设置（两个分支一致）
        let settingsIndex = 3
        if selectedIndex == previousSelectedIndex && previousSelectedIndex == settingsIndex {
            settingsPath?.navigationController?.popToRootViewController(animated: true)
        }
        previousSelectedIndex = selectedIndex
    }
}

// MARK: - Keyboard Shortcuts
extension TabBarController {
    override var keyCommands: [UIKeyCommand]? {
        tabBar.items?.enumerated().map { index, item in
            UIKeyCommand(
                title: item.title ?? "Tab \(index + 1)",
                action: #selector(selectTab),
                input: "\(index + 1)",
                modifierFlags: .shiftOrCommand,
                alternates: [],
                attributes: [],
                state: .off
            )
        }
    }

    @objc private func selectTab(sender: UIKeyCommand) {
        guard
            let input = sender.input,
            let newIndex = Int(input),
            newIndex >= 1 && newIndex <= (tabBar.items?.count ?? 0)
        else { return }
        selectedIndex = newIndex - 1
    }

    override var canBecomeFirstResponder: Bool { true }
}
