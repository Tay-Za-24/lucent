import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Current database schema version.
///  1: 0.1.0 / 0.2.0 (settings, categories, entries, budgets)
///  2: 0.3.0 adds savings_goals
///  3: budgets gain a scope (base = usual amount, month = own amount)
///  4: budget_parts (a named split of a budget amount)
const dbVersion = 4;

/// Opens (and on first run creates) the local SQLite database file.
/// Older files are upgraded step by step, keeping all existing data.
Future<Database> openLucentDb({String? path, int version = dbVersion}) async {
  path ??= p.join(await getDatabasesPath(), 'lucent.db');
  return openDatabase(
    path,
    version: version,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    onCreate: (db, v) async {
      await _createV1(db);
      if (v >= 2) await _createV2(db);
      if (v >= 3) {
        await db.execute('DROP TABLE budgets');
        await _createBudgetsV3(db);
      }
      if (v >= 4) await _createPartsV4(db);
    },
    onUpgrade: (db, from, to) async {
      if (from < 2 && to >= 2) await _createV2(db);
      if (from < 3 && to >= 3) await _upgradeV3(db);
      if (from < 4 && to >= 4) await _createPartsV4(db);
    },
  );
}

/// v2: one savings goal for the book. Like budgets, a row applies from
/// `month` onwards until a later row replaces it; kind 'none' = no goal.
Future<void> _createV2(DatabaseExecutor db) => db.execute('''
  CREATE TABLE IF NOT EXISTS savings_goals (
    month TEXT PRIMARY KEY,
    kind TEXT NOT NULL CHECK (kind IN ('amount','percent','none')),
    value INTEGER NOT NULL DEFAULT 0
  )''');

/// v3: a budget row is either a 'base' (usual amount, applies from `month`
/// onwards until a later base row) or a 'month' row (this month only).
Future<void> _createBudgetsV3(DatabaseExecutor db) => db.execute('''
  CREATE TABLE budgets (
    id TEXT PRIMARY KEY,
    category_id TEXT NOT NULL REFERENCES categories(id),
    month TEXT NOT NULL,
    amount INTEGER,
    scope TEXT NOT NULL DEFAULT 'base' CHECK (scope IN ('base','month')),
    UNIQUE (category_id, month, scope)
  )''');

/// v4: a budget row can carry a named split. Parts belong to the row the
/// amount comes from and are removed with it.
///
/// Warning for future migrations: with foreign_keys ON, rebuilding `budgets`
/// via RENAME (like [_upgradeV3]) repoints budget_parts' foreign key, and
/// DROP TABLE budgets cascades and deletes every part. Rebuild with foreign
/// keys off, or copy the parts.
Future<void> _createPartsV4(DatabaseExecutor db) async {
  await db.execute('''
  CREATE TABLE budget_parts (
    id TEXT PRIMARY KEY,
    budget_id TEXT NOT NULL REFERENCES budgets(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    amount INTEGER NOT NULL CHECK (amount > 0),
    position INTEGER NOT NULL
  )''');
  await db.execute('CREATE INDEX idx_budget_parts_budget ON budget_parts(budget_id)');
}

/// Old rows keep their meaning: they become base rows.
Future<void> _upgradeV3(DatabaseExecutor db) async {
  await db.execute('ALTER TABLE budgets RENAME TO budgets_old');
  await _createBudgetsV3(db);
  await db.execute(
    "INSERT INTO budgets (id, category_id, month, amount, scope) "
    "SELECT id, category_id, month, amount, 'base' FROM budgets_old",
  );
  await db.execute('DROP TABLE budgets_old');
}

Future<void> _createV1(DatabaseExecutor db) async {
  await db.execute('''
        CREATE TABLE settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )''');
  await db.execute('''
        CREATE TABLE categories (
          id TEXT PRIMARY KEY,
          name TEXT NOT NULL,
          kind TEXT NOT NULL CHECK (kind IN ('expense','income')),
          color INTEGER NOT NULL DEFAULT 0,
          archived INTEGER NOT NULL DEFAULT 0,
          created_at INTEGER NOT NULL
        )''');
  await db.execute('''
        CREATE TABLE entries (
          id TEXT PRIMARY KEY,
          kind TEXT NOT NULL CHECK (kind IN ('expense','income')),
          amount INTEGER NOT NULL CHECK (amount > 0),
          category_id TEXT NOT NULL REFERENCES categories(id),
          date TEXT NOT NULL,
          note TEXT,
          created_at INTEGER NOT NULL
        )''');
  await db.execute('CREATE INDEX idx_entries_date ON entries(date)');
  // A budget row sets a category's monthly limit from `month` onwards,
  // until a later row replaces it. amount NULL = no limit from that month.
  await db.execute('''
        CREATE TABLE budgets (
          id TEXT PRIMARY KEY,
          category_id TEXT NOT NULL REFERENCES categories(id),
          month TEXT NOT NULL,
          amount INTEGER,
          UNIQUE (category_id, month)
        )''');
}
