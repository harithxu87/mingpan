# MingDisk 0.1.1

本地、只读优先的 macOS 磁盘清理与专业分析工具。所有扫描都在本机进行，不上传数据。

## 下载

| 文件 | 适用芯片 |
|---|---|
| `MingDisk-0.1.1-arm64.zip` | Apple Silicon：M1、M2、M3、M4 及之后的 Apple 芯片 |
| `MingDisk-0.1.1-x86_64.zip` | Intel / 非 Apple Silicon（x86_64） |

要求 macOS 12 或更高版本。**0.1.0 的最低系统要求是 macOS 14；0.1.1 起最低支持 macOS 12.0。**

## 关于签名

这两个包使用 ad-hoc 签名，没有 Apple Developer ID。首次打开时 macOS 可能提示“无法验证开发者”：

1. 在“访达”中右键点击「明盘.app」，选择“打开”
2. 在弹窗中再次点击“打开”
3. 如果仍被拦截，运行：`xattr -dr com.apple.quarantine /Applications/明盘.app`

## macOS 12 提示“无法安装”？

先确认下载文件名是 `MingDisk-0.1.1-x86_64.zip`，并且“显示简介”里的版本是 **0.1.1**。`0.1.0` 最低要求 macOS 14，不能在 macOS 12 上使用。

如果确认是 0.1.1 仍被拦截，可打开“终端”运行下面这行命令。它会从终端下载当前最新版、核对 SHA-256、选择正确的芯片架构并安装到“应用程序”；终端下载的文件不会带上浏览器的隔离属性：

```bash
curl -fsSL https://github.com/harithxu87/mingpan/releases/download/v0.1.1/install_release.sh | bash
```

仍然失败时，运行只读诊断脚本，并把完整输出和系统弹窗原文一起反馈：

```bash
curl -fsSL https://github.com/harithxu87/mingpan/releases/download/v0.1.1/diagnose_macos_install.sh | bash
```

## 本版本包含

- **macOS 12 兼容**：部署目标从 macOS 14 降到 macOS 12；保留原本的清理、恢复、磁盘与专业工具箱功能

- 清理目录、引导式清理和高级列表
- 系统数据与卸载残留分析、权限失败后的管理员废纸篓备用操作
- 全盘大文件扫描、上次扫描缓存与文件存在性复核
- 专业工具箱：应用与卸载、大文件夹地图、开发工具清理、APFS 快照、磁盘占用进程、启动项与后台代理、iOS 备份
- 动态壁纸素材管理与用于在重启后保持自动下载禁用的 LaunchDaemon 守护项
- 回收站管理、Docker 分析、磁盘工具

完整说明见仓库 README。SHA-256 校验值见 `SHA256SUMS.txt`。
