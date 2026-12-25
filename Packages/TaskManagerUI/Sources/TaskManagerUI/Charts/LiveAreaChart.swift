import SwiftUI

/// Ultra-low-CPU Canvas sparkline used in Performance sidebar cards and Menu Bar popover.
public struct SparklineView: View {
    public let values: [Double]
    public let color: Color
    public let maxValue: Double?

    public init(values: [Double], color: Color, maxValue: Double? = 100) {
        self.values = values
        self.color = color
        self.maxValue = maxValue
    }

    public var body: some View {
        Canvas { context, size in
            guard values.count >= 2, size.width > 2, size.height > 2 else { return }
            let ceiling = max(maxValue ?? (values.max() ?? 1.0), 1.0)
            let count = values.count
            let stepX = size.width / CGFloat(max(count - 1, 1))

            var linePath = Path()
            var fillPath = Path()

            for (idx, raw) in values.enumerated() {
                let x = CGFloat(idx) * stepX
                let normalized = min(1.0, max(0.0, raw / ceiling))
                let y = size.height - (CGFloat(normalized) * (size.height - 2)) - 1
                let pt = CGPoint(x: x, y: y)
                if idx == 0 {
                    linePath.move(to: pt)
                    fillPath.move(to: CGPoint(x: x, y: size.height))
                    fillPath.addLine(to: pt)
                } else {
                    linePath.addLine(to: pt)
                    fillPath.addLine(to: pt)
                }
            }

            fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
            fillPath.closeSubpath()

            context.fill(
                fillPath,
                with: .linearGradient(
                    Gradient(colors: [color.opacity(0.32), color.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            context.stroke(linePath, with: .color(color), lineWidth: 1.5)
        }
        .drawingGroup()
    }
}

public struct ChartSeries: Sendable {
    public let label: String
    public let values: [Double]
    public let color: Color

    public init(label: String, values: [Double], color: Color) {
        self.label = label
        self.values = values
        self.color = color
    }
}

/// Windows-Task-Manager-inspired real-time grid area chart rendered with SwiftUI Canvas.
public struct LiveAreaChart: View {
    public let series: [ChartSeries]
    public let maxValue: Double?
    /// Time span covered by the full chart width, which depends on the sampling interval.
    public let windowSeconds: Double
    public let yAxisFormatter: (Double) -> String

    public init(
        series: [ChartSeries],
        maxValue: Double? = 100,
        windowSeconds: Double = 60,
        yAxisFormatter: @escaping (Double) -> String = { "\(Int($0))%" }
    ) {
        self.series = series
        self.maxValue = maxValue
        self.windowSeconds = windowSeconds
        self.yAxisFormatter = yAxisFormatter
    }

    private var computedMax: Double {
        if let fixed = maxValue { return fixed }
        let peak = series.flatMap(\.values).max() ?? 1.0
        return max(peak * 1.15, 1.0)
    }

    public var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Canvas { context, size in
                    drawGrid(in: &context, size: size)
                    let ceiling = computedMax
                    for s in series {
                        drawSeries(s, ceiling: ceiling, in: &context, size: size)
                    }
                }
                .drawingGroup()
                .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 1)
                )

                VStack(alignment: .trailing) {
                    Text(yAxisFormatter(computedMax))
                    Spacer()
                    Text(yAxisFormatter(computedMax * 0.75))
                    Spacer()
                    Text(yAxisFormatter(computedMax * 0.50))
                    Spacer()
                    Text(yAxisFormatter(computedMax * 0.25))
                    Spacer()
                    Text(yAxisFormatter(0))
                }
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .trailing)
            }

            HStack {
                Text(timeLabel(fraction: 1))
                Spacer()
                Text(timeLabel(fraction: 0.75))
                Spacer()
                Text(timeLabel(fraction: 0.5))
                Spacer()
                Text(timeLabel(fraction: 0.25))
                Spacer()
                Text("0s")
                Spacer().frame(width: 64)
            }
            .font(.system(size: 10.5).monospacedDigit())
            .foregroundStyle(.secondary)

            HStack(spacing: 16) {
                ForEach(Array(series.enumerated()), id: \.offset) { _, s in
                    HStack(spacing: 6) {
                        Circle()
                            .fill(s.color)
                            .frame(width: 8, height: 8)
                        Text(s.label)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func timeLabel(fraction: Double) -> String {
        String(format: "%gs", windowSeconds * fraction)
    }

    private func drawGrid(in context: inout GraphicsContext, size: CGSize) {
        let gridColor = Color.primary.opacity(0.08)
        let rows = 4
        let cols = 6

        var gridPath = Path()
        for r in 1..<rows {
            let y = size.height * CGFloat(r) / CGFloat(rows)
            gridPath.move(to: CGPoint(x: 0, y: y))
            gridPath.addLine(to: CGPoint(x: size.width, y: y))
        }
        for c in 1..<cols {
            let x = size.width * CGFloat(c) / CGFloat(cols)
            gridPath.move(to: CGPoint(x: x, y: 0))
            gridPath.addLine(to: CGPoint(x: x, y: size.height))
        }
        context.stroke(gridPath, with: .color(gridColor), lineWidth: 1)
    }

    private func drawSeries(_ series: ChartSeries, ceiling: Double, in context: inout GraphicsContext, size: CGSize) {
        let values = series.values
        guard values.count >= 2 else { return }
        let capacity = 60
        let stepX = size.width / CGFloat(capacity - 1)
        let startIndex = max(0, capacity - values.count)

        var linePath = Path()
        var fillPath = Path()
        var firstX: CGFloat = 0

        for (offset, raw) in values.enumerated() {
            let x = CGFloat(startIndex + offset) * stepX
            let normalized = min(1.0, max(0.0, raw / ceiling))
            let y = size.height - (CGFloat(normalized) * (size.height - 6)) - 3
            let pt = CGPoint(x: x, y: y)
            if offset == 0 {
                firstX = x
                linePath.move(to: pt)
                fillPath.move(to: CGPoint(x: x, y: size.height))
                fillPath.addLine(to: pt)
            } else {
                linePath.addLine(to: pt)
                fillPath.addLine(to: pt)
            }
        }

        let lastX = CGFloat(startIndex + values.count - 1) * stepX
        fillPath.addLine(to: CGPoint(x: lastX, y: size.height))
        fillPath.addLine(to: CGPoint(x: firstX, y: size.height))
        fillPath.closeSubpath()

        context.fill(
            fillPath,
            with: .linearGradient(
                Gradient(colors: [series.color.opacity(0.32), series.color.opacity(0.03)]),
                startPoint: CGPoint(x: 0, y: 0),
                endPoint: CGPoint(x: 0, y: size.height)
            )
        )
        context.stroke(linePath, with: .color(series.color), lineWidth: 2.0)
    }
}
