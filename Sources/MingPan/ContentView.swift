import AppKit
import MingPanCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack(spacing: 0) {
            SidebarView()

            Group {
                switch model.mode {
                case .clean:
                    cleanWorkspace
                case .recover:
                    RecoveryModeView()
                case .disks:
                    DisksModeView()
                }
            }
            .transition(.opacity)
        }
        .frame(minWidth: 1080, minHeight: 720)
        .background(Theme.canvas)
        .animation(.easeInOut(duration: 0.18), value: model.mode)
        .task {
            if model.mode == .clean {
                model.startScanIfNeeded()
            }
        }
        .onChange(of: model.mode) { _, newMode in
            if newMode == .clean {
                model.startScanIfNeeded()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard model.permissionRefreshPending else { return }
            model.permissionRefreshPending = false
            model.startScan(clearBanner: false)
        }
        .sheet(item: $model.activeSheet) { sheet in
            switch sheet {
            case .cleanup:
                CleanupConfirmationSheet(items: model.selectedItems) { mode in
                    model.performCleanup(mode: mode)
                }
            case .safety:
                SafetySheet()
            case .disclaimer:
                DisclaimerSheet()
            case .profile(let profile):
                ProfileSheet(profile: profile)
            case .largestFiles:
                LargestFilesSheet()
            case .dockerAnalysis:
                DockerAnalysisSheet()
            case .systemData:
                SystemDataSheet()
            case .aerialWallpapers:
                AerialAnalysisSheet()
            case .proToolsHub:
                ProToolsHubView()
            }
        }
        .alert(
            "出错了",
            isPresented: Binding(
                get: { model.errorMessage != nil },
                set: { if !$0 { model.errorMessage = nil } }
            )
        ) {
            Button("好", role: .cancel) {
                model.errorMessage = nil
            }
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var cleanWorkspace: some View {
        VStack(spacing: 0) {
            HeaderView()
            Hairline()
            if model.usesGuidedCleanup {
                GuidedCleanupView()
            } else {
                SummaryStrip()
                ScrollView {
                    scrollContent
                }
                Hairline()
                BottomBar()
            }
        }
        .background(mainBackground)
    }

    private var mainBackground: some View {
        ZStack {
            Theme.canvas
            LinearGradient(
                colors: [
                    Theme.brand.opacity(0.055),
                    Color.clear,
                    Theme.brand.opacity(0.018)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .ignoresSafeArea()
    }

    private var scrollContent: some View {
        LazyVStack(alignment: .leading, spacing: 14) {
            if let banner = model.banner {
                OutcomeBannerView(banner: banner)
            }
            if model.isScanning, model.hasAnyResults {
                ScanProgressBanner(progress: model.progress)
            }
            if model.hasPermissionIssue {
                PermissionBanner()
            }

            if model.visibleResults.isEmpty {
                if model.isInitialScanState {
                    InitialScanningView(progress: model.progress)
                } else if let riskFilter = model.riskFilter, model.searchIsEmpty {
                    EmptyStateView(
                        icon: "line.3.horizontal.decrease.circle",
                        title: L10n.string("当前筛选下没有内容"),
                        message: L10n.format(
                            "没有路径符合「%@」筛选。可以清除筛选后再试。",
                            riskFilter.label
                        ),
                        actionTitle: L10n.string("清除筛选"),
                        action: { model.clearRiskFilter() }
                    )
                } else if !model.searchIsEmpty {
                    EmptyStateView(
                        icon: "magnifyingglass",
                        title: L10n.string("没有匹配的路径"),
                        message: L10n.format(
                            "没有路径匹配「%@」。可以试试搜索“缓存”“日志”“Xcode”或“备份”。",
                            model.searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                        ),
                        actionTitle: L10n.string("清空搜索"),
                        action: { model.searchText = "" }
                    )
                } else if case .category = model.filter {
                    EmptyStateView(
                        icon: "tray",
                        title: L10n.string("这个分类暂时没有内容"),
                        message: L10n.string("明盘只扫描已审核的固定路径。可以回到总览看看其他分类。"),
                        actionTitle: L10n.string("查看总览"),
                        action: { model.filter = .all }
                    )
                } else {
                    EmptyStateView(
                        icon: "tray",
                        title: L10n.string("没有发现可展示的路径"),
                        message: L10n.string("这台 Mac 上没有找到路径词典中的可读取内容。可以尝试重新扫描。"),
                        actionTitle: L10n.string("重新扫描"),
                        action: { model.startScan() }
                    )
                }
            } else {
                ForEach(model.visibleSections, id: \.category) { section in
                    VStack(alignment: .leading, spacing: 12) {
                        if model.filter == .all || !model.searchIsEmpty {
                            SectionHeader(
                                category: section.category,
                                results: section.results
                            )
                        }
                        ForEach(section.results) { result in
                            RuleCardView(result: result)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 26)
        .padding(.top, 2)
        .padding(.bottom, 26)
    }
}

private struct SectionHeader: View {
    let category: CleanupCategory
    let results: [RuleScanResult]

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: category.symbolName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.brand)
            Text(category.title)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
            Text(L10n.format("%d 个路径", results.count))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Spacer()
            Text(ByteText.string(results.reduce(0) { $0 + $1.totalBytes }))
                .font(.system(size: 10.5, design: .rounded))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.top, 4)
    }
}

private struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    let actionTitle: String
    let action: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.brand.opacity(0.08))
                Image(systemName: icon)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(Theme.brand)
            }
            .frame(width: 70, height: 70)

            Text(title)
                .font(.system(size: 19, weight: .semibold, design: .rounded))
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 430)
                .fixedSize(horizontal: false, vertical: true)

            Button(actionTitle, action: action)
                .buttonStyle(SecondaryButtonStyle())
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 72)
    }
}
