import Accessibility
import SwiftUI

struct StudioAudioGraphPoint: Equatable, Sendable {
    let label: String
    let value: Double?
}

struct StudioDurationSeriesAudioGraph: Equatable, Sendable {
    let title: String
    var summary: String? = nil
    let xAxisTitle: String
    let seriesName: String
    let points: [StudioAudioGraphPoint]
    var secondarySeriesName: String? = nil
    var secondaryPoints: [StudioAudioGraphPoint] = []
    var isContinuous: Bool = true

    private static func axPoints(from points: [StudioAudioGraphPoint]) -> [AXDataPoint] {
        points.compactMap { pt in pt.value.map { AXDataPoint(x: pt.label, y: $0) } }
    }

    func buildDescriptor() -> AXChartDescriptor {
        let xAxis = AXCategoricalDataAxisDescriptor(title: xAxisTitle, categoryOrder: points.map(\.label))
        let maxMinutes = max((points.compactMap(\.value) + secondaryPoints.compactMap(\.value)).max() ?? 0, 1.0)
        let yAxis = AXNumericDataAxisDescriptor(
            title: L10n.tr("lens.duration"),
            range: 0...maxMinutes,
            gridlinePositions: []
        ) { L10n.duration($0 * 60.0) }

        var series = [
            AXDataSeriesDescriptor(name: seriesName, isContinuous: isContinuous, dataPoints: Self.axPoints(from: points))
        ]
        if let secName = secondarySeriesName, !secondaryPoints.isEmpty {
            series.append(AXDataSeriesDescriptor(name: secName, isContinuous: true, dataPoints: Self.axPoints(from: secondaryPoints)))
        }
        return AXChartDescriptor(title: title, summary: summary, xAxis: xAxis, yAxis: yAxis, additionalAxes: [], series: series)
    }
}

enum StudioAudioGraphDescriptor: AXChartDescriptorRepresentable, Equatable, Sendable {
    case duration(StudioDurationSeriesAudioGraph)

    func makeChartDescriptor() -> AXChartDescriptor {
        switch self {
        case .duration(let model): model.buildDescriptor()
        }
    }
}

extension View {
    /// Attaches a unified `Equatable` VoiceOver Audio Graph without invalidating structural branches.
    func studioAudioGraph(_ descriptor: StudioAudioGraphDescriptor?) -> some View {
        modifier(StudioAudioGraphModifier(descriptor: descriptor))
    }

    /// Attaches a lazily-evaluated VoiceOver Audio Graph built only when VoiceOver requests it.
    func studioAudioGraph(enabled: Bool = true, lazy builder: @escaping () -> StudioAudioGraphDescriptor) -> some View {
        modifier(LazyStudioAudioGraphModifier(enabled: enabled, builder: builder))
    }
}

private struct StudioAudioGraphModifier: ViewModifier {
    let descriptor: StudioAudioGraphDescriptor?

    func body(content: Content) -> some View {
        if let descriptor {
            content.accessibilityChartDescriptor(descriptor)
        } else {
            content
        }
    }
}

private struct LazyStudioAudioGraphRepresentable: AXChartDescriptorRepresentable {
    let builder: () -> StudioAudioGraphDescriptor
    func makeChartDescriptor() -> AXChartDescriptor { builder().makeChartDescriptor() }
}

private struct LazyStudioAudioGraphModifier: ViewModifier {
    let enabled: Bool
    let builder: () -> StudioAudioGraphDescriptor

    func body(content: Content) -> some View {
        if enabled {
            content.accessibilityChartDescriptor(LazyStudioAudioGraphRepresentable(builder: builder))
        } else {
            content
        }
    }
}
