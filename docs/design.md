# MingDisk（明盘）设计说明

## 定位

MingDisk（中文名：明盘）是一款免费、离线、无订阅的 macOS 磁盘工具箱。常规清理维护一份可审查的路径词典，每条常用路径都写清楚 **作用、为什么可以删（或为什么不能直接删）、清理后的影响**；恢复和磁盘模式则使用废纸篓、Time Machine、APFS 快照和 `diskutil` 等系统能力。

目标用户是希望自己掌控 Mac、但不想为清理软件付费的普通用户和开发者。产品承诺是：**不自动清理、常规清理不删除白名单以外的路径、高级全盘扫描默认只读并二次确认、默认可恢复、永久删除必须再次确认。**

## 核心原则

1. **常规清理只清明白的东西**：常规清理目标来自内置路径词典；用户不能输入任意路径让程序删除。专业模式的全盘大文件和 Docker 分析是单独的高级流程：全盘扫描默认只读，Docker 移除只通过 Docker 命令行逐项确认，且都不会直接删除 Docker.raw。
2. **解释与清理同样重要**：路径卡片直接展示作用、可删原因、影响与建议，不把关键说明藏在付费墙、悬浮提示或外链里。
3. **默认可恢复**：清理默认使用系统废纸篓；选择“永久删除”需要额外勾选确认。
4. **保守处理**：备份、邮件、信息、Docker.raw、模拟器设备目录等只展示、只解释，不提供删除按钮，并给出更安全的替代做法。专业 Docker 分析只管理 Docker 内部镜像和容器，不直接删除 Docker.raw。
5. **完全本机**：没有网络请求、没有统计上报、没有账号体系。
6. **按经验分级**：新手模式隐藏全盘扫描、Docker 分析、卷检查、快照细节和深度恢复说明；专业模式显示这些工具，但保留必要警告。

## 功能范围（v1）

- 启动自动扫描；可重新扫描、搜索、按路径分类筛选；顶部容量摘要卡同时是风险筛选按钮（可安全清理／需确认／仅供了解），再次点击同一张卡片取消筛选。
- 顶部显示磁盘已用/可用空间、可安全清理、需确认、仅供了解的容量摘要；三张风险卡可点击筛选，选中态有强调边框和对勾。
- 路径卡片展示：名称、路径、风险徽标、作用、为什么可以删、清理后影响、建议。
- 可清理的路径拆成具体项目（例如缓存目录下的各个应用缓存），支持逐项勾选；只读路径不提供删除入口。
- 应用或缓存条目、应用专属路径卡片带 i 按钮；点击打开只读的应用资料窗口。
- 一键选中全部“可安全清理”项；标记为“需确认”的项只能逐项勾选。
- 清理确认页：在“移入废纸篓（可恢复，清倒废纸篓后释放）”和“永久删除（立即释放，不可恢复）”之间选择；涉及需确认项或永久删除时强制勾选确认。
- 清理后显示结果、失败数量与原因，并自动重新扫描。
- 需要完整磁盘访问权限时给出说明、打开系统设置的入口和重新扫描提示。
- 中英文界面和路径词典；默认跟随 macOS / 每应用语言设置，CLI 支持 `--lang`。
- 三种模式：清理、恢复、磁盘；侧栏切换。新手/专业等级持久化保存。
- 专业模式全盘大文件：只读扫描启动磁盘可写数据卷，开始前警告和确认；结果移入废纸篓前第二次确认；不永久删除。
- 专业 Docker 分析：查看 Docker.raw 大小、`docker system df`、具体镜像和容器信息；镜像/容器通过 Docker CLI 逐项确认后移除；镜像被容器使用时禁止移除；数据卷和构建缓存只统计。
- 专业工具菜单：专业模式可直接打开 Docker 分析和系统磁盘工具；磁盘模式仍保留磁盘工具入口。
- 恢复：废纸篓项目恢复到所选文件夹（复制，保留原文件）；打开时间机器；专业模式查看本地快照和 PhotoRec 说明。
- 磁盘：只读查看卷/物理磁盘容量、SMART 和介质错误；专业模式运行只读 `diskutil verifyVolume`；分区、修复和 First Aid 打开磁盘工具。
- CLI 伴随工具（`mingpan-cli`）用于打印扫描结果，不提供删除命令。

## 非目标（v1 不做）

- 常规清理不做全盘大文件扫描。专业模式提供单独的只读全盘扫描，但不负责判断文件是否适合删除，不提供永久删除。
- 常规清理不处理系统级目录（`/Library/Caches`、`/System/Library/Caches`、`/private/var/vm` 只展示并解释）；专业模式全盘扫描排除了 `/private/var/vm` 和独立系统卷，但仍可能列出 `/Library` 等系统数据。
- 不做自动清理、定时清理、后台常驻、菜单栏监控。
- 不清理浏览器历史、密码、书签、聊天记录，也不清理“应用残留”这类难以可靠判断的内容。
- 不删除废纸篓。废纸篓可由恢复模式复制文件，具体清倒仍由用户在访达中完成。
- 不实现已清空废纸篓后的原始恢复，不捆绑 PhotoRec/testdisk，不运行原始设备恢复。
- 不在应用内直接分区、修复或做底层坏道扫描；这些操作交给磁盘工具或专业工具。

## 架构

- `MingPanCore`：纯 Foundation Swift 库，包含路径词典、路径解析、目录大小计算、扫描引擎、清理引擎、应用资料库、已安装应用索引、磁盘服务、命令执行器、大文件扫描、恢复和盘片信息解析。可单测，不依赖 UI。
- `MingPan`：SwiftUI 原生应用，只负责状态、呈现和用户确认。界面不直接拼路径、不直接删除文件。
- `MingPanCLI`：调用 `MingPanCore` 的只读扫描工具，支持中英文输出。
- 本地化：`AppEnvironment` 决定运行语言；`Catalog.english` 提供完整英文词典；UI 使用 `en.lproj` / `zh-Hans.lproj` 的 `Localizable.strings` 与 `InfoPlist.strings`；应用英文显示名为 MingDisk。侧栏地球按钮写入应用级语言覆盖并重启应用，`跟随系统` 时清除覆盖，回到 macOS 每应用语言。
- Swift Package Manager 构建；脚本打包成 `.app`，ad-hoc 签名，无需付费开发者账号。

### 扫描数据流

1. 路径词典提供 `CatalogRule`（路径、解释、风险、是否可清理、是否展开子目录）。
2. `ScanEngine` 解析 `~` 和系统绝对路径，检查存在性；遇到符号链接跳过，避免统计到链接目标。
3. 对可展开的父目录（如 `~/Library/Caches`），按一级子项计算大小；如果某个子路径已有专属规则（如 `pip`、`JetBrains`），父目录跳过它，避免重复统计。
4. 每个条目得到字节数、文件数和读取错误数；读取失败不会让整体扫描失败，只会产生警告。
5. 结果按规则增量回传 UI，同时按规则顺序排序；只有完整结果才用于最终选择。
6. 清理时 `Cleaner` 再次校验：规则必须可清理、条目必须位于规则白名单路径内、展开条目必须是父目录的直接子项。

### 清理数据流

1. UI 汇总选中条目并打开确认页。
2. 用户选择清理方式并完成必要确认。
3. `Cleaner` 逐项调用 `FileManager.trashItem`（移入废纸篓，保留可恢复路径）或 `FileManager.removeItem`（永久删除）。
4. 返回成功、失败、跳过数量及失败原因；UI 展示结果并重新扫描。

### 应用资料数据流

1. `AppProfileCatalog` 提供中英文应用资料，按规则 ID、缓存目录别名、Bundle ID 或 Bundle ID 前缀匹配；`LarkShell`、`*.ShipIt`、`*.BundleMigration` 等辅助名称也有专门说明。
2. `InstalledAppsIndex` 扫描 `/Applications`、`~/Applications` 和 `/System/Applications` 中的 `.app` 元数据，读取名称、版本、Bundle ID 和版权信息；它只在后台预热或用户打开资料窗口时工作。
3. `AppProfileResolver` 生成只读资料：已知开发者、用途、目录关系、已安装应用版本和官网；未收录但本机已安装的应用只显示应用包元数据；完全无法识别的目录明确标记为未验证。
4. 资料窗口不会修改清理规则、选择或路径守卫；版本来自已安装应用，不推测缓存目录中的版本。打开官网会交给默认浏览器处理，应用自身不请求网络。

### 高级大文件数据流

1. 仅专业模式可从清理页打开。`LargeFilesSheet` 首先显示警告；必须勾选确认后才能启动。
2. `LargeFileScanner` 以异步只读方式遍历启动磁盘可写数据卷的元数据，只记录最大的 N 个普通文件；跳过符号链接、虚拟内存、其他卷和系统元数据目录。
3. 结果页允许逐项勾选；移入废纸篓前再次弹出确认并勾选；仅调用 `FileManager.trashItem`，不提供永久删除。
4. 扫描、选择和移动都有明确的进度、取消入口和失败数量；文件移动前再次校验仍在扫描根内、仍是普通文件且不是符号链接。

### 专业工具箱数据流

1. 专业菜单只增加一个 `Pro Tools Hub`，`ProToolsHubStore` 按需加载选中的工具，不在进入时扫描全部内容。
2. `ProToolsInventory` 提供纯解析/收集函数：应用相关路径、文件夹直接子项、`lsof +L1` 解析、LaunchDaemon plist 解析、iOS Backup `Info.plist` 解析；它们不执行永久删除。
3. 应用卸载只有在用户选中应用并再次确认后，才把应用包和相关路径逐个 `trashItem`；失败保留错误提示。开发工具页复用主扫描结果，APFS/进程/启动项/iOS 备份均为只读。
4. 文件夹地图只测量当前层级的直接子项，点击文件夹再计算下一层；这样不会在打开时递归整盘。
5. 解析器由 `ProToolsServicesTests` 用临时目录和固定文本覆盖；不执行真实的全盘扫描。

### 全盘大文件缓存数据流

1. 每次完整扫描完成后，`LargeFileCache` 把报告和扫描时间写入 `~/Library/Application Support/MingDisk/largest-files-last-scan.json`；扫描被取消时不覆盖上次完整缓存。
2. 再次打开 `LargestFilesSheet` 时，`LargestFilesStore` 先加载缓存并直接进入结果页，不再要求重新扫描确认。
3. 加载后立即对缓存里的每条路径做轻量核对：仅检查 `isRegularFile` / 符号链接 / 大小 / 修改时间。缺失或被替换的条目移除，仍存在的条目更新大小和时间，再按大小排序；界面显示缺失数量、大小变化数量和核对时间。
4. 核对完成后写回缓存；移入废纸篓后也会更新缓存。结果页保留显式的「重新扫描」按钮，重新扫描仍走完整的只读全盘扫描流程。
5. 缓存只保存路径、大小和修改时间，不保存文件内容；迁移或删除文件后会在下次打开时被移除。

### 动态壁纸数据流

1. 专业模式从「专业工具」菜单打开 `AerialAnalysisSheet`，读取 `com.apple.idleassetsd`：
   - `Customer/entries.json`：素材 ID、名称 key、分类、预览 URL；
   - `Customer/TVIdleScreenStrings.bundle/{en,zh_CN}.lproj/Localizable.nocache.strings`：本地化名称；
   - `Customer/4KSDR240FPS/<UUID>.mov`：实际视频，按实际分配空间计大小；
   - `snapshots/asset-preview-<UUID>.jpg`：本地预览；
   - `com.apple.wallpaper.SystemWallpaperURL` 和 wallpaper Store Index：当前素材和轮播状态。
2. 当前壁纸始终保留。默认保留全部已下载素材；“采用推荐”只保留当前壁纸。用户切换保留状态后，移除范围是“已下载、非当前、未保留”。
3. 移除视频使用管理员权限执行 `rm`，只接受已知目录下存在的 UUID 视频，不进废纸篓。视频属于 Apple 可重新下载的系统素材；移除前提示先禁用自动下载。
4. 自动更新通过本机 LaunchDaemon 守护项 `io.github.harithxu87.mingpan.aerialguard` 持久保持禁用：守护项开机运行并每 300 秒执行 `launchctl disable/bootout system/com.apple.idleassetsd`。恢复时移除守护项并 `enable/kickstart`。一次性 `launchctl disable` 在重启后被系统清除，所以不能只靠它。
5. 与 System Data 只读页不同，这是显式的高级管理页；不会删除当前壁纸、预览、entries 或 SQLite。

### 引导式清理数据流

1. 清理页默认显示 `GuidedCleanupView`，侧栏“清理方式”可在引导式和高级列表之间切换；选择保存在 `MingDisk.usesGuidedCleanup`。
2. 五步：概览 → 可安全清理 → 需确认 → 仅供了解 → 最终确认。第 2 步通过 `AppModel.prepareGuidedCleanup()` 只预选可安全项；需确认项默认不选；仅供了解只读。
3. 最终确认仍复用 `CleanupConfirmationSheet`，选择移入废纸篓或永久删除，并保留责任确认、免责声明和二次确认；引导页本身不删除任何文件。
4. 清理完成后 `AppModel.banner` 驱动结果步骤。高级列表保留原有搜索、分类筛选和批量选择，和引导模式共用扫描结果与 `selectedIDs`。

### 废纸篓管理数据流

1. 清理词典不再把废纸篓作为“仅供了解”规则；废纸篓由恢复模式管理。
2. `RecoveryEngine.trashItems` 读取 `~/.Trash` 顶层项目，并解析 `~/.Trash/.DS_Store` 中的 Finder put-back 记录（`ptbN` 原名、`ptbL` 原目录）。解析器只读，缺失记录是正常情况。
3. 恢复界面支持多选：放回原位置、复制到指定文件夹、永久删除选中项、清空废纸篓。放回和复制不覆盖同名项目；永久删除和清空需要额外确认勾选。
4. 永久删除和清空只处理废纸篓顶层项目，不可恢复；复制恢复保留废纸篓原文件。所有操作都在最近一次 `trashItems` 结果上重新校验。

### 系统数据与卸载残留数据流

1. 专业模式从「专业工具」菜单打开只读的 `SystemDataSheet`。
2. `SystemDataScanner` 测量已知 System Data 来源（用户 Library 的 Caches、Application Support、Containers、Group Containers、Logs、Developer，以及系统 idleassetsd、系统缓存/日志、Docker.raw），并只展示，不删除。
3. 卸载候选扫描把用户 Library 中形如 Bundle ID 的目录/文件（Containers、Group Containers、Application Scripts、Caches、Application Support、Preferences、Saved State、HTTPStorages、WebKit）与已安装应用 Bundle ID 及 helper 前缀对照；排除 Apple 系统项。
4. 候选按可重新生成程度分类：缓存、窗口状态、HTTP/WebKit 数据为“可安全清理”并默认勾选；容器、共享容器、应用支持、偏好设置、应用脚本为“需确认”并默认不勾选。两组的数量/大小可在页面摘要中查看和筛选。
5. `SystemDataCleaner` 只接受用户资源库白名单根目录下的直接子项，拒绝符号链接、当前已安装应用和越界路径；通过 `FileManager.trashItem` 移入废纸篓，不提供永久删除。确认表单包含摘要、理解勾选和废纸篓说明。
   - 扫描页使用基于耗时的预估进度条（不是逐文件进度）。
   - 从“去授权”进入系统设置并返回时，`permissionRefreshPending` 触发主扫描和 System Data 重新检查；检查期间隐藏旧权限提示，避免已授权后仍显示“去授权”。
   - 部分项因 App Data/完全磁盘访问权限失败时，成功项继续完成，失败项 ID 在重新扫描后保留选择；页面提供去授权和显式管理员备用操作。管理员备用命令只接受同样的白名单校验路径，移动到用户废纸篓并处理重名。
6. System Data 大项仍为只读参考，行内链接到主清理页（缓存/日志）、Docker 分析（Docker.raw）和动态壁纸专项（idleassetsd）。
7. `SystemDataScanner` 的条目不是 macOS Storage 分类的精确重建；系统分类还会包含系统快照、可清除空间等无法仅靠目录求和的内容。

### Docker 数据流

1. 专业模式可从清理页的「专业工具」菜单或 Docker.raw 路径卡片打开 `DockerAnalysisSheet`。
2. `DockerService` 通过固定候选路径查找 Docker CLI；通过本机 `docker version`、`docker system df`、`docker image ls`、`docker ps` 和 `docker inspect` 读取状态，只解析 JSON/制表符输出，不读取镜像或容器内的文件，不显示环境变量等敏感字段。
3. `Docker.raw` 的大小使用文件系统的逻辑大小和实际分配大小；镜像列表按 ID 合并标签，容器引用通过 inspect 映射；被容器使用的镜像不可移除。
4. 移除镜像调用 `docker image rm <id>`；移除容器调用 `docker container stop <id>`（需要时）再 `docker container rm <id>`，不使用 `--force`。每次移除都要先经过对象级警告和勾选确认。
5. Docker Desktop 未运行时只展示 Docker.raw 信息和启动引导；数据卷、构建缓存只显示统计，不在移除范围内；`Docker.raw` 本身永远不会被直接删除。Docker 内部回收后文件可能不会立即缩小。

### 恢复数据流

1. `RecoveryEngine` 读取用户废纸篓的顶层项目并测量大小；跳过 `.DS_Store` 和符号链接。
2. 恢复是把源项目复制到用户选择的文件夹；目标重名时自动加后缀，原项目仍留在废纸篓。Finder 的“放回原处”仍可用于原始位置。
3. `tmutil listlocalsnapshots` 提供本地快照列表；时间机器入口打开系统 Time Machine。PhotoRec 仅检测并给出说明，不在应用内运行。
4. 已清空废纸篓的文件不属于恢复能力范围；界面明确说明 APFS 加密和 SSD TRIM 的限制。

### 磁盘数据流

1. `DiskService` 调用 `diskutil list -plist` / `diskutil info -plist` 解析卷和物理磁盘；结果只读展示。侧栏“本机磁盘”和磁盘模式的启动磁盘容量使用 `volumeAvailableCapacityForImportantUsage`，与 Finder/系统设置的可用容量一致（包含可清除空间）；卷卡片保留各卷的实际已用空间。
2. 专业模式可对卷运行 `diskutil verifyVolume`，输出只读显示；可取消。命令由固定可执行文件和参数数组启动，不经过 shell。
3. 分区、修复和 First Aid 不在应用内直接执行，而是打开磁盘工具；SMART 和介质错误计数是健康提示，不等同于通用坏道表面扫描。

## 路径词典

### 缓存与日志

- `~/Library/Caches`：各应用缓存；可重新生成，不含文档/聊天记录；清理后首次加载变慢。
- `~/Library/Logs`：运行日志与崩溃报告；只用于排查问题；清理后历史诊断线索减少。
- `~/Library/Caches/Google`：Chrome/Google 应用缓存；书签、密码、登录状态在其他目录。
- `~/Library/Caches/Firefox`：Firefox 缓存；配置文件在其他目录。

### 开发工具

- `~/Library/Caches/pip`、`~/Library/Caches/Homebrew`、`~/Library/Caches/JetBrains`、`~/Library/Caches/org.swift.swiftpm`、`~/Library/Caches/CocoaPods`、`~/Library/Caches/Yarn`：包管理器/IDE 缓存，可重新下载或重建。
- `~/Library/Caches/ms-playwright`：Playwright 浏览器二进制；可删但会让自动化测试暂时找不到浏览器，需重新安装，标记“需确认”。
- `~/.npm/_cacache`、`~/.gradle/caches`：npm/Gradle 缓存；Gradle 离线构建可能受影响，标记“需确认”。
- `~/Library/Developer/Xcode/DerivedData`：编译中间产物；可重新生成。
- `~/Library/Developer/Xcode/Archives`：历史构建归档与符号文件；删除会丢失旧归档，标记“需确认”。
- `~/Library/Developer/Xcode/iOS DeviceSupport`：设备系统符号；首次连接设备时重新生成。
- `~/Library/Developer/CoreSimulator/Caches`：模拟器运行时缓存；不删除模拟器里的 App 数据。
- `~/Library/Developer/CoreSimulator/Devices`：模拟器设备与 App 数据；只展示，建议在 Xcode 中管理。
- Docker Desktop 的 `Docker.raw`：本地镜像、容器与卷；只展示，建议用 Docker 自带清理或专业 Docker 分析移除内部镜像/容器，不要手删 Docker.raw。

### 备份与用户文件

- `~/.Trash`、`~/Library/Application Support/MobileSync/Backup`、`~/Library/Mail`、`~/Library/Messages`、`~/Downloads`、`~/Library/Application Support/Steam/steamapps`：只展示和解释，不提供删除入口。

### 系统路径

- `/Library/Caches`、`/System/Library/Caches`、`/private/var/vm`：只展示和解释。

## 界面

- 左侧：品牌、磁盘使用环、模式切换、新手/专业切换、清理分类导航（或模式说明）、本机隐私说明、语言按钮、完整磁盘访问权限入口。
- 专业模式顶部：全盘大文件按钮、专业工具菜单（Docker 镜像分析、打开磁盘工具）、重新扫描。
- Docker 分析窗口：Docker.raw 大小、空间使用摘要、镜像列表、容器列表、逐项移除确认、Docker Desktop/磁盘工具快捷入口。
- 模式视觉：清理（墨绿）、恢复（蓝色）、磁盘（靛蓝）。恢复和磁盘使用独立的标题区、卡片和操作布局。
- 主区：标题与搜索、容量摘要、扫描进度、按分类分组的路径卡片、底部固定选择/清理栏。
- 卡片：图标、标题、风险徽标、大小、路径、可展开子项。说明区用“作用 / 为什么可以删 / 清理后”三个字段；只读路径改为“为什么不要直接删 / 如果直接删除 / 建议”。
- 英文界面：品牌名显示 MingDisk，说明字段为 What it is / Why it's safe / After cleaning；只读路径为 Why not delete / If deleted / Better option。侧栏分类标签缩短以避免英文截断，磁盘容量数字允许缩放。
- 视觉：原生 SwiftUI、自适应浅色/深色；清理为墨绿，恢复为蓝色，磁盘为靛蓝；信息密度按模式区分。
- 可访问性：全部控件使用原生按钮/复选框，风险不只依赖颜色，配有文字标签。
- 应用资料：条目名称旁有小 i 按钮；窗口显示开发者、用途、目录关系、已安装版本、Bundle ID、官网和资料来源。未验证资料有明确标签。

## 安全边界

- 常规清理目标只能来自路径词典；UI 和 CLI 都不接受用户自定义路径。专业模式全盘大文件是例外：默认只读，二次确认后只能移入系统废纸篓。
- 每次清理都在界面中要求用户勾选责任确认：已核对项目、接受免责声明、对本次清理负责；未勾选时确认按钮不可用。用户可随时从侧栏、菜单或确认页打开完整免责声明。
- `PathGuard` 拒绝规则根路径之外、嵌套层级不符、非可清理规则或系统绝对路径的清理请求。
- 扫描跳过符号链接；删除目录时不会跟随其中的链接去删除链接目标。
- 默认使用废纸篓；永久删除需显式选择并再次勾选确认。
- 缓存类“可安全清理”项可以一键选中；`ms-playwright`、Gradle 和 Xcode Archives 等标记为“需确认”，不会被一键选中。
- 扫描错误按路径保留，不会因某个受保护目录读取失败而中断整个扫描。
- 应用不发起网络请求，不包含分析 SDK；打开官网或 PhotoRec 说明是用户发起的系统浏览器操作。
- 废纸篓由恢复模式管理：放回、复制、永久删除选中项和清空废纸篓都需要明确确认；磁盘检查只读；大文件扫描只读取元数据，移动只使用系统废纸篓。
- Docker 移除只通过 Docker CLI 执行，不进入废纸篓，明盘不能撤销；镜像被容器使用时禁止移除，不强制执行；Docker.raw 本身永远不直接删除。
- 应用资料只读，不改变清理规则、选择或路径守卫；版本只取自已安装应用，未识别目录不会编造开发者或版本。
- 语言切换不会改变清理规则和路径守卫；中英文词典结构必须一致。
- 新手/专业切换不会改变已执行的清理规则：新手只隐藏高级入口，专业仍保留警告和确认。
- 专业模式全盘扫描不是白名单流程，不能把它的结果当作“安全可清理”；界面必须保留警告、逐项核对和二次确认。
- Docker 分析不是白名单清理流程；镜像/容器必须逐项确认，移除由 Docker 执行；Docker Desktop 未运行、无 CLI 或标准路径缺失时必须明确说明。
- 免责声明区分“用户对确认的清理负责”和“法律允许范围内开发者不承担责任”，并明确保留欺诈、故意不当行为、重大过失、人身伤害等依法不能排除的责任。该声明不构成法律意见，具体司法辖区的可执行性需由当地律师评估。

## 测试

- 路径词典完整性：ID/路径唯一，可清理项都位于用户主目录，说明字段完整，只读系统路径不可清理。
- 扫描：临时目录中创建缓存/日志/专属缓存，验证大小、专属路径去重、缺失路径不产生卡片、符号链接不被统计。
- 清理：用临时“假废纸篓”测试移入废纸篓、永久删除、删除保护拒绝、越界路径拒绝、错误汇报。
- 中英文词典结构一致；类别/风险标签和国际化字符串表可验证。
- 应用资料：中英文条目完整性、规则映射有效性、LarkShell 与辅助目录名匹配、已安装版本读取、JetBrains 多应用匹配、未识别目录的诚实回退。
- 大文件扫描：临时目录中的文件排序、限制、符号链接跳过、排除目录和取消。
- 恢复：废纸篓扫描跳过 `.DS_Store`/符号链接、复制恢复保留源文件、重名目标生成不同文件名、无效目标拒绝。
- 磁盘：`diskutil list/info` 解析、SMART/介质错误字段、只读 `verifyVolume` 命令。
- 构建后在本机运行 CLI 扫描真实主目录，确认中英文输出；启动 `.app` 验证中英文清理界面、三模式布局、新手/专业切换、安全说明、权限提示、恢复和磁盘视图。

## Compatibility

- Deployment target is macOS 12.0; do not introduce APIs newer than macOS 12 without an availability fallback.
- `scripts/check_minimum_os.sh` checks both Info.plist and the Mach-O `minos` for arm64 and x86_64 and fails if either is above 12.2.1.
- Ad-hoc packages are not notarized. `scripts/install_release.sh` provides a Terminal install path that uses `curl` (which avoids the browser quarantine attribute), verifies SHA-256 and the bundled architecture/version, and installs to `/Applications` (or `~/Applications` when `/Applications` is not writable). `scripts/diagnose_macos_install.sh` is read-only and reports bundle version, minimum OS, architecture, signature, Gatekeeper, and quarantine state for support.
- Distribution lessons: keep v0.1.0 separate and clearly labeled macOS 14+; a stale `MingDisk-0.1.0-x86_64.zip` in Downloads can look identical to the supported 0.1.1 package. The installer checks `CFBundleShortVersionString` and `LSMinimumSystemVersion`, not just the file name.
