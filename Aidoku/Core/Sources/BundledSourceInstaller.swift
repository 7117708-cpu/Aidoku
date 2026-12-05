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
    /// UserDefaults key recording which bundled package file was last
    /// imported, so a rebuild shipping a newer package updates the source.
    private static let installedPackageDefaultsKey = "BundledSourceInstaller.installedPackage"

    static func installIfNeeded() async {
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

        // Install when the source is missing, and re-import (update) when
        // this build bundles a different package file than last time, e.g.
        // zh.msxhm-v13.aix replacing zh.msxhm-v11.aix.
        let packageName = url.lastPathComponent
        let missing = await SourceManager.shared.missingExternalSourceKeys(in: [sourceKey])
        let alreadyCurrent = UserDefaults.standard.string(forKey: installedPackageDefaultsKey) == packageName
        guard missing.contains(sourceKey) || !alreadyCurrent else { return }

        if await SourceManager.shared.importSource(from: url) != nil {
            UserDefaults.standard.set(packageName, forKey: installedPackageDefaultsKey)
        } else {
            LogManager.logger.error("Failed to install bundled source \(sourceKey)")
        }
    }
}
