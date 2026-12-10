
//
//  YomuBrowseTabIcon.swift
//  Xin
//
//  Yomu 浏览 tab 图标：实心圆 + 白指南针。原图标是 Yomu 的专有美术资源，
//  这里用代码等效绘制，不搬原文件。
//
//  画成 .alwaysOriginal 双图（选中/未选中各一张）：圆按选中态着色
//  （未选中黑 / 选中 #FF2D55），针始终纯白。模板蒙版做不到这一点——
//  针镂空处会透出药丸底色（选中时灰、未选中时白），不是纯白。
//  调用方把两张图分别挂到 image / selectedImage 上。
//
//  iOS 26.0 的 UITab 没有 selectedImage（26.1 才有，见下）：26.0 下退回
//  模板蒙版（makeTemplateImage），由 tab bar tint 着色；26.1+ 走双图。
//  UITabBarItem 的 selectedImage 自 iOS 7 就有，低版本分支直接用双图。
//

import UIKit

enum YomuBrowseTabIcon {
    /// 图标画布 28pt（规格图标约 26–28pt）。
    private static let canvasSize = CGSize(width: 28, height: 28)

    /// .alwaysOriginal 图：圆按选中态着色，针始终纯白。
    static func makeImage(selected: Bool) -> UIImage? {
        let size = canvasSize
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { _ in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            // 实心圆：未选中黑（深色下白，随 .label 走）、选中 #FF2D55
            let discColor: UIColor = selected ? YomuTheme.accentUIColor : .label
            let disc = UIBezierPath(
                arcCenter: center,
                radius: 13.5,
                startAngle: 0,
                endAngle: .pi * 2,
                clockwise: true
            )
            discColor.setFill()
            disc.fill()

            // 指南针针：旋转约 45° 的菱形，东北长、西南短。
            // 按规格画法：东北半（针尖 + 两侧角）白色实心，
            // 西南半（针尖 + 两侧角）白色空心描边。
            let northTip = CGPoint(x: center.x + 7.5, y: center.y - 7.5)
            let southTip = CGPoint(x: center.x - 5.5, y: center.y + 5.5)
            let eastCorner = CGPoint(x: center.x + 2.5, y: center.y + 2.5)
            let westCorner = CGPoint(x: center.x - 2.5, y: center.y - 2.5)

            let northHalf = UIBezierPath()
            northHalf.move(to: northTip)
            northHalf.addLine(to: eastCorner)
            northHalf.addLine(to: westCorner)
            northHalf.close()
            UIColor.white.setFill()
            northHalf.fill()

            let southHalf = UIBezierPath()
            southHalf.move(to: southTip)
            southHalf.addLine(to: eastCorner)
            southHalf.addLine(to: westCorner)
            southHalf.close()
            southHalf.lineWidth = 1.2
            southHalf.lineJoinStyle = .round
            UIColor.white.setStroke()
            southHalf.stroke()
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    /// 模板蒙版（圆实心、针形镂空）：仅 iOS 26.0 的 UITab 分支用，
    /// 该版本没有 selectedImage，一张图要靠 tab bar tint 兼顾选中/未选中。
    /// 针镂空处透出底色（选中时灰色药丸底、未选中时白底），是已知妥协。
    static func makeTemplateImage() -> UIImage? {
        let size = canvasSize
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let cgContext = context.cgContext
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            // 实心圆
            let disc = UIBezierPath(
                arcCenter: center,
                radius: 13.5,
                startAngle: 0,
                endAngle: .pi * 2,
                clockwise: true
            )
            UIColor.black.setFill()
            disc.fill()
            // 指南针针形镂空：指向东北的菱形针，东北长、西南短
            cgContext.setBlendMode(.destinationOut)
            let needle = UIBezierPath()
            needle.move(to: CGPoint(x: center.x + 7.5, y: center.y - 7.5)) // 东北针尖
            needle.addLine(to: CGPoint(x: center.x + 2.5, y: center.y + 2.5)) // 东南侧角
            needle.addLine(to: CGPoint(x: center.x - 5.5, y: center.y + 5.5)) // 西南针尖
            needle.addLine(to: CGPoint(x: center.x - 2.5, y: center.y - 2.5)) // 西北侧角
            needle.close()
            UIColor.black.setFill()
            needle.fill()
        }
        return image.withRenderingMode(.alwaysTemplate)
    }
}
