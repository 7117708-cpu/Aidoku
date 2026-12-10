//
//  RedeemCodeView.swift
//  Xin
//
//  兑换代码页。Yomu 的兑换代码依赖订阅／优惠码后端（Adapty 或 App Store
//  订阅优惠码），Xin 没有订阅体系，因此本页只有输入界面，不做任何
//  真实兑换：提交后明确提示暂未开放，不假装成功、不编造判定逻辑。
//
//  输入：4 格分开的数字输入框（feature-pages-spec.md §16 “4 位数代码”），
//  每格 1 位数字，输满自动跳下一格，退格删空自动回上一格，粘贴多位
//  数字时按顺序分到各格。
//  顶部说明行用的中性措辞：规格原文是“%@ 上显示了一个二维码。请扫描它，
//  或输入下方的 4 位数代码。”，但 %@ 指哪台设备／哪个页面未证实，
//  故不写 %@，只写“请扫描二维码，或输入下方的 4 位数代码。”。
//

import SwiftUI

struct RedeemCodeView: View {
    @State private var digits: [String] = ["", "", "", ""]
    @State private var showingNotAvailableAlert = false
    @FocusState private var focusedIndex: Int?

    /// 4 格都填满时兑换按钮可点。
    private var isComplete: Bool {
        digits.allSatisfy { $0.count == 1 }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // MARK: - 顶部：礼物图标 + 说明
                VStack(spacing: 12) {
                    Image(systemName: "gift")
                        .font(.system(size: 44))
                        .foregroundColor(YomuTheme.bodyText)
                        .padding(.top, 24)

                    Text("兑换代码")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(YomuTheme.bodyText)

                    Text("请扫描二维码，或输入下方的 4 位数代码。")
                        .font(YomuTheme.body())
                        .foregroundColor(YomuTheme.secondaryText)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }

                // MARK: - 4 位数代码输入 + 兑换按钮（白卡片）
                VStack(spacing: 16) {
                    Text("4 位数代码")
                        .font(YomuTheme.footnote())
                        .foregroundColor(YomuTheme.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: 12) {
                        ForEach(digits.indices, id: \.self) { index in
                            TextField("", text: Binding(
                                get: { digits[index] },
                                set: { handleDigitInput($0, at: index) }
                            ))
                            .font(.system(size: 24, weight: .semibold))
                            .foregroundColor(YomuTheme.bodyText)
                            .multilineTextAlignment(.center)
                            .keyboardType(.numberPad)
                            .focused($focusedIndex, equals: index)
                            .frame(width: 56, height: 64)
                            .background(YomuTheme.groupedBackground)
                            .cornerRadius(12)
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(
                                        focusedIndex == index ? YomuTheme.accent : Color.clear,
                                        lineWidth: 2
                                    )
                            )
                        }
                    }
                    .frame(maxWidth: .infinity)

                    Button {
                        focusedIndex = nil
                        showingNotAvailableAlert = true
                    } label: {
                        Text("兑换")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(isComplete ? YomuTheme.accent : YomuTheme.accent.opacity(0.4))
                            .cornerRadius(25)
                    }
                    .disabled(!isComplete)
                    .alert("兑换功能暂未开放", isPresented: $showingNotAvailableAlert) {
                        Button("好", role: .cancel) {}
                    } message: {
                        Text("Xin 目前没有订阅后端，兑换代码功能暂未开放。")
                    }
                }
                .padding(16)
                .background(YomuTheme.cardBackground)
                .cornerRadius(YomuTheme.cardCornerRadius)
                .padding(.horizontal, YomuTheme.cardMargin)

                // MARK: - 脚注：说明为什么不可用
                Text("兑换代码需要订阅后端支持，当前版本暂未开放。")
                    .font(YomuTheme.footnote())
                    .foregroundColor(YomuTheme.secondaryText)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Spacer(minLength: 16)
            }
        }
        .background(YomuTheme.groupedBackground)
        .navigationTitle("兑换代码")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            focusedIndex = 0
        }
    }

    /// 处理第 index 格的输入：只留数字；填 1 位后自动跳下一格；
    /// 删空后自动回上一格；粘贴多位数字时按顺序分到后续各格。
    private func handleDigitInput(_ newValue: String, at index: Int) {
        let numbers = newValue.filter { $0.isNumber }
        // 已是规范化后的值（程序性回写触发的二次调用），直接返回防循环。
        if numbers == digits[index] && newValue == digits[index] {
            return
        }
        if numbers.isEmpty {
            digits[index] = ""
            if index > 0 {
                focusedIndex = index - 1
            }
            return
        }
        // 粘贴多位：从当前格起按顺序分发。
        var remaining = Array(numbers)
        var position = index
        while !remaining.isEmpty && position < digits.count {
            digits[position] = String(remaining.removeFirst())
            position += 1
        }
        focusedIndex = min(position, digits.count - 1)
        if digits.allSatisfy({ $0.count == 1 }) {
            focusedIndex = nil
        }
    }
}
