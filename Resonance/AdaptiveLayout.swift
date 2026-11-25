import SwiftUI

// MARK: - Adaptive Two-Column Dashboard Layout (iPad + iPhone Duo Fold-Aware)

/// Column placement for cards inside `AdaptiveDashboardColumns`.
/// Keeps compact single-column reading & VoiceOver order while reflowing cleanly into
/// two columns on regular-width displays (iPad, iPhone Duo inner display, landscape windows).
enum DashboardColumnPlacement: Sendable, Hashable {
    case leading
    case trailing
    case fullWidth
}

private struct DashboardColumnKey: LayoutValueKey {
    static let defaultValue: DashboardColumnPlacement = .fullWidth
}

extension View {
    func dashboardColumn(_ placement: DashboardColumnPlacement) -> some View {
        layoutValue(key: DashboardColumnKey.self, value: placement)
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
    var columnSpacing: CGFloat = 18
    var rowSpacing: CGFloat = 16
    var leadingWeight: CGFloat = 0.50
    var foldMinX: CGFloat? = nil
    var foldMaxX: CGFloat? = nil
    var isFoldActive: Bool = false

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

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let totalWidth = proposal.width ?? 760
        let cols = columnGeometry(totalWidth: totalWidth)

        var yLeading: CGFloat = 0
        var yTrailing: CGFloat = 0
        var hasLeading = false
        var hasTrailing = false

        for subview in subviews {
            switch subview[DashboardColumnKey.self] {
            case .fullWidth:
                let topY = max(yLeading, yTrailing)
                let startY = (hasLeading || hasTrailing) ? topY + rowSpacing : topY
                let sz = subview.sizeThatFits(ProposedViewSize(width: totalWidth, height: nil))
                let nextY = startY + sz.height
                yLeading = nextY
                yTrailing = nextY
                hasLeading = true
                hasTrailing = true

            case .leading:
                let startY = hasLeading ? yLeading + rowSpacing : yLeading
                let sz = subview.sizeThatFits(ProposedViewSize(width: cols.leadingW, height: nil))
                yLeading = startY + sz.height
                hasLeading = true

            case .trailing:
                let startY = hasTrailing ? yTrailing + rowSpacing : yTrailing
                let sz = subview.sizeThatFits(ProposedViewSize(width: cols.trailingW, height: nil))
                yTrailing = startY + sz.height
                hasTrailing = true
            }
        }

        return CGSize(width: totalWidth, height: max(yLeading, yTrailing))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let totalWidth = bounds.width
        let cols = columnGeometry(totalWidth: totalWidth)

        var yLeading: CGFloat = 0
        var yTrailing: CGFloat = 0
        var hasLeading = false
        var hasTrailing = false

        for subview in subviews {
            switch subview[DashboardColumnKey.self] {
            case .fullWidth:
                let topY = max(yLeading, yTrailing)
                let startY = (hasLeading || hasTrailing) ? topY + rowSpacing : topY
                let sz = subview.sizeThatFits(ProposedViewSize(width: totalWidth, height: nil))
                subview.place(
                    at: CGPoint(x: bounds.minX, y: bounds.minY + startY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: totalWidth, height: sz.height)
                )
                let nextY = startY + sz.height
                yLeading = nextY
                yTrailing = nextY
                hasLeading = true
                hasTrailing = true

            case .leading:
                let startY = hasLeading ? yLeading + rowSpacing : yLeading
                let sz = subview.sizeThatFits(ProposedViewSize(width: cols.leadingW, height: nil))
                subview.place(
                    at: CGPoint(x: bounds.minX + cols.leadingX, y: bounds.minY + startY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: cols.leadingW, height: sz.height)
                )
                yLeading = startY + sz.height
                hasLeading = true

            case .trailing:
                let startY = hasTrailing ? yTrailing + rowSpacing : yTrailing
                let sz = subview.sizeThatFits(ProposedViewSize(width: cols.trailingW, height: nil))
                subview.place(
                    at: CGPoint(x: bounds.minX + cols.trailingX, y: bounds.minY + startY),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: cols.trailingW, height: sz.height)
                )
                yTrailing = startY + sz.height
                hasTrailing = true
            }
        }
    }
}

/// Adaptive card container that preserves child `@State` across fold/unfold/resize via `AnyLayout`.
struct AdaptiveDashboardColumns<Content: View>: View {
    var columnSpacing: CGFloat = 18
    var rowSpacing: CGFloat = 16
    var leadingWeight: CGFloat = 0.50
    @ViewBuilder let content: () -> Content

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var metrics = AdaptiveContainerMetrics()

    private var useTwoColumns: Bool {
        !typeSize.isAccessibilitySize && (metrics.supportsTwoColumns || (metrics.width == 0 && horizontalSizeClass == .regular))
    }

    private var horizontalPadding: CGFloat {
        useTwoColumns ? 24 : 18
    }

    var body: some View {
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
            content()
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
            content.onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.width
            } action: { newWidth in
                if abs(newWidth - metrics.width) > 2 {
                    metrics = AdaptiveContainerMetrics(width: newWidth)
                }
            }
        }
    }
}
