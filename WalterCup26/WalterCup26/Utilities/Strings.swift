//
//  Strings.swift
//  WalterCup26
//
//  Created by Daniel on 6/21/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import Foundation

/// Centralized access to localized strings for the application.
/// Provides type-safe access to all user-facing text.
enum LocalizedString {
    // MARK: - Settings View
    static let settingsTitle = NSLocalizedString("settings_title", comment: "Settings screen title")
    static let settingsDone = NSLocalizedString("settings_done", comment: "Done button in settings")
    static let settingsPromptCustomization = NSLocalizedString("settings_prompt_customization", comment: "AI Prompt Customization section header")
    static let settingsDataToggles = NSLocalizedString("settings_data_toggles", comment: "Data Set Toggles section header")
    static let settingsCustomData = NSLocalizedString("settings_custom_data", comment: "Custom Data Sets section header")
    static let settingsAddDataSet = NSLocalizedString("settings_add_data_set", comment: "Add New Data Set label")
    static let settingsDataName = NSLocalizedString("settings_data_name", comment: "Data Set Name field placeholder")
    static let settingsDataPrompt = NSLocalizedString("settings_data_prompt", comment: "Prompt Text field placeholder")
    static let settingsDataURL = NSLocalizedString("settings_data_url", comment: "Data Source URL field placeholder")
    static let settingsAddButton = NSLocalizedString("settings_add_button", comment: "Add Data Set button")
    static let settingsDataSource = NSLocalizedString("settings_data_source", comment: "Source label for data sets")
    static func settingsCharacterCount(_ count: Int) -> String {
        return String(format: NSLocalizedString("settings_prompt_character_count", comment: "Character count format"), count)
    }
    static let settingsResetButton = NSLocalizedString("settings_reset_button", comment: "Reset button")

    // MARK: - Prompt Section Titles
    static let promptPreGame = NSLocalizedString("prompt_pre_game", comment: "Pre-Game Analysis Prompt title")
    static let promptInGame = NSLocalizedString("prompt_in_game", comment: "In-Game Analysis Prompt title")
    static let promptPostGame = NSLocalizedString("prompt_post_game", comment: "Post-Game Analysis Prompt title")

    // MARK: - Data Set Names
    static let datasetStats = NSLocalizedString("dataset_stats", comment: "Match Statistics toggle label")
    static let datasetHistory = NSLocalizedString("dataset_history", comment: "Historical Context toggle label")
    static let datasetForm = NSLocalizedString("dataset_form", comment: "Recent Form toggle label")
    static let datasetRoster = NSLocalizedString("dataset_roster", comment: "Squad Information toggle label")
    static let datasetRankings = NSLocalizedString("dataset_rankings", comment: "FIFA Rankings toggle label")

    // MARK: - Footers
    static let footerDataSources = NSLocalizedString("footer_data_sources", comment: "Data sources footer explanation")
    static let footerCustomData = NSLocalizedString("footer_custom_data", comment: "Custom data footer explanation")

    // MARK: - Content View
    static let contentMatches = NSLocalizedString("content_matches", comment: "Matches tab title")
    static let contentStandings = NSLocalizedString("content_standings", comment: "Standings tab title")
    static let contentFilterTeam = NSLocalizedString("content_filter_team", comment: "Team filter label")
    static let contentFilterGroup = NSLocalizedString("content_filter_group", comment: "Group filter label")
    static let contentFilterVenue = NSLocalizedString("content_filter_venue", comment: "Venue filter label")
    static let contentFilterClear = NSLocalizedString("content_filter_clear", comment: "Clear filters button")
    static let contentRefresh = NSLocalizedString("content_refresh", comment: "Refresh button")

    // MARK: - Match Detail View
    static let matchDetailAnalysis = NSLocalizedString("match_detail_analysis", comment: "AI Analysis section title")
    static let matchDetailTimeline = NSLocalizedString("match_detail_timeline", comment: "Match Timeline section title")
    static let matchDetailStats = NSLocalizedString("match_detail_stats", comment: "Match Statistics section title")
    static let matchDetailRoster = NSLocalizedString("match_detail_roster", comment: "Team Rosters section title")
    static let matchDetailForm = NSLocalizedString("match_detail_form", comment: "Recent Form section title")
    static let matchDetailPick = NSLocalizedString("match_detail_pick", comment: "AI Prediction section title")
    static let matchDetailRefresh = NSLocalizedString("match_detail_refresh", comment: "Refresh Data button")

    // MARK: - Common
    static let commonCancel = NSLocalizedString("common_cancel", comment: "Cancel button")
    static let commonSave = NSLocalizedString("common_save", comment: "Save button")
    static let commonDelete = NSLocalizedString("common_delete", comment: "Delete button")
    static let commonClose = NSLocalizedString("common_close", comment: "Close button")
    static let commonBack = NSLocalizedString("common_back", comment: "Back button")
    static let commonInfo = NSLocalizedString("common_info", comment: "Info indicator")
    
    // MARK: - Analysis Prompts
    static let pickInstructions = NSLocalizedString("pick_instructions", comment: "You must pick one team exactly as written. Output ONLY the team name.")
    static let subPhaseAnalysis = NSLocalizedString("sub_phase_analysis", comment: "You are a football (soccer) analyst. Give a quick live update. Keep it short and conversational. Do NOT pick a winner.")
}
