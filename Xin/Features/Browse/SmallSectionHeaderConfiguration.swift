//
//  SmallSectionHeaderConfiguration.swift
//  Aidoku (iOS)
//
//  Created by Skitty on 12/31/22.
//

import UIKit

struct SmallSectionHeaderConfiguration: UIContentConfiguration {

    var title: String?

    func makeContentView() -> UIView & UIContentView {
        SmallSectionHeaderContentView(self)
    }

    func updated(for state: UIConfigurationState) -> Self {
        self
    }
}

class SmallSectionHeaderContentView: UIView, UIContentView {

    var configuration: UIContentConfiguration {
        didSet {
            configure()
        }
    }

    let titleLabel = UILabel()

    init(_ configuration: UIContentConfiguration) {
        self.configuration = configuration
        super.init(frame: .zero)

        // Yomu 浏览页分区标题：灰色小字（如“已安装 1 个”）。
        // 截图里标题左缘约 36pt，与卡片内图标左缘（卡片边距 20pt + 卡片内边距 20pt）大致对齐。
        titleLabel.font = .systemFont(ofSize: 15, weight: .medium)
        titleLabel.textColor = .secondaryLabel
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: topAnchor),
            titleLabel.bottomAnchor.constraint(equalTo: bottomAnchor),
            titleLabel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 36),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20)
        ])

        configure()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure() {
        guard let configuration = configuration as? SmallSectionHeaderConfiguration else { return }
        titleLabel.text = configuration.title
    }
}
