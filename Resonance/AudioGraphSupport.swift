import Accessibility
import SwiftUI

// MARK: - Zero-Overhead Equatable VoiceOver Audio Graph Descriptors

struct StudioAudioGraphPoint: Equatable, Sendable {
    let label: String
    let value: Double?
}

struct StudioDurationSeriesAudioGraph: Equatable, Sendable {
    let title: String
    let summary: String?
    let xAxisTitle: String
    let seriesName: String
    let points: [StudioAudioGraphPoint]
    let secondarySeriesName: String?
    let secondaryPoints: [StudioAudioGraphPoint]
    let isContinuous: Bool

    init(
        title: String,
        summary: String? = nil,
        xAxisTitle: String,
        seriesName: String,
        points: [StudioAudioGraphPoint],
        secondarySeriesName: String? = nil,
        secondaryPoints: [StudioAudioGraphPoint] = [],
        isContinuous: Bool = true
    ) {
        self.title = title
        self.summary = summary
        self.xAxisTitle = xAxisTitle
        self.seriesName = seriesName
        self.points = points
        self.secondarySeriesName = secondarySeriesName
        self.secondaryPoints = secondaryPoints
        self.isContinuous = isContinuous
    }

    func buildDescriptor() -> AXChartDescriptor {
        let categories = points.map(\.label)
        let xAxis = AXCategoricalDataAxisDescriptor(
            title: xAxisTitle,
            categoryOrder: categories
        )
        let allValues = points.compactMap(\.value) + secondaryPoints.compactMap(\.value)
        let maxMinutes = max(allValues.max() ?? 0, 1.0)
        let yAxis = AXNumericDataAxisDescriptor(
            title: L10n.tr("lens.duration"),
            range: 0...maxMinutes,
            gridlinePositions: []
        ) { minutes in
            L10n.duration(minutes * 60.0)
        }

        var descriptors: [AXDataSeriesDescriptor] = [
            AXDataSeriesDescriptor(
                name: seriesName,
                isContinuous: isContinuous,
                dataPoints: points.compactMap { pt in
                    guard let val = pt.value else { return nil }
                    return AXDataPoint(x: pt.label, y: val)
                }
            )
        ]

        if let secName = secondarySeriesName, !secondaryPoints.isEmpty {
            descriptors.append(
                AXDataSeriesDescriptor(
                    name: secName,
                    isContinuous: true,
                    dataPoints: secondaryPoints.compactMap { pt in
                        guard let val = pt.value else { return nil }
                        return AXDataPoint(x: pt.label, y: val)
                    }
                )
            )
        }

        return AXChartDescriptor(
            title: title,
            summary: summary,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: descriptors
        )
    }
}

struct StudioDecibelSeriesAudioGraph: Equatable, Sendable {
    let title: String
    let summary: String?
    let xAxisTitle: String
    let seriesName: String
    let points: [StudioAudioGraphPoint]
    let isContinuous: Bool

    init(
        title: String,
        summary: String? = nil,
        xAxisTitle: String,
        seriesName: String,
        points: [StudioAudioGraphPoint],
        isContinuous: Bool = false
    ) {
        self.title = title
        self.summary = summary
        self.xAxisTitle = xAxisTitle
        self.seriesName = seriesName
        self.points = points
        self.isContinuous = isContinuous
    }

    func buildDescriptor() -> AXChartDescriptor {
        let categories = points.map(\.label)
        let xAxis = AXCategoricalDataAxisDescriptor(
            title: xAxisTitle,
            categoryOrder: categories
        )
        let valid = points.compactMap(\.value)
        let lo = min(45.0, valid.min() ?? 45.0)
        let hi = max(95.0, valid.max() ?? 85.0)
        let yAxis = AXNumericDataAxisDescriptor(
            title: L10n.tr("lens.level_db"),
            range: lo...hi,
            gridlinePositions: [80.0]
        ) { db in
            "\(db.formatted(.number.precision(.fractionLength(1)))) dB(A)"
        }
        let dataPoints = points.compactMap { pt -> AXDataPoint? in
            guard let val = pt.value else { return nil }
            return AXDataPoint(x: pt.label, y: val)
        }
        let series = AXDataSeriesDescriptor(
            name: seriesName,
            isContinuous: isContinuous,
            dataPoints: dataPoints
        )
        return AXChartDescriptor(
            title: title,
            summary: summary,
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}

enum StudioAudioGraphDescriptor: AXChartDescriptorRepresentable, Equatable, Sendable {
    case duration(StudioDurationSeriesAudioGraph)
    case decibels(StudioDecibelSeriesAudioGraph)

    func makeChartDescriptor() -> AXChartDescriptor {
        switch self {
        case .duration(let model): return model.buildDescriptor()
        case .decibels(let model): return model.buildDescriptor()
        }
    }
}

extension View {
    /// Attaches a unified `Equatable` VoiceOver Audio Graph without invalidating structural branches.
    func studioAudioGraph(_ descriptor: StudioAudioGraphDescriptor?) -> some View {
        modifier(StudioAudioGraphModifier(descriptor: descriptor))
    }

    /// Attaches a lazily-evaluated VoiceOver Audio Graph.
    /// The builder closure is ONLY invoked when VoiceOver / Audio Graphs actually requests
    /// `makeChartDescriptor()`, keeping 60–120Hz scrolling and scrubbing completely zero-allocation.
    func studioAudioGraph(
        enabled: Bool = true,
        lazy builder: @escaping () -> StudioAudioGraphDescriptor
    ) -> some View {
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

    func makeChartDescriptor() -> AXChartDescriptor {
        builder().makeChartDescriptor()
    }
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
