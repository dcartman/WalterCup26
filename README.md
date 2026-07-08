# WalterCup26 — AI-Powered World Cup 2026 Companion

An iOS app for following the FIFA World Cup 2026 with live match tracking, tournament standings, bracket visualization, and on-device AI game analysis powered by Apple Intelligence or MLX using 'prism-ml/Ternary-Bonsai-1.7B-mlx-2bit'.

## Thoughts...
I've been working with AI agents for a few months, but needed a practical project to dig my teeth into. This was my first attempt at building a "complete" iOS application through an agentic AI system. The result was/is a functioning iOS app that my wife and I used to follow the FIFA World Cup. It's not pretty. Seriously, my design friends would probably have a heart attack and my disown my for even making something this unpolished public.

But it works... sort of... ok it functions. 

Playing with AI coding agents, I've gotten excited at the idea of personalized software. There have been so many times in my life that I wanted a simple application to fill a need in my life, but that application is either expensive or doesn't work the way I want it to. AI coding agents offer individuals the ability to produce an application that works for them. 

I wanted a world cup tracker with my own personalized analyst.

### What works?
- The core functionality for tracking matches through the tournament works... not great, lots of little bugs that we fixed in real time.
- The AI analyst: Well, it's ok. Most of the time the AI produces semi-accurate responses, but they are small on device models so they do a lot of hallucinating. They make up lots of stuff, eventually they became so good at making shirt up that unless you really know and follow FIFA you might start to believe them. 
- The Apple Intelligence model was much better at using tools and putting together a comprehensible summary of the match. It kept things short and sweet.
- The Bonsai model is my current favorite local model. It's a Ternary 2bit model, that can run well on a CPU, and is somewhat quick. I added this as a fallback for when the Apple Intelligence model wasn't available. (Like on my iPhone 13). For this application I used the 1.7B model, which is much worse than it's 8B sibling... which still isn't great.

### Struggles
- The biggest struggle is the UI. After each feature was was built I would go back and clean up the UI code... mostly. Some of it I left.
- Spagetti code, strings everywhere, no reusable components. The AI likes to get stuff done, and would generally rebuild the same component each place it was used. Again, code clean up was required. 
- The AI responses left something to be desired... ok a lot to be desired. But it was fun trying to get it be engaging. I think the Apple Model may actually produce good dialog, if I were to focus in on the prompting and chat system... which will be my next project. 
- I add a widget at the very start of the project, but never really developed it. Too much time with the app itself. 
- Data persistence: The AI just stored the entire JSON blobs in Swift data, rather an the individual fields which made it difficult to debug data issues. 

### Take aways
- Working with an AI coding agent is like working with a small team of interns engineers. They're eager, but don't have the experience to think through and architect a full application.
- Define the architecture up front. 
- Be specific about key features, like data persistence, UI components, etc.
- Break down the features into the smallest feature you can, have the AI build the small feature and work your way up.

### My Setup
- I use the 'pi' coding agent. It's simple and quick, works well with both local and server based models.
- Plugins: pi-total-recall, pi-lens, web-api, pi-subagents, pi-docparser, pi-markdown-preview
- I used both locally hosted as well as cloud models from Opencode Zen.
- Local Models: Qwen 3.5 9B and Ternary Bonsai 8B. The Qwen model actually produced functional code, but would get totally lost with large feature implementations and tool a very long time.
- Opencode Zen: I used their free models Minimax 2.5 and Deepseek v4 flash. I could generally get a day of work out of the free models before I ran out of tokens. It would take a couple day for the tokens to refresh, which is when I switched to the local models.
- Eventually I paid for Opencode Zen ($60 worth of tokens) to "finish" the app off.

## Features

- **Live Match Tracking** — Real-time scores, stats, events, and timeline via an undocumented API
- **Tournament Standings** — Group tables with advancement coloring (qualified, tied-last, eliminated)
- **Bracket Visualization** — Full knockout bracket with team names and group finish labels
- **AI Game Analysis** — Pre-game, in-game, and post-game analysis generated on-device
- **AI Chat** — Interactive chat with full match context and historical database tool access
- **Historical World Cup Data** — 1,248 matches across 30 tournaments (1930–2022) queryable by AI via SQL (Fjelstul, Joshua C. "The Fjelstul World Cup Database v.1.2.0." July 19, 2023. https://www.github.com/jfjelstul/worldcup.)
- **Personality System** — Choose AI tone: Snarky, Know-It-All, Caveman, or Custom
- **Widget Support** — Today widget for quick match glance

## Requirements

- iOS 26.0+
- Xcode 16+
- Apple Intelligence capable device (A17 Pro / M-series) for Apple Intelligence path
- Or use on-device MLX model (any device) as fallback

## Architecture

The app follows MVVM with SwiftData persistence, Repository pattern, and a layered service architecture.

```
WalterCup26/
├── Models/                  # Domain models + ESPN API Codable types
│   ├── Domain/              # Match, MatchSummary, StandingsGroup
│   ├── SwiftData/           # @Model persisted records
│   ├── ESPN*.swift          # ESPN API response types
│   ├── GameModels.swift     # Bracket, TeamForm, MatchEvent domain types
│   ├── HistoricalModels.swift
│   └── SettingsModel.swift  # Settings + AIPersonality enum
├── Services/                # API, DB, AI services
│   ├── ESPNService.swift    # HTTP layer with retry + caching
│   ├── WorldCupService.swift # EnrichedGame bridge, UnifiedEvent merge
│   ├── GameAnalysisService.swift  # Apple Intelligence analysis + chat
│   ├── MLXAnalysisService.swift   # MLX fallback analysis + chat
│   ├── HistoricalDataService.swift # In-memory historical context
│   ├── HistoricalDatabaseTool.swift # SQLite query tool for AI
│   ├── WebSearchTool.swift  # Web search tool for AI
│   └── SettingsManager.swift # UserDefaults persistence
├── Repositories/            # Cache→fetch→save→domain bridge
├── ViewModels/              # WorldCupViewModel
├── Views/                   # SwiftUI views
│   ├── MatchDetailView.swift # Match details + AI chat + timeline
│   ├── BracketView.swift    # Knockout bracket
│   ├── StandingsView.swift  # Group standings
│   ├── SettingsView.swift   # MLX toggle, personality picker, prompts
│   └── ...
├── Components/              # Reusable SwiftUI components
└── Utilities/               # AppStrings, Strings, extensions
```

### Data Flow

```
ESPN API (public, no auth)
  ↓
ESPNService (actor, retry)
  ↓
ESPN Codable models
  ↓
WorldCupService → EnrichedGame / UnifiedEvent
  ↓
MatchRepository / RosterRepository (SwiftData cache)
  ↓
WorldCupViewModel (published state)
  ↓
Views
```

## AI Systems

The app provides two AI inference backends with identical capabilities:

### Apple Intelligence Path (Default)

Uses `SystemLanguageModel` from `FoundationModels` framework (requires iOS 26.0+ and Apple Silicon / A17 Pro). Creates a `LanguageModelSession` with tools and instructions. Supports ~4K token context.

### MLX Fallback Path

Uses `MLXHuggingFace` to run `prism-ml/Ternary-Bonsai-1.7B-mlx-2bit` (~0.5 GB, 32K token context). Model auto-downloads on first use. Used when:
- Device lacks Apple Intelligence capability
- User forces MLX via Settings toggle

### Analysis Types

| Type | When | What |
|------|------|------|
| Pre-game | Match not started | Team comparison, form, key players |
| In-game (live) | Match in progress | Momentum, tactical adjustments, star performers |
| Post-game | Match finished | Result analysis, key moments, prediction review |
| Live sub-phases | Mid first half, half time, mid second half | Quick 1-2 sentence updates |

### Chat System

Interactive chat per match with:
- Full match context (score, events, leaders, odds, news) injected as system instructions
- Historical World Cup data queryable via `query_world_cup_history` SQL tool
- Web search tool for player/team background lookup
- Session maintains conversation history internally
- MLX fallback duplicates chat capability with tool dispatch

### Historical Database

5 JSON files (1.4 MB) of World Cup historical data from 1930–2022 are bundled and converted to a SQLite database (540 KB) on first use:

| Table | Rows | Content |
|-------|------|---------|
| `teams` | 88 | Team names, codes, regions per tournament |
| `tournaments` | 30 | Years, hosts, winners, team counts |
| `matches` | 1,248 | Scores, stages, groups, dates |
| `rankings` | 211 | FIFA rankings with points |
| `team_name_mapping` | 18 | Alternate name variants |

The AI can query this data via SQL `SELECT` statements through the `query_world_cup_history` tool.

### Personality System

4 personality options controlled via Settings:

| Personality | Tone |
|-------------|------|
| Snarky | Sarcastic, condescending, witty but harsh |
| Know-It-All | Omniscient, absolute certainty, imaginary statistics |
| Caveman | Terse, no articles, fragments, technical only |
| Custom | User-defined personality prompt |

Personality applies to all AI analysis and chat responses. Winner predictions remain neutral (personality-free).

### Tools Available to AI

| Tool | Description |
|------|-------------|
| `web_search` | Look up team/player backgrounds, recent form, h2h stats |
| `query_world_cup_history` | SQL SELECT queries against historical DB (5 tables) |

## ESPN API Integration

Uses an undocumented ESPN API for the data. Not something to do in a production app, but since my wife and I are the only ones that used it...

## Settings

- **MLX Model Toggle** — Force on-device MLX instead of Apple Intelligence
- **AI Personality** — Choose chat/analysis tone (Snarky, Know-It-All, Caveman, Custom)
- **Editable Prompts** — Customize pre-game, in-game, post-game analysis prompts
- **Data Sources** — Toggle which data sets feed into AI context (stats, history, rosters, etc.)
- **Custom Data Sets** — Add your own data sources with name, prompt, and URL

## Building

Open `WalterCup26.xcodeproj` in Xcode 16+, select an iOS 26.0+ simulator or device, build and run. All `.swift` files are auto-included via `PBXFileSystemSynchronizedRootGroup`. Historical JSON files build into the SQLite database automatically on first AI query.

No API keys, no external dependencies, no package managers required.
