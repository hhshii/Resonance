import Observation
import SwiftUI

// MARK: - Adaptive Two-Column Dashboard Layout (iPad + iPhone Duo Fold-Aware)

enum DashboardColumnPlacement: Sendable, Hashable {
    case leading, trailing, fullWidth, rowLeading, rowTrailing
}

private struct DashboardColumnKey: LayoutValueKey {
    static let defaultValue: DashboardColumnPlacement = .fullWidth
}

enum AdaptiveWidthTier: Equatable, Sendable {
    case compact, medium, expanded
}

struct AdaptiveLayoutContext: Equatable, Sendable {
    let width: CGFloat
    var horizontalPadding: CGFloat = 18
    let useTwoColumns, isFoldActive, isCompactHeight: Bool
    var tier: AdaptiveWidthTier { useTwoColumns ? (width >= 940 ? .expanded : .medium) : .compact }
    var isWideUnfolded: Bool { useTwoColumns && !isFoldActive }
}

struct AdaptiveCanvasSpec: Equatable, Sendable {
    let outerWidth, horizontalPadding, maxCanvasWidth, effectiveInnerWidth: CGFloat
    let useTwoColumns, isExpanded, isCompactHeight, isFoldActive: Bool
    let localFoldMinX, localFoldMaxX: CGFloat?

    static func resolve(
        outerWidth: CGFloat,
        horizontalSizeClass: UserInterfaceSizeClass?,
        verticalSizeClass: UserInterfaceSizeClass? = nil,
        isAccessibilitySize: Bool,
        foldMinX: CGFloat? = nil,
        foldMaxX: CGFloat? = nil,
        isFoldActive: Bool = false
    ) -> AdaptiveCanvasSpec {
        let measured = outerWidth > 0 ? outerWidth : (horizontalSizeClass == .regular ? 900 : 393)
        let compactH = verticalSizeClass == .compact
        let usableFold = isFoldActive && (foldMinX.map { $0 >= 236 } ?? false) && (foldMaxX.map { measured - $0 >= 236 } ?? false)
        let twoCols = !isAccessibilitySize && (usableFold || measured >= 680)
        let expanded = twoCols && !compactH && measured >= 1000
        let hPad: CGFloat = expanded ? 32 : (twoCols ? (compactH ? 12 : 24) : (measured < 390 ? 16 : 18))
        let maxW: CGFloat = expanded ? 1320 : (twoCols ? 1180 : 660)
        let clampedW = min(measured, maxW)
        let leadOffset = max(0, (measured - clampedW) / 2.0) + hPad
        return AdaptiveCanvasSpec(
            outerWidth: measured, horizontalPadding: hPad, maxCanvasWidth: maxW,
            effectiveInnerWidth: max(0, clampedW - hPad * 2), useTwoColumns: twoCols,
            isExpanded: expanded, isCompactHeight: compactH, isFoldActive: isFoldActive,
            localFoldMinX: foldMinX.map { $0 - leadOffset }, localFoldMaxX: foldMaxX.map { $0 - leadOffset }
        )
    }
}

struct AdaptiveContainerMetrics: Equatable, Sendable {
    var width: CGFloat = 0
    var foldMinX: CGFloat? = nil
    var foldMaxX: CGFloat? = nil
    var isFoldActive: Bool = false
}

struct TwoColumnDashboardLayout: Layout {
    struct Cache {
        struct LayoutKey: Equatable {
            let widthBucket, subviewCount: Int
            let columnSpacing, rowSpacing, leadingWeight: CGFloat
            let foldMinX, foldMaxX: CGFloat?
            let isFoldActive: Bool
        }
        struct Placement {
            let index: Int
            let x, y, width, height: CGFloat
        }
        var key: LayoutKey?
        var totalHeight: CGFloat = 0
        var placements: [Placement] = []
    }
    var columnSpacing: CGFloat = 18
    var rowSpacing: CGFloat = 16
    var leadingWeight: CGFloat = 0.50
    var foldMinX: CGFloat? = nil
    var foldMaxX: CGFloat? = nil
    var isFoldActive: Bool = false

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache.key = nil
        cache.placements.removeAll(keepingCapacity: true)
    }

    private func columnGeometry(totalWidth: CGFloat) -> (leadingX: CGFloat, leadingW: CGFloat, trailingX: CGFloat, trailingW: CGFloat) {
        guard totalWidth > 0 else { return (0, 0, 0, 0) }
        if isFoldActive, let fMin = foldMinX, let fMax = foldMaxX, fMin > 180, totalWidth - fMax > 180 {
            let halfGap = columnSpacing / 2
            let leadingW = max(160, fMin - halfGap), trailingX = min(totalWidth - 160, fMax + halfGap)
            return (0, leadingW, trailingX, max(160, totalWidth - trailingX))
        }
        let usable = max(0, totalWidth - columnSpacing), leadingW = floor(usable * leadingWeight)
        return (0, leadingW, leadingW + columnSpacing, max(0, usable - leadingW))
    }

    private func computeLayout(totalWidth: CGFloat, subviews: Subviews, cache: inout Cache) {
        let nextKey = Cache.LayoutKey(
            widthBucket: Int((totalWidth * 2).rounded()), subviewCount: subviews.count,
            columnSpacing: columnSpacing, rowSpacing: rowSpacing, leadingWeight: leadingWeight,
            foldMinX: foldMinX, foldMaxX: foldMaxX, isFoldActive: isFoldActive
        )
        if cache.key == nextKey, cache.placements.count == subviews.count { return }
        cache.key = nextKey
        cache.placements.removeAll(keepingCapacity: true)
        cache.placements.reserveCapacity(subviews.count)
        let cols = columnGeometry(totalWidth: totalWidth)
        var yLead: CGFloat = 0, yTrail: CGFloat = 0
        var hasLead = false, hasTrail = false
        func fitH(_ i: Int, width: CGFloat) -> CGFloat {
            subviews[i].sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        }
        func add(_ i: Int, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            cache.placements.append(.init(index: i, x: x, y: y, width: w, height: h))
        }
        func syncBoth(_ y: CGFloat) {
            yLead = y
            yTrail = y
            hasLead = true
            hasTrail = true
        }
        func placeInColumn(_ i: Int, x: CGFloat, w: CGFloat, y: inout CGFloat, has: inout Bool) {
            let startY = has ? y + rowSpacing : y
            let h = fitH(i, width: w)
            add(i, x, startY, w, h)
            y = startY + h
            has = true
        }
        var index = 0
        while index < subviews.count {
            let syncedStart = max(yLead, yTrail) + ((hasLead || hasTrail) ? rowSpacing : 0)
            switch subviews[index][DashboardColumnKey.self] {
            case .fullWidth:
                let h = fitH(index, width: totalWidth)
                add(index, 0, syncedStart, totalWidth, h)
                syncBoth(syncedStart + h)
                index += 1
            case .rowLeading:
                let hL = fitH(index, width: cols.leadingW)
                if index + 1 < subviews.count, subviews[index + 1][DashboardColumnKey.self] == .rowTrailing {
                    let rowH = max(hL, fitH(index + 1, width: cols.trailingW))
                    add(index, cols.leadingX, syncedStart, cols.leadingW, rowH)
                    add(index + 1, cols.trailingX, syncedStart, cols.trailingW, rowH)
                    syncBoth(syncedStart + rowH)
                    index += 2
                } else {
                    add(index, cols.leadingX, syncedStart, cols.leadingW, hL)
                    yLead = syncedStart + hL
                    hasLead = true
                    index += 1
                }
            case .leading:
                placeInColumn(index, x: cols.leadingX, w: cols.leadingW, y: &yLead, has: &hasLead)
                index += 1
            case .trailing, .rowTrailing:
                placeInColumn(index, x: cols.trailingX, w: cols.trailingW, y: &yTrail, has: &hasTrail)
                index += 1
            }
        }
        cache.totalHeight = max(yLead, yTrail)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let totalWidth = proposal.width ?? 760
        computeLayout(totalWidth: totalWidth, subviews: subviews, cache: &cache)
        return CGSize(width: totalWidth, height: cache.totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        computeLayout(totalWidth: bounds.width, subviews: subviews, cache: &cache)
        for p in cache.placements where subviews.indices.contains(p.index) {
            subviews[p.index].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), anchor: .topLeading, proposal: ProposedViewSize(width: p.width, height: p.height))
        }
    }
}

struct AdaptiveDashboardColumns<Content: View>: View {
    var columnSpacing: CGFloat = 18
    var rowSpacing: CGFloat = 16
    var leadingWeight: CGFloat = 0.50
    @ViewBuilder let content: (AdaptiveLayoutContext) -> Content
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var metrics = AdaptiveContainerMetrics()

    init(columnSpacing: CGFloat = 18, rowSpacing: CGFloat = 16, leadingWeight: CGFloat = 0.50, @ViewBuilder content: @escaping (AdaptiveLayoutContext) -> Content) {
        self.columnSpacing = columnSpacing
        self.rowSpacing = rowSpacing
        self.leadingWeight = leadingWeight
        self.content = content
    }

    var body: some View {
        let spec = AdaptiveCanvasSpec.resolve(
            outerWidth: metrics.width, horizontalSizeClass: horizontalSizeClass, verticalSizeClass: verticalSizeClass,
            isAccessibilitySize: typeSize.isAccessibilitySize, foldMinX: metrics.foldMinX, foldMaxX: metrics.foldMaxX,
            isFoldActive: metrics.isFoldActive
        )
        let context = AdaptiveLayoutContext(width: spec.effectiveInnerWidth, horizontalPadding: spec.horizontalPadding, useTwoColumns: spec.useTwoColumns, isFoldActive: spec.isFoldActive, isCompactHeight: spec.isCompactHeight)
        let colGap: CGFloat = spec.isExpanded ? max(columnSpacing, 22) : (spec.isCompactHeight ? min(columnSpacing, 14) : columnSpacing)
        let rowGap: CGFloat = spec.isExpanded ? max(rowSpacing, 20) : (spec.isCompactHeight ? min(rowSpacing, 14) : rowSpacing)
        let layout: AnyLayout = spec.useTwoColumns
            ? AnyLayout(TwoColumnDashboardLayout(columnSpacing: colGap, rowSpacing: rowGap, leadingWeight: leadingWeight, foldMinX: spec.localFoldMinX, foldMaxX: spec.localFoldMaxX, isFoldActive: spec.isFoldActive))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: rowGap))
        layout { content(context) }
            .padding(.horizontal, spec.horizontalPadding)
            .frame(maxWidth: spec.maxCanvasWidth)
            .frame(maxWidth: .infinity)
            .modifier(FoldGeometryObserver(metrics: $metrics))
    }
}

private struct FoldGeometryObserver: ViewModifier {
    @Binding var metrics: AdaptiveContainerMetrics

    private func apply(_ next: AdaptiveContainerMetrics) {
        if abs(next.width - metrics.width) > 2 || next.isFoldActive != metrics.isFoldActive || next.foldMinX != metrics.foldMinX || next.foldMaxX != metrics.foldMaxX {
            metrics = next
        }
    }

    func body(content: Content) -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.1, *) {
            content.onGeometryChange(for: AdaptiveContainerMetrics.self) { proxy in
                if let v = proxy.reservedRegions(kind: .division, options: .includeInactive).first(where: { $0.frame.height > $0.frame.width }) {
                    return AdaptiveContainerMetrics(width: proxy.size.width, foldMinX: v.frame.minX, foldMaxX: v.frame.maxX, isFoldActive: v.isActive)
                }
                return AdaptiveContainerMetrics(width: proxy.size.width)
            } action: { apply($0) }
        } else {
            content.onGeometryChange(for: CGFloat.self, of: \.size.width) { apply(AdaptiveContainerMetrics(width: $0)) }
        }
        #else
        content.onGeometryChange(for: CGFloat.self, of: \.size.width) { apply(AdaptiveContainerMetrics(width: $0)) }
        #endif
    }
}

struct AccessibleHStack<Content: View>: View {
    var alignment: VerticalAlignment = .center
    var spacing: CGFloat = 8
    var vAlignment: HorizontalAlignment = .leading
    var vSpacing: CGFloat = 6
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    init(alignment: VerticalAlignment = .center, spacing: CGFloat = 8, vAlignment: HorizontalAlignment = .leading, vSpacing: CGFloat = 6, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.spacing = spacing
        self.vAlignment = vAlignment
        self.vSpacing = vSpacing
        self.content = content()
    }

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: vAlignment, spacing: vSpacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        layout { content }
    }
}

// MARK: - iOS 18+ / iOS 26+ Liquid Glass & Surface Compatibility Layer

private enum AdaptiveSurfaceMode {
    #if targetEnvironment(simulator)
    static let forceLegacyFallback = ProcessInfo.processInfo.arguments.contains("-ResonanceForceLegacyGlass")
    #else
    static let forceLegacyFallback = false
    #endif
    static var usesLiquidGlass: Bool {
        guard !forceLegacyFallback else { return false }
        if #available(iOS 26.0, *) { return true }
        return false
    }
}

enum AdaptiveGlassShape { case capsule, circle }

struct AdaptiveGlassContainer<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            GlassEffectContainer(spacing: spacing) { content() }
        } else {
            content()
        }
    }
}

private struct LegacyFrostedGlassModifier: ViewModifier {
    let shape: AdaptiveGlassShape
    let interactive: Bool
    @Environment(\.colorScheme) private var scheme

    private func apply<S: InsettableShape>(_ content: Content, in s: S) -> some View {
        let stroke = scheme == .dark ? Color.white.opacity(interactive ? 0.16 : 0.12) : Color.black.opacity(interactive ? 0.08 : 0.06)
        return content
            .background(.ultraThinMaterial, in: s)
            .overlay { s.strokeBorder(stroke, lineWidth: 0.75) }
            .shadow(color: .black.opacity(scheme == .dark ? 0.26 : 0.08), radius: interactive ? 8 : 6, y: interactive ? 3 : 2)
    }

    func body(content: Content) -> some View {
        switch shape {
        case .capsule: apply(content, in: Capsule())
        case .circle: apply(content, in: Circle())
        }
    }
}

@Observable
final class StudioHeaderScrollState {
    var isScrolled = false
    var fillProgress: CGFloat = 0

    @MainActor
    func applyQuantizedStep(_ step: Int) {
        let clamped = max(0, min(24, step)), next = CGFloat(clamped) / 24.0
        if abs(next - fillProgress) > 0.001 { fillProgress = next }
        if clamped >= 6 && !isScrolled { isScrolled = true }
        else if clamped <= 1 && isScrolled { isScrolled = false }
    }
}

struct StudioHeaderScrollFill: View {
    let state: StudioHeaderScrollState
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Rectangle().fill(.ultraThinMaterial)
            .overlay(Palette.canvas.opacity(scheme == .dark ? 0.56 : 0.72))
            .overlay(alignment: .bottom) { Rectangle().fill(Palette.hairline).frame(height: 0.5) }
            .ignoresSafeArea(edges: .top).opacity(state.fillProgress)
    }
}

private struct StudioScrollHeaderKey: EnvironmentKey {
    static let defaultValue: @MainActor (Int) -> Void = { _ in }
}

extension EnvironmentValues {
    var updateStudioHeaderScroll: @MainActor (Int) -> Void {
        get { self[StudioScrollHeaderKey.self] }
        set { self[StudioScrollHeaderKey.self] = newValue }
    }
}

@available(iOS 26.0, *)
private struct StudioTopEdgePocketGate: ViewModifier {
    let state: StudioHeaderScrollState
    func body(content: Content) -> some View {
        content.scrollEdgeEffectStyle(.soft, for: .top).scrollEdgeEffectHidden(!state.isScrolled, for: .top)
    }
}

private struct StudioScrollHeaderTracker: ViewModifier {
    @Environment(\.updateStudioHeaderScroll) private var updateScroll
    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Int.self) { geo in
                let offset = geo.contentOffset.y + geo.contentInsets.top
                return offset <= 0.5 ? 0 : (offset >= 24.0 ? 24 : Int(offset.rounded()))
            } action: { _, step in updateScroll(step) }
            .onAppear { updateScroll(0) }
    }
}

extension View {
    func dashboardColumn(_ placement: DashboardColumnPlacement) -> some View { layoutValue(key: DashboardColumnKey.self, value: placement) }
    func trackStudioScrollHeader() -> some View { modifier(StudioScrollHeaderTracker()) }

    func settingsDoneToolbar(_ onDone: (() -> Void)?) -> some View {
        toolbar {
            if let onDone {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.tr("common.done"), action: onDone).accessibilityIdentifier("settings-done-button")
                }
            }
        }
    }

    @ViewBuilder
    func adaptiveGlassSurface(in shape: AdaptiveGlassShape, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            let effect: Glass = interactive ? .regular.interactive() : .regular
            switch shape {
            case .capsule: glassEffect(effect, in: .capsule)
            case .circle: glassEffect(effect, in: .circle)
            }
        } else {
            modifier(LegacyFrostedGlassModifier(shape: shape, interactive: interactive))
        }
    }

    @ViewBuilder
    func adaptiveGlassButtonStyle(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            if prominent { buttonStyle(.glassProminent) } else { buttonStyle(.glass) }
        } else {
            if prominent { buttonStyle(.borderedProminent) } else { buttonStyle(.bordered) }
        }
    }

    @ViewBuilder
    func adaptiveSoftScrollEdgeEffect(for edges: Edge.Set = .all) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass { scrollEdgeEffectStyle(.soft, for: edges) } else { self }
    }

    @ViewBuilder
    func adaptiveTabBarMinimizeOnScrollDown() -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass { tabBarMinimizeBehavior(.onScrollDown) } else { self }
    }

    @ViewBuilder
    func adaptiveGlassID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass { glassEffectID(id, in: namespace) } else { self }
    }

    @ViewBuilder
    func adaptiveTopSafeAreaBar<BarContent: View, FallbackFill: View>(
        scrollState: StudioHeaderScrollState, @ViewBuilder content: () -> BarContent, @ViewBuilder fallbackFill: () -> FallbackFill
    ) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            safeAreaInset(edge: .top, spacing: 0) { content() }.modifier(StudioTopEdgePocketGate(state: scrollState))
        } else {
            safeAreaInset(edge: .top, spacing: 0) { content().background { fallbackFill() } }
        }
    }

    @ViewBuilder
    func adaptiveBottomSafeAreaBar<BarContent: View>(isVisible: Bool = true, @ViewBuilder content: () -> BarContent) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            safeAreaBar(edge: .bottom) { if isVisible { content() } }
        } else {
            safeAreaInset(edge: .bottom, spacing: 0) {
                if isVisible {
                    content().frame(maxWidth: .infinity).background(.bar).overlay(alignment: .top) { Divider().opacity(0.45) }
                }
            }
        }
    }

    @ViewBuilder
    func matchedZoomSource<ID: Hashable>(id: ID?, cornerRadius: CGFloat, namespace: Namespace.ID?, surfaceColor: Color) -> some View {
        if let id, let namespace {
            matchedTransitionSource(id: id, in: namespace) {
                $0.background(surfaceColor).clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            self
        }
    }

    func matchedDeviceZoomSource(origin: DeviceZoomOrigin?, cornerRadius: CGFloat, namespace: Namespace.ID?, surfaceColor: Color) -> some View {
        matchedZoomSource(id: origin, cornerRadius: cornerRadius, namespace: namespace, surfaceColor: surfaceColor)
    }
}

// MARK: - Collision-Free Hardware Detail Zoom Transition Coordinates

enum DeviceZoomOrigin: Hashable, Sendable {
    case carousel(String), shareRow(String), award(String), todayRow(String), overviewScoped(String)
}

struct InspectedDevicePresentation: Identifiable, Hashable, Sendable {
    let device: DeviceListeningTotal
    let origin: DeviceZoomOrigin
    let space: ResonanceSpace
    let dayScope: Date?
    var id: String { "\(space)-\(device.id)-\(origin.hashValue)" }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.device.id == rhs.device.id && lhs.origin == rhs.origin && lhs.space == rhs.space && lhs.dayScope == rhs.dayScope
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(device.id)
        hasher.combine(origin)
        hasher.combine(space)
        hasher.combine(dayScope)
    }
}

struct DetailZoomModifier<SourceID: Hashable>: ViewModifier {
    let sourceID: SourceID
    let namespace: Namespace.ID
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        if !reduceMotion { content.navigationTransition(.zoom(sourceID: sourceID, in: namespace)) } else { content }
    }
}
