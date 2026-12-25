import SwiftUI

public struct ControlPanelView: View {
    @ObservedObject var state: SkyDeskState

    public init(state: SkyDeskState) {
        self.state = state
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerSection
            Divider().opacity(0.4)

            Picker("", selection: $state.selectedPanelTab) {
                Text("气象").tag(0)
                Text("城市").tag(1)
                Text("偏好").tag(2)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    if state.selectedPanelTab == 0 {
                        weatherTabContent
                    } else if state.selectedPanelTab == 1 {
                        citiesTabContent
                    } else {
                        preferencesTabContent
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
            }

            Divider().opacity(0.4)
            footerSection
        }
        .frame(width: 348, height: 530)
        .background(.ultraThinMaterial)
    }

    private var headerSection: some View {
        VStack(spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(heroGradient)
                        .frame(width: 44, height: 44)
                    Image(systemName: state.effectiveWeather.sfSymbol)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolRenderingMode(.multicolor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(state.activeCity.shortName)
                            .font(.system(size: 15, weight: .semibold))
                        if state.settings.viewingCompanionCity {
                            Text("TA 的城市")
                                .font(.system(size: 10, weight: .medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.pink.opacity(0.18), in: Capsule())
                                .foregroundStyle(.pink)
                        }
                        if state.settings.sourceMode == .sandbox {
                            Text("沙盒")
                                .font(.system(size: 10, weight: .medium))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor.opacity(0.18), in: Capsule())
                                .foregroundStyle(Color.accentColor)
                        }
                    }

                    Text(subtitleLine)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 4) {
                    if let snap = state.activeSnapshot, state.settings.sourceMode == .live {
                        Text(snap.formattedTemp)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                    } else {
                        Toggle("", isOn: $state.settings.isEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }
            }

            if let comp = state.companionCity {
                HStack(spacing: 6) {
                    dualCityPill(
                        title: state.primaryCity.shortName,
                        temp: state.primarySnapshot?.formattedTemp ?? "--",
                        symbol: state.primarySnapshot?.kind.sfSymbol ?? "cloud.fill",
                        isSelected: !state.settings.viewingCompanionCity
                    ) {
                        state.switchViewingCity(companion: false)
                    }

                    dualCityPill(
                        title: "TA · \(comp.shortName)",
                        temp: state.companionSnapshot?.formattedTemp ?? "--",
                        symbol: state.companionSnapshot?.kind.sfSymbol ?? "cloud.fill",
                        isSelected: state.settings.viewingCompanionCity
                    ) {
                        state.switchViewingCity(companion: true)
                    }

                    Spacer(minLength: 0)

                    Button {
                        Task { await state.refreshAllWeather() }
                    } label: {
                        Image(systemName: state.isLoadingWeather ? "arrow.triangle.2.circlepath.circle.fill" : "arrow.clockwise")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.borderless)
                    .help("立即刷新实况天气")

                    Toggle("", isOn: $state.settings.isEnabled)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .controlSize(.mini)
                        .help("开启/暂停桌面特效 (⌃⌥W)")
                }
            }

            if let snap = state.activeSnapshot, snap.hasUpcomingRainAlert, state.settings.sourceMode == .live {
                HStack(spacing: 6) {
                    Image(systemName: "umbrella.fill")
                        .foregroundStyle(.cyan)
                    Text("未来 1 小时降雨概率 \(snap.precipitationProbabilityNextHour)%，出门记得带伞")
                        .font(.system(size: 11, weight: .medium))
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            }

            if let err = state.lastErrorMessage {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(err)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 12)
    }

    private func dualCityPill(title: String, temp: String, symbol: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 10))
                Text(title)
                    .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                Text(temp)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.20) : Color.primary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(isSelected ? Color.accentColor.opacity(0.55) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var subtitleLine: String {
        if state.settings.sourceMode == .live, let snap = state.activeSnapshot {
            return "\(snap.kind.titleCN) · 体感 \(Int(round(snap.apparentTemperatureC)))° · 风速 \(Int(round(snap.windSpeedKmh)))km/h"
        }
        return state.effectiveWeather.shortHint
    }

    private var heroGradient: LinearGradient {
        switch state.effectiveWeather {
        case .sunny:
            return LinearGradient(colors: [.orange, .yellow], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .partlyCloudy:
            return LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .cloudy, .fog:
            return LinearGradient(colors: [.gray, .secondary], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .rain:
            return LinearGradient(colors: [.blue, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .storm:
            return LinearGradient(colors: [.indigo, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .snow:
            return LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .windLeaves:
            return LinearGradient(colors: [.pink, .orange], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .clearNight:
            return LinearGradient(colors: [.indigo, .black], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    private var weatherTabContent: some View {
        VStack(spacing: 12) {
            cardBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("气象模式")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Picker("", selection: $state.settings.sourceMode) {
                            ForEach(WeatherSourceMode.allCases) { mode in
                                Text(mode.titleCN).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 168)
                        .controlSize(.small)
                    }

                    if state.settings.sourceMode == .live {
                        VStack(alignment: .leading, spacing: 8) {
                            if let snap = state.activeSnapshot {
                                HStack(spacing: 8) {
                                    metricBadge(icon: "humidity.fill", label: "湿度", value: "\(snap.humidityPercent)%")
                                    metricBadge(icon: "wind", label: "风速", value: "\(Int(round(snap.windSpeedKmh)))km/h")
                                    metricBadge(icon: "sun.max.fill", label: "紫外线", value: String(format: "%.0f", snap.uvIndex))
                                }
                            } else {
                                Text("正在同步「\(state.activeCity.shortName)」实时气象数据...")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            HStack(spacing: 6) {
                                Text("快捷预览：")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                                ForEach([WeatherKind.snow, .rain, .sunny, .windLeaves], id: \.self) { quickKind in
                                    Button {
                                        state.settings.sourceMode = .sandbox
                                        state.settings.sandboxWeather = quickKind
                                        state.settings.isEnabled = true
                                    } label: {
                                        HStack(spacing: 3) {
                                            Image(systemName: quickKind.sfSymbol)
                                                .font(.system(size: 10))
                                            Text(String(quickKind.titleCN.prefix(2)))
                                                .font(.system(size: 10.5, weight: .medium))
                                        }
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(Color.primary.opacity(0.07), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    } else {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 3), spacing: 6) {
                            ForEach(WeatherKind.allCases) { kind in
                                let selected = state.settings.sandboxWeather == kind
                                Button {
                                    state.settings.sandboxWeather = kind
                                    if !state.settings.isEnabled { state.settings.isEnabled = true }
                                } label: {
                                    VStack(spacing: 4) {
                                        Image(systemName: kind.sfSymbol)
                                            .font(.system(size: 14))
                                            .symbolRenderingMode(.multicolor)
                                        Text(kind.titleCN)
                                            .font(.system(size: 10.5, weight: selected ? .semibold : .regular))
                                            .lineLimit(1)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 7)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(selected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.05))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(selected ? Color.accentColor : Color.clear, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if state.effectiveWeather == .windLeaves {
                        HStack {
                            Text("飘落主题")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker("", selection: $state.settings.leafStyle) {
                                ForEach(SeasonalLeafStyle.allCases) { s in
                                    Text(s.titleCN).tag(s)
                                }
                            }
                            .pickerStyle(.segmented)
                            .controlSize(.mini)
                            .frame(width: 210)
                        }
                        .padding(.top, 2)
                    }
                }
            }

            cardBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("桌面小玩具 · 一键互动")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("零遮挡可穿透")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                        toyButton(icon: "figure.snowboarding", title: "窗口堆小雪人", color: .cyan) {
                            state.triggerSnowman()
                        }
                        toyButton(icon: "snowflake.circle.fill", title: "扔一排雪球", color: .blue) {
                            state.triggerSnowballVolley()
                        }
                        toyButton(icon: "truck.box.fill", title: "召唤铲雪车", color: .red) {
                            state.triggerSnowPlow()
                        }
                        toyButton(icon: "wind", title: "吹一阵大风", color: .teal) {
                            state.triggerGust()
                        }
                        toyButton(icon: "rainbow", title: "召唤彩虹", color: .orange) {
                            state.triggerRainbow()
                        }
                        toyButton(icon: "sparkles", title: "许愿流星雨", color: .purple) {
                            state.triggerWishMeteorShower()
                        }
                    }

                    // Contextual hidden gesture tip for the active weather
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "hand.tap.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.accentColor)
                            .padding(.top, 1)
                        Text(activeGestureTip)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.accentColor.opacity(0.09), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                    if state.effectiveWeather == .snow {
                        HStack(spacing: 8) {
                            Button {
                                state.triggerSleigh()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "gift.fill")
                                    Text("驯鹿雪橇")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)

                            Button {
                                state.clearSnow()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "wand.and.stars")
                                    Text("抖落全部积雪")
                                        .font(.system(size: 11, weight: .medium))
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5)
                                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            cardBox {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("视觉风格")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Picker("", selection: $state.settings.visualTheme) {
                            ForEach(VisualTheme.allCases) { theme in
                                Text(theme.titleCN).tag(theme)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 168)
                        .controlSize(.small)
                    }

                    HStack {
                        Text("特效强度")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Picker("", selection: $state.settings.intensity) {
                            ForEach(EffectIntensity.allCases) { level in
                                Text(level.titleCN).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 168)
                        .controlSize(.small)
                    }

                    HStack {
                        Image(systemName: state.settings.soundEnabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .foregroundStyle(state.settings.soundEnabled ? Color.accentColor : .secondary)
                            .frame(width: 16)
                        Text("气象白噪音")
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Toggle("", isOn: $state.settings.soundEnabled)
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .controlSize(.small)
                    }

                    if state.settings.soundEnabled {
                        HStack(spacing: 8) {
                            Image(systemName: "speaker.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                            Slider(value: $state.settings.soundVolume, in: 0.05...0.85)
                                .controlSize(.small)
                            Image(systemName: "speaker.wave.3.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var activeGestureTip: String {
        switch state.effectiveWeather {
        case .snow:
            return "无打扰玩法：按住 Option(⌥)+点窗口顶边「堆雪人」· Option(⌥)+点空白处「扔雪球」· 拖动窗口自动抖雪（日常点击零误触）"
        case .rain, .storm:
            return "无打扰玩法：鼠标悬停「隐形撑伞」· 按住 Option(⌥)+点击激起「雨面水圈」· 左右快速摇鼠标抖落伞面水珠"
        case .sunny, .partlyCloudy:
            return "无打扰玩法：鼠标移进头顶光束触发「七彩棱镜分光」· 按住 Option(⌥)+点击激起金尘 · 快速摇鼠标召唤彩虹"
        case .windLeaves:
            return "无打扰玩法：鼠标划过吹飞停在窗口的落叶 · 左右快速摇鼠标卷起「落叶旋风」"
        case .clearNight:
            return "无打扰玩法：鼠标靠近顶部星空自动「连星成座」· 按住 Option(⌥)+点击夜空「放许愿流星」"
        case .fog:
            return "无打扰玩法：划动鼠标即可实时「擦散屏幕雾气」"
        case .cloudy:
            return "无打扰玩法：快速左右摇晃鼠标可吹起一阵微风加速云层流动"
        }
    }

    private func metricBadge(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 0) {
                Text(label)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func toyButton(icon: String, title: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var citiesTabContent: some View {
        VStack(spacing: 10) {
            cardBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Picker("", selection: $state.editingCompanionCity) {
                            Text("我的城市: \(state.primaryCity.shortName)").tag(false)
                            Text("TA 的城市: \(state.companionCity?.shortName ?? "未设")").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .controlSize(.small)
                    }

                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("搜索城市（支持全球任意城市中文/英文）", text: $state.citySearchQuery)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .onSubmit {
                                state.performRemoteCitySearch()
                            }
                        if !state.citySearchQuery.isEmpty {
                            Button {
                                state.citySearchQuery = ""
                                state.remoteSearchResults = []
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))

                    HStack(spacing: 8) {
                        Button {
                            state.locateCurrentCity()
                        } label: {
                            Label("定位当前城市", systemImage: "location.fill")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button {
                            state.performRemoteCitySearch()
                        } label: {
                            Label(state.isSearchingRemote ? "搜索中..." : "在线查全球城市", systemImage: "globe.asia.australia.fill")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(state.citySearchQuery.trimmingCharacters(in: .whitespaces).count < 2 || state.isSearchingRemote)
                    }
                }
            }

            let displayCities: [City] = {
                let local = CityCatalog.search(state.citySearchQuery)
                if state.remoteSearchResults.isEmpty { return local }
                let existingIds = Set(local.map(\.id))
                return local + state.remoteSearchResults.filter { !existingIds.contains($0.id) }
            }()

            cardBox {
                VStack(spacing: 2) {
                    ForEach(displayCities.prefix(18)) { city in
                        let isCurrent = state.editingCompanionCity
                            ? (state.companionCity?.id == city.id)
                            : (state.primaryCity.id == city.id)
                        Button {
                            if state.editingCompanionCity {
                                state.selectCompanionCity(city)
                            } else {
                                state.selectPrimaryCity(city)
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(city.displayName)
                                        .font(.system(size: 12, weight: isCurrent ? .semibold : .regular))
                                    Text(city.region)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if isCurrent {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(isCurrent ? Color.accentColor.opacity(0.12) : Color.clear, in: RoundedRectangle(cornerRadius: 7))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var preferencesTabContent: some View {
        VStack(spacing: 10) {
            cardBox {
                VStack(spacing: 10) {
                    prefToggle(
                        title: "开机自动启动",
                        subtitle: "登录 macOS 时静默在菜单栏启动晴窗",
                        isOn: Binding(
                            get: { state.launchAtLogin },
                            set: { state.setLaunchAtLogin($0) }
                        )
                    )
                    Divider().opacity(0.35)
                    prefToggle(
                        title: "投屏与截图自动隐身",
                        subtitle: "飞书/Zoom 共享屏幕及系统截图时自动隐藏特效",
                        isOn: $state.settings.hideInScreenSharing
                    )
                    Divider().opacity(0.35)
                    prefToggle(
                        title: "普通左键点击触发互动",
                        subtitle: "关闭时仅按住 Option(⌥)+点击生效，日常办公零误触",
                        isOn: $state.settings.clickEffectsEnabled
                    )
                    Divider().opacity(0.35)
                    prefToggle(
                        title: "窗口物理碰撞与积雪",
                        subtitle: "雪花积压窗口顶边，移动窗口自动抖落",
                        isOn: $state.settings.windowPhysicsEnabled
                    )
                    Divider().opacity(0.35)
                    prefToggle(
                        title: "鼠标零阻塞互动",
                        subtitle: "雨天隐形撑伞、雪天拨雪、晴天棱镜、晴夜星座",
                        isOn: $state.settings.mouseInteractionEnabled
                    )
                    Divider().opacity(0.35)
                    prefToggle(
                        title: "边缘共生模式（专注工作）",
                        subtitle: "粒子主要留在屏幕四周，保持中心阅读区纯净",
                        isOn: $state.settings.edgeOnlyMode
                    )
                    Divider().opacity(0.35)
                    prefToggle(
                        title: "全屏应用自动静默",
                        subtitle: "全屏看视频/开会/写代码时自动渐隐并暂停渲染",
                        isOn: $state.settings.pauseInFullscreen
                    )
                    Divider().opacity(0.35)
                    prefToggle(
                        title: "雷暴柔和闪光",
                        subtitle: "雷阵雨时屏幕顶部边缘出现低亮度闪光",
                        isOn: $state.settings.allowLightningFlash
                    )
                }
            }

            cardBox {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("快捷键与隐私说明")
                            .font(.system(size: 12, weight: .semibold))
                        Spacer()
                        Text("⌃⌥W 开关")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
                    }
                    Text("SkyDesk 完全本地运行，零录屏权限、零辅助功能权限、零后台服务器；已避让系统及浏览器 ⌘⇧W 快捷键。当前实况天气由 Open-Meteo 公开接口直连提供。")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func prefToggle(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .labelsHidden()
                .controlSize(.small)
        }
    }

    private func cardBox<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(11)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .stroke(Color.primary.opacity(0.07), lineWidth: 0.8)
            )
    }

    private var footerSection: some View {
        HStack {
            Text("SkyDesk 晴窗 · 桌面微气候")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
            Button("退出") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}
