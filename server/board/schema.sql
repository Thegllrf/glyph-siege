-- The world leaderboard. Every statement may run again and works when pasted alone, in this order.
CREATE TABLE IF NOT EXISTS results (who TEXT NOT NULL, mode TEXT NOT NULL, name TEXT NOT NULL, mech TEXT NOT NULL, tier INTEGER NOT NULL, won INTEGER NOT NULL, stage INTEGER NOT NULL, kills INTEGER NOT NULL, seconds INTEGER NOT NULL, version TEXT NOT NULL, score INTEGER NOT NULL, at INTEGER NOT NULL, PRIMARY KEY (who, mode));
CREATE INDEX IF NOT EXISTS results_order ON results (mode, score DESC, at);
CREATE TABLE IF NOT EXISTS totals (mode TEXT PRIMARY KEY, n INTEGER NOT NULL);
INSERT OR IGNORE INTO totals (mode, n) SELECT 'siege', COUNT(*) FROM results WHERE mode = 'siege';
INSERT OR IGNORE INTO totals (mode, n) SELECT 'write', COUNT(*) FROM results WHERE mode = 'write';
INSERT OR IGNORE INTO totals (mode, n) SELECT 'train', COUNT(*) FROM results WHERE mode = 'train';
CREATE TABLE IF NOT EXISTS salts (day INTEGER PRIMARY KEY, salt TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS senders (id TEXT PRIMARY KEY, day INTEGER NOT NULL, slot INTEGER NOT NULL, slot_n INTEGER NOT NULL, day_n INTEGER NOT NULL);
