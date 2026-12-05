import Observation
import SwiftUI

// MARK: - Adaptive Two-Column Dashboard Layout (iPad + iPhone Duo Fold-Aware)

/// Column placement for cards inside `AdaptiveDashboardColumns`.
/// Keeps compact single-column reading & VoiceOver order while reflowing cleanly into
/// two columns on regular-width displays (iPad, iPhone Duo inner display, landscape windows).
enum DashboardColumnPlacement: Sendable, Hashable {
    case leading
    case trailing
    case fullWidth
    /// Pairs with an immediately following `.rowTrailing` card so both cards share the exact same row height.
    case rowLeading
    /// Pairs with an immediately preceding `.rowLeading` card so both cards share the exact same row height.
    case rowTrailing
}

private struct DashboardColumnKey: LayoutValueKey {
    static let defaultValue: DashboardColumnPlacement = .fullWidth
}

extension View {
    func dashboardColumn(_ placement: DashboardColumnPlacement) -> some View {
        layoutValue(key: DashboardColumnKey.self, value: placement)
    }
}

/// Continuous fluid width tiers spanning compact iPhone / Slide Over, iPhone Duo / iPad mini,
/// and expansive iPad Air / iPad Pro 11"–13" displays.
enum AdaptiveWidthTier: Equatable, Sendable {
    /// Narrow single-column canvas (iPhone portrait, iPhone Duo outer display, iPad Slide Over).
    case compact
    /// Balanced two-column canvas (iPhone Duo unfolded, iPad mini portrait, iPad 1/2 Split View).
    case medium
    /// Expansive studio canvas (iPad mini landscape, iPad Air / iPad Pro 11" & 13").
    case expanded
}

/// Live layout context passed into `AdaptiveDashboardColumns` content so views can choose
/// full-width charts, 3–4 column strips, equal-height paired rows, or fold-safe column placement.
struct AdaptiveLayoutContext: Equatable, Sendable {
    let width: CGFloat
    let useTwoColumns: Bool
    let isFoldActive: Bool
    let isCompactHeight: Bool

    var tier: AdaptiveWidthTier {
        if !useTwoColumns { return .compact }
        return width >= 940 ? .expanded : .medium
    }

    /// Wide canvas without an active vertical fold seam (iPad, landscape large iPhone, flat Duo).
    var isWideUnfolded: Bool {
        useTwoColumns && !isFoldActive
    }
}

/// Pure, deterministic canvas geometry derived solely from unclamped outer viewport width,
/// size classes, and fold state. Guarantees Portrait -> Landscape rotation produces
/// bit-for-bit identical metrics to cold-launching in Landscape.
struct AdaptiveCanvasSpec: Equatable, Sendable {
    let outerWidth: CGFloat
    let useTwoColumns: Bool
    let isExpanded: Bool
    let isCompactHeight: Bool
    let horizontalPadding: CGFloat
    let maxCanvasWidth: CGFloat
    let effectiveInnerWidth: CGFloat
    let localFoldMinX: CGFloat?
    let localFoldMaxX: CGFloat?
    let isFoldActive: Bool

    static func resolve(
        outerWidth: CGFloat,
        horizontalSizeClass: UserInterfaceSizeClass?,
        verticalSizeClass: UserInterfaceSizeClass? = nil,
        isAccessibilitySize: Bool,
        foldMinX: CGFloat? = nil,
        foldMaxX: CGFloat? = nil,
        isFoldActive: Bool = false
    ) -> AdaptiveCanvasSpec {
        let measuredOuter = outerWidth > 0 ? outerWidth : (horizontalSizeClass == .regular ? 900 : 393)
        let isCompactHeight = verticalSizeClass == .compact

        let hasUsableVerticalFold: Bool = {
            guard isFoldActive, let fMin = foldMinX, let fMax = foldMaxX else { return false }
            return fMin >= 236 && (measuredOuter - fMax) >= 236
        }()

        // Two-column threshold based strictly on UNCLAMPED outer viewport width:
        // - iPad mini portrait (744pt) / iPhone Duo unfolded (~875–951pt) / iPhone landscape (~734–836pt safe) -> 2 columns
        // - iPhone portrait (375–440pt) / Duo outer (466pt) / Duo portrait (~593–669pt) / iPad 1/3 Split -> 1 column
        let useTwoColumns = !isAccessibilitySize && (hasUsableVerticalFold || measuredOuter >= 680)
        let isExpanded = useTwoColumns && !isCompactHeight && measuredOuter >= 1000

        // Apple HIG layout margins:
        // - iPhone landscape (compact height) already receives ~59–62pt horizontal safe-area insets for Dynamic Island,
        //   so use tighter 12pt inner padding to prevent double-margin squeezing.
        // - iPad expanded uses generous 32pt studio margins; medium (iPad mini / Duo / Split View) uses 24pt.
        // - Compact iPhone portrait uses 16pt on narrow widths (<390pt) and 18pt on standard/Pro Max widths.
        let horizontalPadding: CGFloat = {
            if isExpanded { return 32 }
            if useTwoColumns { return isCompactHeight ? 12 : 24 }
            return measuredOuter < 390 ? 16 : 18
        }()

        let maxCanvasWidth: CGFloat = isExpanded ? 1320 : (useTwoColumns ? 1180 : 660)
        let clampedCanvasWidth = min(measuredOuter, maxCanvasWidth)
        let effectiveInnerWidth = max(0, clampedCanvasWidth - horizontalPadding * 2)

        // Translate fold coordinates from unclamped outer frame into inner TwoColumnDashboardLayout local space
        let leadingOffset = max(0, (measuredOuter - clampedCanvasWidth) / 2.0) + horizontalPadding
        let localFoldMinX = foldMinX.map { $0 - leadingOffset }
        let localFoldMaxX = foldMaxX.map { $0 - leadingOffset }

        return AdaptiveCanvasSpec(
            outerWidth: measuredOuter,
            useTwoColumns: useTwoColumns,
            isExpanded: isExpanded,
            isCompactHeight: isCompactHeight,
            horizontalPadding: horizontalPadding,
            maxCanvasWidth: maxCanvasWidth,
            effectiveInnerWidth: effectiveInnerWidth,
            localFoldMinX: localFoldMinX,
            localFoldMaxX: localFoldMaxX,
            isFoldActive: isFoldActive
        )
    }
}

/// Equatable, Sendable snapshot of UNCLAMPED outer container width and optional iPhone Duo vertical fold division.
struct AdaptiveContainerMetrics: Equatable, Sendable {
    /// Unclamped viewport width offered by the parent ScrollView/container (never feedback-clamped by maxWidth).
    var width: CGFloat = 0
    /// Vertical fold division bounds in the outer container's coordinate space (only set when height > width).
    var foldMinX: CGFloat? = nil
    var foldMaxX: CGFloat? = nil
    var isFoldActive: Bool = false
}

/// Custom masonry two-column SwiftUI `Layout` that places `.leading` and `.trailing` cards
/// in separate columns, spans `.fullWidth` items across the container, and aligns the inter-column
/// gutter directly over an active vertical fold on iPhone Duo (iOS 27.1+).
struct TwoColumnDashboardLayout: Layout {
    struct Cache {
        struct LayoutKey: Equatable {
            let widthBucket: Int
            let columnSpacing: CGFloat
            let rowSpacing: CGFloat
            let leadingWeight: CGFloat
            let foldMinX: CGFloat?
            let foldMaxX: CGFloat?
            let isFoldActive: Bool
            let subviewCount: Int
        }
        struct Placement {
            let index: Int
            let x: CGFloat
            let y: CGFloat
            let width: CGFloat
            let height: CGFloat
        }
        var key: LayoutKey? = nil
        var totalHeight: CGFloat = 0
        var placements: [Placement] = []
    }

    var columnSpacing: CGFloat = 18
    var rowSpacing: CGFloat = 16
    var leadingWeight: CGFloat = 0.50
    var foldMinX: CGFloat? = nil
    var foldMaxX: CGFloat? = nil
    var isFoldActive: Bool = false

    func makeCache(subviews: Subviews) -> Cache {
        Cache()
    }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        cache.key = nil
        cache.placements.removeAll(keepingCapacity: true)
    }

    private func columnGeometry(totalWidth: CGFloat) -> (leadingX: CGFloat, leadingW: CGFloat, trailingX: CGFloat, trailingW: CGFloat) {
        guard totalWidth > 0 else { return (0, 0, 0, 0) }

        if isFoldActive,
           let fMin = foldMinX,
           let fMax = foldMaxX,
           fMin > 180,
           totalWidth - fMax > 180 {
            let halfGap = columnSpacing / 2
            let leadingW = max(160, fMin - halfGap)
            let trailingX = min(totalWidth - 160, fMax + halfGap)
            let trailingW = max(160, totalWidth - trailingX)
            return (0, leadingW, trailingX, trailingW)
        }

        let usable = max(0, totalWidth - columnSpacing)
        let leadingW = floor(usable * leadingWeight)
        let trailingW = max(0, usable - leadingW)
        return (0, leadingW, leadingW + columnSpacing, trailingW)
    }

    private func computeLayout(totalWidth: CGFloat, subviews: Subviews, cache: inout Cache) {
        let nextKey = Cache.LayoutKey(
            widthBucket: Int((totalWidth * 2).rounded()),
            columnSpacing: columnSpacing,
            rowSpacing: rowSpacing,
            leadingWeight: leadingWeight,
            foldMinX: foldMinX,
            foldMaxX: foldMaxX,
            isFoldActive: isFoldActive,
            subviewCount: subviews.count
        )
        if cache.key == nextKey, cache.placements.count == subviews.count {
            return
        }
        cache.key = nextKey
        cache.placements.removeAll(keepingCapacity: true)
        cache.placements.reserveCapacity(subviews.count)

        let cols = columnGeometry(totalWidth: totalWidth)
        var yLeading: CGFloat = 0
        var yTrailing: CGFloat = 0
        var hasLeading = false
        var hasTrailing = false

        var index = 0
        while index < subviews.count {
            let subview = subviews[index]
            switch subview[DashboardColumnKey.self] {
            case .fullWidth:
                let topY = max(yLeading, yTrailing)
                let startY = (hasLeading || hasTrailing) ? topY + rowSpacing : topY
                let sz = subview.sizeThatFits(ProposedViewSize(width: totalWidth, height: nil))
                cache.placements.append(.init(index: index, x: 0, y: startY, width: totalWidth, height: sz.height))
                let nextY = startY + sz.height
                yLeading = nextY
                yTrailing = nextY
                hasLeading = true
                hasTrailing = true
                index += 1

            case .rowLeading:
                let topY = max(yLeading, yTrailing)
                let startY = (hasLeading || hasTrailing) ? topY + rowSpacing : topY
                let szL = subview.sizeThatFits(ProposedViewSize(width: cols.leadingW, height: nil))
                if index + 1 < subviews.count, subviews[index + 1][DashboardColumnKey.self] == .rowTrailing {
                    let szT = subviews[index + 1].sizeThatFits(ProposedViewSize(width: cols.trailingW, height: nil))
                    let rowH = max(szL.height, szT.height)
                    cache.placements.append(.init(index: index, x: cols.leadingX, y: startY, width: cols.leadingW, height: rowH))
                    cache.placements.append(.init(index: index + 1, x: cols.trailingX, y: startY, width: cols.trailingW, height: rowH))
                    let nextY = startY + rowH
                    yLeading = nextY
                    yTrailing = nextY
                    hasLeading = true
                    hasTrailing = true
                    index += 2
                } else {
                    cache.placements.append(.init(index: index, x: cols.leadingX, y: startY, width: cols.leadingW, height: szL.height))
                    yLeading = startY + szL.height
                    hasLeading = true
                    index += 1
                }

            case .leading:
                let startY = hasLeading ? yLeading + rowSpacing : yLeading
                let sz = subview.sizeThatFits(ProposedViewSize(width: cols.leadingW, height: nil))
                cache.placements.append(.init(index: index, x: cols.leadingX, y: startY, width: cols.leadingW, height: sz.height))
                yLeading = startY + sz.height
                hasLeading = true
                index += 1

            case .trailing, .rowTrailing:
                let startY = hasTrailing ? yTrailing + rowSpacing : yTrailing
                let sz = subview.sizeThatFits(ProposedViewSize(width: cols.trailingW, height: nil))
                cache.placements.append(.init(index: index, x: cols.trailingX, y: startY, width: cols.trailingW, height: sz.height))
                yTrailing = startY + sz.height
                hasTrailing = true
                index += 1
            }
        }
        cache.totalHeight = max(yLeading, yTrailing)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let totalWidth = proposal.width ?? 760
        computeLayout(totalWidth: totalWidth, subviews: subviews, cache: &cache)
        return CGSize(width: totalWidth, height: cache.totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        computeLayout(totalWidth: bounds.width, subviews: subviews, cache: &cache)
        for p in cache.placements where subviews.indices.contains(p.index) {
            subviews[p.index].place(
                at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: p.width, height: p.height)
            )
        }
    }
}

/// Adaptive card container that preserves child `@State` across fold/unfold/resize via `AnyLayout`.
struct AdaptiveDashboardColumns<Content: View>: View {
    var columnSpacing: CGFloat = 18
    var rowSpacing: CGFloat = 16
    var leadingWeight: CGFloat = 0.50
    @ViewBuilder let content: (AdaptiveLayoutContext) -> Content

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var metrics = AdaptiveContainerMetrics()

    init(
        columnSpacing: CGFloat = 18,
        rowSpacing: CGFloat = 16,
        leadingWeight: CGFloat = 0.50,
        @ViewBuilder content: @escaping (AdaptiveLayoutContext) -> Content
    ) {
        self.columnSpacing = columnSpacing
        self.rowSpacing = rowSpacing
        self.leadingWeight = leadingWeight
        self.content = content
    }

    init(
        columnSpacing: CGFloat = 18,
        rowSpacing: CGFloat = 16,
        leadingWeight: CGFloat = 0.50,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.columnSpacing = columnSpacing
        self.rowSpacing = rowSpacing
        self.leadingWeight = leadingWeight
        self.content = { _ in content() }
    }

    var body: some View {
        let spec = AdaptiveCanvasSpec.resolve(
            outerWidth: metrics.width,
            horizontalSizeClass: horizontalSizeClass,
            verticalSizeClass: verticalSizeClass,
            isAccessibilitySize: typeSize.isAccessibilitySize,
            foldMinX: metrics.foldMinX,
            foldMaxX: metrics.foldMaxX,
            isFoldActive: metrics.isFoldActive
        )
        let context = AdaptiveLayoutContext(
            width: spec.effectiveInnerWidth,
            useTwoColumns: spec.useTwoColumns,
            isFoldActive: spec.isFoldActive,
            isCompactHeight: spec.isCompactHeight
        )
        let resolvedColumnSpacing: CGFloat = spec.isExpanded
            ? max(columnSpacing, 22)
            : (spec.isCompactHeight ? min(columnSpacing, 14) : columnSpacing)
        let resolvedRowSpacing: CGFloat = spec.isExpanded
            ? max(rowSpacing, 20)
            : (spec.isCompactHeight ? min(rowSpacing, 14) : rowSpacing)
        let layout: AnyLayout = spec.useTwoColumns
            ? AnyLayout(TwoColumnDashboardLayout(
                columnSpacing: resolvedColumnSpacing,
                rowSpacing: resolvedRowSpacing,
                leadingWeight: leadingWeight,
                foldMinX: spec.localFoldMinX,
                foldMaxX: spec.localFoldMaxX,
                isFoldActive: spec.isFoldActive
            ))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: resolvedRowSpacing))

        layout {
            content(context)
        }
        .padding(.horizontal, spec.horizontalPadding)
        .frame(maxWidth: spec.maxCanvasWidth)
        .frame(maxWidth: .infinity)
        .modifier(FoldGeometryObserver(metrics: $metrics))
    }
}

private struct FoldGeometryObserver: ViewModifier {
    @Binding var metrics: AdaptiveContainerMetrics

    func body(content: Content) -> some View {
        #if compiler(>=6.4)
        if #available(iOS 27.1, *) {
            content.onGeometryChange(for: AdaptiveContainerMetrics.self) { proxy in
                let w = proxy.size.width
                let divisions = proxy.reservedRegions(kind: .division, options: .includeInactive)
                if let vertical = divisions.first(where: { $0.frame.height > $0.frame.width }) {
                    return AdaptiveContainerMetrics(
                        width: w,
                        foldMinX: vertical.frame.minX,
                        foldMaxX: vertical.frame.maxX,
                        isFoldActive: vertical.isActive
                    )
                }
                return AdaptiveContainerMetrics(width: w)
            } action: { newValue in
                if abs(newValue.width - metrics.width) > 2
                    || newValue.isFoldActive != metrics.isFoldActive
                    || newValue.foldMinX != metrics.foldMinX
                    || newValue.foldMaxX != metrics.foldMaxX {
                    metrics = newValue
                }
            }
        } else {
            widthOnlyObserver(for: content)
        }
        #else
        widthOnlyObserver(for: content)
        #endif
    }

    private func widthOnlyObserver(for content: Content) -> some View {
        content.onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            if abs(newWidth - metrics.width) > 2 {
                metrics = AdaptiveContainerMetrics(width: newWidth)
            }
        }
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
        if forceLegacyFallback { return false }
        if #available(iOS 26.0, *) { return true }
        return false
    }
}

enum AdaptiveGlassShape {
    case capsule
    case circle
}

struct AdaptiveGlassContainer<Content: View>: View {
    let spacing: CGFloat
    @ViewBuilder let content: () -> Content

    init(spacing: CGFloat = 8, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    var body: some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
    }
}

private struct LegacyFrostedGlassModifier: ViewModifier {
    let shape: AdaptiveGlassShape
    let interactive: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let strokeColor = scheme == .dark
            ? Color.white.opacity(interactive ? 0.16 : 0.12)
            : Color.black.opacity(interactive ? 0.08 : 0.06)
        let shadowColor = Color.black.opacity(scheme == .dark ? 0.26 : 0.08)

        switch shape {
        case .capsule:
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay {
                    Capsule().strokeBorder(strokeColor, lineWidth: 0.75)
                }
                .shadow(color: shadowColor, radius: interactive ? 8 : 6, y: interactive ? 3 : 2)
        case .circle:
            content
                .background(.ultraThinMaterial, in: Circle())
                .overlay {
                    Circle().strokeBorder(strokeColor, lineWidth: 0.75)
                }
                .shadow(color: shadowColor, radius: interactive ? 8 : 6, y: interactive ? 3 : 2)
        }
    }
}

extension View {
    @ViewBuilder
    func adaptiveGlassSurface(in shape: AdaptiveGlassShape, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            switch shape {
            case .capsule:
                self.glassEffect(interactive ? .regular.interactive() : .regular, in: .capsule)
            case .circle:
                self.glassEffect(interactive ? .regular.interactive() : .regular, in: .circle)
            }
        } else {
            self.modifier(LegacyFrostedGlassModifier(shape: shape, interactive: interactive))
        }
    }

    @ViewBuilder
    func adaptiveGlassButtonStyle(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            if prominent {
                self.buttonStyle(.borderedProminent)
            } else {
                self.buttonStyle(.bordered)
            }
        }
    }
}

@Observable
final class StudioHeaderScrollState {
    /// Hysteresis-gated boolean for iOS 26+ top pocket activation (>6pt on, <1.5pt off).
    var isScrolled = false
    /// Quantized 0...1 progress (1/24 steps over 0...24pt) for silky iOS 18 material + hairline transition.
    var fillProgress: CGFloat = 0

    @MainActor
    func applyQuantizedStep(_ step: Int) {
        let clamped = max(0, min(24, step))
        let nextProgress = CGFloat(clamped) / 24.0
        if abs(nextProgress - fillProgress) > 0.001 {
            fillProgress = nextProgress
        }
        if clamped >= 6 && !isScrolled {
            isScrolled = true
        } else if clamped <= 1 && isScrolled {
            isScrolled = false
        }
    }

    @MainActor
    func reset() {
        fillProgress = 0
        isScrolled = false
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
        content
            .scrollEdgeEffectStyle(.soft, for: .top)
            .scrollEdgeEffectHidden(!state.isScrolled, for: .top)
    }
}

private struct StudioScrollHeaderTracker: ViewModifier {
    @Environment(\.updateStudioHeaderScroll) private var updateScroll

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Int.self) { geo in
                let offset = geo.contentOffset.y + geo.contentInsets.top
                if offset <= 0.5 { return 0 }
                if offset >= 24.0 { return 24 }
                return Int(offset.rounded())
            } action: { _, step in
                updateScroll(step)
            }
            .onAppear {
                updateScroll(0)
            }
    }
}

extension View {
    func trackStudioScrollHeader() -> some View {
        modifier(StudioScrollHeaderTracker())
    }

    @ViewBuilder
    func adaptiveSoftScrollEdgeEffect(for edges: Edge.Set = .all) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            self.scrollEdgeEffectStyle(.soft, for: edges)
        } else {
            self
        }
    }

    @ViewBuilder
    func adaptiveTabBarMinimizeOnScrollDown() -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            self.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            self
        }
    }

    @ViewBuilder
    func adaptiveGlassID<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            self.glassEffectID(id, in: namespace)
        } else {
            self
        }
    }

    @ViewBuilder
    func adaptiveTopSafeAreaBar<BarContent: View, FallbackFill: View>(
        scrollState: StudioHeaderScrollState,
        @ViewBuilder content: () -> BarContent,
        @ViewBuilder fallbackFill: () -> FallbackFill
    ) -> some View {
        // Use layout-driven safeAreaInset instead of safeAreaBar so zoom transitions
        // never detach or collapse the top header during dismiss/present.
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            self.safeAreaInset(edge: .top, spacing: 0) {
                content()
            }
            .modifier(StudioTopEdgePocketGate(state: scrollState))
        } else {
            self.safeAreaInset(edge: .top, spacing: 0) {
                content()
                    .background {
                        fallbackFill()
                    }
            }
        }
    }

    @ViewBuilder
    func adaptiveBottomSafeAreaBar<BarContent: View>(
        isVisible: Bool = true,
        @ViewBuilder content: () -> BarContent
    ) -> some View {
        if #available(iOS 26.0, *), AdaptiveSurfaceMode.usesLiquidGlass {
            self.safeAreaBar(edge: .bottom) {
                if isVisible {
                    content()
                }
            }
        } else {
            self.safeAreaInset(edge: .bottom, spacing: 0) {
                if isVisible {
                    content()
                        .frame(maxWidth: .infinity)
                        .background(.bar)
                        .overlay(alignment: .top) {
                            Divider().opacity(0.45)
                        }
                }
            }
        }
    }

    @ViewBuilder
    func matchedZoomSource<ID: Hashable>(
        id: ID?,
        cornerRadius: CGFloat,
        namespace: Namespace.ID?,
        surfaceColor: Color
    ) -> some View {
        if let id, let namespace {
            self.matchedTransitionSource(id: id, in: namespace) { config in
                config
                    .background(surfaceColor)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            self
        }
    }

    @ViewBuilder
    func matchedDeviceZoomSource(
        origin: DeviceZoomOrigin?,
        cornerRadius: CGFloat,
        namespace: Namespace.ID?,
        surfaceColor: Color
    ) -> some View {
        self.matchedZoomSource(
            id: origin,
            cornerRadius: cornerRadius,
            namespace: namespace,
            surfaceColor: surfaceColor
        )
    }
}

// MARK: - Collision-Free Hardware Detail Zoom Transition Coordinates

enum DeviceZoomOrigin: Hashable, Sendable {
    case carousel(String)
    case shareRow(String)
    case award(String)
    case hygiene(String)
    case todayRow(String)
    case overviewScoped(String)
}

struct InspectedDevicePresentation: Identifiable, Hashable, Sendable {
    let device: DeviceListeningTotal
    let origin: DeviceZoomOrigin
    let space: ResonanceSpace
    let dayScope: Date?
    var id: String { "\(space)-\(device.id)-\(origin.hashValue)" }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.device.id == rhs.device.id && lhs.origin == rhs.origin && lhs.space == rhs.space
            && lhs.dayScope == rhs.dayScope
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
        if !reduceMotion {
            content
                .navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            content
        }
    }
}
