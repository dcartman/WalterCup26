import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel = WorldCupViewModel()
    @State private var scrollToSectionID: String?

    @State private var showTeamFilter = false
    @State private var showGroupFilter = false
    @State private var showVenueFilter = false
    @State private var teamSearchText = ""
    @State private var venueSearchText = ""
    @State private var initialScrollDone = false
    @State private var autoRefreshTask: Task<Void, Never>?
    @State private var showingSettings = false

    /// Any game currently live (🔴 prefix)
    private var hasLiveGames: Bool {
        viewModel.matches.contains { $0.status.text.hasPrefix("\u{1F534}") }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Title Bar
                titleBar

                // View Mode Picker
                Picker("View", selection: $viewModel.viewMode) {
                    ForEach(ViewMode.allCases, id: \.self) { mode in
                        Text(mode.localizedString).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color(red: 0x1A/255, green: 0x1A/255, blue: 0x2E/255))
                .onAppear {
                    let selectedBg = UIColor.white
                    let selectedText = UIColor(red: 0x1A/255, green: 0x1A/255, blue: 0x2E/255, alpha: 1)
                    let normalText = UIColor.white
                    UISegmentedControl.appearance().selectedSegmentTintColor = selectedBg
                    UISegmentedControl.appearance().setTitleTextAttributes([.foregroundColor: selectedText], for: .selected)
                    UISegmentedControl.appearance().setTitleTextAttributes([.foregroundColor: normalText], for: .normal)
                }

                switch viewModel.viewMode {
                case .matches:
                    matchesContent
                case .standings:
                    standingsContent
                case .bracket:
                    bracketContent
                }
            }
            .background(Color(.systemGroupedBackground))
            .ignoresSafeArea(edges: .top)
                                    .task {
                guard !initialScrollDone else { return }
                initialScrollDone = true
                AppLog.info("UI", "ContentView appeared")
                viewModel.modelContext = modelContext
                await viewModel.initialLoad()
                // Yield to let SwiftUI render the section views before scrolling
                try? await Task.sleep(for: .milliseconds(100))
                let target = viewModel.scrollTargetForCurrentFilters()
                scrollToSectionID = target
            }
            // Auto-refresh: 60s when live, 300s when idle
            .task {
                autoRefreshTask = Task {
                    while !Task.isCancelled {
                        let interval: Duration = hasLiveGames ? .seconds(60) : .seconds(300)
                        try? await Task.sleep(for: interval)
                        guard !Task.isCancelled else { break }
                        AppLog.info("UI", "auto-refresh (interval=\(interval))")
                        await viewModel.refresh()
                    }
                }
            }
            .onDisappear {
                autoRefreshTask?.cancel()
                autoRefreshTask = nil
            }
                                                .onChange(of: viewModel.viewMode) { _, newMode in
                if newMode == .matches, let saved = viewModel.lastScrolledSectionID {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(100))
                        guard !Task.isCancelled else { return }
                        scrollToSectionID = saved
                    }
                }
            }
        }
    }

    // MARK: - Scroll to Today

    // MARK: - Matches Content

    @ViewBuilder
    private var matchesContent: some View {
        VStack(spacing: 0) {
            if viewModel.groupedGames.isEmpty && !viewModel.isLoading {
                emptyView
            } else {
                VStack(spacing: 0) {
                    filterBar
                    matchList
                }
            }
            statusBar
        }
        .overlay {
            if viewModel.isLoading {
                loadingOverlay
            }
        }
        .navigationDestination(for: Match.self) { game in
            MatchDetailView(game: game, viewModel: viewModel)
        }
    }

    // MARK: - Standings Content

    @ViewBuilder
    private var standingsContent: some View {
        VStack(spacing: 0) {
            if viewModel.isLoadingStandings {
                VStack(spacing: 12) {
                    Spacer()
                    ProgressView()
                        .controlSize(.large)
                    Text("Loading standings...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let err = viewModel.standingsError {
                VStack(spacing: 12) {
                    Spacer()
                    Text("\u{26A0} \(err)")
                        .font(.body)
                        .foregroundColor(.secondary)
                    Button("Retry") {
                        Task { await viewModel.loadStandings() }
                    }
                    .buttonStyle(.bordered)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if viewModel.standings.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Text("No standings data")
                        .font(.body)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                StandingsView(groups: viewModel.standings, advancementStatus: viewModel.advancementStatus)
            }
        }
        .task {
            await viewModel.loadStandings()
        }
    }

    // MARK: - Bracket Content

    @ViewBuilder
    private var bracketContent: some View {
        Group {
            if viewModel.bracketRounds.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Text("No bracket data")
                        .font(.body)
                        .foregroundColor(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                BracketView(rounds: viewModel.bracketRounds, viewModel: viewModel)
            }
        }
        .task {
            await viewModel.loadStandings()
        }
    }

    // MARK: - Title Bar

    private var titleBar: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Text("\u{26BD} World Cup 2026")
                    .font(.title.weight(.bold))
                    .foregroundColor(.white)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, safeAreaTop + 8)
            .padding(.bottom, 4)
        }
        .background(Color(red: 0x1A/255, green: 0x1A/255, blue: 0x2E/255))
    }

    // MARK: - Sectioned Match List with ScrollReader

    private var matchList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(displayGames, id: \.dateString) { section in
                        VStack(spacing: 0) {
                            // Date header
                            HStack {
                                Text(section.label)
                                    .font(.title2.weight(.bold))
                                    .foregroundColor(.primary)
                                    .id(section.dateString)
                                    .onAppear { viewModel.lastScrolledSectionID = section.dateString }
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, 12)
                            .padding(.bottom, 4)
                            .background(Color(.secondarySystemGroupedBackground))

                            // Games
                            ForEach(Array(section.games.enumerated()), id: \.element.id) { idx, game in
                                NavigationLink(value: game) {
                                    MatchRowView(game: game)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                }
                                .buttonStyle(.plain)

                                if idx < section.games.count - 1 {
                                    Divider()
                                        .padding(.leading, 60)
                                }
                            }
                        }
                        .background(Color(.secondarySystemGroupedBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .padding(.horizontal, 8)
                    }
                }
                .padding(.vertical, 4)
            }
            .background(Color(.systemGroupedBackground))
            .refreshable {
                await viewModel.refresh()
            }
            .onChange(of: scrollToSectionID) { target in
                guard let target = target else { return }
                withAnimation { proxy.scrollTo(target, anchor: .top) }
                scrollToSectionID = nil
            }
        }
    }

    // MARK: - Empty / Loading

    private var emptyView: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("\u{1F3F4}\u{E0067}\u{E0062}\u{E0077}\u{E006C}\u{E0073}\u{E007F}")
                .font(.largeTitle)
            Text("No matches found")
                .font(.body)
                .foregroundColor(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var loadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .transition(.opacity)

            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                Text(viewModel.statusMessage.isEmpty ? "Loading..." : viewModel.statusMessage)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .shadow(radius: 12)
            .padding(.horizontal, 40)
        }
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.2), value: viewModel.isLoading)
    }

    // MARK: - Status Bar

    private var statusBar: some View {
        ZStack(alignment: .trailing) {
            Text(viewModel.statusMessage)
                .font(.caption)
                .foregroundColor(Color(red: 0xA0/255, green: 0xA0/255, blue: 0xB0/255))
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.leading)
                .padding(.vertical, 6)

            HStack {
                Button(action: {
                    showingSettings = true
                }) {
                    Image(systemName: "gearshape")
                        .font(.title2.weight(.bold))
                        .foregroundColor(.white)
                }

                Button(action: {
                    Task { await viewModel.refresh() }
                }) {
                    Text("\u{21BB}")
                        .font(.title2.weight(.bold))
                        .foregroundColor(.white)
                }
            }
            .padding(.trailing, 6)
        }
        .background(Color(red: 0x1A/255, green: 0x1A/255, blue: 0x2E/255))
    }

    // MARK: - Display Games (respects filters)

    private var displayGames: [GameSection] {
        viewModel.hasActiveFilters ? viewModel.filteredGroupedGames : viewModel.groupedGames
    }

    // MARK: - Filter Bar

    @ViewBuilder
    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(
                    label: LocalizedString.contentFilterTeam,
                    active: viewModel.filterTeam,
                    action: { showTeamFilter = true }
                )
                filterChip(
                    label: LocalizedString.contentFilterGroup,
                    active: viewModel.filterGroup,
                    action: { showGroupFilter = true }
                )
                filterChip(
                    label: LocalizedString.contentFilterVenue,
                    active: viewModel.filterVenue,
                    action: { showVenueFilter = true }
                )
                if viewModel.hasActiveFilters {
                    Button(action: {
                        viewModel.clearFilters()
                        scrollToSectionID = viewModel.scrollTargetForCurrentFilters()
                    }) {
                        Text("\u{2715} \(LocalizedString.contentFilterClear)")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
        .background(Color(.systemGroupedBackground))
        // Sheets
        .sheet(isPresented: $showTeamFilter) {
            teamFilterSheet
        }
        .sheet(isPresented: $showGroupFilter) {
            groupFilterSheet
        }
        .sheet(isPresented: $showVenueFilter) {
            venueFilterSheet
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
    }

    private func filterChip(label: String, active: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(active.map { "\(label): \($0)" } ?? "+ \(label)")
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                if active != nil {
                    Text("\u{25BE}")
                        .font(.caption)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(active != nil ? Color(red: 0x1A/255, green: 0x1A/255, blue: 0x2E/255).opacity(0.12) : Color(.systemGray5))
            .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Filter Sheets

    private var teamFilterSheet: some View {
        NavigationStack {
            List {
                if !viewModel.availableTeams.isEmpty {
                    Section {
                        ForEach(viewModel.availableTeams.filter {
                            teamSearchText.isEmpty || $0.localizedCaseInsensitiveContains(teamSearchText)
                        }, id: \.self) { team in
                            Button(action: {
                                if viewModel.filterTeam == team { viewModel.filterTeam = nil } else { viewModel.filterTeam = team }
                                showTeamFilter = false
                                scrollToSectionID = viewModel.scrollTargetForCurrentFilters()
                            }) {
                                HStack {
                                    Text(team)
                                        .foregroundColor(.primary)
                                    Spacer()
                                    if viewModel.filterTeam == team {
                                        Image(systemName: "checkmark")
                                            .foregroundColor(.accentColor)
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Text("No teams available")
                        .foregroundColor(.secondary)
                }
            }
            .searchable(text: $teamSearchText, prompt: "Search teams...")
            .navigationTitle("Filter by Team")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showTeamFilter = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Clear") {
                        viewModel.filterTeam = nil
                        showTeamFilter = false
                        scrollToSectionID = viewModel.scrollTargetForCurrentFilters()
                    }
                }
            }
        }
    }

    private var groupFilterSheet: some View {
        NavigationStack {
            List {
                if !viewModel.availableGroups.isEmpty {
                    Section {
                        ForEach(viewModel.availableGroups, id: \.self) { group in
                            Button(action: {
                                if viewModel.filterGroup == group { viewModel.filterGroup = nil } else { viewModel.filterGroup = group }
                                showGroupFilter = false
                                scrollToSectionID = viewModel.scrollTargetForCurrentFilters()
                            }) {
                                HStack {
                                    Text("Group \(group)")
                                        .foregroundColor(.primary)
                                    Spacer()
                                    if viewModel.filterGroup == group {
                                        Image(systemName: "checkmark")
                                            .foregroundColor(.accentColor)
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Text("No groups available")
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Filter by Group")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showGroupFilter = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Clear") {
                        viewModel.filterGroup = nil
                        showGroupFilter = false
                        scrollToSectionID = viewModel.scrollTargetForCurrentFilters()
                    }
                }
            }
        }
    }

    private var venueFilterSheet: some View {
        NavigationStack {
            List {
                if !viewModel.availableVenues.isEmpty {
                    Section {
                        ForEach(viewModel.availableVenues.filter {
                            venueSearchText.isEmpty || $0.localizedCaseInsensitiveContains(venueSearchText)
                        }, id: \.self) { venue in
                            Button(action: {
                                if viewModel.filterVenue == venue { viewModel.filterVenue = nil } else { viewModel.filterVenue = venue }
                                showVenueFilter = false
                                scrollToSectionID = viewModel.scrollTargetForCurrentFilters()
                            }) {
                                HStack {
                                    Text(venue)
                                        .foregroundColor(.primary)
                                    Spacer()
                                    if viewModel.filterVenue == venue {
                                        Image(systemName: "checkmark")
                                            .foregroundColor(.accentColor)
                                    }
                                }
                            }
                        }
                    }
                } else {
                    Text("No venues available")
                        .foregroundColor(.secondary)
                }
            }
            .searchable(text: $venueSearchText, prompt: "Search venues...")
            .navigationTitle("Filter by Venue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showVenueFilter = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Clear") {
                        viewModel.filterVenue = nil
                        showVenueFilter = false
                        scrollToSectionID = viewModel.scrollTargetForCurrentFilters()
                    }
                }
            }
        }
    }

    // MARK: - Safe Area

    private var safeAreaTop: CGFloat {
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            return window.safeAreaInsets.top
        }
        return 0
    }
}

#Preview {
    ContentView()
}
