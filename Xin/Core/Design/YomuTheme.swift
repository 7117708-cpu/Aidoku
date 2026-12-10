//
//  YomuTheme.swift
//  Xin
//
//  Yomu 像素级设计 Token。全部取值为实测值，不许手写近似色。
//
//  测量方法：
//  - 参考截图 1290x2796（@3x，pt = px / 3），用 PIL 逐像素实测。
//  - 字号：中文按字高 ≈ em 换算，拉丁大写按 cap height ≈ 0.72 em 换算；
//    单行字带（ink band）会比 em 小约 1-2px，换算时已计入。
//  - 颜色：取文字/色块核心色众数（modal），JPEG 边缘杂色已排除。
//  - 用户实测 Token（2026-12-10）与 PIL 实测一致处直接采用；
//    不一致处以 PIL 实测为准并在注释里注明（见 darkBodyText）。
//
//  参考图（~/workspace/user/files/）：
//  - 6FEAFDED-...jpg：Yomu 官网深色页（红按钮、红 Y 标、卡片、红色箭头、大标题）
//  - 86BEA29B-...jpg：Yomu App 浅色“我的图源”空屏
//  - 88C77616-...jpg：Yomu App 浅色“添加仓库”
//  - 29BCE58F-...jpg：Yomu App 浅色“扩展源”空屏
//
//  注意：官网大标题 30pt 是网页 hero 尺寸；App 内大标题用 iOS 系统
//  large title（34pt），各 tab 已开启 prefersLargeTitles，不另改字号。

import SwiftUI
import UIKit

enum YomuTheme {
    // MARK: - 颜色（实测）

    /// Yomu 红 accent。Assets.car 实测：AccentColor RGBA (1.0, 0.176, 0.333, 1.0) = #FF2D55。
    /// v1 的 #FF3B30 是 JPEG 截图色偏 + 默认应用图标主色，不是 AccentColor；二进制里也无 #FF3B30 字面量。
    /// v2 全局强调红一律 #FF2D55。浅色/深色同一值。
    static let accent = Color(red: 1.000, green: 0.176, blue: 0.333)
    static let accentUIColor = UIColor(red: 1.000, green: 0.176, blue: 0.333, alpha: 1.000)

    /// 深色页背景。PIL 实测多点均为 #0B0A10（与用户实测一致）。
    static let darkBackground = Color(red: 0.043, green: 0.039, blue: 0.063)
    /// 深色卡片。PIL 实测 (645,700) #14141C（与用户实测一致）。
    static let darkCard = Color(red: 0.078, green: 0.078, blue: 0.110)
    /// 深色页正文。PIL 实测正文核心色众数 #9898A0（同步区与卡片正文一致）。
    /// 用户实测 #C1C0C5 在本截图里是浅色页 sheet 外层背景色，见 backdrop；
    /// 正文用实测 #9898A0，#C1C0C5 保留为深色次要文字。
    static let darkBodyText = Color(red: 0.596, green: 0.596, blue: 0.627)
    /// 深色页次要文字。用户实测 #C1C0C5。
    static let darkSecondaryText = Color(red: 0.757, green: 0.753, blue: 0.773)

    /// 浅色分组底。Assets.car/二进制字面量 #F2F2F7（系统 grouped background）。
    static let lightGroupedBackground = Color(red: 0.949, green: 0.949, blue: 0.969)
    /// 浅色卡片/弹窗。PIL 实测 #FFFFFF（与用户实测一致）。
    static let lightCard = Color.white
    /// 浅色主文字。PIL 实测标题核心色众数 #000000。
    static let lightPrimaryText = Color.black
    /// 浅色次要文字（分区标题/脚注）。PIL 实测众数 #808088。
    static let lightSecondaryText = Color(red: 0.502, green: 0.502, blue: 0.533)
    /// 浅色占位文字。PIL 实测搜索框占位众数 #909090。
    static let lightPlaceholderText = Color(red: 0.565, green: 0.565, blue: 0.565)

    /// 分段控件轨道（浅色）。PIL 实测 (400,600) #E3E2E8。
    static let segmentedTrackLight = Color(red: 0.890, green: 0.886, blue: 0.910)
    /// 描边（胶囊按钮/搜索框）。PIL 实测搜索框左缘 #C6C6C6。
    static let pillBorder = Color(red: 0.776, green: 0.776, blue: 0.776)
    /// sheet 外层遮罩背景。PIL 实测浅色截图顶部 (100,150) #C1C0C5。
    static let backdrop = Color(red: 0.757, green: 0.753, blue: 0.773)

    // MARK: - 动态颜色（浅色 / 深色）

    /// 页面分组底：浅色 #F2F2F7 / 深色 #0B0A10。
    static let groupedBackground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.043, green: 0.039, blue: 0.063, alpha: 1.000)
            : UIColor(red: 0.949, green: 0.949, blue: 0.969, alpha: 1.000)
    })
    static let groupedBackgroundUIColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.043, green: 0.039, blue: 0.063, alpha: 1.000)
            : UIColor(red: 0.949, green: 0.949, blue: 0.969, alpha: 1.000)
    }

    /// 卡片底：浅色 #FFFFFF / 深色 #14141C。
    static let cardBackground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.078, green: 0.078, blue: 0.110, alpha: 1.000)
            : .white
    })
    static let cardBackgroundUIColor = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.078, green: 0.078, blue: 0.110, alpha: 1.000)
            : .white
    }

    /// 正文：浅色 #000000 / 深色 #9898A0。
    static let bodyText = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.596, green: 0.596, blue: 0.627, alpha: 1.000)
            : .black
    })

    /// 次要文字：浅色 #808088 / 深色 #C1C0C5。
    static let secondaryText = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.757, green: 0.753, blue: 0.773, alpha: 1.000)
            : UIColor(red: 0.502, green: 0.502, blue: 0.533, alpha: 1.000)
    })

    /// 分段控件轨道：浅色 #E3E2E8 / 深色复用已实测深色卡片色 #14141C。
    static let segmentedTrack = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.078, green: 0.078, blue: 0.110, alpha: 1.000)
            : UIColor(red: 0.890, green: 0.886, blue: 0.910, alpha: 1.000)
    })

    // MARK: - 尺寸（实测，pt = px / 3）

    /// 卡片左右边距 20pt（卡片 x 61-1230，屏宽 1290）。
    static let cardMargin: CGFloat = 20
    /// 卡片圆角 24pt（feature-pages-spec.md：白色大圆角卡片 20–24pt；v1 的 26pt 是截图拟合偏大）。
    static let cardCornerRadius: CGFloat = 24
    /// sheet 顶部圆角 28pt（顶部弧线拟合 r ≈ 80-90px）。
    static let sheetCornerRadius: CGFloat = 28
    /// 顶部胶囊按钮高 38pt（取消/添加 200x114px）。
    static let headerPillHeight: CGFloat = 38
    /// “完成”胶囊按钮高 29pt（324x86px），胶囊圆角。
    static let donePillHeight: CGFloat = 29
    /// “完成”按钮内黑色圆标 23pt（68x68px）。
    static let doneIconSize: CGFloat = 23
    /// 底部搜索框高 49pt（y 2566-2713），胶囊圆角。
    static let searchBarHeight: CGFloat = 49
    /// 分段控件高 32pt（y 563-658），选中胶囊 93x28pt、圆角 14pt、内缩 2pt。
    static let segmentedHeight: CGFloat = 32
    static let segmentedSelectedHeight: CGFloat = 28
    static let segmentedSelectedCornerRadius: CGFloat = 14
    /// 报错条高 50pt（y 1661-1812），警告三角 17x15pt。
    static let errorBannerHeight: CGFloat = 50
    /// Y 标圆角方块 32pt（95x94px）。
    static let logoSize: CGFloat = 32
    /// 官网下载按钮 63x38pt。
    static let downloadButtonWidth: CGFloat = 63
    static let downloadButtonHeight: CGFloat = 38

    // MARK: - 字号（实测，pt）

    /// 官网 hero 大标题 30pt 加粗（字带 88px）。
    static let heroTitleSize: CGFloat = 30
    /// 卡片标题 21pt 加粗（字带 63px）。
    static let cardTitleSize: CGFloat = 21
    /// 卡片正文 15pt（字高 40-43px）。
    static let bodySize: CGFloat = 15
    /// 导航/弹窗标题 17pt semibold（字带 45px）。
    static let navTitleSize: CGFloat = 17
    /// 分区小标题 13pt semibold（“粘贴 JSON”字带 40px）。
    static let sectionLabelSize: CGFloat = 13
    /// 脚注 12pt（字带 33px）。
    static let footnoteSize: CGFloat = 12
    /// 等宽正文 12pt（字符宽 21px → em 35px），行距 13pt。
    static let monoSize: CGFloat = 12
    static let monoLineSpacing: CGFloat = 13
    /// 分段标签 13pt（字带 33px）。
    static let segmentedLabelSize: CGFloat = 13
    /// 报错文字 13pt（红字字带约 40px）。
    static let errorTextSize: CGFloat = 13
    /// 官网分区 eyebrow（“同步”）12pt semibold 红字（字带 34px）。
    static let eyebrowSize: CGFloat = 12

    // MARK: - 字体

    static func heroTitle() -> Font { .system(size: heroTitleSize, weight: .bold) }
    static func cardTitle() -> Font { .system(size: cardTitleSize, weight: .bold) }
    static func body() -> Font { .system(size: bodySize) }
    static func navTitle() -> Font { .system(size: navTitleSize, weight: .semibold) }
    static func sectionLabel() -> Font { .system(size: sectionLabelSize, weight: .semibold) }
    static func footnote() -> Font { .system(size: footnoteSize) }
    static func mono() -> Font { .system(size: monoSize, design: .monospaced) }
    static func errorText() -> Font { .system(size: errorTextSize) }
}
