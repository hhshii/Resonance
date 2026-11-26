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

/// Live layout context passed into `AdaptiveDashboardColumns` content so views can choose
/// full-width charts, 4-column strips, equal-height paired rows, or fold-safe column placement.
struct AdaptiveLayoutContext: Equatable, Sendable {
    let width: CGFloat
    let useTwoColumns: Bool
    let isFoldActive: Bool
    let isCompactHeight: Bool

    /// Wide canvas without an active vertical fold seam (iPad, landscape large iPhone, flat Duo).
    var isWideUnfolded: Bool {
        useTwoColumns && !isFoldActive
    }
}

/// Equatable, Sendable snapshot of container width and optional iPhone Duo vertical fold division.
struct AdaptiveContainerMetrics: Equatable, Sendable {
    var width: CGFloat = 0
    /// Vertical fold division bounds in the layout's local coordinate space (only set when height > width).
    var foldMinX: CGFloat? = nil
    var foldMaxX: CGFloat? = nil
    var isFoldActive: Bool = false

    /// Switch to two columns when enough horizontal room exists (iPhone Duo inner display, iPad mini/Air/Pro).
    var supportsTwoColumns: Bool {
        width >= 660
    }
}

/// Custom masonry two-column SwiftUI `Layout` that places `.leading` and `.trailing` cards
/// in separate columns, spans `.fullWidth` items across the container, and aligns the inter-column
/// gutter directly over an active vertical fold on iPhone Duo (iOS 27.1+).
struct TwoColumnDashboardLayout: Layout {
    struct Cache {
        struct Placement {
            let index: Int
            let x: CGFloat
            let y: CGFloat
            let width: CGFloat
            let height: CGFloat
        }
        var measuredWidth: CGFloat = -1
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
        cache.measuredWidth = -1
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
        if abs(cache.measuredWidth - totalWidth) < 0.5, cache.placements.count == subviews.count {
            return
        }
        cache.measuredWidth = totalWidth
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

    private var useTwoColumns: Bool {
        !typeSize.isAccessibilitySize && (metrics.supportsTwoColumns || (metrics.width == 0 && horizontalSizeClass == .regular))
    }

    private var horizontalPadding: CGFloat {
        useTwoColumns ? 24 : 18
    }

    private var effectiveWidth: CGFloat {
        if metrics.width > 0 {
            return max(0, metrics.width - horizontalPadding * 2)
        }
        return horizontalSizeClass == .regular ? 860 : 360
    }

    var body: some View {
        let context = AdaptiveLayoutContext(
            width: effectiveWidth,
            useTwoColumns: useTwoColumns,
            isFoldActive: metrics.isFoldActive,
            isCompactHeight: verticalSizeClass == .compact
        )
        let layout: AnyLayout = useTwoColumns
            ? AnyLayout(TwoColumnDashboardLayout(
                columnSpacing: columnSpacing,
                rowSpacing: rowSpacing,
                leadingWeight: leadingWeight,
                foldMinX: metrics.foldMinX,
                foldMaxX: metrics.foldMaxX,
                isFoldActive: metrics.isFoldActive
            ))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: rowSpacing))

        layout {
            content(context)
        }
        .padding(.horizontal, horizontalPadding)
        .frame(maxWidth: useTwoColumns ? 1180 : 640)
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
