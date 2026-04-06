import Foundation

enum MissionDataError: LocalizedError {
    case missingMilestones
    case invalidHTML
    case invalidTimeline

    var errorDescription: String? {
        switch self {
        case .missingMilestones:
            return "NASA flyby milestones could not be parsed from the public mission pages."
        case .invalidHTML:
            return "NASA returned invalid page content."
        case .invalidTimeline:
            return "NASA mission timeline could not be parsed."
        }
    }
}

struct MissionDataService {
    private let userDefaults: UserDefaults

    private static let cacheKey = "ArtemisIILunarCountdown.cachedMissionPayload"
    private static let coverageURL = URL(string: "https://www.nasa.gov/missions/artemis/artemis-2/nasa-sets-coverage-for-artemis-ii-moon-mission/")!
    private static let flybyBlogURL = URL(string: "https://www.nasa.gov/blogs/missions/2026/04/04/artemis-ii-flight-day-4-deep-space-flying-lunar-flyby-prep/")!
    private static let missionPageURL = URL(string: "https://www.nasa.gov/mission/artemis-ii/")!
    private static let launchUpdateURL = URL(string: "https://www.nasa.gov/blogs/missions/2026/04/01/live-artemis-ii-launch-day-updates/")!
    private static let trackArtemisURL = URL(string: "https://www.nasa.gov/trackartemis")!
    private static let arowURL = URL(string: "https://www.nasa.gov/missions/artemis-ii/arow/")!
    private static let trackArticleURL = URL(string: "https://www.nasa.gov/missions/artemis/artemis-2/track-nasas-artemis-ii-mission-in-real-time/")!
    private static let jplHorizonsURL = URL(string: "https://ssd.jpl.nasa.gov/api/horizons.api")!

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
    }

    func loadCachedMissionData() -> MissionFetchResult? {
        guard
            let data = userDefaults.data(forKey: Self.cacheKey),
            let payload = try? JSONDecoder().decode(PersistedMissionPayload.self, from: data)
        else {
            return nil
        }

        return MissionFetchResult(
            config: payload.config,
            crew: payload.crew,
            telemetry: payload.telemetry,
            trackerMetadata: payload.trackerMetadata,
            lastUpdatedFromNASA: payload.lastUpdatedFromNASA,
            usedCache: true
        )
    }

    func fetchLatestMissionData() async throws -> MissionFetchResult {
        let cached = loadCachedMissionData()

        async let coverageHTML = fetchHTML(from: Self.coverageURL)
        async let blogHTML = fetchHTML(from: Self.flybyBlogURL)
        async let missionPageHTML = fetchHTML(from: Self.missionPageURL)
        async let launchUpdateHTML = fetchHTML(from: Self.launchUpdateURL)
        async let trackArticleHTML = fetchHTML(from: Self.trackArticleURL)
        async let trackerMetadata = fetchTrackerMetadata()

        let coverageText = try Self.normalizedText(from: try await coverageHTML)
        let blogText = try Self.normalizedText(from: try await blogHTML)
        let missionPageRawHTML = (try? await missionPageHTML) ?? ""
        let launchText = (try? Self.normalizedText(from: try await launchUpdateHTML)) ?? ""
        let trackArticleRawHTML = (try? await trackArticleHTML) ?? ""

        let parsedCrew = parseCrew(from: missionPageRawHTML)
        let crew = parsedCrew.isEmpty ? (cached?.crew ?? []) : parsedCrew
        let telemetry = (try? await fetchTelemetry(trackArticleHTML: trackArticleRawHTML, missionPageHTML: missionPageRawHTML)) ?? cached?.telemetry
        let tracker = (try? await trackerMetadata) ?? cached?.trackerMetadata
        let timeline = try parseMissionTimeline(coverageText: coverageText, blogText: blogText, launchText: launchText)

        let config = MissionConfig(
            missionName: "Artemis II Mission Console",
            launchDate: timeline.launchDate,
            splashdownDate: timeline.splashdownDate,
            missionEvents: timeline.events,
            keyEventIdentifiers: timeline.events.map(\.id),
            lunarFlybyWindowStart: timeline.lunarFlybyWindowStart,
            lunarFlybyWindowEnd: timeline.lunarFlybyWindowEnd,
            closestApproach: timeline.closestApproach,
            sourceURLs: [
                Self.coverageURL.absoluteString,
                Self.flybyBlogURL.absoluteString,
                Self.missionPageURL.absoluteString,
                Self.launchUpdateURL.absoluteString,
                Self.trackArtemisURL.absoluteString,
                Self.arowURL.absoluteString,
                Self.trackArticleURL.absoluteString,
                Self.jplHorizonsURL.absoluteString
            ],
            trackerProductName: tracker?.productName,
            trackerProductVersion: tracker?.productVersion
        )

        let result = MissionFetchResult(
            config: config,
            crew: crew,
            telemetry: telemetry,
            trackerMetadata: tracker,
            lastUpdatedFromNASA: Date(),
            usedCache: false
        )

        persist(result)
        return result
    }

    private func persist(_ result: MissionFetchResult) {
        let payload = PersistedMissionPayload(
            config: result.config,
            crew: result.crew,
            telemetry: result.telemetry,
            trackerMetadata: result.trackerMetadata,
            lastUpdatedFromNASA: result.lastUpdatedFromNASA
        )

        guard let data = try? JSONEncoder().encode(payload) else { return }
        userDefaults.set(data, forKey: Self.cacheKey)
    }

    private func fetchHTML(from url: URL) async throws -> String {
        let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard
            let httpResponse = response as? HTTPURLResponse,
            (200..<300).contains(httpResponse.statusCode),
            let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .ascii)
        else {
            throw MissionDataError.invalidHTML
        }

        return html
    }

    private func fetchTrackerMetadata() async throws -> TrackerMetadata {
        let html = try await fetchHTML(from: Self.arowURL)

        let productName = Self.firstMatch(in: html, pattern: #"productName:\s*"([^"]+)""#)
        let productVersion = Self.firstMatch(in: html, pattern: #"productVersion:\s*"([^"]+)""#)
        let loaderScript = Self.firstMatch(in: html, pattern: #"loaderUrl\s*=\s*buildUrl\s*\+\s*"/([^"]+)""#)
            .map { "Build/\($0)" }

        return TrackerMetadata(
            pageURL: Self.arowURL.absoluteString,
            productName: productName,
            productVersion: productVersion,
            loaderScript: loaderScript,
            fetchedAt: Date()
        )
    }

    private func fetchTelemetry(trackArticleHTML: String, missionPageHTML: String) async throws -> MissionTelemetry? {
        if let apiTelemetry = try? await fetchTelemetryFromAPI(trackArticleHTML: trackArticleHTML) {
            return apiTelemetry
        }

        return try await fetchTelemetryFromMissionBlogs(missionPageHTML: missionPageHTML)
    }

    private func fetchTelemetryFromMissionBlogs(missionPageHTML: String) async throws -> MissionTelemetry? {
        let discoveredFlightDays = Self.latestFlightDayURLs(in: missionPageHTML)
        let fallbackURLs = [Self.flybyBlogURL, Self.launchUpdateURL]
        let flightDayURLs = Array(NSOrderedSet(array: discoveredFlightDays + fallbackURLs)) as? [URL] ?? fallbackURLs

        var distanceFromEarthMiles: Int?
        var distanceFromMoonMiles: Int?
        var sourceURL: String?
        var sourceTitle: String?

        for url in flightDayURLs.prefix(6) {
            let html = try await fetchHTML(from: url)
            let text = try Self.normalizedText(from: html)
            let articleTitle = Self.firstMatch(in: html, pattern: #"<h1[^>]*>([^<]+)</h1>"#)

            if distanceFromEarthMiles == nil {
                distanceFromEarthMiles = Self.parseEarthDistance(from: text)
            }

            if distanceFromMoonMiles == nil {
                distanceFromMoonMiles = Self.parseMoonDistance(from: text)
            }

            if sourceURL == nil, distanceFromEarthMiles != nil || distanceFromMoonMiles != nil {
                sourceURL = url.absoluteString
                sourceTitle = articleTitle
            }

            if distanceFromEarthMiles != nil, distanceFromMoonMiles != nil {
                break
            }
        }

        if distanceFromEarthMiles == nil, distanceFromMoonMiles == nil {
            return nil
        }

        return MissionTelemetry(
            distanceFromEarthMiles: distanceFromEarthMiles,
            distanceFromMoonMiles: distanceFromMoonMiles,
            distanceFromEarthRateMilesPerSecond: nil,
            distanceToMoonRateMilesPerSecond: nil,
            velocityKilometersPerSecond: nil,
            sampleTime: nil,
            sourceURL: sourceURL,
            sourceTitle: sourceTitle
        )
    }

    private func fetchTelemetryFromAPI(trackArticleHTML: String, now: Date = Date()) async throws -> MissionTelemetry? {
        guard let ephemerisZipURL = Self.parseEphemerisDownloadURL(from: trackArticleHTML) else {
            return nil
        }

        let ephemerisText = try await fetchEphemerisText(from: ephemerisZipURL)
        let samples = try Self.parseOEMSamples(from: ephemerisText)
        guard let orionSample = Self.interpolateOEMSample(samples, at: now) else {
            return nil
        }

        let moonSample = try? await fetchMoonVector(at: now)
        let earthDistanceMiles = Int((orionSample.position.length * Self.milesPerKilometer).rounded())
        let earthDistanceRateMilesPerSecond =
            Self.radialRate(position: orionSample.position, velocity: orionSample.velocity) * Self.milesPerKilometer
        let moonDistanceMiles = moonSample.map {
            Int(((orionSample.position - $0.position).length * Self.milesPerKilometer).rounded())
        }
        let moonDistanceRateMilesPerSecond = moonSample.map { moon in
            let relativePosition = orionSample.position - moon.position
            let relativeVelocity = orionSample.velocity - moon.velocity
            return Self.radialRate(position: relativePosition, velocity: relativeVelocity) * Self.milesPerKilometer
        }

        return MissionTelemetry(
            distanceFromEarthMiles: earthDistanceMiles,
            distanceFromMoonMiles: moonDistanceMiles,
            distanceFromEarthRateMilesPerSecond: earthDistanceRateMilesPerSecond,
            distanceToMoonRateMilesPerSecond: moonDistanceRateMilesPerSecond,
            velocityKilometersPerSecond: orionSample.velocity.length,
            sampleTime: orionSample.date,
            sourceURL: ephemerisZipURL.absoluteString,
            sourceTitle: "NASA AROW ephemeris + JPL Horizons vectors"
        )
    }

    private func fetchEphemerisText(from zipURL: URL) async throws -> String {
        if let directText = try? await fetchDirectEphemerisText(from: zipURL) {
            return directText
        }

        let request = URLRequest(url: zipURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard
            let httpResponse = response as? HTTPURLResponse,
            (200..<300).contains(httpResponse.statusCode)
        else {
            throw MissionDataError.invalidHTML
        }

        let tempDirectory = FileManager.default.temporaryDirectory
        let zipFileURL = tempDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension("zip")
        try data.write(to: zipFileURL, options: .atomic)
        defer { try? FileManager.default.removeItem(at: zipFileURL) }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-p", zipFileURL.path]

        let outputPipe = Pipe()
        let errorPipe = Pipe()
        process.standardOutput = outputPipe
        process.standardError = errorPipe

        try process.run()
        let outputData = outputPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard
            process.terminationStatus == 0,
            let text = String(data: outputData, encoding: .utf8) ?? String(data: outputData, encoding: .ascii),
            !text.isEmpty
        else {
            throw MissionDataError.invalidTimeline
        }

        return text
    }

    private func fetchDirectEphemerisText(from zipURL: URL) async throws -> String {
        for candidateURL in Self.directEphemerisCandidateURLs(from: zipURL) {
            let request = URLRequest(url: candidateURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
                continue
            }

            if let text = String(data: data, encoding: .utf8), text.contains("CCSDS_OEM_VERS") {
                return text
            }
        }

        throw MissionDataError.invalidTimeline
    }

    private func fetchMoonVector(at date: Date) async throws -> OEMSample {
        let request = URLRequest(url: try Self.makeHorizonsURL(for: date), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse, (200..<300).contains(httpResponse.statusCode) else {
            throw MissionDataError.invalidTimeline
        }

        let payload = try JSONDecoder().decode(HorizonsResponse.self, from: data)
        guard let sample = Self.parseHorizonsSample(from: payload.result) else {
            throw MissionDataError.invalidTimeline
        }
        return sample
    }

    private func parseCrew(from missionPageHTML: String) -> [CrewMember] {
        let officialCrew = [
            CrewMember(id: "reid-wiseman", name: "Reid Wiseman", role: "Commander"),
            CrewMember(id: "victor-glover", name: "Victor Glover", role: "Pilot"),
            CrewMember(id: "christina-koch", name: "Christina Koch", role: "Mission Specialist"),
            CrewMember(id: "jeremy-hansen", name: "Jeremy Hansen", role: "Mission Specialist")
        ]

        let pageText = (try? Self.normalizedText(from: missionPageHTML)) ?? missionPageHTML
        let extracted = officialCrew.filter { member in
            pageText.localizedCaseInsensitiveContains(member.name)
        }

        if !extracted.isEmpty {
            return extracted
        }

        let isArtemisIIOfficialPage =
            pageText.localizedCaseInsensitiveContains("Artemis II") &&
            pageText.localizedCaseInsensitiveContains("Our Artemis II Crew")

        return isArtemisIIOfficialPage ? officialCrew : []
    }

    private func parseMissionTimeline(coverageText: String, blogText: String, launchText: String) throws -> MissionTimeline {
        guard
            let launchDate = parseLaunchDate(from: launchText),
            let tli = Self.makeEasternDate(month: 4, day: 2, year: 2026, timeString: Self.requireMatch(in: coverageText, patterns: [
                #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Planned translunar injection burn"#,
                #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*translunar injection burn"#
            ])),
            let flybyStart = Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: Self.requireMatch(in: coverageText, patterns: [
                #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Lunar observation period begins"#
            ])),
            let closestApproach = Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: Self.requireMatch(in: coverageText, patterns: [
                #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:?\s*Orion closest approach to the Moon"#
            ])),
            let flybyEnd = Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: Self.requireMatch(in: coverageText, patterns: [
                #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Lunar observation period \(flyby\) concludes"#
            ])),
            let entryInterface = Self.makeEasternDate(month: 4, day: 10, year: 2026, timeString: Self.requireMatch(in: coverageText, patterns: [
                #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Orion entry interface"#
            ])),
            let splashdown = Self.makeEasternDate(month: 4, day: 10, year: 2026, timeString: Self.requireMatch(in: coverageText, patterns: [
                #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Splashdown in the Pacific Ocean"#
            ]))
        else {
            throw MissionDataError.invalidTimeline
        }

        let lunarSphereEnter = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*a\.m\.)\s*:\s*Orion enters lunar sphere of influence"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: $0) }
        let lunarSphereExit = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Orion departs lunar sphere of influence"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 7, year: 2026, timeString: $0) }
        let rtc1 = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Return trajectory correction-1 burn"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 7, year: 2026, timeString: $0) }
        let rtc2 = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Return trajectory correction-2 burn"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 9, year: 2026, timeString: $0) }
        let rtc3 = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Return trajectory correction-3 burn"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 10, year: 2026, timeString: $0) }
        let solarEclipseStart = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Orion enters period with Moon eclipsing the Sun"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: $0) }
        let solarEclipseEnd = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Solar eclipse period concludes"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: $0) }
        let separation = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Orion crew module and service module separation"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 10, year: 2026, timeString: $0) }
        let raiseBurn = Self.firstMatch(in: coverageText, pattern: #"(\d{1,2}:\d{2}\s*p\.m\.)\s*:\s*Crew module raise burn"#)
            .flatMap { Self.makeEasternDate(month: 4, day: 10, year: 2026, timeString: $0) }

        let events = [
            MissionEvent(
                id: "launch",
                name: "Launch",
                utcDate: launchDate,
                context: "Artemis II lifts off from Kennedy Space Center and begins the crewed lunar mission.",
                kind: .launch
            ),
            MissionEvent(
                id: "tli",
                name: "Translunar Injection Burn",
                utcDate: tli,
                context: "Orion performs the burn that sends the crew out of Earth orbit and toward the Moon.",
                kind: .burn
            ),
            MissionEvent(
                id: "lunarFlybyWindowStart",
                name: "Flyby Window Start",
                utcDate: flybyStart,
                context: "The crew begins the formal lunar observation window for geology, imaging, and observations.",
                kind: .flyby
            ),
            MissionEvent(
                id: "closestApproach",
                name: "Closest Approach",
                utcDate: closestApproach,
                context: "Orion reaches closest approach to the Moon, passing behind it before heading home.",
                kind: .flyby
            ),
            MissionEvent(
                id: "lunarFlybyWindowEnd",
                name: "Flyby Window End",
                utcDate: flybyEnd,
                context: "The main lunar flyby observation period concludes.",
                kind: .flyby
            ),
            MissionEvent(
                id: "entryInterface",
                name: "Entry Interface",
                utcDate: entryInterface,
                context: "Orion reaches entry interface as the spacecraft begins atmospheric re-entry.",
                kind: .reentry
            ),
            MissionEvent(
                id: "splashdown",
                name: "Splashdown",
                utcDate: splashdown,
                context: "The crew returns to Earth and splashes down in the Pacific Ocean.",
                kind: .landing
            )
        ]
        + optionalEvents(
            lunarSphereEnter: lunarSphereEnter,
            lunarSphereExit: lunarSphereExit,
            rtc1: rtc1,
            rtc2: rtc2,
            rtc3: rtc3,
            solarEclipseStart: solarEclipseStart,
            solarEclipseEnd: solarEclipseEnd,
            separation: separation,
            raiseBurn: raiseBurn
        )

        let sortedEvents = events.sorted { $0.utcDate < $1.utcDate }
        return MissionTimeline(
            launchDate: launchDate,
            splashdownDate: splashdown,
            lunarFlybyWindowStart: flybyStart,
            closestApproach: closestApproach,
            lunarFlybyWindowEnd: flybyEnd,
            events: sortedEvents
        )
    }

    private func optionalEvents(
        lunarSphereEnter: Date?,
        lunarSphereExit: Date?,
        rtc1: Date?,
        rtc2: Date?,
        rtc3: Date?,
        solarEclipseStart: Date?,
        solarEclipseEnd: Date?,
        separation: Date?,
        raiseBurn: Date?
    ) -> [MissionEvent] {
        [
            lunarSphereEnter.map {
                MissionEvent(
                    id: "lunarSphereEnter",
                    name: "Enter Lunar Sphere of Influence",
                    utcDate: $0,
                    context: "The Moon’s gravity becomes the dominant influence on Orion’s trajectory.",
                    kind: .milestone
                )
            },
            solarEclipseStart.map {
                MissionEvent(
                    id: "solarEclipseStart",
                    name: "Solar Eclipse Begins",
                    utcDate: $0,
                    context: "From Orion, the Moon begins to eclipse the Sun during the flyby.",
                    kind: .flyby
                )
            },
            solarEclipseEnd.map {
                MissionEvent(
                    id: "solarEclipseEnd",
                    name: "Solar Eclipse Ends",
                    utcDate: $0,
                    context: "The eclipse period concludes as Orion continues outbound from the Moon.",
                    kind: .flyby
                )
            },
            lunarSphereExit.map {
                MissionEvent(
                    id: "lunarSphereExit",
                    name: "Depart Lunar Sphere of Influence",
                    utcDate: $0,
                    context: "Orion exits the Moon’s sphere of influence and transitions to the return leg.",
                    kind: .milestone
                )
            },
            rtc1.map {
                MissionEvent(
                    id: "rtc1",
                    name: "Return Trajectory Correction-1",
                    utcDate: $0,
                    context: "A planned correction burn refines Orion’s return path toward Earth.",
                    kind: .burn
                )
            },
            rtc2.map {
                MissionEvent(
                    id: "rtc2",
                    name: "Return Trajectory Correction-2",
                    utcDate: $0,
                    context: "A second correction burn tunes Orion’s Earth-return trajectory.",
                    kind: .burn
                )
            },
            rtc3.map {
                MissionEvent(
                    id: "rtc3",
                    name: "Return Trajectory Correction-3",
                    utcDate: $0,
                    context: "The final planned trajectory correction burn prepares Orion for re-entry operations.",
                    kind: .burn
                )
            },
            separation.map {
                MissionEvent(
                    id: "separation",
                    name: "Crew Module Separation",
                    utcDate: $0,
                    context: "The crew module separates from the service module ahead of entry and recovery.",
                    kind: .reentry
                )
            },
            raiseBurn.map {
                MissionEvent(
                    id: "raiseBurn",
                    name: "Crew Module Raise Burn",
                    utcDate: $0,
                    context: "A final re-entry preparation burn positions Orion for atmospheric entry.",
                    kind: .reentry
                )
            }
        ]
        .compactMap { $0 }
    }

    private func parseBlogMilestones(from text: String) throws -> (windowStart: Date, closestApproach: Date, windowEnd: Date) {
        let closestTime = Self.firstMatch(
            in: text,
            pattern: #"closest approach at approximately (\d{1,2}:\d{2}\s*p\.m\.)"#
        )

        let rangePattern = #"flyby will last from (\d{1,2}:\d{2})\s*[–-]\s*(\d{1,2}:\d{2})\s*PM EDT on April 6, 2026"#
        let rangeMatches = Self.captureGroups(in: text, pattern: rangePattern)

        guard
            rangeMatches.count >= 3,
            let start = Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: "\(rangeMatches[1]) p.m."),
            let end = Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: "\(rangeMatches[2]) p.m."),
            let closestTime,
            let closest = Self.makeEasternDate(month: 4, day: 6, year: 2026, timeString: closestTime)
        else {
            throw MissionDataError.missingMilestones
        }

        return (start, closest, end)
    }
}

private extension MissionDataService {
    struct OEMSample {
        let date: Date
        let position: Vector3
        let velocity: Vector3
    }

    struct Vector3: Hashable {
        let x: Double
        let y: Double
        let z: Double

        var length: Double {
            sqrt((x * x) + (y * y) + (z * z))
        }

        static func - (lhs: Vector3, rhs: Vector3) -> Vector3 {
            Vector3(x: lhs.x - rhs.x, y: lhs.y - rhs.y, z: lhs.z - rhs.z)
        }

        static func + (lhs: Vector3, rhs: Vector3) -> Vector3 {
            Vector3(x: lhs.x + rhs.x, y: lhs.y + rhs.y, z: lhs.z + rhs.z)
        }

        static func * (lhs: Vector3, rhs: Double) -> Vector3 {
            Vector3(x: lhs.x * rhs, y: lhs.y * rhs, z: lhs.z * rhs)
        }
    }

    struct MissionTimeline {
        let launchDate: Date
        let splashdownDate: Date
        let lunarFlybyWindowStart: Date
        let closestApproach: Date
        let lunarFlybyWindowEnd: Date
        let events: [MissionEvent]
    }

    struct HorizonsResponse: Decodable {
        let result: String
    }

    static let milesPerKilometer = 0.621371
    static let oemFractionalDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        return formatter
    }()

    static let oemWholeSecondDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter
    }()

    static let horizonsInputFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MMM-dd HH:mm:ss"
        return formatter
    }()

    static let horizonsFractionalInputFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MMM-dd HH:mm:ss.SSSS"
        return formatter
    }()

    static func makeHorizonsURL(for date: Date) throws -> URL {
        let timeString = horizonsInputFormatter.string(from: date)
        let encodedTime = "'\(timeString)'".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let queryItems = [
            "format=json",
            "COMMAND=%27301%27",
            "OBJ_DATA=%27NO%27",
            "MAKE_EPHEM=%27YES%27",
            "EPHEM_TYPE=%27VECTORS%27",
            "CENTER=%27500@399%27",
            "REF_PLANE=%27FRAME%27",
            "REF_SYSTEM=%27ICRF%27",
            "OUT_UNITS=%27KM-S%27",
            "VEC_TABLE=%273%27",
            "VEC_CORR=%27NONE%27",
            "TLIST=\(encodedTime)",
            "TLIST_TYPE=%27CAL%27",
            "TIME_TYPE=%27UT%27"
        ]

        guard var components = URLComponents(url: Self.jplHorizonsURL, resolvingAgainstBaseURL: false) else {
            throw MissionDataError.invalidTimeline
        }
        components.percentEncodedQuery = queryItems.joined(separator: "&")

        guard let url = components.url else {
            throw MissionDataError.invalidTimeline
        }
        return url
    }

    static func parseEphemerisDownloadURL(from html: String) -> URL? {
        let patterns = [
            #"<a href="(https://www\.nasa\.gov/wp-content/uploads/[^"]+artemis-ii[^"]+\.zip[^"]*)""#,
            #"<a href="(https://www\.nasa\.gov/wp-content/uploads/[^"]+\.zip[^"]*)"[^>]*>[^<]*\s*<br"#
        ]

        for pattern in patterns {
            if let value = firstMatch(in: html, pattern: pattern),
               let url = URL(string: value) {
                return url
            }
        }

        return nil
    }

    static func directEphemerisCandidateURLs(from zipURL: URL) -> [URL] {
        let baseString = zipURL.absoluteString
        let strippedQuery = baseString.components(separatedBy: "?").first ?? baseString
        let lowerASC = strippedQuery.replacingOccurrences(of: ".zip", with: ".asc")

        var candidates = [lowerASC]

        if let filename = URL(string: strippedQuery)?.lastPathComponent {
            let inferred = inferDirectASCFilename(fromZipFilename: filename)
            if let folder = strippedQuery.split(separator: "/").dropLast().joined(separator: "/") as String?,
               !inferred.isEmpty {
                candidates.append("\(folder)/\(inferred)")
            }
        }

        return candidates.compactMap(URL.init(string:))
    }

    static func inferDirectASCFilename(fromZipFilename filename: String) -> String {
        let stem = filename.replacingOccurrences(of: ".zip", with: "")
        let parts = stem.split(separator: "-").map(String.init)
        guard parts.count >= 7 else { return "" }

        let prefix = ["Artemis", "II", "OEM"]
        let dateParts = Array(parts.dropFirst(3).prefix(3))
        let tail = parts.dropFirst(6)

        let formattedTail = tail.enumerated().map { index, token -> String in
            let upper = token.uppercased()
            if token == "pre" || token == "post" {
                return token.capitalized
            }
            if token == "to" {
                return "to"
            }
            if upper.hasPrefix("OTC") || upper == "EI" || upper == "LOI" || upper == "TLI" {
                return upper
            }
            return token.capitalized
        }

        var filenameCore = (prefix + dateParts).joined(separator: "_")
        if !formattedTail.isEmpty {
            if formattedTail.count >= 2, formattedTail[0] == "Pre" || formattedTail[0] == "Post" {
                filenameCore += "_\(formattedTail[0])-\(formattedTail[1])"
                if formattedTail.count > 2 {
                    filenameCore += "_" + formattedTail.dropFirst(2).joined(separator: "_")
                }
            } else {
                filenameCore += "_" + formattedTail.joined(separator: "_")
            }
        }

        return "\(filenameCore).asc"
    }

    static func parseOEMSamples(from text: String) throws -> [OEMSample] {
        let samples = text
            .split(separator: "\n")
            .compactMap { line -> OEMSample? in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix("2026-") else { return nil }

                let parts = trimmed.split(whereSeparator: \.isWhitespace)
                guard parts.count == 7 else { return nil }
                guard
                    let date = parseOEMDate(String(parts[0])),
                    let x = Double(parts[1]),
                    let y = Double(parts[2]),
                    let z = Double(parts[3]),
                    let vx = Double(parts[4]),
                    let vy = Double(parts[5]),
                    let vz = Double(parts[6])
                else {
                    return nil
                }

                return OEMSample(
                    date: date,
                    position: Vector3(x: x, y: y, z: z),
                    velocity: Vector3(x: vx, y: vy, z: vz)
                )
            }

        guard !samples.isEmpty else {
            throw MissionDataError.invalidTimeline
        }

        return samples.sorted { $0.date < $1.date }
    }

    static func parseOEMDate(_ raw: String) -> Date? {
        oemFractionalDateFormatter.date(from: raw) ?? oemWholeSecondDateFormatter.date(from: raw)
    }

    static func interpolateOEMSample(_ samples: [OEMSample], at date: Date) -> OEMSample? {
        guard let first = samples.first, let last = samples.last else { return nil }
        if date <= first.date { return first }
        if date >= last.date { return last }

        for index in 1..<samples.count {
            let previous = samples[index - 1]
            let next = samples[index]
            guard date <= next.date else { continue }

            let span = next.date.timeIntervalSince(previous.date)
            guard span > 0 else { return previous }
            let fraction = date.timeIntervalSince(previous.date) / span

            return OEMSample(
                date: date,
                position: previous.position + ((next.position - previous.position) * fraction),
                velocity: previous.velocity + ((next.velocity - previous.velocity) * fraction)
            )
        }

        return last
    }

    static func parseHorizonsSample(from result: String) -> OEMSample? {
        let cleaned = result.replacingOccurrences(of: "\r", with: "")
        guard
            let x = firstMatch(in: cleaned, pattern: #"X\s*=\s*([-\d.E+]+)"#).flatMap(Double.init),
            let y = firstMatch(in: cleaned, pattern: #"Y\s*=\s*([-\d.E+]+)"#).flatMap(Double.init),
            let z = firstMatch(in: cleaned, pattern: #"Z\s*=\s*([-\d.E+]+)"#).flatMap(Double.init),
            let vx = firstMatch(in: cleaned, pattern: #"VX\s*=\s*([-\d.E+]+)"#).flatMap(Double.init),
            let vy = firstMatch(in: cleaned, pattern: #"VY\s*=\s*([-\d.E+]+)"#).flatMap(Double.init),
            let vz = firstMatch(in: cleaned, pattern: #"VZ\s*=\s*([-\d.E+]+)"#).flatMap(Double.init),
            let dateString = firstMatch(in: cleaned, pattern: #"=\s*A\.D\.\s*([0-9A-Za-z\-: .]+?)\s*UTC"#),
            let date = parseHorizonsDate(dateString)
        else {
            return nil
        }

        return OEMSample(
            date: date,
            position: Vector3(x: x, y: y, z: z),
            velocity: Vector3(x: vx, y: vy, z: vz)
        )
    }

    static func parseHorizonsDate(_ raw: String) -> Date? {
        let sanitized = raw
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return horizonsFractionalInputFormatter.date(from: sanitized) ?? horizonsInputFormatter.date(from: sanitized)
    }

    static func radialRate(position: Vector3, velocity: Vector3) -> Double {
        let distance = position.length
        guard distance > 0 else { return 0 }
        return ((position.x * velocity.x) + (position.y * velocity.y) + (position.z * velocity.z)) / distance
    }

    static func normalizedText(from html: String) throws -> String {
        guard !html.isEmpty else { throw MissionDataError.invalidHTML }

        var text = html.replacingOccurrences(
            of: #"(?is)<script.*?</script>"#,
            with: " ",
            options: .regularExpression
        )
        text = text.replacingOccurrences(
            of: #"(?is)<style.*?</style>"#,
            with: " ",
            options: .regularExpression
        )
        text = text.replacingOccurrences(of: #"<[^>]+>"#, with: " ", options: .regularExpression)
        text = text
            .replacingOccurrences(of: "&nbsp;", with: " ")
            .replacingOccurrences(of: "&#8211;", with: "–")
            .replacingOccurrences(of: "&#8217;", with: "'")
            .replacingOccurrences(of: "&amp;", with: "&")
        text = text.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return text
    }

    static func firstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return nil
        }

        let range = NSRange(text.startIndex..., in: text)
        guard
            let match = regex.firstMatch(in: text, options: [], range: range),
            match.numberOfRanges > 1,
            let valueRange = Range(match.range(at: 1), in: text)
        else {
            return nil
        }

        return String(text[valueRange])
    }

    static func requireMatch(in text: String, pattern: String) -> String {
        firstMatch(in: text, pattern: pattern) ?? ""
    }

    static func requireMatch(in text: String, patterns: [String]) -> String {
        for pattern in patterns {
            if let value = firstMatch(in: text, pattern: pattern) {
                return value
            }
        }
        return ""
    }

    static func captureGroups(in text: String, pattern: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive, .dotMatchesLineSeparators]) else {
            return []
        }

        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range) else {
            return []
        }

        return (0..<match.numberOfRanges).compactMap { index in
            guard let resultRange = Range(match.range(at: index), in: text) else {
                return nil
            }
            return String(text[resultRange])
        }
    }

    static func makeEasternDate(month: Int, day: Int, year: Int, timeString: String) -> Date? {
        let normalizedTime = timeString
            .replacingOccurrences(of: "a.m.", with: "AM")
            .replacingOccurrences(of: "p.m.", with: "PM")
            .replacingOccurrences(of: ".", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "America/New_York")
        formatter.dateFormat = "yyyy-M-d h:mm a"

        return formatter.date(from: "\(year)-\(month)-\(day) \(normalizedTime)")
    }

    static func latestFlightDayURLs(in html: String) -> [URL] {
        guard let regex = try? NSRegularExpression(
            pattern: #"https://www\.nasa\.gov/blogs/missions/2026/\d{2}/\d{2}/artemis-ii-flight-day-[^"' ]+"#,
            options: [.caseInsensitive]
        ) else {
            return []
        }

        let range = NSRange(html.startIndex..., in: html)
        let matches = regex.matches(in: html, options: [], range: range)

        var seen = Set<String>()
        let urls = matches.compactMap { match -> URL? in
            guard let foundRange = Range(match.range, in: html) else { return nil }
            let raw = String(html[foundRange])
            guard seen.insert(raw).inserted else { return nil }
            return URL(string: raw)
        }

        return urls.sorted { $0.absoluteString > $1.absoluteString }
    }

    static func parseEarthDistance(from text: String) -> Int? {
        let patterns = [
            #"([0-9,]+)\s*miles from Earth"#,
            #"([0-9,]+)\s*mi from Earth"#,
            #"more than\s*([0-9,]+)\s*miles from Earth"#,
            #"at\s*([0-9,]+)\s*miles from Earth"#
        ]

        for pattern in patterns {
            if let value = firstMatch(in: text, pattern: pattern) {
                return normalizedInteger(from: value)
            }
        }

        return nil
    }

    static func parseMoonDistance(from text: String) -> Int? {
        let patterns = [
            #"([0-9,]+)\s*miles from the Moon"#,
            #"([0-9,]+)\s*mi from the Moon"#,
            #"about\s*([0-9,]+)\s*miles to go away from the moon"#,
            #"now flying about\s*([0-9,]+)\s*miles from the Moon"#
        ]

        for pattern in patterns {
            if let value = firstMatch(in: text, pattern: pattern) {
                return normalizedInteger(from: value)
            }
        }

        return nil
    }

    static func normalizedInteger(from text: String) -> Int? {
        Int(text.replacingOccurrences(of: ",", with: "").trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func parseLaunchDate(from launchText: String) -> Date? {
        let patterns = [
            #"launched at\s*(\d{1,2}:\d{2}\s*p\.m\.)\s*EDT"#,
            #"lifted off.*?at\s*(\d{1,2}:\d{2}\s*p\.m\.)\s*EDT"#,
            #"(\d{1,2}:\d{2}\s*p\.m\.)\s*Artemis II Test Flight Launch"#
        ]

        for pattern in patterns {
            if let time = Self.firstMatch(in: launchText, pattern: pattern),
               let date = Self.makeEasternDate(month: 4, day: 1, year: 2026, timeString: time) {
                return date
            }
        }

        return nil
    }
}
