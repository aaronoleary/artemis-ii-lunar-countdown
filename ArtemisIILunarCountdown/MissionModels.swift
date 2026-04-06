import Foundation

enum MissionPhase: String, Codable {
    case outboundToMoon
    case lunarFlybyBeforeClosest
    case lunarFlybyAfterClosest
    case returnLeg
    case reentry
    case missionComplete

    var phaseLabel: String {
        switch self {
        case .outboundToMoon:
            return "Outbound to Moon"
        case .lunarFlybyBeforeClosest, .lunarFlybyAfterClosest:
            return "Lunar Flyby"
        case .returnLeg:
            return "Return to Earth"
        case .reentry:
            return "Re-entry & Recovery"
        case .missionComplete:
            return "Mission Complete"
        }
    }
}

enum MissionEventKind: String, Codable, Hashable {
    case launch
    case burn
    case milestone
    case flyby
    case reentry
    case landing
}

struct MissionEvent: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let utcDate: Date
    let context: String
    let kind: MissionEventKind
}

struct MissionConfig: Codable, Hashable {
    let missionName: String
    let launchDate: Date
    let splashdownDate: Date
    let missionEvents: [MissionEvent]
    let keyEventIdentifiers: [String]
    let lunarFlybyWindowStart: Date
    let lunarFlybyWindowEnd: Date
    let closestApproach: Date
    let sourceURLs: [String]
    let trackerProductName: String?
    let trackerProductVersion: String?
}

struct CrewMember: Identifiable, Codable, Hashable {
    let id: String
    let name: String
    let role: String
}

struct MissionTelemetry: Codable, Hashable {
    let distanceFromEarthMiles: Int?
    let distanceFromMoonMiles: Int?
    let distanceFromEarthRateMilesPerSecond: Double?
    let distanceToMoonRateMilesPerSecond: Double?
    let velocityKilometersPerSecond: Double?
    let sampleTime: Date?
    let sourceURL: String?
    let sourceTitle: String?
}

struct TrackerMetadata: Codable, Hashable {
    let pageURL: String
    let productName: String?
    let productVersion: String?
    let loaderScript: String?
    let fetchedAt: Date
}

struct PersistedMissionPayload: Codable {
    let config: MissionConfig
    let crew: [CrewMember]
    let telemetry: MissionTelemetry?
    let trackerMetadata: TrackerMetadata?
    let lastUpdatedFromNASA: Date
}

struct MissionFetchResult {
    let config: MissionConfig
    let crew: [CrewMember]
    let telemetry: MissionTelemetry?
    let trackerMetadata: TrackerMetadata?
    let lastUpdatedFromNASA: Date
    let usedCache: Bool
}
