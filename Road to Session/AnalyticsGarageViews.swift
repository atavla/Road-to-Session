import Charts
import PhotosUI
import SwiftData
import SwiftUI

struct AnalyticsView: View {
    @Query(sort: \Journey.departureDate) private var journeys: [Journey]

    private var completed: [Journey] { journeys.filter { $0.status == .completed } }
    private var missed: [Journey] { journeys.filter { $0.status == .missed } }
    private var totalResult: Double { completed.compactMap(\.finalResult).reduce(0, +) }
    private var totalBudget: Double { completed.map(\.budget).reduce(0, +) }
    private var roi: Double { totalBudget == 0 ? 0 : totalResult / totalBudget * 100 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    ScreenTitle(text: "Road Analytics")
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        metricCard("Total Planned", "\(journeys.count)", "scope", AppTheme.yellow)
                        metricCard("Completed", "\(completed.count)", "chart.line.uptrend.xyaxis", AppTheme.green)
                        metricCard("Missed", "\(missed.count)", "arrow.down.right", AppTheme.red)
                        metricCard("ROI", "\(roi.formatted(.number.precision(.fractionLength(1))))%", "diamond.fill", AppTheme.yellow)
                    }

                    AppCard {
                        VStack(spacing: 12) {
                            Text("Bankroll Odometer")
                                .font(.headline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text(totalResult >= 0 ? "+\(totalResult.usd)" : totalResult.usd)
                                .font(.system(size: 46, weight: .bold, design: .rounded))
                                .foregroundStyle(totalResult >= 0 ? AppTheme.green : AppTheme.red)
                            Text("Total Distance Traveled")
                                .foregroundStyle(AppTheme.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }

                    if completed.isEmpty {
                        AppCard {
                            ContentUnavailableView(
                                "No Analytics Yet",
                                systemImage: "chart.xyaxis.line",
                                description: Text("Complete a journey to unlock charts and performance insights.")
                            )
                        }
                    } else {
                        routeChart
                        resultsChart
                        gameChart
                        disciplineCard
                    }
                }
                .padding(16)
            }
            .navigationBarHidden(true)
            .appScreen()
        }
    }

    private func metricCard(_ title: String, _ value: String, _ icon: String, _ color: Color) -> some View {
        AppCard {
            VStack(alignment: .leading, spacing: 8) {
                Label(title, systemImage: icon)
                    .font(.subheadline)
                    .foregroundStyle(AppTheme.secondary)
                Text(value)
                    .font(.title.bold())
                    .foregroundStyle(color)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var routeChart: some View {
        let values = monthlyProfit
        return AnalyticsChartCard(title: "Route vs Reality") {
            Chart(values) { value in
                LineMark(
                    x: .value("Month", value.month),
                    y: .value("Profit", value.profit)
                )
                .foregroundStyle(AppTheme.yellow)
                .lineStyle(StrokeStyle(lineWidth: 2))

                PointMark(
                    x: .value("Month", value.month),
                    y: .value("Profit", value.profit)
                )
                .foregroundStyle(AppTheme.yellow)
                .symbolSize(45)
            }
            .chartXAxis {
                AxisMarks(values: values.map(\.month)) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3]))
                        .foregroundStyle(.white.opacity(0.08))
                    AxisTick().foregroundStyle(AppTheme.secondary)
                    AxisValueLabel {
                        if let month = value.as(Date.self) {
                            Text(month.formatted(.dateTime.month(.abbreviated)))
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3]))
                        .foregroundStyle(.white.opacity(0.08))
                    AxisTick().foregroundStyle(AppTheme.secondary)
                    AxisValueLabel {
                        if let amount = value.as(Double.self) {
                            Text(axisCurrency(amount))
                                .foregroundStyle(AppTheme.secondary)
                        }
                    }
                }
            }
            .chartYScale(domain: profitDomain)
        }
    }

    private var resultsChart: some View {
        let profits = completed.filter { ($0.finalResult ?? 0) > 0 }.count
        let losses = completed.filter { ($0.finalResult ?? 0) < 0 }.count
        let even = completed.count - profits - losses
        let values = [
            ResultSlice(name: "Profit", count: profits, color: AppTheme.green),
            ResultSlice(name: "Loss", count: losses, color: AppTheme.red),
            ResultSlice(name: "Break Even", count: even, color: .white)
        ]
        let chartValues = values.filter { $0.count > 0 }

        return AnalyticsChartCard(title: "Session Results") {
            VStack(spacing: 10) {
                Chart(chartValues) { value in
                    SectorMark(
                        angle: .value("Sessions", value.count),
                        angularInset: 0
                    )
                    .foregroundStyle(value.color)
                    .cornerRadius(0)
                    .foregroundStyle(by: .value("Result", value.name))
                }
                .chartForegroundStyleScale(
                    domain: chartValues.map(\.name),
                    range: chartValues.map(\.color)
                )
                .chartLegend(.hidden)
                .frame(height: 165)
                HStack(spacing: 14) {
                    ForEach(values) { value in
                        HStack(spacing: 5) {
                            Circle()
                                .fill(value.color)
                                .frame(width: 8, height: 8)
                            Text("\(value.name): \(value.count)")
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private var gameChart: some View {
        let values = GameType.allCases.map { type in
            GameCount(type: type.rawValue, count: completed.filter { $0.gameType == type }.count)
        }

        return AnalyticsChartCard(title: "Vehicle Distribution") {
            Chart(values) { value in
                BarMark(
                    x: .value("Game", value.type),
                    y: .value("Sessions", value.count)
                )
                .foregroundStyle(AppTheme.yellow)
            }
            .chartXAxis {
                AxisMarks { value in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3]))
                        .foregroundStyle(.white.opacity(0.08))
                    AxisTick().foregroundStyle(AppTheme.secondary)
                    AxisValueLabel {
                        if let label = value.as(String.self) {
                            Text(shortGameName(label))
                                .font(.caption2)
                                .foregroundStyle(AppTheme.secondary)
                        }
                    }
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 5)) { _ in
                    AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3]))
                        .foregroundStyle(.white.opacity(0.08))
                    AxisTick().foregroundStyle(AppTheme.secondary)
                    AxisValueLabel().foregroundStyle(AppTheme.secondary)
                }
            }
            .chartYScale(domain: 0...vehicleUpperBound)
        }
    }

    private var monthlyProfit: [MonthlyProfit] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: completed) { journey in
            calendar.date(from: calendar.dateComponents([.year, .month], from: journey.departureDate))
                ?? calendar.startOfDay(for: journey.departureDate)
        }
        return grouped
            .map { month, journeys in
                MonthlyProfit(month: month, profit: journeys.compactMap(\.finalResult).reduce(0, +))
            }
            .sorted { $0.month < $1.month }
    }

    private var profitDomain: ClosedRange<Double> {
        let profits = monthlyProfit.map(\.profit)
        guard let minimum = profits.min(), let maximum = profits.max() else { return -10...10 }
        let padding = max((maximum - minimum) * 0.2, 10)
        let lower = min(0, minimum - padding)
        let upper = max(0, maximum + padding)
        return lower...upper
    }

    private var vehicleUpperBound: Int {
        let maximum = GameType.allCases.map { type in
            completed.filter { $0.gameType == type }.count
        }.max() ?? 0
        return max(2, maximum)
    }

    private func axisCurrency(_ value: Double) -> String {
        value.formatted(
            .number
                .locale(Locale(identifier: "en_US"))
                .grouping(.automatic)
                .precision(.fractionLength(0...1))
        )
    }

    private func shortGameName(_ value: String) -> String {
        switch value {
        case GameType.blackjack.rawValue: "Blackjack"
        default: value
        }
    }

    private var disciplineCard: some View {
        let ratings = completed.compactMap(\.disciplineRating)
        let average = ratings.isEmpty ? 0 : Double(ratings.reduce(0, +)) / Double(ratings.count)
        return AppCard {
            VStack(spacing: 18) {
                Text("Discipline Score")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(average.formatted(.number.precision(.fractionLength(1))))
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .foregroundStyle(AppTheme.yellow)
                Text("out of 5.0").foregroundStyle(AppTheme.secondary)
            }
        }
    }
}

private struct AnalyticsChartCard<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 14) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                content
                    .frame(maxWidth: .infinity, minHeight: 205, maxHeight: 205)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct MonthlyProfit: Identifiable {
    let month: Date
    let profit: Double

    var id: Date { month }
}

private struct ResultSlice: Identifiable {
    let id = UUID()
    let name: String
    let count: Int
    let color: Color
}

private struct GameCount: Identifiable {
    let id = UUID()
    let type: String
    let count: Int
}

struct GarageView: View {
    @EnvironmentObject private var preferences: PreferencesStore
    @Query private var journeys: [Journey]
    @State private var showsProfile = false
    @State private var showsBudget = false
    @State private var showsNotifications = false
    @State private var selectedTrophy: Trophy?

    private var unlockedCount: Int {
        Trophy.all.filter { $0.isUnlocked(in: journeys) }.count
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    ScreenTitle(text: "Garage")
                    profileCard
                    trophiesCard
                    settingsButton("Budget Settings", icon: "dollarsign") {
                        showsBudget = true
                    }
                    settingsButton("Notification Settings", icon: "bell") {
                        showsNotifications = true
                    }
                }
                .padding(16)
            }
            .navigationBarHidden(true)
            .appScreen()
            .sheet(isPresented: $showsProfile) {
                EditProfileView()
                    .appModalPresentation()
            }
            .sheet(isPresented: $showsBudget) {
                BudgetSettingsView()
                    .appModalPresentation()
            }
            .sheet(isPresented: $showsNotifications) {
                NotificationSettingsView()
                    .appModalPresentation()
            }
            .sheet(item: $selectedTrophy) { trophy in
                TrophyDetailView(trophy: trophy, journeys: journeys)
                    .appModalPresentation()
            }
        }
    }

    private var profileCard: some View {
        AppCard {
            VStack(spacing: 18) {
                HStack(spacing: 16) {
                    ProfileAvatarView(profile: preferences.profile)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(preferences.profile.name).font(.title2.bold())
                        Text(preferences.profile.nickname).foregroundStyle(AppTheme.secondary)
                        Text(memberText)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.secondary)
                    }
                    Spacer()
                }
                Divider().overlay(.white.opacity(0.08))
                HStack {
                    profileMetric("\(driverLevel)", "Driver Level")
                    profileMetric("\(journeys.filter { $0.status == .completed }.count)", "Total Sessions")
                    profileMetric("\(unlockedCount)", "Achievements")
                }
                Button {
                    showsProfile = true
                } label: {
                    Label("Edit Profile", systemImage: "person")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private var trophiesCard: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 18) {
                Label("Road Trophies", systemImage: "medal")
                    .font(.title3.bold())
                    .foregroundStyle(.white)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 14) {
                    ForEach(Trophy.all) { trophy in
                        let unlocked = trophy.isUnlocked(in: journeys)
                        Button {
                            selectedTrophy = trophy
                        } label: {
                            VStack(spacing: 8) {
                                Text(unlocked ? trophy.emoji : "🔒")
                                    .font(.system(size: 28))
                                Text(trophy.title)
                                    .font(.caption)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.75)
                            }
                            .foregroundStyle(unlocked ? .white : AppTheme.secondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 92)
                            .background(unlocked ? AppTheme.yellow.opacity(0.18) : AppTheme.field.opacity(0.45))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(unlocked ? AppTheme.yellow : .white.opacity(0.04), lineWidth: 2)
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                        .accessibilityLabel("\(trophy.title), \(unlocked ? "unlocked" : "locked")")
                    }
                }
                Divider().overlay(.white.opacity(0.08))
                HStack {
                    Text("Unlocked:").foregroundStyle(AppTheme.secondary)
                    Spacer()
                    Text("\(unlockedCount) / \(Trophy.all.count)")
                        .foregroundStyle(AppTheme.yellow)
                        .fontWeight(.bold)
                }
            }
        }
    }

    private func profileMetric(_ value: String, _ title: String) -> some View {
        VStack(spacing: 5) {
            Text(value).font(.title.bold()).foregroundStyle(AppTheme.yellow)
            Text(title).font(.caption2).foregroundStyle(AppTheme.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func settingsButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon)
                Text(title)
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(minHeight: 50)
            .overlay(Capsule().stroke(.white.opacity(0.12)))
        }
    }

    private var memberText: String {
        "Member since \(preferences.profile.memberSince.formatted(.dateTime.month(.wide).year()))"
    }

    private var driverLevel: Int {
        max(1, journeys.filter { $0.status == .completed }.count / 10 + 1)
    }
}

struct TrophyDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let trophy: Trophy
    let journeys: [Journey]

    private var progress: Int { trophy.currentProgress(in: journeys) }
    private var unlocked: Bool { trophy.isUnlocked(in: journeys) }

    var body: some View {
        VStack(spacing: 24) {
            Text("Road Trophy").font(.title2.bold())
            ZStack {
                Circle()
                    .fill(AppTheme.yellow.opacity(unlocked ? 0.2 : 0.03))
                    .frame(width: 128, height: 128)
                Circle()
                    .stroke(unlocked ? AppTheme.yellow : AppTheme.field, lineWidth: 4)
                    .frame(width: 128, height: 128)
                Text(unlocked ? trophy.emoji : "🔒").font(.system(size: 58))
            }
            Text(trophy.title).font(.largeTitle.bold())
            Text(trophy.description).foregroundStyle(AppTheme.secondary)
            AppCard {
                VStack(spacing: 14) {
                    HStack {
                        Text("Progress").foregroundStyle(AppTheme.secondary)
                        Spacer()
                        Text("\(progress) / \(trophy.target)")
                    }
                    ProgressView(value: Double(progress), total: Double(trophy.target))
                        .tint(AppTheme.yellow)
                    Divider().overlay(.white.opacity(0.08))
                    HStack {
                        Text("Reward:").foregroundStyle(AppTheme.secondary)
                        Spacer()
                        Text("+\(trophy.reward) XP").foregroundStyle(AppTheme.yellow).bold()
                    }
                }
            }
            Button("Continue Journey") { dismiss() }
                .buttonStyle(PrimaryButtonStyle())
            Spacer()
        }
        .padding(24)
        .appScreen()
    }
}

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var preferences: PreferencesStore
    @State private var draft: Profile
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var selectedPhotoData: Data?
    @State private var removesPhoto = false
    @State private var isLoadingPhoto = false
    @State private var errorMessage: String?

    init() {
        _draft = State(initialValue: Profile())
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("Edit Profile").font(.title2.bold())
                VStack(spacing: 12) {
                    avatarPreview
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label(draft.avatarPhotoFilename == nil && selectedPhotoData == nil ? "Choose Photo" : "Change Photo", systemImage: "photo")
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    if draft.avatarPhotoFilename != nil || selectedPhotoData != nil {
                        Button("Use Car Placeholder", role: .destructive) {
                            selectedPhoto = nil
                            selectedPhotoData = nil
                            removesPhoto = true
                        }
                        .foregroundStyle(AppTheme.red)
                    }
                }
                LabeledField(title: "Name") {
                    TextField("Name", text: $draft.name)
                }
                LabeledField(title: "Nickname") {
                    TextField("Nickname", text: $draft.nickname)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bio").font(.subheadline.weight(.medium))
                    TextEditor(text: $draft.bio)
                        .frame(minHeight: 110)
                        .padding(10)
                        .scrollContentBackground(.hidden)
                        .background(AppTheme.field)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(AppTheme.red)
                }
                Spacer()
                HStack(spacing: 14) {
                    Button("Cancel") { dismiss() }.buttonStyle(SecondaryButtonStyle())
                    Button("Save") { save() }.buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(20)
            .onAppear { draft = preferences.profile }
            .onChange(of: selectedPhoto) { _, item in
                guard let item else { return }
                isLoadingPhoto = true
                Task {
                    let data = try? await item.loadTransferable(type: Data.self)
                    await MainActor.run {
                        selectedPhotoData = data
                        removesPhoto = false
                        isLoadingPhoto = false
                        if data == nil {
                            errorMessage = "The selected photo could not be loaded."
                        }
                    }
                }
            }
            .keyboardDismissToolbar()
            .appScreen()
        }
    }

    private func save() {
        guard !draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Name cannot be empty."
            return
        }
        guard !draft.nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Nickname cannot be empty."
            return
        }
        if removesPhoto {
            AvatarPhotoStore.remove(filename: draft.avatarPhotoFilename)
            draft.avatarPhotoFilename = nil
        } else if let selectedPhotoData,
                  let image = UIImage(data: selectedPhotoData),
                  let jpegData = image.preparingThumbnail(of: CGSize(width: 600, height: 600))?.jpegData(compressionQuality: 0.82) {
            do {
                draft.avatarPhotoFilename = try AvatarPhotoStore.save(
                    jpegData,
                    replacing: draft.avatarPhotoFilename
                )
            } catch {
                errorMessage = "The profile photo could not be saved."
                return
            }
        }
        preferences.profile = draft
        dismiss()
    }

    @ViewBuilder
    private var avatarPreview: some View {
        if isLoadingPhoto {
            ProgressView()
                .frame(width: 110, height: 110)
        } else if let selectedPhotoData, let image = UIImage(data: selectedPhotoData) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 110, height: 110)
                .clipShape(Circle())
                .overlay(Circle().stroke(AppTheme.yellow, lineWidth: 4))
        } else if removesPhoto {
            ProfileAvatarView(profile: Profile(), size: 110)
        } else {
            ProfileAvatarView(profile: draft, size: 110)
        }
    }
}

struct BudgetSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var preferences: PreferencesStore
    @State private var monthly = ""
    @State private var weekly = ""
    @State private var daily = ""
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("Budget Settings").font(.title2.bold())
                LabeledField(title: "Monthly Fuel Reserve ($)") {
                    TextField("1200", text: $monthly).keyboardType(.decimalPad)
                }
                LabeledField(title: "Weekly Limit ($)") {
                    TextField("300", text: $weekly).keyboardType(.decimalPad)
                }
                LabeledField(title: "Daily Limit ($)") {
                    TextField("80", text: $daily).keyboardType(.decimalPad)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(AppTheme.red)
                }
                Spacer()
                HStack(spacing: 14) {
                    Button("Cancel") { dismiss() }.buttonStyle(SecondaryButtonStyle())
                    Button("Save") { save() }.buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(20)
            .onAppear {
                monthly = String(format: "%.0f", preferences.budget.monthlyReserve)
                weekly = String(format: "%.0f", preferences.budget.weeklyLimit)
                daily = String(format: "%.0f", preferences.budget.dailyLimit)
            }
            .keyboardDismissToolbar()
            .appScreen()
        }
    }

    private func save() {
        guard
            let monthlyValue = Double(monthly), monthlyValue > 0,
            let weeklyValue = Double(weekly), weeklyValue > 0,
            let dailyValue = Double(daily), dailyValue > 0
        else {
            errorMessage = "All limits must be valid numbers greater than zero."
            return
        }
        guard dailyValue <= weeklyValue, weeklyValue <= monthlyValue else {
            errorMessage = "Daily limit must not exceed weekly, and weekly must not exceed monthly."
            return
        }
        preferences.budget = BudgetSettings(
            monthlyReserve: monthlyValue,
            weeklyLimit: weeklyValue,
            dailyLimit: dailyValue
        )
        dismiss()
    }
}

struct NotificationSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var preferences: PreferencesStore
    @State private var draft = NotificationSettings()

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text("Notification Settings").font(.title2.bold())
                toggle("Achievement Alerts", value: $draft.achievementAlerts)
                toggle("Budget Alerts", value: $draft.budgetAlerts)
                toggle("Session Reminders", value: $draft.sessionReminders)
                toggle("Weekly Reports", value: $draft.weeklyReports)
                toggle("Missed Sessions", value: $draft.missedSessions)
                Text("These preferences are stored locally. The app does not schedule system notifications.")
                    .font(.footnote)
                    .foregroundStyle(AppTheme.secondary)
                Spacer()
                HStack(spacing: 14) {
                    Button("Cancel") { dismiss() }.buttonStyle(SecondaryButtonStyle())
                    Button("Save") {
                        preferences.notifications = draft
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
            }
            .padding(20)
            .onAppear { draft = preferences.notifications }
            .appScreen()
        }
    }

    private func toggle(_ title: String, value: Binding<Bool>) -> some View {
        Toggle(title, isOn: value)
            .tint(AppTheme.yellow)
            .padding(.vertical, 5)
    }
}
