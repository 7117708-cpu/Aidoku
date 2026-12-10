//
//  PremiumIntroView.swift
//  Xin
//
//  Yomu 高级会员介绍页。权益行逐条照抄 feature-pages-spec.md §15 原文。
//
//  硬限制：Xin 没有商店商品、没有订阅后端，主按钮不接任何购买流程，
//  点开只提示暂未开放购买；文案里不写价格、不写支付承诺。
//  底部无“恢复购买”行（原版有，但 Xin 无购买可恢复，故不加）。
//

import SwiftUI

struct PremiumIntroView: View {
    @State private var showingNotAvailableAlert = false

    /// 付费墙权益行（feature-pages-spec.md §15 原文照抄）。
    private let benefits: [String] = [
        "完整阅读所有高级会员作品和抢先看章节",
        "每月1次系列免费兑换",
        "解锁翻译、追踪器、iCloud 同步、自动备份、隐身模式，Komga、Kavita、Jellyfin 和 OPDS 服务器等更多功能。",
        "解锁无限书库、追踪器、备份与恢复、隐身模式、应用锁定、Komga、Kavita、Jellyfin 和 OPDS 服务器、仓库等更多功能。",
        "无需观看广告，想下载多少章都可以",
        "免费读者每天有下载额度；高级会员下载不限量。",
        "使用设备端 AI 为黑白页面上色。高级会员。",
        "使用设备端 AI 锐化低分辨率页面。高级会员。"
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // MARK: - 顶部：红皇冠 + 标题 + 一次付费说明
                VStack(spacing: 12) {
                    Image(systemName: "crown.fill")
                        .font(.system(size: 44))
                        .foregroundColor(YomuTheme.accent)
                        .padding(.top, 24)

                    Text("Xin 高级会员")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(YomuTheme.bodyText)

                    Text("一次付费，高级会员永久有效。")
                        .font(YomuTheme.body())
                        .foregroundColor(YomuTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                // MARK: - 权益列表（白卡片、红色对勾 + 原文）
                VStack(spacing: 0) {
                    ForEach(benefits.indices, id: \.self) { index in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(YomuTheme.accent)
                                .frame(width: 28, height: 28)

                            Text(benefits[index])
                                .font(YomuTheme.body())
                                .foregroundColor(YomuTheme.bodyText)
                                .multilineTextAlignment(.leading)

                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        if index < benefits.count - 1 {
                            Divider()
                                .padding(.leading, 58)
                        }
                    }
                }
                .background(YomuTheme.cardBackground)
                .cornerRadius(YomuTheme.cardCornerRadius)
                .padding(.horizontal, YomuTheme.cardMargin)

                // MARK: - 红色主按钮（不接购买流程）
                Button {
                    showingNotAvailableAlert = true
                } label: {
                    Text("升级高级会员")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(YomuTheme.accent)
                        .cornerRadius(25)
                }
                .padding(.horizontal, YomuTheme.cardMargin)
                .alert("暂未开放购买", isPresented: $showingNotAvailableAlert) {
                    Button("好", role: .cancel) {}
                } message: {
                    Text("Xin 目前没有接入商店购买，高级会员购买功能暂未开放。")
                }

                Spacer(minLength: 16)
            }
        }
        .background(YomuTheme.groupedBackground)
        .navigationTitle("升级高级会员")
        .navigationBarTitleDisplayMode(.inline)
    }
}
