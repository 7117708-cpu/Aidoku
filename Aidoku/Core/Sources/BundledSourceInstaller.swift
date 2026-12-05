//
//  BundledSourceInstaller.swift
//  Aidoku
//
//  Installs the source package bundled with this dedicated build
//  (zh.msxhm, 漫小肆韓漫) the first time the app launches.
//

import Foundation

enum BundledSourceInstaller {
    /// Source id of the bundled package (see Payload/source.json inside the .aix).
    static let sourceKey = "zh.msxhm"
    static let packageExtension = "aix"

    /// Installs the bundled source unless it is already installed.
    ///
    /// The check goes through the same Core Data registry `importSource` writes
    /// to, so this is a no-op on every later launch and after the user removes
    /// and re-imports any version of the source manually. Installing through
    /// `SourceManager.importSource` means the source afterwards behaves like
    /// any normally installed source (library, settings, and updating by
    /// importing a newer .aix all keep working).
    static func installIfNeeded() async {
        let missing = await SourceManager.shared.missingExternalSourceKeys(in: [sourceKey])
        guard missing.contains(sourceKey) else { return }

        // File-system synchronized groups may copy the package into a
        // subdirectory of the bundle, so search recursively instead of
        // assuming a fixed location.
        guard
            let url = Bundle.main.urls(forResourcesWithExtension: packageExtension, subdirectory: nil)?
                .first(where: { $0.lastPathComponent.contains(sourceKey) || $0.lastPathComponent.hasPrefix("zh.msxhm") })
        else {
            LogManager.logger.error("Bundled source package not found in app bundle")
            return
        }

        if await SourceManager.shared.importSource(from: url) == nil {
            LogManager.logger.error("Failed to install bundled source \(sourceKey)")
        }
    }
}
