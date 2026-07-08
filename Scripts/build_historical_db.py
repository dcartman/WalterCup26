#!/usr/bin/env python3
"""Convert bundled World Cup historical JSONs into SQLite database.

Reads 5 JSON files from ../WalterCup26/WalterCup26/Data/historical/
and produces waltercup_history.sqlite in same directory.

Each run replaces the file atomically (write tmp, rename).

Usage:
    python3 Scripts/build_historical_db.py
"""

import json
import os
import sqlite3
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
DATA_DIR = os.path.join(HERE, "historical")
DB_PATH = os.path.join(DATA_DIR, "waltercup_history.sqlite")


def load_json(filename):
    path = os.path.join(DATA_DIR, filename)
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def int_or_none(val):
    if val is None:
        return None
    try:
        return int(val)
    except (ValueError, TypeError):
        return None


def main():
    teams = load_json("teams.json")
    tournaments = load_json("tournaments.json")
    matches = load_json("matches.json")
    rankings = load_json("rankings.json")
    team_name_mapping = load_json("team_name_mapping.json")

    # Write to temp then rename for atomicity
    fd, tmp_path = tempfile.mkstemp(suffix=".sqlite", dir=DATA_DIR)
    os.close(fd)

    conn = sqlite3.connect(tmp_path)
    conn.execute("PRAGMA journal_mode=WAL")
    conn.execute("PRAGMA synchronous=OFF")
    c = conn.cursor()

    # ── Schema ──
    c.executescript("""
        CREATE TABLE IF NOT EXISTS teams (
            team_id TEXT PRIMARY KEY,
            team_name TEXT NOT NULL,
            team_code TEXT,
            mens_team INTEGER DEFAULT 0,
            womens_team INTEGER DEFAULT 0,
            federation_name TEXT,
            region_name TEXT,
            confederation_id TEXT,
            confederation_name TEXT,
            confederation_code TEXT
        );

        CREATE TABLE IF NOT EXISTS tournaments (
            tournament_id TEXT PRIMARY KEY,
            tournament_name TEXT NOT NULL,
            year INTEGER,
            start_date TEXT,
            end_date TEXT,
            host_country TEXT,
            winner TEXT,
            host_won INTEGER DEFAULT 0,
            count_teams INTEGER DEFAULT 0,
            group_stage INTEGER DEFAULT 0,
            second_group_stage INTEGER DEFAULT 0,
            final_round INTEGER DEFAULT 0,
            round_of_16 INTEGER DEFAULT 0,
            quarter_finals INTEGER DEFAULT 0,
            semi_finals INTEGER DEFAULT 0,
            third_place_match INTEGER DEFAULT 0,
            final INTEGER DEFAULT 0
        );

        CREATE TABLE IF NOT EXISTS matches (
            match_id TEXT PRIMARY KEY,
            tournament_id TEXT NOT NULL,
            tournament_name TEXT,
            match_name TEXT,
            stage_name TEXT,
            group_name TEXT,
            group_stage INTEGER DEFAULT 0,
            knockout_stage INTEGER DEFAULT 0,
            replayed INTEGER DEFAULT 0,
            replay INTEGER DEFAULT 0,
            match_date TEXT,
            match_time TEXT,
            stadium_id TEXT,
            stadium_name TEXT,
            city_name TEXT,
            country_name TEXT,
            home_team_id TEXT,
            home_team_name TEXT,
            home_team_code TEXT,
            away_team_id TEXT,
            away_team_name TEXT,
            away_team_code TEXT,
            score TEXT,
            home_team_score INTEGER DEFAULT 0,
            away_team_score INTEGER DEFAULT 0,
            home_team_score_margin INTEGER DEFAULT 0,
            away_team_score_margin INTEGER DEFAULT 0,
            extra_time INTEGER DEFAULT 0,
            penalty_shootout INTEGER DEFAULT 0,
            score_penalties TEXT,
            home_team_score_penalties INTEGER DEFAULT 0,
            away_team_score_penalties INTEGER DEFAULT 0,
            result TEXT,
            home_team_win INTEGER DEFAULT 0,
            away_team_win INTEGER DEFAULT 0,
            draw INTEGER DEFAULT 0,
            FOREIGN KEY (tournament_id) REFERENCES tournaments(tournament_id),
            FOREIGN KEY (home_team_id) REFERENCES teams(team_id),
            FOREIGN KEY (away_team_id) REFERENCES teams(team_id)
        );

        CREATE TABLE IF NOT EXISTS rankings (
            rank INTEGER PRIMARY KEY,
            team_name TEXT NOT NULL,
            change INTEGER DEFAULT 0,
            points REAL DEFAULT 0.0
        );

        CREATE TABLE IF NOT EXISTS team_name_mapping (
            variant TEXT PRIMARY KEY,
            canonical TEXT NOT NULL
        );
    """)

    # ── team_name_mapping ──
    for variant, canonical in sorted(team_name_mapping.items()):
        c.execute(
            "INSERT OR REPLACE INTO team_name_mapping (variant, canonical) VALUES (?, ?)",
            (variant, canonical),
        )

    # ── teams ──
    for t in teams:
        c.execute(
            """
            INSERT OR REPLACE INTO teams
                (team_id, team_name, team_code, mens_team, womens_team,
                 federation_name, region_name, confederation_id,
                 confederation_name, confederation_code)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
            (
                t["team_id"],
                t["team_name"],
                t.get("team_code"),
                int_or_none(t.get("mens_team", "0")),
                int_or_none(t.get("womens_team", "0")),
                t.get("federation_name"),
                t.get("region_name"),
                t.get("confederation_id"),
                t.get("confederation_name"),
                t.get("confederation_code"),
            ),
        )

    # ── tournaments ──
    for t in tournaments:
        c.execute(
            """
            INSERT OR REPLACE INTO tournaments
                (tournament_id, tournament_name, year,
                 start_date, end_date, host_country, winner,
                 host_won, count_teams, group_stage, second_group_stage,
                 final_round, round_of_16, quarter_finals,
                 semi_finals, third_place_match, final)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
            (
                t["tournament_id"],
                t["tournament_name"],
                int_or_none(t.get("year")),
                t.get("start_date"),
                t.get("end_date"),
                t.get("host_country"),
                t.get("winner"),
                int_or_none(t.get("host_won", "0")),
                int_or_none(t.get("count_teams", "0")),
                int_or_none(t.get("group_stage", "0")),
                int_or_none(t.get("second_group_stage", "0")),
                int_or_none(t.get("final_round", "0")),
                int_or_none(t.get("round_of_16", "0")),
                int_or_none(t.get("quarter_finals", "0")),
                int_or_none(t.get("semi_finals", "0")),
                int_or_none(t.get("third_place_match", "0")),
                int_or_none(t.get("final", "0")),
            ),
        )

    # ── matches ──
    for m in matches:
        c.execute(
            """
            INSERT OR REPLACE INTO matches
                (match_id, tournament_id, tournament_name,
                 match_name, stage_name, group_name,
                 group_stage, knockout_stage, replayed, replay,
                 match_date, match_time,
                 stadium_id, stadium_name, city_name, country_name,
                 home_team_id, home_team_name, home_team_code,
                 away_team_id, away_team_name, away_team_code,
                 score, home_team_score, away_team_score,
                 home_team_score_margin, away_team_score_margin,
                 extra_time, penalty_shootout,
                 score_penalties, home_team_score_penalties,
                 away_team_score_penalties,
                 result, home_team_win, away_team_win, draw)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                    ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                    ?, ?, ?, ?, ?, ?, ?, ?, ?, ?,
                    ?, ?, ?, ?, ?, ?)
        """,
            (
                m["match_id"],
                m["tournament_id"],
                m.get("tournament_name"),
                m.get("match_name"),
                m.get("stage_name"),
                m.get("group_name"),
                int_or_none(m.get("group_stage", "0")),
                int_or_none(m.get("knockout_stage", "0")),
                int_or_none(m.get("replayed", "0")),
                int_or_none(m.get("replay", "0")),
                m.get("match_date"),
                m.get("match_time"),
                m.get("stadium_id"),
                m.get("stadium_name"),
                m.get("city_name"),
                m.get("country_name"),
                m.get("home_team_id"),
                m.get("home_team_name"),
                m.get("home_team_code"),
                m.get("away_team_id"),
                m.get("away_team_name"),
                m.get("away_team_code"),
                m.get("score"),
                int_or_none(m.get("home_team_score", "0")),
                int_or_none(m.get("away_team_score", "0")),
                int_or_none(m.get("home_team_score_margin", "0")),
                int_or_none(m.get("away_team_score_margin", "0")),
                int_or_none(m.get("extra_time", "0")),
                int_or_none(m.get("penalty_shootout", "0")),
                m.get("score_penalties"),
                int_or_none(m.get("home_team_score_penalties", "0")),
                int_or_none(m.get("away_team_score_penalties", "0")),
                m.get("result"),
                int_or_none(m.get("home_team_win", "0")),
                int_or_none(m.get("away_team_win", "0")),
                int_or_none(m.get("draw", "0")),
            ),
        )

    # ── rankings ──
    for r in rankings:
        c.execute(
            """
            INSERT OR REPLACE INTO rankings (rank, team_name, change, points)
            VALUES (?, ?, ?, ?)
        """,
            (r["rank"], r["team"], r.get("change", 0), r.get("points", 0.0)),
        )

    # ── Indexes ──
    c.executescript("""
        CREATE INDEX IF NOT EXISTS idx_matches_tournament ON matches(tournament_id);
        CREATE INDEX IF NOT EXISTS idx_matches_home_team ON matches(home_team_id);
        CREATE INDEX IF NOT EXISTS idx_matches_away_team ON matches(away_team_id);
        CREATE INDEX IF NOT EXISTS idx_matches_date ON matches(match_date);
        CREATE INDEX IF NOT EXISTS idx_matches_stage ON matches(stage_name);
        CREATE INDEX IF NOT EXISTS idx_matches_group ON matches(group_name);
        CREATE INDEX IF NOT EXISTS idx_rankings_points ON rankings(points DESC);
        CREATE INDEX IF NOT EXISTS idx_teams_name ON teams(team_name);
        CREATE INDEX IF NOT EXISTS idx_teams_code ON teams(team_code);
    """)

    conn.commit()
    conn.close()

    # Atomic replace
    os.replace(tmp_path, DB_PATH)
    db_size = os.path.getsize(DB_PATH)
    print(f"✅ Created {DB_PATH}")
    print(f"   Size: {db_size:,} bytes ({db_size / 1024:.1f} KB)")

    # Quick stats
    conn2 = sqlite3.connect(DB_PATH)
    c2 = conn2.cursor()
    for table in ["teams", "tournaments", "matches", "rankings", "team_name_mapping"]:
        c2.execute(f"SELECT COUNT(*) FROM {table}")
        count = c2.fetchone()[0]
        print(f"   {table}: {count:,} rows")
    conn2.close()


if __name__ == "__main__":
    main()
