import Combine
import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var selectedTab: AppTab = .archive
    @Published var presentsPlanner = false
    @Published var activeJourney: Journey?
    @Published var presentsCompletion = false
    private var pendingJourney: Journey?

    func start(_ journey: Journey) {
        prepareToStart(journey)
        presentPendingJourney()
    }

    func prepareToStart(_ journey: Journey) {
        journey.status = .active
        journey.startedAt = .now
        journey.pausedAt = nil
        journey.pausedSeconds = 0
        pendingJourney = journey
    }

    func presentPendingJourney() {
        guard let pendingJourney else { return }
        self.pendingJourney = nil
        activeJourney = pendingJourney
        selectedTab = .planner
    }

    func restoreActiveJourney(from journeys: [Journey]) {
        guard activeJourney == nil else { return }
        guard let journey = journeys.first(where: { $0.status == .active }) else { return }
        activeJourney = journey
        selectedTab = .planner
    }
}

enum AppTab: CaseIterable {
    case archive
    case planner
    case analytics
    case garage

    var title: String {
        switch self {
        case .archive: "Archive"
        case .planner: "Planner"
        case .analytics: "Analytics"
        case .garage: "Garage"
        }
    }

    var icon: String {
        switch self {
        case .archive: "archivebox"
        case .planner: "calendar"
        case .analytics: "chart.line.uptrend.xyaxis"
        case .garage: "gearshape"
        }
    }
}

@MainActor
final class PreferencesStore: ObservableObject {
    @Published var profile: Profile { didSet { save(profile, key: Keys.profile) } }
    @Published var budget: BudgetSettings { didSet { save(budget, key: Keys.budget) } }
    @Published var notifications: NotificationSettings { didSet { save(notifications, key: Keys.notifications) } }

    private enum Keys {
        static let profile = "profile"
        static let budget = "budget"
        static let notifications = "notifications"
    }

    init() {
        profile = Self.load(Profile.self, key: Keys.profile) ?? Profile()
        budget = Self.load(BudgetSettings.self, key: Keys.budget) ?? BudgetSettings()
        notifications = Self.load(NotificationSettings.self, key: Keys.notifications) ?? NotificationSettings()
    }

    private func save<T: Encodable>(_ value: T, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private static func load<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
