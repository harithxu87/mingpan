# MingDisk（明盘）

<img src="Resources/AppIcon-1024.png" width="96" alt="明盘图标">

**一款免费、完全本机运行的 macOS 磁盘清理工具：清理前把每一条路径讲清楚。**

[English](README.md) | 简体中文

明盘不把“变大”当成“可以删”：每条常见路径都写清楚**作用**、**为什么可以删**（或为什么不能直接删）和**清理后的影响**，让你在释放空间前先看懂会发生什么。英文名为 **MingDisk**，中文名为 **明盘**。

- 支持 macOS 14+
- 原生 SwiftUI 应用，无第三方运行时依赖
- 支持英文与简体中文界面和路径说明
- 当前版本：0.1.0

## 功能

- 内置经过审核的路径词典，覆盖缓存、日志、开发工具、备份和系统路径。
- 每条路径展示：作用、可删原因、清理后影响、提示；只读路径改为展示为什么不能删。
- 每个应用或缓存条目、每种应用专属路径卡片都带可点击的 **i** 图标。点击后打开应用资料窗口：开发者、软件用途、目录与软件的关系、从应用包读取的已安装版本、Bundle ID 和官网。
- 默认移入废纸篓；永久删除必须在确认页额外勾选，二次确认。
- 每次清理都必须勾选责任确认：确认已核对项目、接受免责声明，并对本次清理负责；未勾选时确认按钮不可用。
- 可安全清理项可以一键选中；“需确认”项只能逐项勾选。
- 支持搜索、分类筛选、磁盘空间摘要、权限提示和清理后结果反馈。
- 附带只读命令行工具 `mingpan-cli`，不会删除任何文件。
- 完全离线：没有网络请求、统计 SDK、账号体系或付费订阅。

## 怎么用

1. 打开「明盘」（英文系统显示为 MingDisk），等待扫描完成。结果按分类展示，每张卡片都带说明。
2. 勾选要清理的项目；也可以点击「选中全部安全项」。
   - **可安全清理**：可以重新生成的缓存，一键选中只会选这些。
   - **需确认**：清理有明显代价（例如 Playwright 浏览器要重新下载），只能逐项勾选。
   - **仅供了解**：用户文件、备份或系统路径，没有勾选框，只展示原因和建议。
3. 点击底部「清理选中项」，在确认页选择：
   - **移到废纸篓**：可恢复；**清倒废纸篓后**空间才会真正释放。
   - **永久删除**：立即释放空间；删除后无法恢复。
   在确认按钮可用之前，你还必须确认已核对项目、接受免责声明，并对本次清理负责。确认页中的链接可以打开完整免责声明。
4. 清理完成后会自动重新扫描并显示结果。

### 空间去哪了？

默认的「移到废纸篓」是为安全考虑：文件只是换了个位置，磁盘占用不会立刻下降。确认内容后，在访达中清倒废纸篓才会释放空间。如果想要立即释放空间，可以在确认页显式选择「永久删除」。

### 可选：完全磁盘访问权限

部分目录受 macOS 保护（邮件、信息、iOS 备份，以及一些 Apple 应用的缓存）。没有授权时仍然可以清理其他缓存，但受保护的目录会提示「没有读取权限」。

授权步骤：

1. 点击界面上的「去授权」，或打开 **系统设置 → 隐私与安全性 → 完全磁盘访问权限**。
2. 点击列表下方的 `+`，从「应用程序」中选择 **MingDisk**（中文系统显示为「明盘」）；也可以把构建好的 App 拖进去。确保右侧开关打开。
3. 回到明盘，点击「重新扫描」。

第一次扫描时，macOS 还可能询问是否允许访问「下载」文件夹。这个权限只用于读取大小；本工具不会自动删除下载文件。

说明：本应用使用 ad-hoc 签名。重新构建、移动应用或替换应用后，macOS 可能要求重新授权一次。没有授权不会影响缓存类路径的安全清理。

## 安全边界

- **只清明白的路径**：清理目标只能来自内置路径词典；应用和 CLI 都不接受用户输入的任意路径。
- **默认可恢复**：默认进入废纸篓；永久删除需要额外勾选确认。
- **责任确认由界面强制。** 包括移入废纸篓在内的每次清理，都必须勾选上述责任确认。
- **需确认项不参与一键选择**：全局「选中全部安全项」只会选中 `safe` 项目。
- **清理前二次校验**：`PathGuard` 会在真正删除前再次检查规则是否可清理、路径是否仍在白名单内、展开目录的子项是否是直接子项。
- **不跟随符号链接**：扫描跳过符号链接；删除目录时也不会顺着目录内的链接删除外部文件。
- **只读路径不提供清理入口**：邮件、信息、本地备份、Docker 镜像、模拟器设备、Steam 游戏数据、`~/Downloads` 等只解释和建议。
- **不碰系统路径**：`/Library/Caches`、`/System/Library/Caches`、`/private/var/vm` 仅作为说明展示。
- **完全离线**：没有网络请求、没有统计 SDK、没有账号、没有自动更新页面。

## 路径词典（节选）

完整词典内置在应用里，也可以在命令行运行 `mingpan-cli` 打印每条规则的完整说明（`--short` 只看摘要）。每条规则都包含「作用 / 为什么可以删 / 清理后 / 提示」；只读规则显示「为什么不要直接删 / 如果直接删除 / 建议」。

| 路径 | 作用 | 处理方式 |
| --- | --- | --- |
| `~/Library/Caches` | 应用为了加速加载保存的临时数据、缩略图、索引、下载分片 | 可安全清理；拆成具体子项，且排除下面有专属规则的缓存 |
| `~/Library/Logs` | 应用、安装器和组件的运行日志、崩溃报告 | 可安全清理；拆成具体子项 |
| `~/Library/Caches/pip` | pip 下载的 Python 包缓存 | 可安全清理；不卸载已安装的包 |
| `~/Library/Caches/Homebrew` | Homebrew 下载的安装包缓存 | 可安全清理；不卸载软件 |
| `~/Library/Caches/JetBrains` | JetBrains IDE 的索引、编译和插件缓存 | 可安全清理；重新打开项目时重新建索引 |
| `~/Library/Caches/Google` | Chrome / Google 应用的网页缓存 | 可安全清理；书签、密码、登录状态不在这里 |
| `~/Library/Caches/ms-playwright` | Playwright 下载的浏览器二进制 | 需确认；删除后测试前要重新安装浏览器 |
| `~/Library/Caches/CocoaPods` | CocoaPods 的 Pod 源码与 spec 缓存 | 可安全清理；下次安装重新下载 |
| `~/Library/Caches/Yarn` | Yarn 的包缓存 | 可安全清理；不删除 `node_modules` |
| `~/.npm/_cacache` | npm 包元数据和 tarball 缓存 | 可安全清理；不删除已安装的 `node_modules` |
| `~/.gradle/caches` | Gradle 依赖与构建缓存 | 需确认；离线构建可能失败 |
| `~/Library/Developer/Xcode/DerivedData` | Xcode 编译中间产物和索引 | 可安全清理；第一次重新编译变慢 |
| `~/Library/Developer/Xcode/iOS DeviceSupport` | 连接 iOS 设备时缓存的系统符号 | 可安全清理；首次调试需重新准备 |
| `~/Library/Developer/CoreSimulator/Caches` | 模拟器运行时缓存 | 可安全清理；不删除模拟器内的 App 数据 |
| `~/Library/Developer/Xcode/Archives` | 历史构建归档与符号文件 | 需确认；会丢失旧构建和崩溃符号 |
| `~/Library/Developer/CoreSimulator/Devices` | 模拟器设备、App 与本地文件 | 仅供了解；在 Xcode 中管理，别整个目录删 |
| `~/Library/Containers/com.docker.docker/.../Docker.raw` | Docker Desktop 的虚拟机磁盘镜像 | 仅供了解；请用 Docker 自带清理，不要手删文件 |
| `~/Library/Application Support/MobileSync/Backup` | iPhone / iPad 本地备份 | 仅供了解；可能是唯一完整备份 |
| `~/Library/Mail`、`~/Library/Messages` | 邮件 / 信息的本地数据库和附件 | 仅供了解；在对应 App 内清理 |
| `~/Downloads` | 你的下载文件 | 仅供了解；按时间自行筛选 |
| `/Library/Caches`、`/System/Library/Caches`、`/private/var/vm` | 系统级缓存、系统缓存、虚拟内存/休眠镜像 | 仅供了解；不要手动清理 |

为什么不提供一个“全盘找出最大文件”的按钮？因为那会把文档、照片、项目文件等用户数据变成删除候选；大小本身并不能证明可以安全删除。本工具选择只覆盖能被解释清楚、可重建的缓存类路径，并明确标出哪些大空间需要你自己判断。

### 大小是怎么计算的

- 使用文件的**实际分配空间**作为近似值，再汇总成卡片和分类的大小。
- APFS 的克隆、硬链接共享空间以及压缩可能让所有条目直接相加与访达/Disk Utility 有差异；以系统显示为准。
- 受权限限制的内容会计入读取问题提示，大小可能偏小。

## 语言

默认跟随 macOS 的应用语言。英文界面和应用显示名为 **MingDisk**，中文界面和应用显示名为 **明盘**。

只给本应用切换语言：

1. 打开 **系统设置 → 通用 → 语言与地区**。
2. 在「应用程序」中点 `+`，选择 **明盘**（英文系统显示为 MingDisk）。
3. 选择 **English** 或 **简体中文**，然后重新打开应用。

测试时也可以用 `-AppleLanguages '(en)'` 启动。命令行支持 `--lang en` 和 `--lang zh-Hans`；不传时跟随系统语言。

## 开发与构建

仓库不附带预编译二进制。要求 macOS 14+、Swift 6 工具链或 Xcode Command Line Tools。测试使用工具链自带的 Swift Testing，不需要完整 Xcode。

```bash
git clone https://github.com/harithxu87/mingpan.git
cd mingpan

# 运行 45 个测试
swift test

# 校验中英文界面字符串覆盖率和格式占位符
python3 scripts/check_localizations.py

# 只读扫描当前主目录，不删除任何文件
swift run mingpan-cli --short
swift run mingpan-cli --all

# 强制输出语言
swift run mingpan-cli --lang en --short
swift run mingpan-cli --lang zh-Hans --short

# 构建、ad-hoc 签名并打包到 dist/
./scripts/build_app.sh

# 安装到 /Applications 并打开
./scripts/install_app.sh

# 只打开已安装的应用
open /Applications/明盘.app
```

重新生成图标（需要 Python 3、Pillow、numpy；图标已经随仓库提供）：

```bash
REGENERATE_ICON=1 ./scripts/build_app.sh
```

### 目录结构

```
Sources/MingPanCore/        扫描、清理、路径词典、路径守卫（无 UI 依赖）
Sources/MingPan/            SwiftUI 界面、状态、本地化和确认流程
Sources/MingPanCLI/         只读扫描命令行
Tests/MingPanCoreTests/     45 个 Swift Testing 测试
Resources/                  Info.plist、图标、en.lproj、zh-Hans.lproj
scripts/                    构建、安装、图标生成
docs/design.md              设计与安全决策
DISCLAIMER.md               用户责任与责任限制声明（中英文）
```

仓库、bundle identifier 和可执行 target 为了兼容性保留了原来的 `mingpan` / `MingPan` 命名；面向用户的英文产品名是 MingDisk，中文名是明盘。

### 安全相关测试

- 路径词典字段完整性、ID/路径唯一性、可清理路径都在用户主目录内。
- 扫描去重（父缓存跳过已有专属规则的子项）、跳过符号链接、跳过空目录。
- `PathGuard` 拒绝越界、嵌套、只读规则、符号链接、主目录本身和用户主目录外的绝对路径。
- 清理引擎区分废纸篓与永久删除；永久删除不调用废纸篓；拒绝伪造条目；删除目录时不会跟随内部链接。
- 中英文词典结构一致；中英文界面字符串覆盖率和格式占位符由 `scripts/check_localizations.py` 校验（`build_app.sh` 在 Python 3 可用时也会运行它）。
- 应用资料能把 LarkShell、Cursor/Trae 的 ShipIt 缓存、WorkBuddy 的 BundleMigration、Qoder、Codex、JetBrains 等常见名称对应到正确的开发者和版本；版本来自已安装应用元数据；未识别的缓存目录会标记为未验证，不会编造发布者或版本。

### 已知限制

- 只覆盖经过审核的内置路径，不做应用残留、全盘大文件、浏览器历史或系统日志的清理。
- 不做自动清理、后台常驻或定时任务。
- 不进行废纸篓清倒（保留给用户做最终判断）。
- 应用资料由内置资料库和本机已安装应用的元数据组成。长尾应用可能只显示“未验证”的元数据；版本是已安装应用的版本，不是缓存目录里的版本；应用更新后资料文字可能过期。
- 项目在 Apple Silicon 上构建和验证；Intel Mac 需要自行重新构建。
- 本地 ad-hoc 签名没有 Apple 公证；直接把构建好的 App 发给其他 Mac 时，首次打开可能需要在“系统设置 → 隐私与安全性”中允许，或右键“打开”。

## 免责声明与责任

明盘只在你核对所选路径并确认清理后才会执行。你对自己确认的清理、对所选路径的核对，以及数据备份负责。本软件按“现状”提供，不提供保证。在适用法律允许的最大范围内，开发者不对数据丢失或其他损害负责；依据法律不能排除的责任仍然保留。本文件不构成法律意见。完整中英文文本见 [DISCLAIMER.md](DISCLAIMER.md)。

使用明盘即表示你已阅读并接受本免责声明和 MIT 许可证。

## 许可

MIT License。详见 [LICENSE](LICENSE)。

MingDisk（明盘）不是 Apple 官方产品，与 Apple 无关。
