import Foundation
import SwiftUI

@MainActor
final class MissionTimerViewModel: ObservableObject {
    @Published private(set) var missionConfig: MissionConfig?
    @Published private(set) var crew: [CrewMember] = []
    @Published private(set) var telemetry: MissionTelemetry?
    @Published private(set) var trackerMetadata: TrackerMetadata?
    @Published private(set) var phase: MissionPhase = .outboundToMoon
    @Published private(set) var phaseText = MissionPhase.outboundToMoon.phaseLabel
    @Published private(set) var primaryTarget: Date?
    @Published private(set) var primaryCountdownText = "--d --h --m --s"
    @Published private(set) var primaryDescription = "Loading NASA mission data..."
    @Published private(set) var progressLabel = "Mission progress"
    @Published private(set) var progressValue: Double = 0
    @Published private(set) var menuBarTitle = "Loading"
    @Published private(set) var missionEvents: [MissionEvent] = []
    @Published private(set) var missionElapsedText = "--d --h --m"
    @Published private(set) var distanceLine = "Connecting to NASA telemetry..."
    @Published private(set) var contextLine = "Awaiting mission timeline..."
    @Published private(set) var orionTrackPosition: Double = 0.08
    @Published private(set) var lastUpdatedFromNASA: Date?
    @Published private(set) var dataStatusText = "Connecting to NASA..."

    private let service: MissionDataService
    private var secondTicker: Timer?
    private var refreshTicker: Timer?
    private var lastTelemetrySample: (telemetry: MissionTelemetry, at: Date)?

    init(service: MissionDataService = MissionDataService()) {
        self.service = service

        if let cached = service.loadCachedMissionData() {
            apply(fetchResult: cached)
        }

        startTimers()

        Task {
            await refreshMissionData()
        }
    }

    deinit {
        secondTicker?.invalidate()
        refreshTicker?.invalidate()
    }

    func refreshMissionData() async {
        do {
            let result = try await service.fetchLatestMissionData()
            apply(fetchResult: result)
        } catch {
            if let cached = service.loadCachedMissionData() {
                apply(fetchResult: cached)
                dataStatusText = "Using cached data"
            } else {
                dataStatusText = error.localizedDescription
            }
        }
    }

    func eventStatus(for event: MissionEvent, now: Date = Date()) -> String {
        if now < event.utcDate {
            return "upcoming in \(Self.relativeDescription(from: now, to: event.utcDate))"
        }

        switch event.id {
        case "launch":
            return "launched \(Self.relativeDescription(from: event.utcDate, to: now)) ago"
        case "lunarFlybyWindowStart":
            return "started \(Self.relativeDescription(from: event.utcDate, to: now)) ago"
        case "lunarFlybyWindowEnd":
            return "ended \(Self.relativeDescription(from: event.utcDate, to: now)) ago"
        case "entryInterface":
            return "began \(Self.relativeDescription(from: event.utcDate, to: now)) ago"
        case "splashdown":
            return "completed \(Self.relativeDescription(from: event.utcDate, to: now)) ago"
        default:
            return "passed \(Self.relativeDescription(from: event.utcDate, to: now)) ago"
        }
    }

    func eventOpacity(for event: MissionEvent, now: Date = Date()) -> Double {
        if event.id == nextUpcomingEventID(now: now) {
            return 1.0
        }

        return now >= event.utcDate ? 0.54 : 0.82
    }

    func isNextUpcomingEvent(_ event: MissionEvent, now: Date = Date()) -> Bool {
        event.id == nextUpcomingEventID(now: now)
    }

    func localTimestamp(for event: MissionEvent) -> String {
        Self.localDateFormatter.string(from: event.utcDate)
    }

    func telemetrySourceText() -> String? {
        guard let telemetry else { return nil }
        if telemetry.sampleTime == nil {
            if let title = telemetry.sourceTitle, !title.isEmpty {
                return "Telemetry fallback: static context from \(title)"
            }
            return "Telemetry fallback: static context from NASA public updates"
        }
        if let title = telemetry.sourceTitle, !title.isEmpty {
            let sampleTimestamp = Self.lastUpdatedFormatter.string(from: telemetry.sampleTime ?? Date())
            return "Live telemetry: \(title) · sample \(sampleTimestamp)"
        }
        if let sourceURL = telemetry.sourceURL, let url = URL(string: sourceURL) {
            let sampleTimestamp = Self.lastUpdatedFormatter.string(from: telemetry.sampleTime ?? Date())
            return "Live telemetry: \(url.lastPathComponent.replacingOccurrences(of: "-", with: " ")) · sample \(sampleTimestamp)"
        }
        return nil
    }

    func visibleEvents(now: Date = Date()) -> [MissionEvent] {
        let sorted = missionEvents.sorted { $0.utcDate < $1.utcDate }
        let past = sorted.filter { $0.utcDate <= now }
        let future = sorted.filter { $0.utcDate > now }
        return Array(past.suffix(2) + future.prefix(5))
    }

    func lastUpdatedText() -> String {
        guard let lastUpdatedFromNASA else { return "Waiting for NASA..." }
        return Self.lastUpdatedFormatter.string(from: lastUpdatedFromNASA)
    }

    private func startTimers() {
        secondTicker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.recomputeDisplayState()
            }
        }

        refreshTicker = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshMissionData()
            }
        }

        RunLoop.main.add(secondTicker!, forMode: .common)
        RunLoop.main.add(refreshTicker!, forMode: .common)
    }

    private func apply(fetchResult: MissionFetchResult) {
        if let previousTelemetry = telemetry {
            lastTelemetrySample = (previousTelemetry, lastUpdatedFromNASA ?? Date())
        }

        missionConfig = fetchResult.config
        crew = fetchResult.crew
        telemetry = fetchResult.telemetry
        trackerMetadata = fetchResult.trackerMetadata
        lastUpdatedFromNASA = fetchResult.lastUpdatedFromNASA
        missionEvents = fetchResult.config.missionEvents

        dataStatusText = fetchResult.usedCache ? "Using cached data" : "Live NASA data"
        recomputeDisplayState()
    }

    private func recomputeDisplayState(now: Date = Date()) {
        guard let missionConfig else {
            menuBarTitle = "Loading"
            primaryTarget = nil
            primaryCountdownText = "--d --h --m --s"
            primaryDescription = "Loading NASA mission data..."
            progressLabel = "Mission progress"
            progressValue = 0
            phase = .outboundToMoon
            phaseText = phase.phaseLabel
            missionElapsedText = "--d --h --m"
            distanceLine = "Connecting to NASA telemetry..."
            contextLine = "Awaiting mission timeline..."
            orionTrackPosition = 0.08
            return
        }

        let launch = missionConfig.launchDate
        let flybyStart = missionConfig.lunarFlybyWindowStart
        let closest = missionConfig.closestApproach
        let flybyEnd = missionConfig.lunarFlybyWindowEnd
        let entryInterface = eventDate("entryInterface") ?? missionConfig.splashdownDate
        let splashdown = missionConfig.splashdownDate

        phase = Self.phase(
            now: now,
            flybyStart: flybyStart,
            closestApproach: closest,
            flybyEnd: flybyEnd,
            entryInterface: entryInterface,
            splashdown: splashdown
        )
        phaseText = phase.phaseLabel
        missionElapsedText = "MET: \(Self.compactDuration(since: launch, now: now))"
        orionTrackPosition = Self.orionTrackPosition(
            now: now,
            launch: launch,
            closestApproach: closest,
            flybyEnd: flybyEnd,
            splashdown: splashdown
        )

        let nextEvent = nextUpcomingEvent(now: now)
        primaryTarget = nextEvent?.utcDate

        switch phase {
        case .outboundToMoon:
            if let nextEvent {
                primaryCountdownText = Self.countdownString(until: nextEvent.utcDate, now: now)
                primaryDescription = "to \(nextEvent.name)"
                contextLine = nextEvent.context
                menuBarTitle = Self.compactMenuBarCountdown(until: nextEvent.utcDate, now: now)
            }
            progressLabel = "Progress to Lunar Flyby"
            progressValue = Self.segmentProgress(now: now, start: launch, end: flybyStart)
        case .lunarFlybyBeforeClosest:
            primaryCountdownText = Self.countdownString(until: closest, now: now)
            primaryDescription = "to Closest Approach"
            contextLine = event(id: "closestApproach")?.context ?? "Orion reaches its closest pass of the Moon."
            menuBarTitle = "Flyby: \(Self.compactMenuBarCountdown(until: closest, now: now))"
            progressLabel = "Flyby Progress"
            progressValue = Self.segmentProgress(now: now, start: flybyStart, end: closest)
        case .lunarFlybyAfterClosest:
            primaryCountdownText = Self.countdownString(until: flybyEnd, now: now)
            primaryDescription = "to Flyby Window End"
            contextLine = event(id: "lunarFlybyWindowEnd")?.context ?? "The lunar observation window concludes."
            menuBarTitle = "Flyby: \(Self.compactMenuBarCountdown(until: flybyEnd, now: now))"
            progressLabel = "Flyby Wrap-up"
            progressValue = Self.segmentProgress(now: now, start: closest, end: flybyEnd)
        case .returnLeg:
            if let nextEvent {
                primaryCountdownText = Self.countdownString(until: nextEvent.utcDate, now: now)
                primaryDescription = "to \(nextEvent.name)"
                contextLine = nextEvent.context
                menuBarTitle = Self.compactMenuBarCountdown(until: nextEvent.utcDate, now: now)
            }
            progressLabel = "Return Leg Progress"
            progressValue = Self.segmentProgress(now: now, start: flybyEnd, end: entryInterface)
        case .reentry:
            if now < splashdown {
                primaryCountdownText = Self.countdownString(until: splashdown, now: now)
                primaryDescription = "to Splashdown"
                contextLine = event(id: "splashdown")?.context ?? "Orion is descending toward splashdown in the Pacific."
                menuBarTitle = "Re-entry: \(Self.compactMenuBarCountdown(until: splashdown, now: now))"
            }
            progressLabel = "Re-entry & Recovery"
            progressValue = Self.segmentProgress(now: now, start: entryInterface, end: splashdown)
        case .missionComplete:
            primaryTarget = nil
            primaryCountdownText = "Mission complete"
            primaryDescription = "Splashdown occurred \(Self.relativeDescription(from: splashdown, to: now)) ago"
            contextLine = event(id: "splashdown")?.context ?? "Artemis II has completed its mission."
            menuBarTitle = "Mission done"
            progressLabel = "Mission Progress"
            progressValue = 1
        }

        distanceLine = formattedDistanceLine(now: now, launch: launch)
    }

    private func formattedDistanceLine(now: Date, launch: Date) -> String {
        if let telemetry, telemetry.sampleTime == nil {
            return "Live telemetry unavailable right now"
        }

        var components: [String] = []
        let currentDistances = liveDistanceValues(now: now)

        if let earth = currentDistances.earth ?? telemetry?.distanceFromEarthMiles {
            components.append("Distance from Earth: \(Self.milesFormatter.string(from: NSNumber(value: earth)) ?? "\(earth)") mi")
        }

        if let moon = currentDistances.moon ?? telemetry?.distanceFromMoonMiles {
            components.append("Distance to Moon: \(Self.milesFormatter.string(from: NSNumber(value: moon)) ?? "\(moon)") mi")
        }

        if let speed = telemetry?.velocityKilometersPerSecond ?? approximateSpeedKilometersPerSecond(now: now, launch: launch) {
            let prefix = telemetry?.velocityKilometersPerSecond == nil ? "Approx speed" : "Speed"
            components.append(String(format: "\(prefix): %.1f km/s", speed))
        }

        return components.isEmpty ? missionElapsedText : components.joined(separator: " · ")
    }

    private func liveDistanceValues(now: Date) -> (earth: Int?, moon: Int?) {
        guard
            let telemetry,
            let sampleTime = telemetry.sampleTime
        else {
            return (nil, nil)
        }

        let elapsed = now.timeIntervalSince(sampleTime)
        let earth = telemetry.distanceFromEarthMiles.map { base -> Int in
            let projected = Double(base) + ((telemetry.distanceFromEarthRateMilesPerSecond ?? 0) * elapsed)
            return max(0, Int(projected.rounded()))
        }
        let moon = telemetry.distanceFromMoonMiles.map { base -> Int in
            let projected = Double(base) + ((telemetry.distanceToMoonRateMilesPerSecond ?? 0) * elapsed)
            return max(0, Int(projected.rounded()))
        }

        return (earth, moon)
    }

    private func approximateSpeedKilometersPerSecond(now: Date, launch: Date) -> Double? {
        if let currentTelemetry = telemetry,
           let sample = lastTelemetrySample,
           let lastUpdatedFromNASA,
           lastUpdatedFromNASA > sample.at {
            let elapsed = lastUpdatedFromNASA.timeIntervalSince(sample.at)
            if elapsed > 0 {
                if let current = currentTelemetry.distanceFromEarthMiles, let previous = sample.telemetry.distanceFromEarthMiles {
                    return abs(Double(current - previous)) * 1.60934 / elapsed
                }
                if let current = currentTelemetry.distanceFromMoonMiles, let previous = sample.telemetry.distanceFromMoonMiles {
                    return abs(Double(current - previous)) * 1.60934 / elapsed
                }
            }
        }

        guard let earthDistance = telemetry?.distanceFromEarthMiles else { return nil }
        let elapsed = max(now.timeIntervalSince(launch), 1)
        return Double(earthDistance) * 1.60934 / elapsed
    }

    private func event(id: String) -> MissionEvent? {
        missionEvents.first { $0.id == id }
    }

    private func eventDate(_ id: String) -> Date? {
        event(id: id)?.utcDate
    }

    private func nextUpcomingEvent(now: Date) -> MissionEvent? {
        missionEvents
            .filter { $0.utcDate > now }
            .sorted { $0.utcDate < $1.utcDate }
            .first
    }

    private func nextUpcomingEventID(now: Date) -> String? {
        nextUpcomingEvent(now: now)?.id
    }

    private static func phase(
        now: Date,
        flybyStart: Date,
        closestApproach: Date,
        flybyEnd: Date,
        entryInterface: Date,
        splashdown: Date
    ) -> MissionPhase {
        if now < flybyStart { return .outboundToMoon }
        if now < closestApproach { return .lunarFlybyBeforeClosest }
        if now < flybyEnd { return .lunarFlybyAfterClosest }
        if now < entryInterface { return .returnLeg }
        if now < splashdown { return .reentry }
        return .missionComplete
    }

    private static func segmentProgress(now: Date, start: Date, end: Date) -> Double {
        if now <= start { return 0 }
        if now >= end { return 1 }
        let total = end.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(max(now.timeIntervalSince(start) / total, 0), 1)
    }

    private static func countdownString(until target: Date, now: Date) -> String {
        formattedDuration(max(0, Int(target.timeIntervalSince(now))))
    }

    private static func compactMenuBarCountdown(until target: Date, now: Date) -> String {
        let interval = max(0, Int(target.timeIntervalSince(now)))
        let days = interval / 86_400
        let hours = (interval % 86_400) / 3_600
        let minutes = (interval % 3_600) / 60

        if days > 0 {
            return "T-\(days)d \(String(format: "%02dh", hours))"
        }

        if hours > 0 {
            return "T-\(hours)h \(String(format: "%02dm", minutes))"
        }

        return "T-\(minutes)m"
    }

    private static func compactDuration(since start: Date, now: Date) -> String {
        let interval = max(0, Int(now.timeIntervalSince(start)))
        let days = interval / 86_400
        let hours = (interval % 86_400) / 3_600
        let minutes = (interval % 3_600) / 60
        return "\(days)d \(String(format: "%02dh", hours)) \(String(format: "%02dm", minutes))"
    }

    private static func formattedDuration(_ totalSeconds: Int) -> String {
        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60
        return String(format: "%02dd %02dh %02dm %02ds", days, hours, minutes, seconds)
    }

    private static func relativeDescription(from earlier: Date, to later: Date) -> String {
        let interval = max(0, Int(later.timeIntervalSince(earlier)))
        let days = interval / 86_400
        let hours = (interval % 86_400) / 3_600
        let minutes = (interval % 3_600) / 60

        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes)m" }
        return "\(minutes)m"
    }

    private static func orionTrackPosition(now: Date, launch: Date, closestApproach: Date, flybyEnd: Date, splashdown: Date) -> Double {
        if now <= launch { return 0.08 }
        if now < closestApproach {
            return 0.08 + 0.82 * segmentProgress(now: now, start: launch, end: closestApproach)
        }
        if now < flybyEnd {
            return 0.92
        }
        if now < splashdown {
            return 0.92 - 0.84 * segmentProgress(now: now, start: flybyEnd, end: splashdown)
        }
        return 0.08
    }

    private static let localDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        formatter.timeZone = .current
        return formatter
    }()

    private static let lastUpdatedFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        formatter.timeZone = .current
        return formatter
    }()

    private static let milesFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter
    }()
}
