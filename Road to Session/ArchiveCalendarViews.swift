import SwiftData
import SwiftUI

struct ArchiveView: View {
    @EnvironmentObject private var appState: AppState
    @Query(sort: \Journey.departureDate, order: .reverse) private var journeys: [Journey]
    @State private var selectedJourney: Journey?

    private var recordedJourneys: [Journey] {
        journeys.filter { $0.status == .completed || $0.status == .missed }
    }

    var body: some View {
        NavigationStack {
            Group {
                if recordedJourneys.isEmpty {
                    EmptyArchiveView {
                        appState.presentsPlanner = true
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ScreenTitle(text: "Journey Archive")
                            ForEach(recordedJourneys) { journey in
                                Button {
                                    selectedJourney = journey
                                } label: {
                                    JourneyCard(journey: journey)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(16)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationBarHidden(true)
            .appScreen()
            .sheet(item: $selectedJourney) { journey in
                SessionDetailsView(journey: journey)
                    .appModalPresentation()
            }
        }
    }
}

private struct EmptyArchiveView: View {
    let create: () -> Void

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                Circle().fill(AppTheme.surface).frame(width: 96, height: 96)
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 42))
                    .foregroundStyle(AppTheme.secondary)
            }
            Text("No Journeys Recorded Yet")
                .font(.title2.bold())
            Text("Start your first road trip to see it here")
                .foregroundStyle(AppTheme.secondary)
                .multilineTextAlignment(.center)
            Button("Create First Route", action: create)
                .buttonStyle(PrimaryButtonStyle())
                .frame(maxWidth: 220)
            Spacer()
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppTheme.background)
    }
}

struct JourneyCard: View {
    let journey: Journey

    var body: some View {
        AppCard {
            VStack(spacing: 14) {
                HStack(alignment: .top) {
                    Image(systemName: "mappin.and.ellipse")
                        .foregroundStyle(AppTheme.yellow)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(journey.destination)
                            .font(.title3.bold())
                            .foregroundStyle(.white)
                        Text(journey.gameType.rawValue)
                            .foregroundStyle(AppTheme.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(AppTheme.secondary)
                }
                HStack {
                    Label(journey.departureDate.formatted(date: .abbreviated, time: .omitted), systemImage: "clock")
                    Spacer()
                    Label(durationText, systemImage: "timer")
                }
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondary)
                Divider().overlay(.white.opacity(0.08))
                HStack {
                    Text(resultText)
                        .font(.title3.bold())
                        .foregroundStyle(resultColor)
                    Spacer()
                    Text(statusText)
                        .font(.subheadline.weight(.medium))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(resultColor.opacity(0.18))
                        .foregroundStyle(resultColor)
                        .clipShape(Capsule())
                }
                if let rating = journey.disciplineRating {
                    HStack {
                        Text("Discipline:")
                            .font(.caption)
                            .foregroundStyle(AppTheme.secondary)
                        ForEach(1...5, id: \.self) { index in
                            Capsule()
                                .fill(index <= rating ? AppTheme.yellow : AppTheme.field)
                                .frame(height: 4)
                        }
                    }
                }
            }
        }
    }

    private var durationText: String {
        let hours = journey.actualDuration ?? journey.plannedDuration
        return "\(hours.formatted(.number.precision(.fractionLength(0...2))))h"
    }

    private var resultText: String {
        guard journey.status != .missed else { return "Missed" }
        let result = journey.finalResult ?? 0
        return result > 0 ? "+\(result.usd)" : result.usd
    }

    private var statusText: String {
        switch journey.status {
        case .completed:
            switch journey.resultKind {
            case .profit: "↗ Profit"
            case .loss: "↘ Loss"
            case .breakEven: "Break Even"
            }
        case .missed: "Missed"
        default: "Planned"
        }
    }

    private var resultColor: Color {
        if journey.status == .missed { return .orange }
        return switch journey.resultKind {
        case .profit: AppTheme.green
        case .loss: AppTheme.red
        case .breakEven: .white
        }
    }
}

struct SessionDetailsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    let journey: Journey

    @State private var showsEdit = false
    @State private var confirmsDelete = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    Text("Session Details").font(.title2.bold())
                    AppCard {
                        VStack(alignment: .leading, spacing: 18) {
                            Label(journey.destination, systemImage: "mappin.and.ellipse")
                                .font(.title2.bold())
                                .foregroundStyle(AppTheme.yellow)
                            infoGrid
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity)
                    if journey.status == .completed {
                        AppCard {
                            VStack(alignment: .leading, spacing: 16) {
                                HStack {
                                    Text("Results").font(.headline)
                                    Spacer()
                                    Text(resultLabel).foregroundStyle(resultColor)
                                }
                                HStack {
                                    Text("Final Result:").foregroundStyle(AppTheme.secondary)
                                    Spacer()
                                    Text(resultValue).font(.title.bold()).foregroundStyle(resultColor)
                                }
                                if let rating = journey.disciplineRating {
                                    Text("Discipline Rating:").foregroundStyle(AppTheme.secondary)
                                    HStack {
                                        ForEach(1...5, id: \.self) { index in
                                            Capsule()
                                                .fill(index <= rating ? AppTheme.yellow : AppTheme.field)
                                                .frame(height: 7)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    if !journey.notes.isEmpty || !journey.journalEntry.isEmpty {
                        AppCard {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Notes").font(.headline)
                                Text(journey.journalEntry.isEmpty ? journey.notes : journey.journalEntry)
                                    .foregroundStyle(AppTheme.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                    HStack(spacing: 12) {
                        Button("Duplicate") { duplicate() }
                            .buttonStyle(SecondaryButtonStyle())
                        Button("Edit") { showsEdit = true }
                            .buttonStyle(SecondaryButtonStyle())
                        Button("Delete", role: .destructive) { confirmsDelete = true }
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(AppTheme.red)
                            .clipShape(Capsule())
                    }
                }
                .padding(20)
            }
            .navigationBarHidden(true)
            .appScreen()
            .sheet(isPresented: $showsEdit) {
                PlannerView(journey: journey)
                    .appModalPresentation()
            }
            .alert("Delete Journey?", isPresented: $confirmsDelete) {
                Button("Cancel", role: .cancel) {}
                Button("Delete", role: .destructive) {
                    modelContext.delete(journey)
                    try? modelContext.save()
                    dismiss()
                }
            } message: {
                Text("This action cannot be undone.")
            }
        }
    }

    private var infoGrid: some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 18) {
            GridRow {
                detail("Game Type", journey.gameType.rawValue)
                detail("Date & Time", journey.departureDate.formatted(date: .abbreviated, time: .shortened))
            }
            GridRow {
                detail("Budget", journey.budget.usd)
                detail("Profit Goal", journey.profitGoal?.usd ?? "None")
            }
            GridRow {
                detail("Duration", "\(journey.plannedDuration.formatted())h")
                detail("Status", journey.status.rawValue.capitalized)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detail(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.subheadline).foregroundStyle(AppTheme.secondary)
            Text(value).font(.subheadline.bold()).foregroundStyle(.white)
        }
    }

    private var resultLabel: String {
        switch journey.resultKind {
        case .profit: "↗ Profit"
        case .loss: "↘ Loss"
        case .breakEven: "Break Even"
        }
    }

    private var resultColor: Color {
        switch journey.resultKind {
        case .profit: AppTheme.green
        case .loss: AppTheme.red
        case .breakEven: .white
        }
    }

    private var resultValue: String {
        let result = journey.finalResult ?? 0
        return result > 0 ? "+\(result.usd)" : result.usd
    }

    private func duplicate() {
        let copy = Journey(
            departureDate: max(Date(), journey.departureDate),
            gameType: journey.gameType,
            destination: journey.destination,
            budget: journey.budget,
            profitGoal: journey.profitGoal,
            plannedDuration: journey.plannedDuration,
            notes: journey.notes
        )
        modelContext.insert(copy)
        try? modelContext.save()
        dismiss()
        appState.selectedTab = .planner
    }
}

struct CalendarView: View {
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    @Query(sort: \Journey.departureDate) private var journeys: [Journey]
    @State private var displayedMonth = Calendar.current.startOfMonth(for: .now)
    @State private var selectedDate: Date?
    @State private var createsOnDate: Date?

    private let columns = Array(repeating: GridItem(.flexible()), count: 7)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    ScreenTitle(text: "Road Calendar")
                    AppCard {
                        VStack(spacing: 18) {
                            HStack {
                                Button { changeMonth(-1) } label: { Image(systemName: "chevron.left") }
                                Spacer()
                                Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
                                    .font(.headline)
                                Spacer()
                                Button { changeMonth(1) } label: { Image(systemName: "chevron.right") }
                            }
                            LazyVGrid(columns: columns, spacing: 14) {
                                ForEach(Calendar.current.shortWeekdaySymbols, id: \.self) {
                                    Text($0).font(.caption.bold()).foregroundStyle(AppTheme.secondary)
                                }
                                ForEach(monthCells.indices, id: \.self) { index in
                                    if let date = monthCells[index] {
                                        Button {
                                            if journeys(on: date).isEmpty {
                                                createsOnDate = date
                                            } else {
                                                selectedDate = date
                                            }
                                        } label: {
                                            dayCell(date)
                                        }
                                        .buttonStyle(.plain)
                                    } else {
                                        Color.clear.frame(height: 40)
                                    }
                                }
                            }
                        }
                    }
                    legend
                }
                .padding(16)
            }
            .navigationBarHidden(true)
            .appScreen()
            .onAppear { markMissedJourneys() }
            .sheet(item: $selectedDate) { date in
                DayJourneysView(date: date, journeys: journeys(on: date))
                    .appModalPresentation()
            }
            .sheet(item: $createsOnDate, onDismiss: {
                appState.presentPendingJourney()
            }) { date in
                PlannerView(initialDate: Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date)
                    .appModalPresentation()
            }
        }
    }

    private var monthCells: [Date?] {
        let calendar = Calendar.current
        guard let range = calendar.range(of: .day, in: .month, for: displayedMonth) else { return [] }
        let weekday = calendar.component(.weekday, from: displayedMonth)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        return Array(repeating: nil, count: leading) + range.compactMap {
            calendar.date(byAdding: .day, value: $0 - 1, to: displayedMonth)
        }.map(Optional.some)
    }

    private func dayCell(_ date: Date) -> some View {
        let items = journeys(on: date)
        let color = statusColor(for: items)
        return ZStack {
            Circle()
                .stroke(color ?? .clear, lineWidth: 2)
                .background(Circle().fill(color?.opacity(0.1) ?? .clear))
            Text(date.formatted(.dateTime.day()))
                .foregroundStyle(.white)
        }
        .frame(width: 40, height: 40)
        .accessibilityLabel("\(date.formatted(date: .long, time: .omitted)), \(items.count) journeys")
    }

    private var legend: some View {
        AppCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("Legend").font(.title3.bold())
                Grid(alignment: .leading, horizontalSpacing: 26, verticalSpacing: 14) {
                    GridRow {
                        legendItem("Planned", .blue)
                        legendItem("Profit", AppTheme.green)
                    }
                    GridRow {
                        legendItem("Loss", AppTheme.red)
                        legendItem("Break Even", .white)
                    }
                    GridRow {
                        legendItem("Missed", .orange)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func legendItem(_ title: String, _ color: Color) -> some View {
        Label {
            Text(title)
        } icon: {
            Circle().stroke(color, lineWidth: 2).frame(width: 22, height: 22)
        }
    }

    private func journeys(on date: Date) -> [Journey] {
        journeys.filter { Calendar.current.isDate($0.departureDate, inSameDayAs: date) }
    }

    private func statusColor(for items: [Journey]) -> Color? {
        if items.contains(where: { $0.status == .active || $0.status == .planned }) { return .blue }
        if items.contains(where: { $0.status == .missed }) { return .orange }
        if items.contains(where: { ($0.finalResult ?? 0) < 0 }) { return AppTheme.red }
        if items.contains(where: { ($0.finalResult ?? 0) > 0 }) { return AppTheme.green }
        if !items.isEmpty { return .white }
        return nil
    }

    private func changeMonth(_ amount: Int) {
        displayedMonth = Calendar.current.date(byAdding: .month, value: amount, to: displayedMonth) ?? displayedMonth
    }

    private func markMissedJourneys() {
        let today = Calendar.current.startOfDay(for: .now)
        var changed = false
        for journey in journeys where journey.status == .planned && journey.departureDate < today {
            journey.status = .missed
            changed = true
        }
        if changed { try? modelContext.save() }
    }
}

struct DayJourneysView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    let date: Date
    let journeys: [Journey]
    @State private var selectedJourney: Journey?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text(date.formatted(date: .long, time: .omitted))
                        .font(.title2.bold())
                    ForEach(journeys) { journey in
                        Button {
                            if journey.status == .planned {
                                selectedJourney = journey
                            } else {
                                selectedJourney = journey
                            }
                        } label: {
                            JourneyCard(journey: journey)
                        }
                        .buttonStyle(.plain)
                    }
                    Button("Add Another Journey") {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            appState.presentsPlanner = true
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                }
                .padding(20)
            }
            .navigationBarHidden(true)
            .appScreen()
            .sheet(item: $selectedJourney) { journey in
                PlannedJourneyActionsView(journey: journey)
                    .appModalPresentation()
            }
            .onChange(of: appState.activeJourney?.id) { _, activeJourneyID in
                if activeJourneyID != nil {
                    dismiss()
                }
            }
        }
    }
}

struct PlannedJourneyActionsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var appState: AppState
    let journey: Journey
    @State private var showsEdit = false
    @State private var confirmsDelete = false

    var body: some View {
        if journey.status == .planned {
            NavigationStack {
                VStack(spacing: 20) {
                    JourneyCard(journey: journey)
                    Button("Start Journey") {
                        appState.start(journey)
                        try? modelContext.save()
                        dismiss()
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button("Edit Route") { showsEdit = true }
                        .buttonStyle(SecondaryButtonStyle())
                    Button("Mark as Missed") {
                        journey.status = .missed
                        try? modelContext.save()
                        dismiss()
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    Button("Delete Journey", role: .destructive) { confirmsDelete = true }
                        .foregroundStyle(AppTheme.red)
                    Spacer()
                }
                .padding(20)
                .appScreen()
                .sheet(isPresented: $showsEdit) {
                    PlannerView(journey: journey)
                        .appModalPresentation()
                }
                .alert("Delete Journey?", isPresented: $confirmsDelete) {
                    Button("Cancel", role: .cancel) {}
                    Button("Delete", role: .destructive) {
                        modelContext.delete(journey)
                        try? modelContext.save()
                        dismiss()
                    }
                }
            }
        } else {
            SessionDetailsView(journey: journey)
        }
    }
}

private extension Calendar {
    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? date
    }
}

extension Date: @retroactive Identifiable {
    public var id: TimeInterval { timeIntervalSinceReferenceDate }
}
