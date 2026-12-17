import Foundation
import Testing
@testable import MingPanCore

@Suite("动态壁纸")
struct AerialServiceTests {
    @Test("解析本地视频、预览、名称和当前壁纸")
    func scansLocalAssets() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let root = home.appendingPathComponent("idleassetsd", isDirectory: true)
        let id1 = UUID().uuidString
        let id2 = UUID().uuidString
        let id3 = UUID().uuidString

        let entries: [String: Any] = [
            "assets": [
                [
                    "id": id1,
                    "localizedNameKey": "A001_NAME",
                    "accessibilityLabel": "Sequoia Sunrise",
                    "includeInShuffle": true,
                    "categories": ["CAT1"],
                    "subcategories": ["SUB1"]
                ],
                [
                    "id": id2,
                    "localizedNameKey": "A002_NAME",
                    "accessibilityLabel": "Antarctica",
                    "includeInShuffle": true,
                    "categories": ["CAT1"]
                ],
                [
                    "id": id3,
                    "localizedNameKey": "A003_NAME",
                    "accessibilityLabel": "Not Downloaded",
                    "categories": ["CAT1"]
                ]
            ],
            "categories": [
                [
                    "id": "CAT1",
                    "localizedNameKey": "CAT1_NAME",
                    "subcategories": [
                        ["id": "SUB1", "localizedNameKey": "SUB1_NAME"]
                    ]
                ]
            ]
        ]
        try TestSupport.createDirectory("idleassetsd/Customer", in: home)
        try JSONSerialization.data(withJSONObject: entries)
            .write(to: root.appendingPathComponent("Customer/entries.json"), options: .atomic)

        let bundle = root.appendingPathComponent("Customer/TVIdleScreenStrings.bundle")
        let zh: [String: String] = [
            "A001_NAME": "红杉日出",
            "A002_NAME": "南极洲",
            "A003_NAME": "未下载",
            "CAT1_NAME": "风景",
            "SUB1_NAME": "红杉"
        ]
        let en: [String: String] = [
            "A001_NAME": "Sequoia Sunrise",
            "A002_NAME": "Antarctica",
            "A003_NAME": "Not Downloaded",
            "CAT1_NAME": "Landscapes",
            "SUB1_NAME": "Sequoia"
        ]
        for (code, values) in [("zh_CN", zh), ("en", en)] {
            try TestSupport.createDirectory(
                "idleassetsd/Customer/TVIdleScreenStrings.bundle/\(code).lproj",
                in: home
            )
            let data = try PropertyListSerialization.data(
                fromPropertyList: values,
                format: .binary,
                options: 0
            )
            try data.write(
                to: bundle.appendingPathComponent("\(code).lproj/Localizable.nocache.strings"),
                options: .atomic
            )
        }
        try TestSupport.writeFile(
            "idleassetsd/Customer/4KSDR240FPS/\(id1).mov",
            bytes: 4096,
            in: home
        )
        try TestSupport.writeFile(
            "idleassetsd/Customer/4KSDR240FPS/\(id2).mov",
            bytes: 8192,
            in: home
        )
        try TestSupport.writeFile(
            "idleassetsd/snapshots/asset-preview-\(id1).jpg",
            bytes: 256,
            in: home
        )

        let indexURL = home.appendingPathComponent("Index.plist")
        let index: [String: Any] = [
            "AllSpacesAndDisplays": [
                "Linked": [
                    "Content": [
                        "Shuffle": ["Type": "continous"]
                    ]
                ]
            ]
        ]
        try PropertyListSerialization.data(
            fromPropertyList: index,
            format: .xml,
            options: 0
        ).write(to: indexURL, options: .atomic)

        let currentURL = root.appendingPathComponent("Customer/4KSDR240FPS/\(id1).mov")
        let report = AerialService.scan(
            root: root,
            language: .chinese,
            currentWallpaperURL: currentURL,
            indexURL: indexURL,
            autoDownloadDisabled: true
        )

        #expect(report.currentAssetID == id1)
        #expect(report.currentName == "红杉日出")
        #expect(report.isShuffle)
        #expect(report.autoDownloadDisabled)
        #expect(report.downloadedCount == 2)
        #expect(report.downloadedBytes == 12288)

        let current = try #require(report.assets.first { $0.id == id1 })
        #expect(current.isCurrent)
        #expect(current.isDownloaded)
        #expect(current.name == "红杉日出")
        #expect(current.englishName == "Sequoia Sunrise")
        #expect(current.category == "风景")
        #expect(current.subcategory == "红杉")
        #expect(current.previewPath != nil)

        let second = try #require(report.assets.first { $0.id == id2 })
        #expect(second.name == "南极洲")
        #expect(second.isDownloaded)
        #expect(second.videoPath != nil)
        #expect(second.bytes == 8192)

        let third = try #require(report.assets.first { $0.id == id3 })
        #expect(!third.isDownloaded)
        #expect(third.videoPath == nil)
        #expect(report.assets.first?.id == id1)

        let zhEnglish = AerialService.scan(
            root: root,
            language: .english,
            currentWallpaperURL: nil,
            indexURL: nil,
            autoDownloadDisabled: false
        )
        #expect(zhEnglish.assets.first { $0.id == id1 }?.name == "Sequoia Sunrise")
    }

    @Test("移除只接受已下载的 UUID 视频，并生成安全命令")
    func removalCommands() throws {
        let home = try TestSupport.makeTemporaryHome()
        defer { TestSupport.remove(home) }
        let root = home.appendingPathComponent("idleassetsd", isDirectory: true)
        let id = UUID().uuidString
        try TestSupport.writeFile(
            "idleassetsd/Customer/4KSDR240FPS/\(id).mov",
            bytes: 1024,
            in: home
        )
        try TestSupport.writeFile(
            "idleassetsd/Customer/4KSDR240FPS/not-a-uuid.mov",
            bytes: 1024,
            in: home
        )
        let missing = UUID().uuidString
        let paths = AerialService.removalPaths(
            for: [id, missing, "not-a-uuid", "../../etc/passwd"],
            root: root
        )
        #expect(paths == [root.appendingPathComponent("Customer/4KSDR240FPS/\(id).mov").path])

        let command = try #require(AerialService.removalShellCommand(paths: paths))
        #expect(command.hasPrefix("/bin/rm -f -- '"))
        #expect(command.contains(id))

        let script = AerialService.adminAppleScript(shellCommand: "echo \"hi\"")
        #expect(script.contains("with administrator privileges"))
        #expect(script.contains("\\\"hi\\\""))

        #expect(AerialService.autoDownloadCommand(disabled: true).contains("io.github.harithxu87.mingpan.aerialguard"))
        #expect(AerialService.autoDownloadCommand(disabled: true).contains("StartInterval"))
        #expect(AerialService.autoDownloadCommand(disabled: true).contains("launchctl disable system/com.apple.idleassetsd"))
        #expect(AerialService.autoDownloadCommand(disabled: false).contains("launchctl enable system/com.apple.idleassetsd"))
        #expect(AerialService.removalShellCommand(paths: []) == nil)
    }
}
