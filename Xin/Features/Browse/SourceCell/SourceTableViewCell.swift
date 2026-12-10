
//
//  SourceTableViewCell.swift
//  Aidoku (iOS)
//
//  Created by Skitty on 1/23/22.
//

import UIKit
import Nuke

protocol SourceCellDelegate: AnyObject {
    func getButtonPressed(cell: SourceTableViewCell)
    func warningButtonPressed(cell: SourceTableViewCell)
}

class SourceTableViewCell: UITableViewCell {
    var info: SourceInfo?
    var section: BrowseViewController.Section?
    weak var delegate: SourceCellDelegate?

    // Yomu 浏览页：图标 56pt，圆角 56 * 0.225 ≈ 12.6pt，带 1pt 细边框。
    private var iconSize: CGFloat = 56 {
        didSet {
            iconView.layer.cornerRadius = iconSize * 0.225
        }
    }

    // Yomu 白色大圆角卡片：圆角 24pt（YomuTheme.cardCornerRadius），左右留白 20pt，上下留白 6pt。
    private let cardView = UIView()
    private let labelStack = UIStackView()
    private let titleStack = UIStackView()
    private let trailingStack = UIStackView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let flagLabel = UILabel()
    private let badgeView = UIView()
    private let badgeLabel = UILabel()
    private let subtitleLabel = UILabel()
    private let warningButton = UIButton()
    private let chevronView = UIImageView()
    let getButton = GetButtonView()

    private var imageTask: ImageTask?

    var buttonTitle: String? {
        get {
            getButton.title
        }
        set {
            getButton.title = newValue
        }
    }

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        configure()
        constrain()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure() {
        // TODO: use contentConfiguration
        // 卡片样式：cell 本身透明，卡片是 cardView；选中态用卡片变色表示，
        // 不用系统默认的满宽灰色 selectedBackgroundView。
        backgroundColor = .clear
        contentView.backgroundColor = .clear
        selectedBackgroundView = UIView()
        accessoryType = .none

        cardView.backgroundColor = YomuTheme.cardBackgroundUIColor
        cardView.layer.cornerRadius = YomuTheme.cardCornerRadius
        cardView.layer.cornerCurve = .continuous
        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(cardView)

        iconView.image = UIImage(named: "MangaPlaceholder")
        iconView.clipsToBounds = true
        iconView.layer.cornerRadius = iconSize * 0.225
        iconView.layer.cornerCurve = .continuous
        iconView.layer.borderColor = UIColor.quaternarySystemFill.cgColor
        iconView.layer.borderWidth = 1
        iconView.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(iconView)

        labelStack.distribution = .equalSpacing
        labelStack.axis = .vertical
        labelStack.spacing = 4
        labelStack.alignment = .leading
        labelStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(labelStack)

        titleStack.distribution = .fill
        titleStack.axis = .horizontal
        titleStack.spacing = 6
        titleStack.alignment = .center
        labelStack.addArrangedSubview(titleStack)

        titleLabel.font = .systemFont(ofSize: 17, weight: .semibold)
        titleStack.addArrangedSubview(titleLabel)

        // 语言国旗，如 zh -> 🇨🇳；多语言或未知语言时隐藏。
        flagLabel.font = .systemFont(ofSize: 17)
        titleStack.addArrangedSubview(flagLabel)

        // 18+ 徽章：红字 #FF2D55 + 浅粉底（红 12% 透明）。
        badgeView.backgroundColor = YomuTheme.accentUIColor.withAlphaComponent(0.12)
        badgeView.layer.cornerRadius = 6
        badgeView.layer.cornerCurve = .continuous

        badgeLabel.text = "18+"
        badgeLabel.textColor = YomuTheme.accentUIColor
        badgeLabel.font = .systemFont(ofSize: 12, weight: .semibold)
        badgeLabel.textAlignment = .center
        badgeLabel.translatesAutoresizingMaskIntoConstraints = false
        badgeView.addSubview(badgeLabel)
        titleStack.addArrangedSubview(badgeView)

        subtitleLabel.font = .systemFont(ofSize: 15)
        subtitleLabel.textColor = .secondaryLabel
        labelStack.addArrangedSubview(subtitleLabel)

        trailingStack.distribution = .fill
        trailingStack.axis = .horizontal
        trailingStack.spacing = 12
        trailingStack.alignment = .center
        trailingStack.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(trailingStack)

        let warningConfig = UIImage.SymbolConfiguration(pointSize: 16, weight: .regular)
        let warningImage = UIImage(systemName: "exclamationmark.triangle", withConfiguration: warningConfig)
        warningButton.setImage(warningImage, for: .normal)
        warningButton.addTarget(self, action: #selector(warningPressed), for: .touchUpInside)
        warningButton.tintColor = .systemGray3
        warningButton.translatesAutoresizingMaskIntoConstraints = false
        trailingStack.addArrangedSubview(warningButton)

        getButton.button.addTarget(self, action: #selector(getPressed), for: .touchUpInside)
        getButton.translatesAutoresizingMaskIntoConstraints = false
        trailingStack.addArrangedSubview(getButton)

        // Yomu 的 chevron 在卡片内部、右侧约 20pt 处；不用系统 accessory。
        let chevronConfig = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        chevronView.image = UIImage(systemName: "chevron.right", withConfiguration: chevronConfig)
        chevronView.tintColor = .tertiaryLabel
        chevronView.contentMode = .scaleAspectFit
        chevronView.translatesAutoresizingMaskIntoConstraints = false
        trailingStack.addArrangedSubview(chevronView)
    }

    func constrain() {
        NSLayoutConstraint.activate([
            // 卡片：左右留白 20pt，上下留白 6pt（行间距 12pt）。
            cardView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            cardView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),
            cardView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 6),
            cardView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),

            // 图标 56pt，卡片内边距：左 20pt，上下各 24pt。
            iconView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 20),
            iconView.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 24),
            iconView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -24),
            iconView.widthAnchor.constraint(equalToConstant: iconSize),
            iconView.heightAnchor.constraint(equalToConstant: iconSize),

            labelStack.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 16),
            labelStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingStack.leadingAnchor, constant: -12),
            labelStack.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),

            badgeLabel.centerYAnchor.constraint(equalTo: badgeView.centerYAnchor),
            badgeLabel.centerXAnchor.constraint(equalTo: badgeView.centerXAnchor),
            badgeView.widthAnchor.constraint(equalTo: badgeLabel.widthAnchor, constant: 10),
            badgeView.heightAnchor.constraint(equalTo: badgeLabel.heightAnchor, constant: 4),

            trailingStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -20),
            trailingStack.centerYAnchor.constraint(equalTo: cardView.centerYAnchor),

            warningButton.widthAnchor.constraint(equalToConstant: 24),
            warningButton.heightAnchor.constraint(equalToConstant: 24),

            getButton.widthAnchor.constraint(equalTo: getButton.backgroundView.widthAnchor),
            getButton.heightAnchor.constraint(equalToConstant: 28),

            // 卡片高 104pt（24 + 56 + 24），加上下留白 6pt，行高 116pt。
            contentView.heightAnchor.constraint(equalToConstant: 116)
        ])
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        imageTask?.cancel()
        info = nil
        flagLabel.text = nil
        iconView.image = UIImage(named: "MangaPlaceholder")
    }

    override func setEditing(_ editing: Bool, animated: Bool) {
        super.setEditing(editing, animated: animated)
        // enable highlighting while editing for disabled source cells
        if editing {
            selectionStyle = .default
        } else {
            let disabled = info?.disabled ?? false || section == .updates
            selectionStyle = disabled ? .none : .default
        }
    }

    override func setHighlighted(_ highlighted: Bool, animated: Bool) {
        super.setHighlighted(highlighted, animated: animated)
        updateCardHighlight()
    }

    override func setSelected(_ selected: Bool, animated: Bool) {
        super.setSelected(selected, animated: animated)
        updateCardHighlight()
    }

    private func updateCardHighlight() {
        let highlighted = isHighlighted || isSelected
        cardView.backgroundColor = highlighted ? .systemGray5 : YomuTheme.cardBackgroundUIColor
    }

    func setSourceInfo(_ info: SourceInfo, section: BrowseViewController.Section, sourceListName: String? = nil) {
        self.info = info
        self.section = section

        titleLabel.text = info.name
        flagLabel.text = Self.flagEmoji(for: info.languages)
        flagLabel.isHidden = flagLabel.text == nil
        badgeView.isHidden = info.contentRating != .primarilyNsfw
        // 副文案：版本号 + 来源列表名；列表名还没加载到时退回语言名。
        let listName = sourceListName ?? SourceLanguage.displayName(for: SourceLanguage.primaryCode(for: info.languages))
        subtitleLabel.text = "v" + String(info.version) + " · " + listName

        warningButton.isHidden = !info.external || info.externalInfo != nil
        getButton.isHidden = section != .updates
        buttonTitle = NSLocalizedString("BUTTON_UPDATE")

        contentView.alpha = info.disabled ? 0.45 : 1
        chevronView.isHidden = info.disabled || section == .updates
        selectionStyle = info.disabled || section == .updates ? .none : .default

        imageTask?.cancel()

        // load icon
        if let iconUrl = info.iconUrl {
            Task {
                await loadIcon(url: iconUrl)
            }
        } else {
            switch info.sourceId {
                case LocalSourceRunner.sourceKey:
                    iconView.image = UIImage.local
                case let x where x.hasPrefix(KomgaSourceRunner.sourceKeyPrefix):
                    iconView.image = UIImage.komga
                case let x where x.hasPrefix(KavitaSourceRunner.sourceKeyPrefix):
                    iconView.image = UIImage.kavita
                case let x where x.hasPrefix(SuwayomiSourceRunner.sourceKeyPrefix):
                    iconView.image = UIImage.suwayomi
                default:
                    break
            }
        }
    }

    /// 语言代码 -> 国旗 emoji：取该语言主要地区的区旗，如 zh -> 🇨🇳。
    /// 多语言或未知语言返回 nil（不显示国旗）。
    private static func flagEmoji(for languages: [String]) -> String? {
        let regionCode: String
        switch SourceLanguage.normalized(SourceLanguage.primaryCode(for: languages)) {
            case "zh", "yue": regionCode = "CN"
            case "en": regionCode = "US"
            case "ja": regionCode = "JP"
            case "ko": regionCode = "KR"
            case "es": regionCode = "ES"
            case "fr": regionCode = "FR"
            case "de": regionCode = "DE"
            case "it": regionCode = "IT"
            case "pt": regionCode = "BR"
            case "ru": regionCode = "RU"
            case "uk": regionCode = "UA"
            case "th": regionCode = "TH"
            case "vi": regionCode = "VN"
            case "id": regionCode = "ID"
            case "ms": regionCode = "MY"
            case "tl", "fil": regionCode = "PH"
            case "ar": regionCode = "SA"
            case "hi", "ta": regionCode = "IN"
            case "tr": regionCode = "TR"
            case "nl": regionCode = "NL"
            case "pl": regionCode = "PL"
            case "sv": regionCode = "SE"
            case "da": regionCode = "DK"
            case "fi": regionCode = "FI"
            case "no", "nb": regionCode = "NO"
            case "cs": regionCode = "CZ"
            case "hu": regionCode = "HU"
            case "ro": regionCode = "RO"
            case "el": regionCode = "GR"
            case "he": regionCode = "IL"
            case "bn": regionCode = "BD"
            case "my": regionCode = "MM"
            case "km": regionCode = "KH"
            case "lo": regionCode = "LA"
            case "mn": regionCode = "MN"
            default: return nil
        }
        // Regional Indicator Symbols: U+1F1E6 + (letter - "A").
        let scalars = regionCode.unicodeScalars.compactMap { scalar in
            UnicodeScalar(0x1F1E6 + scalar.value - 65)
        }
        guard scalars.count == 2 else { return nil }
        return String(String.UnicodeScalarView(scalars))
    }

    private func loadIcon(url: URL) async {
        let request = ImageRequest(
            url: url,
            processors: [DownsampleProcessor(width: bounds.width)]
        )
        let wasCached = ImagePipeline.shared.cache.containsCachedImage(for: request)

        imageTask = ImagePipeline.shared.loadImage(with: request) { [weak self] result in
            guard let self else { return }
            switch result {
                case .success(let response):
                    Task { @MainActor in
                        if wasCached {
                            self.iconView.image = response.image
                        } else {
                            UIView.transition(with: self.iconView, duration: 0.3, options: .transitionCrossDissolve) {
                                self.iconView.image = response.image
                            }
                        }
                    }
                case .failure:
                    imageTask = nil
            }
        }
    }

    @objc func getPressed() {
        delegate?.getButtonPressed(cell: self)
    }

    @objc func warningPressed() {
        delegate?.warningButtonPressed(cell: self)
    }
}
