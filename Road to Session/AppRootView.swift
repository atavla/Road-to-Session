import SwiftData
import SwiftUI

struct AppRootView: View {
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @StateObject private var appState = AppState()
    @StateObject private var preferences = PreferencesStore()
    @Query(sort: \Journey.departureDate) private var journeys: [Journey]

    private var storedActiveJourneyID: UUID? {
        journeys.first(where: { $0.status == .active })?.id
    }

    var body: some View {
        Group {
            if hasCompletedOnboarding {
                MainTabView()
                    .environmentObject(appState)
                    .environmentObject(preferences)
            } else {
                OnboardingView {
                    hasCompletedOnboarding = true
                }
            }
        }
        .tint(AppTheme.yellow)
        .onAppear {
            appState.restoreActiveJourney(from: journeys)
        }
        .onChange(of: storedActiveJourneyID, initial: true) { _, _ in
            appState.restoreActiveJourney(from: journeys)
        }
    }
}

private struct OnboardingPage: Identifiable {
    let id: Int
    let icon: String
    let color: Color
    let title: String
    let subtitle: String
}

struct OnboardingView: View {
    let onFinish: () -> Void
    @State private var page = 0

    private let pages = [
        OnboardingPage(id: 0, icon: "mappin.and.ellipse", color: AppTheme.yellow, title: "Your Bankroll Is Your Road", subtitle: "Every session is a journey. Plan your route, set your destination, and hit the road."),
        OnboardingPage(id: 1, icon: "location.north", color: AppTheme.green, title: "Plan Every Route", subtitle: "Set your budget, choose your destination, and define your goals before you start."),
        OnboardingPage(id: 2, icon: "scope", color: .orange, title: "Stay On Course", subtitle: "Track your progress in real time. Keep your eyes on the road and your goals in sight."),
        OnboardingPage(id: 3, icon: "book.closed", color: AppTheme.secondary, title: "Track Every Mile", subtitle: "Journal your journey, analyze your performance, and learn from every trip."),
        OnboardingPage(id: 4, icon: "flag", color: AppTheme.yellow, title: "Ready To Hit The Road?", subtitle: "Your adventure begins now. Start planning your first journey.")
    ]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if page < pages.count - 1 {
                    Button("Skip", action: onFinish)
                        .font(.headline)
                        .foregroundStyle(AppTheme.secondary)
                        .padding()
                }
            }

            TabView(selection: $page) {
                ForEach(pages) { item in
                    VStack(spacing: 28) {
                        Spacer()
                        ZStack {
                            Circle()
                                .fill(item.color.opacity(0.10))
                                .frame(width: 128, height: 128)
                            Circle()
                                .stroke(item.color, lineWidth: 3)
                                .frame(width: 128, height: 128)
                            Image(systemName: item.icon)
                                .font(.system(size: 50, weight: .medium))
                                .foregroundStyle(item.color)
                        }
                        Text(item.title)
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.center)
                        Text(item.subtitle)
                            .font(.title3)
                            .foregroundStyle(AppTheme.secondary)
                            .multilineTextAlignment(.center)
                            .lineSpacing(5)
                        HStack(spacing: 8) {
                            ForEach(pages.indices, id: \.self) { index in
                                Capsule()
                                    .fill(index == page ? AppTheme.yellow : AppTheme.field)
                                    .frame(width: index == page ? 32 : 8, height: 8)
                            }
                        }
                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .tag(item.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            HStack(spacing: 16) {
                if page > 0 {
                    Button("Back") {
                        withAnimation { page -= 1 }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                }
                Button(page == pages.count - 1 ? "Start Journey" : "Next") {
                    if page == pages.count - 1 {
                        onFinish()
                    } else {
                        withAnimation { page += 1 }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
            }
            .padding(24)
        }
        .appScreen()
    }
}

struct MainTabView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch appState.selectedTab {
                case .archive:
                    ArchiveView()
                case .planner:
                    ZStack {
                        CalendarView()
                        if let journey = appState.activeJourney {
                            LiveSessionView(journey: journey)
                                .zIndex(1)
                        }
                    }
                case .analytics:
                    AnalyticsView()
                case .garage:
                    GarageView()
                }
            }
            .padding(.bottom, 58)

            CustomTabBar()
        }
        .appScreen()
        .sheet(isPresented: $appState.presentsPlanner, onDismiss: {
            appState.presentPendingJourney()
        }) {
            PlannerView()
                .appModalPresentation()
        }
    }
}

struct CustomTabBar: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        HStack(spacing: 0) {
            tabButton(.archive)
            tabButton(.planner)
            Button {
                if appState.activeJourney != nil {
                    appState.selectedTab = .planner
                } else {
                    appState.presentsPlanner = true
                }
            } label: {
                ZStack {
                    Circle()
                        .fill(AppTheme.yellow)
                        .frame(width: 58, height: 58)
                        .shadow(color: AppTheme.yellow.opacity(0.35), radius: 9, y: 3)
                    Image(systemName: "plus")
                        .font(.system(size: 27, weight: .medium))
                        .foregroundStyle(.black)
                }
                .offset(y: -17)
                .frame(maxWidth: .infinity)
            }
            .accessibilityLabel("Create journey")
            tabButton(.analytics)
            tabButton(.garage)
        }
        .padding(.horizontal, 8)
        .frame(height: 58)
        .background(AppTheme.field.ignoresSafeArea(edges: .bottom))
    }

    private func tabButton(_ tab: AppTab) -> some View {
        Button {
            appState.selectedTab = tab
        } label: {
            VStack(spacing: 3) {
                Image(systemName: tab.icon)
                    .font(.system(size: 19))
                Text(tab.title)
                    .font(.caption2)
            }
            .foregroundStyle(appState.selectedTab == tab ? AppTheme.yellow : AppTheme.secondary)
            .frame(maxWidth: .infinity)
        }
        .accessibilityLabel(tab.title)
        .accessibilityAddTraits(appState.selectedTab == tab ? .isSelected : [])
    }
}
