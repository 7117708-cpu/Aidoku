//
//  SettingsAboutView.swift
//  Aidoku
//
//  Created by Skitty on 9/19/25.
//

import SwiftUI

struct SettingsAboutView: View {
    @State private var sourceName: String?
    @State private var sourceVersion: Int?

    private var displayName: String {
        Bundle.main.infoDictionary?["CFBundleDisplayName"] as? String ?? "漫屿韩漫"
    }

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
            ?? NSLocalizedString("UNKNOWN")
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String
            ?? NSLocalizedString("UNKNOWN")
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    if let icon = UIImage(named: "AppIcon60x60") {
                        Image(uiImage: icon)
                            .resizable()
                            .frame(width: 76, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                    }
                    Text(displayName)
                        .font(.title3.bold())
                    Text("专注韩漫，打开就看")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 16, leading: 0, bottom: 8, trailing: 0))
            }

            Section {
                HStack {
                    Text(NSLocalizedString("VERSION"))
                    Spacer()
                    Text(appVersion)
                        .foregroundStyle(.secondary)
                }

                HStack {
                    Text(NSLocalizedString("BUILD"))
                    Spacer()
                    Text(buildNumber)
                        .foregroundStyle(.secondary)
                }

                if let sourceName, let sourceVersion {
                    HStack {
                        Text("内置源")
                        Spacer()
                        Text("\(sourceName) v\(sourceVersion)")
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("个人定制版 · 书架与阅读记录仅保存在本机，可在「备份」中导出")
            }
        }
        .navigationTitle(NSLocalizedString("ABOUT"))
        .task {
            if let source = SourceManager.shared.store.source(for: BundledSourceInstaller.sourceKey) {
                sourceName = source.name
                sourceVersion = source.version
            }
        }
    }
}
