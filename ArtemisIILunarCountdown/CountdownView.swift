import AppKit
import SwiftUI

struct CountdownView: View {
    @ObservedObject var viewModel: MissionTimerViewModel

    var body: some View {
        ZStack {
            SpaceBackdrop()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    heroPanel
                    journeyPanel
                    eventsPanel
                    telemetryPanel
                    crewPanel
                    footerPanel
                }
                .padding(18)
            }
        }
        .frame(width: 425, height: 720)
    }

    private var heroPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Artemis II Mission")
                        .font(.system(size: 25, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Phase: \(viewModel.phaseText)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.white.opacity(0.72))
                }

                Spacer()

                Image(systemName: "moon.stars.fill")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white, Color.cyan.opacity(0.85))
            }

            Text(viewModel.primaryCountdownText)
                .font(.system(size: 35, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .minimumScaleFactor(0.75)

            Text(viewModel.primaryDescription)
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.76))

            Text(viewModel.missionElapsedText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.cyan.opacity(0.88))

            Text(viewModel.contextLine)
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.68))
        }
        .padding(18)
        .background(panelBackground(stroke: Color.cyan.opacity(0.16)))
    }

    private var journeyPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(viewModel.progressLabel)
                .font(.headline)
                .foregroundStyle(.white)

            OrionTrackView(
                phase: viewModel.phase,
                segmentProgress: viewModel.progressValue
            )
                .frame(height: 44)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(Int((viewModel.progressValue * 100).rounded()))%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.white.opacity(0.72))
                    Spacer()
                }

                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.08))
                            .frame(height: 10)

                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [Color.cyan, Color.blue, Color.white.opacity(0.95)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(10, geometry.size.width * viewModel.progressValue), height: 10)
                            .shadow(color: Color.cyan.opacity(0.45), radius: 10)
                    }
                }
                .frame(height: 10)
            }

            Text(viewModel.distanceLine)
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.68))
        }
        .padding(18)
        .background(panelBackground(stroke: Color.white.opacity(0.10)))
    }

    private var eventsPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            panelTitle("Live Timeline", systemImage: "clock.arrow.circlepath")

            ForEach(viewModel.visibleEvents()) { event in
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(event.name)
                            .font(viewModel.isNextUpcomingEvent(event) ? .headline.weight(.bold) : .subheadline.weight(.semibold))
                            .foregroundStyle(.white)

                        Spacer()

                        if viewModel.isNextUpcomingEvent(event) {
                            Text("NEXT")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.cyan.opacity(0.18)))
                                .foregroundStyle(Color.cyan.opacity(0.95))
                        }
                    }

                    Text(viewModel.localTimestamp(for: event))
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.76))

                    Text(viewModel.eventStatus(for: event))
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.60))

                    Text(event.context)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.56))
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(viewModel.isNextUpcomingEvent(event) ? Color.cyan.opacity(0.10) : Color.white.opacity(0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(
                                    viewModel.isNextUpcomingEvent(event) ? Color.cyan.opacity(0.22) : Color.white.opacity(0.06),
                                    lineWidth: 1
                                )
                        )
                )
                .opacity(viewModel.eventOpacity(for: event))
            }
        }
        .padding(18)
        .background(panelBackground(stroke: Color.white.opacity(0.10)))
    }

    private var telemetryPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            panelTitle("Telemetry", systemImage: "dot.radiowaves.left.and.right")

            Text(viewModel.distanceLine)
                .font(.subheadline)
                .foregroundStyle(.white)

            if let telemetrySource = viewModel.telemetrySourceText() {
                Text(telemetrySource)
                    .font(.caption)
                    .foregroundStyle(Color.white.opacity(0.60))
            }
        }
        .padding(18)
        .background(panelBackground(stroke: Color.white.opacity(0.10)))
    }

    private var crewPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            panelTitle("Crew Aboard Orion", systemImage: "person.3.fill")

            ForEach(viewModel.crew) { member in
                HStack(spacing: 10) {
                    Circle()
                        .fill(Color.white.opacity(0.12))
                        .frame(width: 8, height: 8)

                    Text(member.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)

                    Spacer()

                    Text(member.role.uppercased())
                        .font(.caption2.weight(.bold))
                        .tracking(1)
                        .foregroundStyle(Color.white.opacity(0.56))
                }
            }
        }
        .padding(18)
        .background(panelBackground(stroke: Color.white.opacity(0.10)))
    }

    private var footerPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Last updated from NASA: \(viewModel.lastUpdatedText())")
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.66))

            Text(viewModel.dataStatusText)
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.66))

            HStack {
                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderedProminent)
                .tint(Color.white.opacity(0.15))
                .keyboardShortcut("q")
            }
        }
        .padding(18)
        .background(panelBackground(stroke: Color.white.opacity(0.08)))
    }

    private func panelTitle(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .foregroundStyle(Color.cyan.opacity(0.88))
            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
        }
    }

    private func panelBackground(stroke: Color) -> some View {
        RoundedRectangle(cornerRadius: 24, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.09),
                        Color.white.opacity(0.05)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(stroke, lineWidth: 1)
            )
    }
}

private struct OrionTrackView: View {
    let phase: MissionPhase
    let segmentProgress: Double

    var body: some View {
        GeometryReader { geometry in
            let earthX = geometry.size.width * 0.08
            let moonX = geometry.size.width * 0.92
            let trackY = geometry.size.height * 0.52
            let normalizedProgress = min(max(segmentProgress, 0), 1)

            ZStack {
                switch phase {
                case .outboundToMoon:
                    straightTrack(
                        startX: earthX,
                        endX: moonX,
                        y: trackY,
                        startLabel: "Earth",
                        endLabel: "Moon",
                        forward: true,
                        progress: normalizedProgress
                    )

                case .lunarFlybyBeforeClosest, .lunarFlybyAfterClosest:
                    flybyTrack(
                        earthX: earthX,
                        moonX: moonX,
                        y: trackY,
                        progress: normalizedProgress,
                        afterClosest: phase == .lunarFlybyAfterClosest
                    )

                case .returnLeg, .reentry, .missionComplete:
                    straightTrack(
                        startX: earthX,
                        endX: moonX,
                        y: trackY,
                        startLabel: "Moon",
                        endLabel: "Earth",
                        forward: false,
                        progress: normalizedProgress
                    )
                }
            }
        }
    }

    @ViewBuilder
    private func straightTrack(
        startX: CGFloat,
        endX: CGFloat,
        y: CGFloat,
        startLabel: String,
        endLabel: String,
        forward: Bool,
        progress: Double
    ) -> some View {
        let travelProgress = CGFloat(forward ? progress : (1 - progress))
        let orionX = startX + ((endX - startX) * travelProgress)

        Path { path in
            path.move(to: CGPoint(x: startX, y: y))
            path.addLine(to: CGPoint(x: endX, y: y))
        }
        .stroke(Color.white.opacity(0.14), style: StrokeStyle(lineWidth: 2, dash: [4, 6]))

        if startLabel == "Earth" {
            earthBody(x: startX, y: y)
            moonBody(x: endX, y: y)
        } else {
            moonBody(x: startX, y: y)
            earthBody(x: endX, y: y)
        }

        bodyLabel(startLabel, x: startX, y: y + 18)
        bodyLabel(endLabel, x: endX, y: y + 18)
        orionMarker(x: orionX, y: y - 2)
    }

    @ViewBuilder
    private func flybyTrack(
        earthX: CGFloat,
        moonX: CGFloat,
        y: CGFloat,
        progress: Double,
        afterClosest: Bool
    ) -> some View {
        let orbitRadius: CGFloat = 18
        let startAngle = Angle.degrees(afterClosest ? -110 : -200)
        let endAngle = Angle.degrees(afterClosest ? 35 : -20)
        let currentAngle = startAngle.radians + ((endAngle.radians - startAngle.radians) * progress)
        let orionX = moonX + (cos(currentAngle) * orbitRadius)
        let orionY = y + (sin(currentAngle) * orbitRadius)

        Path { path in
            path.move(to: CGPoint(x: earthX, y: y))
            path.addLine(to: CGPoint(x: moonX - orbitRadius - 8, y: y))
        }
        .stroke(Color.white.opacity(0.10), style: StrokeStyle(lineWidth: 2, dash: [4, 6]))

        Path { path in
            path.addArc(
                center: CGPoint(x: moonX, y: y),
                radius: orbitRadius,
                startAngle: startAngle,
                endAngle: endAngle,
                clockwise: false
            )
        }
        .stroke(Color.cyan.opacity(0.24), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))

        earthBody(x: earthX, y: y)
        moonBody(x: moonX, y: y)
        bodyLabel("Earth", x: earthX, y: y + 18)
        bodyLabel("Moon", x: moonX, y: y + 18)
        orionMarker(x: orionX, y: orionY)
    }

    private func earthBody(x: CGFloat, y: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [Color.blue.opacity(0.9), Color.blue.opacity(0.35), .clear],
                    center: .center,
                    startRadius: 1,
                    endRadius: 18
                )
            )
            .frame(width: 28, height: 28)
            .position(x: x, y: y)
    }

    private func moonBody(x: CGFloat, y: CGFloat) -> some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [Color.white.opacity(0.95), Color.gray.opacity(0.55), .clear],
                    center: .center,
                    startRadius: 1,
                    endRadius: 18
                )
            )
            .frame(width: 28, height: 28)
            .position(x: x, y: y)
    }

    private func bodyLabel(_ text: String, x: CGFloat, y: CGFloat) -> some View {
        Text(text)
            .font(.caption2)
            .foregroundStyle(Color.white.opacity(0.72))
            .position(x: x, y: y)
    }

    private func orionMarker(x: CGFloat, y: CGFloat) -> some View {
        ZStack {
            Circle()
                .fill(Color.cyan.opacity(0.18))
                .frame(width: 24, height: 24)
            Image(systemName: "location.north.line.fill")
                .font(.caption.weight(.bold))
                .foregroundStyle(.white)
        }
        .position(x: x, y: y)
        .shadow(color: Color.cyan.opacity(0.55), radius: 8)
    }
}

private struct SpaceBackdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.02, green: 0.03, blue: 0.08),
                    Color(red: 0.05, green: 0.07, blue: 0.16),
                    Color(red: 0.02, green: 0.02, blue: 0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Circle()
                .fill(Color.cyan.opacity(0.14))
                .frame(width: 260, height: 260)
                .blur(radius: 40)
                .offset(x: 150, y: -250)

            Circle()
                .fill(Color.blue.opacity(0.12))
                .frame(width: 220, height: 220)
                .blur(radius: 45)
                .offset(x: -140, y: 240)

            StarField()
        }
        .ignoresSafeArea()
    }
}

private struct StarField: View {
    private let stars: [Star] = [
        .init(x: 0.10, y: 0.08, size: 2.5, opacity: 0.70),
        .init(x: 0.21, y: 0.15, size: 1.8, opacity: 0.44),
        .init(x: 0.34, y: 0.05, size: 2.2, opacity: 0.55),
        .init(x: 0.46, y: 0.12, size: 1.7, opacity: 0.38),
        .init(x: 0.62, y: 0.09, size: 2.6, opacity: 0.72),
        .init(x: 0.79, y: 0.16, size: 1.8, opacity: 0.43),
        .init(x: 0.91, y: 0.10, size: 2.1, opacity: 0.62),
        .init(x: 0.14, y: 0.28, size: 1.9, opacity: 0.46),
        .init(x: 0.27, y: 0.24, size: 1.6, opacity: 0.35),
        .init(x: 0.54, y: 0.22, size: 2.0, opacity: 0.58),
        .init(x: 0.72, y: 0.31, size: 2.4, opacity: 0.65),
        .init(x: 0.87, y: 0.26, size: 1.7, opacity: 0.41),
        .init(x: 0.09, y: 0.52, size: 2.3, opacity: 0.61),
        .init(x: 0.19, y: 0.60, size: 1.7, opacity: 0.37),
        .init(x: 0.41, y: 0.58, size: 2.1, opacity: 0.52),
        .init(x: 0.67, y: 0.55, size: 1.6, opacity: 0.40),
        .init(x: 0.82, y: 0.63, size: 2.0, opacity: 0.60),
        .init(x: 0.93, y: 0.50, size: 2.2, opacity: 0.66),
        .init(x: 0.11, y: 0.83, size: 1.8, opacity: 0.44),
        .init(x: 0.29, y: 0.90, size: 2.5, opacity: 0.71),
        .init(x: 0.48, y: 0.80, size: 1.7, opacity: 0.33),
        .init(x: 0.63, y: 0.88, size: 2.2, opacity: 0.56),
        .init(x: 0.86, y: 0.84, size: 1.9, opacity: 0.47)
    ]

    var body: some View {
        GeometryReader { geometry in
            ForEach(Array(stars.enumerated()), id: \.offset) { _, star in
                Circle()
                    .fill(Color.white.opacity(star.opacity))
                    .frame(width: star.size, height: star.size)
                    .position(
                        x: geometry.size.width * star.x,
                        y: geometry.size.height * star.y
                    )
            }
        }
    }

    private struct Star {
        let x: CGFloat
        let y: CGFloat
        let size: CGFloat
        let opacity: Double
    }
}
