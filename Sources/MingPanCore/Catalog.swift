import Foundation

private func makeRule(
    id: String,
    category: CleanupCategory,
    title: String,
    path: String,
    symbol: String,
    risk: RiskLevel = .safe,
    expandsChildren: Bool = false,
    purpose: String,
    why: String,
    impact: String,
    advice: String? = nil
) -> CatalogRule {
    CatalogRule(
        id: id,
        category: category,
        title: title,
        pathTemplate: path,
        symbolName: symbol,
        risk: risk,
        isCleanable: risk != .reference,
        expandsChildren: expandsChildren,
        purpose: purpose,
        why: why,
        impact: impact,
        advice: advice
    )
}

public enum Catalog {
    /// The complete, reviewed path catalog. Every cleanable target lives in the user's home
    /// directory. System locations are reference-only on purpose.
    public static let all: [CatalogRule] = [
        // MARK: - 缓存与日志

        makeRule(
            id: "user-caches",
            category: .caches,
            title: "应用缓存",
            path: "~/Library/Caches",
            symbol: "shippingbox",
            expandsChildren: true,
            purpose: "各个 App 为了加快加载而保存的临时数据：网页资源、缩略图、模型索引、下载分片等。",
            why: "这些内容可以由 App 重新生成；清理不会删除文档、照片、聊天记录或账号。",
            impact: "下次打开相关 App 或页面会稍慢，部分离线内容需要联网重新下载。清理时建议先退出对应的 App。",
            advice: "pip、JetBrains、Google 等占用较大的缓存会在这里单独列出；只列没有专属说明的缓存。"
        ),
        makeRule(
            id: "user-logs",
            category: .caches,
            title: "应用日志",
            path: "~/Library/Logs",
            symbol: "doc.text.magnifyingglass",
            expandsChildren: true,
            purpose: "应用、安装器和系统组件写出的运行日志、崩溃报告。",
            why: "日志只用于排查问题，不是工作文件；删除不会影响 App 正常运行。",
            impact: "以后再遇到问题时，可用于定位原因的历史日志会减少。"
        ),
        makeRule(
            id: "google-cache",
            category: .caches,
            title: "Chrome / Google 缓存",
            path: "~/Library/Caches/Google",
            symbol: "globe",
            purpose: "Chrome 等 Google 应用的网页资源、图片和代码缓存。",
            why: "缓存可以重新生成；书签、密码、扩展和登录状态保存在其他位置，不会被这次清理删除。",
            impact: "首次重新打开网页会慢一些，部分离线页面需要重新联网。建议先退出 Chrome。",
            advice: "书签、密码等用户数据在 Application Support 或钥匙串中，不在这个缓存目录里。"
        ),
        makeRule(
            id: "firefox-cache",
            category: .caches,
            title: "Firefox 缓存",
            path: "~/Library/Caches/Firefox",
            symbol: "flame",
            purpose: "Firefox 的网页资源、图片和代码缓存。",
            why: "缓存可以重新生成；浏览历史、书签、密码和扩展数据保存在其他位置。",
            impact: "首次重新打开网页会变慢，离线缓存需要重新下载。"
        ),

        // MARK: - 开发工具

        makeRule(
            id: "pip-cache",
            category: .developer,
            title: "pip 下载缓存",
            path: "~/Library/Caches/pip",
            symbol: "shippingbox",
            purpose: "pip 下载的 Python 包（wheel / sdist）与包的 HTTP 缓存。",
            why: "这些包可以从 PyPI 重新下载；清理不会卸载已安装的包，也不会删除虚拟环境或项目代码。",
            impact: "下次安装或升级 Python 包需要重新联网下载；完全离线安装可能暂时失败。",
            advice: "也可以使用 `pip cache purge` 达到同样目的。"
        ),
        makeRule(
            id: "homebrew-cache",
            category: .developer,
            title: "Homebrew 下载缓存",
            path: "~/Library/Caches/Homebrew",
            symbol: "cup.and.saucer",
            purpose: "Homebrew 下载的 bottle 安装包和源码压缩包缓存。",
            why: "安装包可以从 Homebrew 源重新下载；清理不会卸载已安装的软件，也不会删除配置。",
            impact: "下次安装或升级软件时需要重新下载，速度取决于网络。",
            advice: "Homebrew 自带的 `brew cleanup` 可以自动清理旧版本。"
        ),
        makeRule(
            id: "jetbrains-cache",
            category: .developer,
            title: "JetBrains IDE 缓存",
            path: "~/Library/Caches/JetBrains",
            symbol: "chevron.left.forwardslash.chevron.right",
            purpose: "IntelliJ IDEA、PyCharm、WebStorm 等 JetBrains IDE 的索引、编译缓存、插件和更新缓存。",
            why: "IDE 缓存可以重建；项目源码、Git 历史和 IDE 设置保存在项目目录与 Application Support，不在这个 Caches 目录里。",
            impact: "清理后第一次打开项目需要重新建立索引，IDE 会慢一阵；某些插件缓存会重新下载。",
            advice: "建议退出 JetBrains IDE 后再清理。"
        ),
        makeRule(
            id: "playwright-cache",
            category: .developer,
            title: "Playwright 浏览器",
            path: "~/Library/Caches/ms-playwright",
            symbol: "theatermasks",
            risk: .caution,
            purpose: "Playwright 下载的 Chromium、Firefox、WebKit 等浏览器二进制文件。",
            why: "可以删，但它不是普通的加速缓存：删除后 Playwright 测试会找不到对应浏览器，需要重新执行 `npx playwright install` 下载。",
            impact: "Playwright 自动化测试暂时无法运行，需要重新下载数百 MB 到 GB 的浏览器。",
            advice: "如果你近期还要跑 Playwright 测试，建议保留。"
        ),
        makeRule(
            id: "swiftpm-cache",
            category: .developer,
            title: "SwiftPM 依赖缓存",
            path: "~/Library/Caches/org.swift.swiftpm",
            symbol: "swift",
            purpose: "Swift Package Manager 缓存的依赖仓库和构建产物。",
            why: "依赖可以从远端重新获取，缓存可以重新生成；不会删除项目源码和 Package.swift。",
            impact: "下次解析依赖需要重新拉取，首次构建变慢；离线环境可能构建失败。"
        ),
        makeRule(
            id: "cocoapods-cache",
            category: .developer,
            title: "CocoaPods 缓存",
            path: "~/Library/Caches/CocoaPods",
            symbol: "shippingbox",
            purpose: "CocoaPods 下载的 Pod 源码与 spec 缓存。",
            why: "Pod 可以从源重新下载；清理不会删除项目中的 Pods 目录、Podfile 或已安装的依赖。",
            impact: "下次 `pod install` 需要重新下载部分 Pod，离线时可能失败。"
        ),
        makeRule(
            id: "yarn-cache",
            category: .developer,
            title: "Yarn 包缓存",
            path: "~/Library/Caches/Yarn",
            symbol: "circle.hexagongrid",
            purpose: "Yarn 保存的 npm 包 tarball 缓存。",
            why: "包可以从 registry 重新下载；清理不会删除项目的 node_modules。",
            impact: "下次安装依赖需要重新联网下载。"
        ),
        makeRule(
            id: "npm-cache",
            category: .developer,
            title: "npm 下载缓存",
            path: "~/.npm/_cacache",
            symbol: "shippingbox",
            purpose: "npm 保存的包元数据和 tarball 缓存。",
            why: "包可以从 registry 重新获取；不会删除已安装的 node_modules 或 package.json。",
            impact: "下次 npm install 需要重新联网下载；离线安装可能失败。",
            advice: "也可以使用 `npm cache clean --force`。"
        ),
        makeRule(
            id: "gradle-cache",
            category: .developer,
            title: "Gradle 依赖缓存",
            path: "~/.gradle/caches",
            symbol: "hammer",
            risk: .caution,
            purpose: "Gradle 下载的依赖包、插件和构建缓存。",
            why: "依赖可以从仓库重新下载；不会删除项目源码和 Gradle 配置。",
            impact: "首次构建会重新下载依赖并变慢，离线构建可能失败。",
            advice: "如果你需要离线构建，建议保留。"
        ),
        makeRule(
            id: "xcode-derived-data",
            category: .developer,
            title: "Xcode DerivedData",
            path: "~/Library/Developer/Xcode/DerivedData",
            symbol: "hammer",
            purpose: "Xcode 的编译中间产物、索引和日志。",
            why: "源码和工程文件不在这个目录；这些中间产物会在下次编译时重新生成。",
            impact: "第一次重新编译会明显变慢，索引需要重建。",
            advice: "如果正在 Xcode 中构建，建议先关闭项目再清理。"
        ),
        makeRule(
            id: "xcode-device-support",
            category: .developer,
            title: "iOS DeviceSupport",
            path: "~/Library/Developer/Xcode/iOS DeviceSupport",
            symbol: "iphone",
            purpose: "连接 iPhone / iPad 时生成的系统符号文件，用于调试。",
            why: "这些符号可以再次从设备生成；不会删除设备里的数据，也不影响已安装的 App。",
            impact: "删除后首次连接设备进行调试时需要重新准备符号，耗时较长。"
        ),
        makeRule(
            id: "simulator-caches",
            category: .developer,
            title: "模拟器运行时缓存",
            path: "~/Library/Developer/CoreSimulator/Caches",
            symbol: "iphone",
            purpose: "iOS Simulator 运行时生成的缓存。",
            why: "缓存可以重新生成；模拟器里安装的 App 和数据在 Devices 目录，不会被这次清理删除。",
            impact: "首次启动模拟器会变慢。"
        ),
        makeRule(
            id: "xcode-archives",
            category: .developer,
            title: "Xcode 历史归档",
            path: "~/Library/Developer/Xcode/Archives",
            symbol: "archivebox",
            risk: .caution,
            purpose: "你归档过的 App 构建包，以及用于调试的符号文件（dSYM）。",
            why: "如果旧构建已经不再需要，可以删除来释放较多空间；源码和 App Store 上已上传的版本不受影响。",
            impact: "删除后无法再从这些旧归档导出构建、调试或符号化崩溃报告。",
            advice: "确认最近没有需要回溯的发布版本后再删除。"
        ),
        makeRule(
            id: "simulator-devices",
            category: .developer,
            title: "模拟器设备与数据",
            path: "~/Library/Developer/CoreSimulator/Devices",
            symbol: "iphone",
            risk: .reference,
            purpose: "各个模拟器的设备数据、已安装 App 和本地文件。",
            why: "直接删除整个目录会丢失所有模拟器里的 App 数据，不适合作为普通缓存清理。",
            impact: "所有模拟器设备及其中的本地 App 数据都会消失，需要重新创建。",
            advice: "在 Xcode → Window → Devices and Simulators 中删除不用的模拟器，或运行 `xcrun simctl delete unavailable`。"
        ),
        makeRule(
            id: "docker-disk-image",
            category: .developer,
            title: "Docker 磁盘镜像",
            path: "~/Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw",
            symbol: "shippingbox",
            risk: .reference,
            purpose: "Docker Desktop 的 Linux 虚拟机磁盘镜像，本地镜像、容器、卷和构建缓存都存放在里面。",
            why: "直接删除会丢失全部 Docker 本地数据，且可能让 Docker Desktop 无法正常启动；它不是普通缓存文件。",
            impact: "所有本地镜像、容器、卷和构建缓存都会丢失。",
            advice: "用 Docker Desktop 的清理功能，或 `docker system prune` / `docker builder prune`；不要手动删除 Docker.raw。"
        ),

        // MARK: - 备份与用户文件

        makeRule(
            id: "trash",
            category: .protectedData,
            title: "废纸篓",
            path: "~/.Trash",
            symbol: "trash",
            risk: .reference,
            purpose: "已经从其他位置删除、但还没有永久清理的文件。",
            why: "本工具不会替你清倒废纸篓；其中可能混有误删的文件，清倒后无法恢复。",
            impact: "里面的文件会被永久删除。",
            advice: "在访达中打开废纸篓，确认内容后手动清倒。"
        ),
        makeRule(
            id: "mobile-backup",
            category: .protectedData,
            title: "iPhone / iPad 本地备份",
            path: "~/Library/Application Support/MobileSync/Backup",
            symbol: "externaldrive",
            risk: .reference,
            purpose: "通过访达或 iTunes 创建的 iPhone / iPad 本地备份。",
            why: "这可能是设备唯一的一份完整备份；iCloud 备份不一定包含全部数据，删除后无法恢复。",
            impact: "本机上的设备备份会永久丢失。",
            advice: "先在访达中确认哪一份是最新备份，再在设备管理中删除旧备份。"
        ),
        makeRule(
            id: "mail-data",
            category: .protectedData,
            title: "邮件本地数据",
            path: "~/Library/Mail",
            symbol: "envelope",
            risk: .reference,
            purpose: "「邮件」App 的本地邮箱数据库、已下载邮件和附件。",
            why: "本地归档邮件可能只存在于这台 Mac；清空后需要从服务器重新同步，本地归档无法恢复。",
            impact: "本地邮件、附件和邮箱索引会丢失，可能需要重新下载。",
            advice: "在邮件 App 里逐个邮箱清理不需要的邮件，或移除不用的账号。"
        ),
        makeRule(
            id: "messages-data",
            category: .protectedData,
            title: "信息本地数据",
            path: "~/Library/Messages",
            symbol: "message",
            risk: .reference,
            purpose: "「信息」App 的对话数据库、图片和附件。",
            why: "这里包含聊天记录与媒体文件；删除后不会从 Apple 服务器完整补回。",
            impact: "本机上的聊天记录和附件会丢失。",
            advice: "在信息 App 中删除不再需要的对话和附件。"
        ),
        makeRule(
            id: "downloads",
            category: .protectedData,
            title: "下载文件夹",
            path: "~/Downloads",
            symbol: "arrow.down.circle",
            risk: .reference,
            purpose: "浏览器和 App 下载到本机的文件。",
            why: "这是你的个人文件，不是缓存；可能包含工作资料、发票、安装包等重要内容。",
            impact: "文件会被永久删除，且可能无法重新下载。",
            advice: "按修改时间排序后自己筛选；不要整目录删除。"
        ),
        makeRule(
            id: "steam-games",
            category: .protectedData,
            title: "Steam 游戏数据",
            path: "~/Library/Application Support/Steam/steamapps",
            symbol: "gamecontroller",
            risk: .reference,
            purpose: "Steam 下载的游戏文件、部分本地存档和创意工坊内容。",
            why: "删除会使游戏需要重新下载，部分只保存在本机的存档可能丢失。",
            impact: "游戏需要重新下载，本地存档和创意工坊内容可能丢失。",
            advice: "在 Steam 客户端里卸载不玩的游戏，或使用 Steam 的存储管理。"
        ),

        // MARK: - 系统路径（只读说明）

        makeRule(
            id: "library-caches",
            category: .system,
            title: "系统级应用缓存",
            path: "/Library/Caches",
            symbol: "building.columns",
            risk: .reference,
            purpose: "所有用户共享的系统级应用缓存。",
            why: "这里需要管理员权限，且可能正被系统服务或其他用户使用；批量删除不属于普通用户清理范围。",
            impact: "可能造成正在运行的服务异常，或需要管理员权限才能修复。",
            advice: "交给 macOS 和各 App 自行管理；本工具不会清理这个目录。"
        ),
        makeRule(
            id: "system-library-caches",
            category: .system,
            title: "macOS 系统缓存",
            path: "/System/Library/Caches",
            symbol: "cpu",
            risk: .reference,
            purpose: "macOS 自身的系统缓存。",
            why: "属于受保护的只读系统卷，误操作会破坏系统；macOS 会自行管理这些缓存。",
            impact: "可能影响系统稳定，且通常无法直接修改。",
            advice: "不需要手动清理。"
        ),
        makeRule(
            id: "swap",
            category: .system,
            title: "虚拟内存与休眠镜像",
            path: "/private/var/vm",
            symbol: "memorychip",
            risk: .reference,
            purpose: "macOS 的虚拟内存交换文件（swap）和休眠镜像。",
            why: "由内核动态管理；删除 swap 会影响正在运行的程序和系统稳定性。",
            impact: "系统可能异常、休眠失败，甚至需要重启。",
            advice: "无需清理，系统会根据内存压力自动收缩。"
        )
    ]

    public static var rulesByCategory: [(category: CleanupCategory, rules: [CatalogRule])] {
        CleanupCategory.allCases.map { category in
            (category, all.filter { $0.category == category })
        }
    }
}
