import SwiftData
import SwiftUI

struct PlannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var preferences: PreferencesStore

    private let journey: Journey?
    @State private var departureDate: Date
    @State private var gameType: GameType
    @State private var destination: String
    @State private var budgetText: String
    @State private var profitGoalText: String
    @State private var durationText: String
    @State private var notes: String
    @State private var errorMessage: String?
    @State private var budgetWarning: String?
    @State private var pendingStart = false

    init(journey: Journey? = nil, initialDate: Date = .now) {
        self.journey = journey
        _departureDate = State(initialValue: journey?.departureDate ?? initialDate)
        _gameType = State(initialValue: journey?.gameType ?? .crash)
        _destination = State(initialValue: journey?.destination ?? "")
        _budgetText = State(initialValue: journey.map { String(format: "%.0f", $0.budget) } ?? "500")
        _profitGoalText = State(initialValue: journey?.profitGoal.map { String(format: "%.0f", $0) } ?? "200")
        _durationText = State(initialValue: journey.map { String(format: "%.2g", $0.plannedDuration) } ?? "4")
        _notes = State(initialValue: journey?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    ScreenTitle(text: journey == nil ? "Plan Your Route" : "Edit Route")
                    AppCard {
                        VStack(spacing: 20) {
                            HStack(alignment: .top, spacing: 16) {
                                LabeledControl(title: "Departure Date") {
                                    DatePicker("", selection: $departureDate, displayedComponents: .date)
                                        .labelsHidden()
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                LabeledControl(title: "Departure Time") {
                                    DatePicker("", selection: $departureDate, displayedComponents: .hourAndMinute)
                                        .labelsHidden()
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            LabeledControl(title: "Game Type") {
                                Picker("Game Type", selection: $gameType) {
                                    ForEach(GameType.allCases) { type in
                                        Text(type.rawValue).tag(type)
                                    }
                                }
                                .pickerStyle(.menu)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            LabeledField(title: "Destination", icon: "mappin.and.ellipse") {
                                TextField("e.g., Bellagio, Vegas", text: $destination)
                                    .textInputAutocapitalization(.words)
                            }
                            HStack(alignment: .top, spacing: 16) {
                                LabeledField(title: "Budget", icon: "dollarsign") {
                                    TextField("500", text: $budgetText)
                                        .keyboardType(.decimalPad)
                                }
                                LabeledField(title: "Profit Goal", icon: "scope", iconColor: AppTheme.green) {
                                    TextField("Optional", text: $profitGoalText)
                                        .keyboardType(.decimalPad)
                                }
                            }
                            LabeledField(title: "Duration (hours)", icon: "clock") {
                                TextField("4", text: $durationText)
                                    .keyboardType(.decimalPad)
                            }
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Notes").font(.subheadline.weight(.medium))
                                TextEditor(text: $notes)
                                    .frame(minHeight: 100)
                                    .padding(10)
                                    .scrollContentBackground(.hidden)
                                    .background(AppTheme.field)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    HStack(spacing: 16) {
                        Button("Cancel") { dismiss() }
                            .buttonStyle(SecondaryButtonStyle())
                        Button(primaryTitle) { validateAndSave() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(16)
            }
            .navigationBarHidden(true)
            .keyboardDismissToolbar()
            .appScreen()
            .alert("Budget Limit", isPresented: Binding(
                get: { budgetWarning != nil },
                set: { if !$0 { budgetWarning = nil } }
            )) {
                Button("Cancel", role: .cancel) { budgetWarning = nil }
                Button("Continue") {
                    budgetWarning = nil
                    persist(startNow: pendingStart)
                }
            } message: {
                Text(budgetWarning ?? "")
            }
        }
    }

    private var shouldStartNow: Bool {
        departureDate <= Date().addingTimeInterval(5 * 60) && journey == nil
    }

    private var primaryTitle: String {
        if journey != nil { return "Save Changes" }
        return shouldStartNow ? "Start Journey" : "Schedule Journey"
    }

    private func validateAndSave() {
        let trimmed = destination.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Enter a destination."
            return
        }
        guard let budget = Double(budgetText.replacingOccurrences(of: ",", with: ".")), budget > 0 else {
            errorMessage = "Enter a budget greater than zero."
            return
        }
        guard let duration = Double(durationText.replacingOccurrences(of: ",", with: ".")), duration > 0 else {
            errorMessage = "Enter a duration greater than zero."
            return
        }
        errorMessage = nil
        pendingStart = shouldStartNow

        var warnings: [String] = []
        if budget > preferences.budget.dailyLimit {
            warnings.append("This journey exceeds your daily limit of \(preferences.budget.dailyLimit.usd).")
        }
        if budget > preferences.budget.weeklyLimit {
            warnings.append("It also exceeds your weekly limit of \(preferences.budget.weeklyLimit.usd).")
        }
        if budget > preferences.budget.monthlyReserve {
            warnings.append("It is above your monthly reserve of \(preferences.budget.monthlyReserve.usd).")
        }
        if warnings.isEmpty {
            persist(startNow: pendingStart)
        } else {
            budgetWarning = warnings.joined(separator: " ")
        }
    }

    private func persist(startNow: Bool) {
        guard
            let budget = Double(budgetText.replacingOccurrences(of: ",", with: ".")),
            let duration = Double(durationText.replacingOccurrences(of: ",", with: "."))
        else { return }
        let goal = Double(profitGoalText.replacingOccurrences(of: ",", with: "."))

        let savedJourney: Journey
        if let journey {
            journey.departureDate = departureDate
            journey.gameType = gameType
            journey.destination = destination.trimmingCharacters(in: .whitespacesAndNewlines)
            journey.budget = budget
            journey.profitGoal = goal
            journey.plannedDuration = duration
            journey.notes = notes
            savedJourney = journey
        } else {
            savedJourney = Journey(
                departureDate: departureDate,
                gameType: gameType,
                destination: destination.trimmingCharacters(in: .whitespacesAndNewlines),
                budget: budget,
                profitGoal: goal,
                plannedDuration: duration,
                notes: notes
            )
            modelContext.insert(savedJourney)
        }

        if startNow {
            appState.prepareToStart(savedJourney)
        }
        try? modelContext.save()
        dismiss()
    }
}

struct LiveSessionView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var currentResult: Double
    @State private var resultText: String
    @State private var showsCompletion = false

    let journey: Journey

    init(journey: Journey) {
        self.journey = journey
        let result = journey.finalResult ?? 0
        _currentResult = State(initialValue: result)
        _resultText = State(initialValue: String(format: "%.0f", result))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    HStack {
                        ScreenTitle(text: "Live Session")
                        Button {
                            appState.selectedTab = .garage
                        } label: {
                            Image(systemName: "gearshape")
                                .font(.title2)
                        }
                        .accessibilityLabel("Open Garage")
                    }

                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        AppCard {
                            VStack(spacing: 18) {
                                Text("Trip Timer")
                                    .foregroundStyle(AppTheme.secondary)
                                Text(elapsed(at: context.date).clockText)
                                    .font(.system(size: 54, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(AppTheme.yellow)
                                    .minimumScaleFactor(0.7)
                                HStack {
                                    metric(title: "Fuel Gauge", icon: "dollarsign", value: journey.budget.usd, detail: lossDetail, color: .white)
                                    Spacer()
                                    metric(title: "Target", icon: "chart.line.uptrend.xyaxis", value: (journey.profitGoal ?? 0).usd, detail: targetDetail, color: AppTheme.green)
                                }
                                Divider().overlay(.white.opacity(0.08))
                                ProgressView(value: min(elapsed(at: context.date) / max(journey.plannedDuration * 3600, 1), 1))
                                    .tint(AppTheme.yellow)
                            }
                        }
                    }

                    AppCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Current Result")
                                .font(.headline)
                            HStack {
                                Button {
                                    updateResult(by: -5)
                                } label: {
                                    Image(systemName: "minus")
                                        .frame(width: 44, height: 44)
                                }
                                .buttonStyle(.bordered)
                                TextField("0", text: $resultText)
                                    .keyboardType(.numbersAndPunctuation)
                                    .multilineTextAlignment(.center)
                                    .font(.title2.bold())
                                    .onChange(of: resultText) { _, value in
                                        currentResult = Double(value.replacingOccurrences(of: ",", with: ".")) ?? 0
                                        journey.finalResult = currentResult
                                    }
                                Button {
                                    updateResult(by: 5)
                                } label: {
                                    Image(systemName: "plus")
                                        .frame(width: 44, height: 44)
                                }
                                .buttonStyle(.bordered)
                            }
                            .foregroundStyle(currentResult >= 0 ? AppTheme.green : AppTheme.red)
                        }
                    }

                    AppCard {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Quick Notes").font(.headline)
                            TextEditor(text: Binding(
                                get: { journey.notes },
                                set: { journey.notes = $0 }
                            ))
                            .frame(minHeight: 90)
                            .padding(8)
                            .scrollContentBackground(.hidden)
                            .background(AppTheme.field)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }

                    HStack(spacing: 16) {
                        Button {
                            togglePause()
                        } label: {
                            Label(journey.pausedAt == nil ? "Pause" : "Resume", systemImage: journey.pausedAt == nil ? "pause" : "play")
                        }
                        .buttonStyle(SecondaryButtonStyle())

                        Button {
                            journey.finalResult = currentResult
                            try? modelContext.save()
                            showsCompletion = true
                        } label: {
                            Label("Finish Session", systemImage: "stop.circle")
                        }
                        .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(16)
            }
            .navigationBarHidden(true)
            .keyboardDismissToolbar()
            .appScreen()
            .sheet(isPresented: $showsCompletion) {
                CompletionView(journey: journey, elapsedSeconds: elapsed(at: .now))
                    .appModalPresentation()
            }
            .onChange(of: scenePhase) { _, phase in
                if phase != .active {
                    journey.finalResult = currentResult
                    try? modelContext.save()
                }
            }
            .onDisappear {
                journey.finalResult = currentResult
                try? modelContext.save()
            }
        }
    }

    private var lossDetail: String {
        let loss = min(max(-currentResult, 0), journey.budget)
        return "-\(loss.usd) used"
    }

    private var targetDetail: String {
        guard let target = journey.profitGoal, target > 0 else { return "No target" }
        return "\(Int(max(currentResult / target, 0) * 100))% reached"
    }

    private func metric(title: String, icon: String, value: String, detail: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondary)
            Text(value).font(.title.bold()).foregroundStyle(color)
            Text(detail).font(.caption).foregroundStyle(currentResult >= 0 ? AppTheme.green : AppTheme.red)
        }
    }

    private func elapsed(at date: Date) -> TimeInterval {
        guard let startedAt = journey.startedAt else { return 0 }
        let end = journey.pausedAt ?? date
        return max(end.timeIntervalSince(startedAt) - journey.pausedSeconds, 0)
    }

    private func updateResult(by amount: Double) {
        currentResult += amount
        resultText = String(format: "%.0f", currentResult)
        journey.finalResult = currentResult
    }

    private func togglePause() {
        if let pausedAt = journey.pausedAt {
            journey.pausedSeconds += Date().timeIntervalSince(pausedAt)
            journey.pausedAt = nil
        } else {
            journey.pausedAt = .now
        }
        try? modelContext.save()
    }
}

struct CompletionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState

    let journey: Journey
    let elapsedSeconds: TimeInterval
    @State private var resultText: String
    @State private var journalEntry: String
    @State private var rating: Int
    @State private var errorMessage: String?

    init(journey: Journey, elapsedSeconds: TimeInterval) {
        self.journey = journey
        self.elapsedSeconds = elapsedSeconds
        _resultText = State(initialValue: String(format: "%.0f", journey.finalResult ?? 0))
        _journalEntry = State(initialValue: journey.journalEntry)
        _rating = State(initialValue: journey.disciplineRating ?? 3)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Text("Complete Your Journey")
                        .font(.title2.bold())
                    LabeledField(title: "Final Result ($)") {
                        TextField("0", text: $resultText)
                            .keyboardType(.numbersAndPunctuation)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Journal Entry").font(.subheadline.weight(.medium))
                        TextEditor(text: $journalEntry)
                            .frame(minHeight: 120)
                            .padding(10)
                            .scrollContentBackground(.hidden)
                            .background(AppTheme.field)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Discipline Rating").font(.subheadline.weight(.medium))
                        HStack {
                            ForEach(1...5, id: \.self) { value in
                                Button {
                                    rating = value
                                } label: {
                                    Text("\(value)")
                                        .font(.headline)
                                        .foregroundStyle(value <= rating ? .black : AppTheme.secondary)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 48)
                                        .background(value <= rating ? AppTheme.yellow : AppTheme.surface)
                                        .clipShape(Circle())
                                }
                                .accessibilityLabel("Discipline \(value) of 5")
                            }
                        }
                    }
                    AppCard {
                        VStack(spacing: 12) {
                            summaryRow("Duration", elapsedSeconds.clockText)
                            summaryRow("Result", Double(resultText) ?? 0 >= 0 ? "+\((Double(resultText) ?? 0).usd)" : (Double(resultText) ?? 0).usd, color: (Double(resultText) ?? 0) >= 0 ? AppTheme.green : AppTheme.red)
                        }
                    }
                    if let errorMessage {
                        Text(errorMessage).foregroundStyle(AppTheme.red)
                    }
                    HStack(spacing: 14) {
                        Button("Cancel") { dismiss() }
                            .buttonStyle(SecondaryButtonStyle())
                        Button("Save To Journal") { save() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                }
                .padding(20)
            }
            .keyboardDismissToolbar()
            .appScreen()
        }
    }

    private func summaryRow(_ title: String, _ value: String, color: Color = .white) -> some View {
        HStack {
            Text(title).foregroundStyle(AppTheme.secondary)
            Spacer()
            Text(value).foregroundStyle(color).fontWeight(.semibold)
        }
    }

    private func save() {
        guard let result = Double(resultText.replacingOccurrences(of: ",", with: ".")) else {
            errorMessage = "Enter a valid final result."
            return
        }
        journey.finalResult = result
        journey.actualDuration = elapsedSeconds / 3600
        journey.journalEntry = journalEntry.trimmingCharacters(in: .whitespacesAndNewlines)
        journey.disciplineRating = rating
        journey.pausedAt = nil
        journey.status = .completed
        try? modelContext.save()
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            appState.activeJourney = nil
            appState.selectedTab = .archive
        }
    }
}

private extension TimeInterval {
    var clockText: String {
        let total = Int(self)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
    }
}
