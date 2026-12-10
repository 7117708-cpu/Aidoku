//
//  PrivacySettingsView.swift
//  Xin
//
//  隐私说明页（设置 → 通用 → 隐私）。
//  Yomu 二进制里有 PrivacySettingsPage，但其具体文案未从包内证实；
//  本页只写 Xin 架构上真实的情况，不编造 Yomu 的隐私文案。
//

import SwiftUI

struct PrivacySettingsView: View {
    var body: some View {
        List {
            Section {
                Text("书库、阅读历史、设置和下载内容默认只保存在本机，不会上传到任何服务器。")
                Text("开启 iCloud 同步后，书库与设置会通过 iCloud 在你的设备间同步。")
                Text("图源与追踪器由你主动添加；阅读时 App 直接连接这些来源或服务，不经过中间服务器。")
                Text("备份文件只保存在你选择的位置，不会自动上传。")
            } footer: {
                Text("删除 App 会一并删除本机保存的全部数据。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollBackgroundHiddenPlease()
        .background(YomuTheme.groupedBackground)
        .navigationTitle("隐私")
    }
}
