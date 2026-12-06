import Foundation
import Observation
import FreeSklCore

enum ActiveChildStorage {
    static let defaultsKey = "freeskl.activeChildProfileId"
}

@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        case loggedOut
        case loading
        case ready
        case failed(String)
    }

    private(set) var phase: Phase = .loggedOut
    private(set) var session: AuthSession?
    private(set) var schoolId: String?
    private(set) var studentId: String?
    private(set) var activeChild: ChildDTO?
    private(set) var children: [ChildDTO] = []
    private(set) var summary: [SubjectSummary] = []
    private(set) var weekDays: [DiaryDayDTO] = []
    private(set) var isLoadingWeek = false
    private(set) var isLoadingGrades = false

    private(set) var classUUID: String?
    private(set) var weeks: [WeekActivityDTO] = []
    private(set) var subjects: [SubjectDTO] = []
    private(set) var currentWeekUUID: String?
    private(set) var summarySubjectIds: [String] = []
    private(set) var subjectMarks: [String: [DatedMark]] = [:]
    private(set) var cacheUpdatedAt: Date?
    private(set) var isShowingCachedData = false

    private let tokenStore: TokenStore
    private let cache: FileCache
    private let now: @Sendable () -> Date
    private var client: ESchoolAPIClient?
    private var timeActivities: [TimeActivityDTO] = []
    private var isRefreshing = false
    private var gradesTask: Task<Void, Never>?
    private var gradesGeneration = UUID()
    private var weekLoadToken = UUID()

    private let baseURL = URL(string: "https://diary.e-schools.by/api/v1")!

    private static let quarterPeriods: [Period] = [
        .firstQuarter, .secondQuarter, .thirdQuarter, .fourthQuarter,
    ]

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let isoFractionalFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        return formatter
    }()

    private static let dateTimeFractionalFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS"
        return formatter
    }()

    private static let apiDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private static let apiRequestDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "dd.MM.yyyy"
        return formatter
    }()

    nonisolated init(
        tokenStore: TokenStore = KeychainTokenStore(),
        cache: FileCache = FileCache(
            directory: FileManager.default
                .urls(for: .cachesDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("FreeSklCache")
        ),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.tokenStore = tokenStore
        self.cache = cache
        self.now = now
    }

    // MARK: - Session lifecycle

    func bootstrap() async {
        if case .loading = phase { return }

        phase = .loading
        clearData()

        guard let stored = try? tokenStore.load() else {
            phase = .loggedOut
            return
        }
        session = stored

        let client = makeClient()
        self.client = client

        do {
            try await client.refreshIfNeeded()
        } catch {
            if isUnauthorized(error) {
                invalidateSession()
                return
            }
            // Other refresh failures (e.g. transient badResponse) must not block
            // bootstrap; proceed with the existing token.
        }

        guard let me = await fetch(key: "me", network: { try await client.me() }) else {
            if isLoggedOut { return }
            phase = .failed("Нет связи и нет сохранённых данных.")
            return
        }
        apply(me)

        guard schoolId != nil, studentId != nil else {
            phase = .failed("Не удалось определить ученика. Войдите снова.")
            return
        }

        await loadStudentScopedData(keepWeekDaysOnFailure: true)
        if isLoggedOut { return }

        phase = .ready
        scheduleGradesLoad()
    }

    func login(_ newSession: AuthSession) {
        do {
            try tokenStore.save(newSession)
        } catch {
            phase = .failed("Не удалось сохранить сессию. Попробуйте войти ещё раз.")
            return
        }
        clearCache()
        session = newSession
        Task { await bootstrap() }
    }

    func logout() {
        try? tokenStore.clear()
        clearCache()
        clearData()
        UserDefaults.standard.removeObject(forKey: ActiveChildStorage.defaultsKey)
        phase = .loggedOut
    }

    // MARK: - Data loading

    func loadWeek(weekUUID: String) async {
        guard weekUUID != currentWeekUUID || weekDays.isEmpty else { return }

        currentWeekUUID = weekUUID
        weekDays = []
        let token = beginWeekLoad()
        defer { finishWeekLoad(token) }

        if classUUID == nil, let week = weeks.first(where: { $0.uuid == weekUUID }) {
            await loadClass(
                for: week,
                cacheKey: cacheKey("classes-\(weekUUID)", includeClass: false)
            )
            guard weekLoadToken == token, !isLoggedOut else { return }
        }

        let days = await fetchDays(weekUUID: weekUUID)
        guard weekLoadToken == token, weekUUID == currentWeekUUID, !isLoggedOut else { return }
        weekDays = days ?? []
    }

    func loadGrades() async {
        guard !isLoadingGrades else { return }
        guard let client, let school = schoolId, let student = studentId else {
            return
        }

        isLoadingGrades = true
        defer { isLoadingGrades = false }

        if timeActivities.isEmpty, let activities = await fetch(key: "time-\(school)", network: {
            try await client.timeActivities()
        }) {
            timeActivities = activities
        }
        if isLoggedOut { return }

        guard let classId = classUUID else { return }

        if let loadedSubjects = await fetch(key: cacheKey("subjects"), network: {
            try await client.subjects(school: school, class: classId, student: student)
        }) {
            subjects = loadedSubjects
        }
        if isLoggedOut { return }

        let finals = await fetch(key: cacheKey("finals"), network: {
            try await client.finalMarks(school: school, class: classId, student: student)
        })
        if isLoggedOut { return }

        let range = resolveCurrentQuarter()

        var weeksToLoad: [WeekActivityDTO] = []
        if let range {
            weeksToLoad = weeks.filter { week in
                guard let start = parseDate(week.startTs), let end = parseDate(week.endTs) else {
                    return false
                }
                return start <= range.end && end >= range.start
            }
        }
        if weeksToLoad.isEmpty, let currentWeekUUID,
           let current = weeks.first(where: { $0.uuid == currentWeekUUID }) {
            weeksToLoad = [current]
        }

        var marksBySubject: [String: [DatedMark]] = [:]
        var includedCurrentWeek = false

        for week in weeksToLoad {
            guard !week.uuid.isEmpty else { continue }

            let days: [DiaryDayDTO]
            if week.uuid == currentWeekUUID, !weekDays.isEmpty {
                days = weekDays
            } else if let fetched = await fetchDays(weekUUID: week.uuid) {
                days = fetched
            } else {
                continue
            }
            if isLoggedOut { return }

            if week.uuid == currentWeekUUID { includedCurrentWeek = true }
            let fallback = parseDate(week.startTs) ?? now()
            collect(marksBySubject: &marksBySubject, from: days, fallbackDate: fallback)
        }

        if !includedCurrentWeek, !weekDays.isEmpty {
            collect(marksBySubject: &marksBySubject, from: weekDays, fallbackDate: now())
        }

        subjectMarks = marksBySubject
        rebuildSummary(from: marksBySubject, finals: finals, range: range)
    }

    func subjectTitle(for key: String) -> String {
        if let title = subjects.first(where: { $0.id == key || $0.uuid == key })?.subjectTitle,
           !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return title
        }

        for day in weekDays {
            for slot in day.slots where slot.subjectId == key {
                if let title = slot.subjectTitle,
                   !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return title
                }
            }
        }

        return key
    }

    func selectChild(_ child: ChildDTO) async {
        guard let profileId = child.profileId, !profileId.isEmpty else { return }
        guard activeChild?.profileId != profileId else { return }

        activeChild = child
        studentId = profileId
        if let childSchoolId = child.schoolId, !childSchoolId.isEmpty {
            schoolId = childSchoolId
        }
        UserDefaults.standard.set(profileId, forKey: ActiveChildStorage.defaultsKey)

        weekDays = []
        summary = []
        summarySubjectIds = []
        subjectMarks = [:]
        currentWeekUUID = nil
        classUUID = nil
        weeks = []
        subjects = []
        cacheUpdatedAt = nil
        isShowingCachedData = false

        await loadStudentScopedData(keepWeekDaysOnFailure: false)
        if isLoggedOut { return }
        phase = .ready
        scheduleGradesLoad()
    }

    func refresh() async {
        guard phase == .ready, let client, !isRefreshing else { return }
        guard schoolId != nil, studentId != nil else { return }

        isRefreshing = true
        defer { isRefreshing = false }

        do {
            try await client.refreshIfNeeded()
        } catch {
            if isUnauthorized(error) {
                invalidateSession()
                return
            }
            // Transient refresh failures must not block a silent refresh.
        }
        if isLoggedOut { return }

        await loadStudentScopedData(keepWeekDaysOnFailure: true)
        if isLoggedOut { return }
        scheduleGradesLoad()
    }

    // MARK: - Bootstrap helpers

    private func loadStudentScopedData(keepWeekDaysOnFailure: Bool) async {
        guard let client, let school = schoolId, let student = studentId else { return }

        let today = Self.apiDateFormatter.string(from: now())

        if let loadedWeeks = await fetch(key: cacheKey("weeks"), network: {
            try await client.weekActivities()
        }) {
            weeks = loadedWeeks
        }
        if isLoggedOut { return }

        let pickedWeek = pickCurrentWeek()
        currentWeekUUID = (pickedWeek?.uuid.isEmpty == false) ? pickedWeek?.uuid : nil

        let token = beginWeekLoad()
        defer { finishWeekLoad(token) }

        if classUUID == nil {
            let range = classRequestRange(for: pickedWeek)
            let classesKey = cacheKey("classes-\(currentWeekUUID ?? today)", includeClass: false)
            if let classes = await fetch(key: classesKey, network: {
                try await client.classes(school: school, student: student, from: range.from, to: range.to)
            }), let resolved = resolveClassUUID(classes, for: today) {
                classUUID = resolved
            }
            guard weekLoadToken == token, !isLoggedOut else { return }
        }

        if let weekUUID = currentWeekUUID {
            let days = await fetchDays(weekUUID: weekUUID)
            guard weekLoadToken == token, !isLoggedOut else { return }
            if currentWeekUUID == weekUUID {
                if let days {
                    weekDays = days
                } else if !keepWeekDaysOnFailure {
                    weekDays = []
                }
            }
        }
    }

    private func beginWeekLoad() -> UUID {
        let token = UUID()
        weekLoadToken = token
        isLoadingWeek = true
        return token
    }

    private func finishWeekLoad(_ token: UUID) {
        guard weekLoadToken == token else { return }
        isLoadingWeek = false
    }

    private func scheduleGradesLoad() {
        guard gradesTask == nil else { return }
        let generation = UUID()
        gradesGeneration = generation
        gradesTask = Task {
            await loadGrades()
            if gradesGeneration == generation {
                gradesTask = nil
            }
        }
    }

    private func loadClass(for week: WeekActivityDTO, cacheKey: String) async {
        guard let client, let school = schoolId, let student = studentId else { return }
        let range = classRequestRange(for: week)
        if let classes = await fetch(key: cacheKey, network: {
            try await client.classes(school: school, student: student, from: range.from, to: range.to)
        }), let resolved = resolveClassUUID(classes, for: Self.apiDateFormatter.string(from: now())) {
            classUUID = resolved
        }
    }

    private func classRequestRange(for week: WeekActivityDTO?) -> (from: String, to: String) {
        if let week,
           let start = parseDate(week.startTs),
           let end = parseDate(week.endTs) {
            return (
                Self.apiRequestDateFormatter.string(from: start),
                Self.apiRequestDateFormatter.string(from: end)
            )
        }

        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        let reference = now()
        let start = calendar.dateInterval(of: .weekOfYear, for: reference)?.start ?? reference
        let end = calendar.date(byAdding: .day, value: 6, to: start) ?? reference
        return (
            Self.apiRequestDateFormatter.string(from: start),
            Self.apiRequestDateFormatter.string(from: end)
        )
    }

    private func makeClient() -> ESchoolAPIClient {
        ESchoolAPIClient(
            baseURL: baseURL,
            transport: TimeoutTransport(
                base: URLSessionTransport(),
                timeout: .seconds(10)
            ),
            tokenStore: tokenStore
        )
    }

    private func apply(_ me: MeDTO) {
        let kind = me.effectivePersonKind?.uppercased()
        let roles = me.effectiveRoles.map { $0.uppercased() }
        let profileId = me.effectiveProfileId

        children = me.effectiveChildren

        if kind == "STUDENT" || roles.contains("STUDENT") {
            schoolId = me.schoolId
            studentId = profileId
            activeChild = nil
            classUUID = me.effectiveClassUuid
        } else {
            let activeId = UserDefaults.standard.string(forKey: ActiveChildStorage.defaultsKey)
            let child = ChildSelection.resolve(children: children, activeId: activeId)
            activeChild = child
            schoolId = child?.schoolId ?? me.schoolId
            studentId = child?.profileId ?? profileId
            classUUID = child?.classUuid ?? me.effectiveClassUuid
            if let profileId = child?.profileId, !profileId.isEmpty {
                UserDefaults.standard.set(profileId, forKey: ActiveChildStorage.defaultsKey)
            }
        }
    }

    private func resolveClassUUID(_ response: ClassesResponseDTO, for date: String) -> String? {
        var candidates: [String] = []
        if let byDate = response.classesByDate {
            if let match = byDate[date]?.first { candidates.append(match.uuid) }
            if let first = byDate.values.first(where: { !$0.isEmpty })?.first {
                candidates.append(first.uuid)
            }
        }
        if let first = response.classes?.first { candidates.append(first.uuid) }
        return candidates.first { !$0.isEmpty }
    }

    private func pickCurrentWeek() -> WeekActivityDTO? {
        let parsed = weeks.compactMap { week -> (WeekActivityDTO, Date, Date)? in
            guard let start = parseDate(week.startTs), let end = parseDate(week.endTs) else {
                return nil
            }
            return (week, start, end)
        }
        .sorted { $0.1 < $1.1 }

        guard !parsed.isEmpty else { return weeks.first }

        let today = now()
        if let current = parsed.first(where: { $0.1 <= today && today <= $0.2 }) {
            return current.0
        }
        if let upcoming = parsed.first(where: { $0.1 > today }) {
            return upcoming.0
        }
        return parsed.last?.0
    }

    private func resolveCurrentQuarter() -> PeriodRange? {
        let parsed = timeActivities.compactMap { activity -> (TimeActivityDTO, Date, Date)? in
            guard let start = parseDate(activity.startDate),
                  let end = parseDate(activity.endDate) else {
                return nil
            }
            return (activity, start, end)
        }
        .sorted { $0.1 < $1.1 }

        guard !parsed.isEmpty else { return nil }

        let quarters = parsed.filter { isQuarter($0.0) }
        let today = now()

        if let index = quarters.firstIndex(where: { $0.1 <= today && today <= $0.2 }) {
            let period = Self.quarterPeriods[min(index, Self.quarterPeriods.count - 1)]
            return PeriodRange(period: period, start: quarters[index].1, end: quarters[index].2)
        }

        return nil
    }

    private func isQuarter(_ activity: TimeActivityDTO) -> Bool {
        let type = activity.type?.uppercased() ?? ""
        if type.contains("QUARTER") { return true }
        let title = activity.title?.lowercased() ?? ""
        return title.contains("четверт") || title.contains("quarter")
    }

    // MARK: - Fetching

    private func fetchDays(weekUUID: String) async -> [DiaryDayDTO]? {
        guard let client, let school = schoolId, let classId = classUUID, let student = studentId else {
            return nil
        }
        return await fetch(key: cacheKey("week-\(weekUUID)"), network: {
            try await client.lessons(school: school, class: classId, student: student, week: weekUUID)
        })
    }

    private func fetch<T: Codable & Sendable>(
        key: String,
        network: () async throws -> T
    ) async -> T? {
        do {
            let value = try await network()
            try? cache.save(value, key: key, at: now())
            cacheUpdatedAt = nil
            isShowingCachedData = false
            return value
        } catch {
            if isUnauthorized(error) {
                invalidateSession()
                return nil
            }
            if let cached = try? cache.load(T.self, key: key) {
                cacheUpdatedAt = cached.updatedAt
                isShowingCachedData = true
                return cached.value
            }
            return nil
        }
    }

    private func invalidateSession() {
        try? tokenStore.clear()
        clearCache()
        clearData()
        phase = .loggedOut
    }

    private func isUnauthorized(_ error: Error) -> Bool {
        guard let apiError = error as? ESchoolAPIError else { return false }
        return apiError == .unauthorized
    }

    // MARK: - Marks and analytics

    private func collect(
        marksBySubject: inout [String: [DatedMark]],
        from days: [DiaryDayDTO],
        fallbackDate: Date
    ) {
        for day in days {
            let date = parseDate(day.date) ?? fallbackDate
            for slot in day.slots {
                guard let subjectId = slot.subjectId, let lessonMark = slot.lessonMark else {
                    continue
                }
                let raw = lessonMark.mark ?? ""
                if lessonMark.kind == nil && raw.isEmpty { continue }

                let kind = lessonMark.kind ?? inferKind(raw)
                let value = MarkValue(raw: raw, kind: kind)
                marksBySubject[subjectId, default: []].append(DatedMark(date: date, value: value))
            }
        }
    }

    private func inferKind(_ raw: String) -> MarkKind {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return .unknown }
        if trimmed.contains("/") { return .double }
        if Int(trimmed) != nil { return .single }
        return .unknown
    }

    private func rebuildSummary(
        from marksBySubject: [String: [DatedMark]],
        finals: FinalMarksDTO?,
        range: PeriodRange?
    ) {
        var consumed: Set<String> = []
        var summaries: [SubjectSummary] = []
        var ids: [String] = []

        func append(key: String, finalsKeys: [String]) {
            let allMarks = marksBySubject[key] ?? []

            // R12b: derive the target from exactly the mark set that
            // `subjectSummary` will display: the quarter-filtered set when a
            // range is resolved, otherwise every collected mark.
            let selectedMarks: [MarkValue]
            if let range {
                selectedMarks = PeriodGrouping.filter(allMarks, in: range)
            } else {
                selectedMarks = allMarks.map(\.value)
            }
            let average = GradeAnalytics.average(selectedMarks)
            let target = targetMark(for: average)

            var finalGrades: [Period: Int] = [:]
            if let finals {
                for finalsKey in finalsKeys {
                    let grades = PeriodGrouping.finalGrades(for: finalsKey, in: finals)
                    if !grades.isEmpty {
                        finalGrades = grades
                        break
                    }
                }
            }

            summaries.append(
                PeriodGrouping.subjectSummary(
                    current: allMarks,
                    range: range,
                    final: finalGrades,
                    target: target,
                    assumedMark: 10
                )
            )
            ids.append(key)
        }

        for subject in subjects {
            let candidates = [subject.id, subject.uuid].compactMap { $0 }
            guard let key = candidates.first(where: { marksBySubject[$0] != nil })
                ?? candidates.first else {
                continue
            }
            guard consumed.insert(key).inserted else { continue }
            append(key: key, finalsKeys: candidates)
        }

        for key in marksBySubject.keys where !consumed.contains(key) {
            consumed.insert(key)
            append(key: key, finalsKeys: [key])
        }

        summary = summaries
        summarySubjectIds = ids
    }

    /// R12b: the smallest integer strictly greater than the subject's current
    /// average, capped at 10. When there are no numeric marks the target is 10.
    private func targetMark(for average: Double?) -> Int {
        guard let average else { return 10 }
        let next = Int(average.rounded(.down)) + 1
        return min(10, max(1, next))
    }

    // MARK: - Dates

    private func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let date = Self.isoFractionalFormatter.date(from: trimmed) { return date }
        if let date = Self.isoFormatter.date(from: trimmed) { return date }
        if let date = Self.dateTimeFractionalFormatter.date(from: trimmed) { return date }
        if let date = Self.dateTimeFormatter.date(from: trimmed) { return date }
        if let date = Self.apiDateFormatter.date(from: trimmed) { return date }
        if let seconds = Double(trimmed), seconds > 1_000_000_000 {
            return Date(timeIntervalSince1970: seconds > 10_000_000_000 ? seconds / 1000 : seconds)
        }
        return nil
    }

    // MARK: - Cache keys

    private func cacheKey(_ prefix: String, includeClass: Bool = true) -> String {
        var parts = [prefix, schoolId ?? "-", studentId ?? "-"]
        if includeClass {
            parts.append(classUUID ?? "-")
        }
        return parts.joined(separator: "-")
    }

    // MARK: - State reset

    /// Removes all cached payloads. Called on explicit logout, on an
    /// unrecoverable 401, and before bootstrapping a fresh login so another
    /// account's cached data can never be reused. Relaunching with a valid
    /// Keychain session (`bootstrap()` without `login`) keeps the cache.
    private func clearCache() {
        let directory = cache.directory
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try? FileManager.default.removeItem(at: directory)
    }

    private var isLoggedOut: Bool {
        if case .loggedOut = phase { return true }
        return false
    }

    private func clearData() {
        session = nil
        schoolId = nil
        studentId = nil
        activeChild = nil
        children = []
        summary = []
        summarySubjectIds = []
        subjectMarks = [:]
        weekDays = []
        classUUID = nil
        weeks = []
        subjects = []
        currentWeekUUID = nil
        timeActivities = []
        client = nil
        cacheUpdatedAt = nil
        isShowingCachedData = false
        isLoadingWeek = false
        isLoadingGrades = false
        isRefreshing = false
        gradesTask?.cancel()
        gradesTask = nil
        gradesGeneration = UUID()
        weekLoadToken = UUID()
    }
}
