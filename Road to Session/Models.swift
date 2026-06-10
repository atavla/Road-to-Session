import Foundation
import SwiftData

enum GameType: String, Codable, CaseIterable, Identifiable {
    case slots = "Slots"
    case roulette = "Roulette"
    case blackjack = "Blackjack"
    case poker = "Poker"
    case crash = "Crash"
    case other = "Other"

    var id: String { rawValue }
}

enum JourneyStatus: String, Codable {
    case planned
    case active
    case completed
    case missed
}

enum ResultKind {
    case profit
    case loss
    case breakEven
}

@Model
final class Journey {
    var id: UUID
    var departureDate: Date
    var gameTypeRaw: String
    var destination: String
    var budget: Double
    var profitGoal: Double?
    var plannedDuration: Double
    var notes: String
    var statusRaw: String
    var startedAt: Date?
    var pausedAt: Date?
    var pausedSeconds: Double
    var finalResult: Double?
    var actualDuration: Double?
    var journalEntry: String
    var disciplineRating: Int?
    var createdAt: Date

    init(
        departureDate: Date,
        gameType: GameType,
        destination: String,
        budget: Double,
        profitGoal: Double?,
        plannedDuration: Double,
        notes: String = "",
        status: JourneyStatus = .planned
    ) {
        id = UUID()
        self.departureDate = departureDate
        gameTypeRaw = gameType.rawValue
        self.destination = destination
        self.budget = budget
        self.profitGoal = profitGoal
        self.plannedDuration = plannedDuration
        self.notes = notes
        statusRaw = status.rawValue
        pausedSeconds = 0
        journalEntry = ""
        createdAt = .now
    }

    var gameType: GameType {
        get { GameType(rawValue: gameTypeRaw) ?? .other }
        set { gameTypeRaw = newValue.rawValue }
    }

    var status: JourneyStatus {
        get { JourneyStatus(rawValue: statusRaw) ?? .planned }
        set { statusRaw = newValue.rawValue }
    }

    var resultKind: ResultKind {
        guard let finalResult else { return .breakEven }
        if finalResult > 0 { return .profit }
        if finalResult < 0 { return .loss }
        return .breakEven
    }
}

struct Profile: Codable {
    var avatar = "🚗"
    var avatarPhotoFilename: String?
    var name = "Alex Carter"
    var nickname = "RoadMaster"
    var bio = ""
    var memberSince = Date()
}

struct BudgetSettings: Codable {
    var monthlyReserve = 1_200.0
    var weeklyLimit = 300.0
    var dailyLimit = 80.0
}

struct NotificationSettings: Codable {
    var achievementAlerts = true
    var budgetAlerts = true
    var sessionReminders = true
    var weeklyReports = true
    var missedSessions = true
}

struct Trophy: Identifiable {
    let id: String
    let emoji: String
    let title: String
    let description: String
    let target: Int
    let reward: Int
    let progress: ([Journey]) -> Int

    func currentProgress(in journeys: [Journey]) -> Int {
        min(target, progress(journeys))
    }

    func isUnlocked(in journeys: [Journey]) -> Bool {
        currentProgress(in: journeys) >= target
    }
}

extension Trophy {
    static let all: [Trophy] = [
        Trophy(id: "first_mile", emoji: "🚗", title: "First Mile", description: "Complete your first session", target: 1, reward: 100) {
            $0.filter { $0.status == .completed }.count
        },
        Trophy(id: "planning_master", emoji: "🗺️", title: "Planning Master", description: "Plan 20 sessions", target: 20, reward: 500) {
            $0.count
        },
        Trophy(id: "ten_routes", emoji: "🏁", title: "Ten Routes", description: "Complete 10 sessions", target: 10, reward: 300) {
            $0.filter { $0.status == .completed }.count
        },
        Trophy(id: "full_tank", emoji: "⛽", title: "Full Tank", description: "Finish 5 sessions within budget", target: 5, reward: 250) {
            $0.filter { $0.status == .completed && ($0.finalResult ?? 0) >= -$0.budget }.count
        },
        Trophy(id: "iron_discipline", emoji: "🛡️", title: "Iron Discipline", description: "Earn 10 perfect ratings", target: 10, reward: 500) {
            $0.filter { $0.disciplineRating == 5 }.count
        },
        Trophy(id: "true_course", emoji: "🧭", title: "True Course", description: "Complete 30 disciplined sessions", target: 30, reward: 700) {
            $0.filter { ($0.disciplineRating ?? 0) >= 4 }.count
        },
        Trophy(id: "precise_route", emoji: "📏", title: "Precise Route", description: "Finish 10 sessions near planned time", target: 10, reward: 400) {
            $0.filter {
                guard let actual = $0.actualDuration, $0.plannedDuration > 0 else { return false }
                return abs(actual - $0.plannedDuration) / $0.plannedDuration < 0.05
            }.count
        },
        Trophy(id: "tailwind", emoji: "💨", title: "Tailwind", description: "Complete 3 profitable sessions", target: 3, reward: 200) {
            $0.filter { ($0.finalResult ?? 0) > 0 }.count
        },
        Trophy(id: "smart_traveler", emoji: "💎", title: "Smart Traveler", description: "Complete 5 profitable sessions", target: 5, reward: 350) {
            $0.filter { ($0.finalResult ?? 0) > 0 }.count
        },
        Trophy(id: "golden_trophy", emoji: "🏆", title: "Golden Trophy", description: "Complete 25 profitable sessions", target: 25, reward: 1_000) {
            $0.filter { ($0.finalResult ?? 0) > 0 }.count
        },
        Trophy(id: "marathon_driver", emoji: "🌄", title: "Marathon Driver", description: "Record activity on 30 days", target: 30, reward: 600) { journeys in
            Set(journeys.map { Calendar.current.startOfDay(for: $0.createdAt) }).count
        },
        Trophy(id: "long_hauler", emoji: "🕐", title: "Long Hauler", description: "Log 50 session hours", target: 50, reward: 800) {
            Int($0.compactMap(\.actualDuration).reduce(0, +))
        },
        Trophy(id: "accident_free", emoji: "🚦", title: "Accident Free", description: "Finish 15 sessions within budget", target: 15, reward: 600) {
            $0.filter { $0.status == .completed && ($0.finalResult ?? 0) >= -$0.budget }.count
        },
        Trophy(id: "navigator", emoji: "🧭", title: "Navigator", description: "Complete 50 sessions", target: 50, reward: 1_000) {
            $0.filter { $0.status == .completed }.count
        },
        Trophy(id: "road_legend", emoji: "👑", title: "Road Legend", description: "Unlock all other trophies", target: 14, reward: 2_000) { journeys in
            Trophy.all.dropLast().filter { $0.isUnlocked(in: journeys) }.count
        }
    ]
}
