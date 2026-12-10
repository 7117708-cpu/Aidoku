//
//  GeneralSettingsView.swift
//  Xin
//
//  通用内页（设置 → 通用）。Yomu 内页结构，准绳：
//  ~/workspace/yomu-settings/settings-page-spec.md
//
//  - 显示 18+ 来源：脚注一字不差照抄 Yomu 原文
//    “开启前，成人来源不会出现在「浏览」和「搜索」中。”
//    （Xin v1 的“开启前，18+ 图源不会出现在浏览和搜索中。”措辞是错的，已弃用。）
//  - 隐身模式、追踪器入口、iCloud 同步、隐私。
//  - 另附 Aidoku 原有子页（外观、书库、下载、高级）：Yomu 内页没有对应入口，
//    不放这里就无处可达，故保留在通用页内；行图标一律不设（不要 29pt 彩色方块）。
//

import SwiftUI

struct GeneralSettingsView: View {
    var onChange: ((String) -> Void)?

    var body: some View {
        List {
            // MARK: - 显示 18+ 来源（Yomu 原文脚注）
            SettingView(setting: .init(value: .group(.init(
                footer: "开启前，成人来源不会出现在「浏览」和「搜索」中。",
                items: [
                    .init(
                        key: AppSettings.browse.showAdultContent.key,
                        title: "显示 18+ 来源",
                        value: .toggle(.init())
                    )
                ]
            ))), onChange: onChange)

            // MARK: - 隐身模式
            Section {
                SettingView(setting: .init(
                    key: AppSettings.general.incognitoMode.key,
                    title: "隐身模式",
                    value: .toggle(.init(subtitle: NSLocalizedString("INCOGNITO_MODE_TEXT")))
                ), onChange: onChange)
            }

            // MARK: - 追踪器、iCloud 同步、隐私
            Section {
                SettingView(setting: .init(
                    key: "Tracking",
                    title: "追踪器",
                    value: .page(.init(items: [], inlineTitle: true))
                ), onChange: onChange)

                SettingView(setting: .init(
                    key: AppSettings.general.icloudSync.key,
                    title: "iCloud 同步",
                    requires: AppSettings.flags.isiCloudAvailable.key,
                    value: .toggle(.init())
                ), onChange: onChange)

                NavigationLink("隐私") {
                    PrivacySettingsView()
                }
            }

            // MARK: - Aidoku 原有子页（无其他入口，保留在通用页内）
            Section {
                SettingView(setting: .init(
                    title: "外观",
                    value: .page(.init(items: Settings.appearanceSettingsPage, inlineTitle: true))
                ), onChange: onChange)

                SettingView(setting: .init(
                    title: "书库",
                    value: .page(.init(items: Settings.librarySettingsPage, inlineTitle: true))
                ), onChange: onChange)

                SettingView(setting: .init(
                    title: "下载",
                    value: .page(.init(items: Settings.downloadSettings, inlineTitle: true))
                ), onChange: onChange)

                SettingView(setting: .init(
                    title: "高级",
                    value: .page(.init(items: Settings.advancedSettingsPage, inlineTitle: true))
                ), onChange: onChange)
            }
        }
        .listStyle(.insetGrouped)
        .scrollBackgroundHiddenPlease()
        .background(YomuTheme.groupedBackground)
        .navigationTitle("通用")
    }
}
