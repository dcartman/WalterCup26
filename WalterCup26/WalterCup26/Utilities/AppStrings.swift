//
//  AppStrings.swift
//  WalterCup26
//
//  Created by Daniel on 6/21/26.
//  Copyright © 2026 Daniel. All rights reserved.
//

import Foundation

/// Structured string constants for non-user-facing strings and identifiers.
/// Used for internal consistency and to avoid typos in keys, identifiers, etc.
struct AppStrings {
    // MARK: - Settings Keys
    struct Settings {
        static let preGame = "preGame"
        static let inGame = "inGame"
        static let postGame = "postGame"
        static let stats = "stats"
        static let history = "history"
        static let schedule = "schedule"
        static let roster = "roster"
        static let rankings = "rankings"
    }

    // MARK: - Data Set Types
    struct DataSets {
        static let matchStatistics = "stats"
        static let historicalContext = "history"
        static let recentForm = "schedule"
        static let squadInformation = "roster"
        static let fifaRankings = "rankings"
    }

    // MARK: - Date Formats
    struct DateFormats {
        static let iso8601 = "yyyy-MM-dd'T'HH:mm:ssZZZZZ"
        static let userFriendly = "MMM d, yyyy"
        static let time12h = "h:mm a"
        static let dayMonth = "MMM d"
    }

    // MARK: - API Endpoints
    struct API {
        static let baseURL = "https://site.api.espn.com/apis/site/v2/sports/soccer/fifa.world"
        static let scoreboard = "/scoreboard"
        static let summary = "/summary"
        static let standings = "/standings"
        static let roster = "/teams/%@/roster"
        static let schedule = "/teams/%@/schedule"
    }

    // MARK: - UserDefaults Keys
    struct UserDefaults {
        static let appSettings = "appSettings"
        static let lastRefresh = "lastRefreshDate"
        static let preferredLanguage = "preferredLanguage"
    }

    // MARK: - Notification Names
    struct Notifications {
        static let settingsUpdated = Notification.Name("SettingsUpdated")
        static let dataRefreshed = Notification.Name("DataRefreshed")
        static let languageChanged = Notification.Name("LanguageChanged")
    }

    // MARK: - Error Messages
    struct Errors {
        static let networkUnavailable = "Network unavailable"
        static let invalidResponse = "Invalid server response"
        static let parsingFailed = "Data parsing failed"
        static let authenticationRequired = "Authentication required"
        static let unknownError = "An unknown error occurred"
    }

    // MARK: - Cache TTL Values (in seconds)
    struct CacheTTL {
        static let games = 300 // 5 minutes
        static let stadiums = 86400 // 24 hours
        static let rosters = 3600 // 1 hour
        static let analysis = 86400 // 24 hours
    }

    // MARK: - Analysis Types
    struct Analysis {
        static let preGame = "preGame"
        static let inGame = "inGame"
        static let postGame = "postGame"
        static let liveSubPhase = "liveSubPhase"
    }

    // MARK: - Live Sub-Phases
    struct LiveSubPhases {
        static let midFirstHalf = "midFirstHalf"
        static let halfTime = "halfTime"
        static let midSecondHalf = "midSecondHalf"
    }
}
