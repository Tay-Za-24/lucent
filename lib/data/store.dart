import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'db.dart';
import 'goal.dart';
import 'models.dart';
import 'plan.dart';
import 'savings.dart';

const _uuid = Uuid();

/// How the Budgets tab visualises spending.
enum BudgetDisplay { bars, ring }

/// Budget status of one expense category for the selected month.
class BudgetLine {
  BudgetLine(this.category, this.limit, this.spent);
  final Category category;
  final int? limit;
  final int spent;
  int get left => (limit ?? 0) - spent;
}

/// Holds app state in memory and writes every change to SQLite.
/// Screens listen to it and rebuild when it changes.
class AppStore extends ChangeNotifier {
  AppStore._(this._db, this.clock) {
    final now = clock();
    month = DateTime(now.year, now.month);
  }
  final Database _db;

  /// Where "now" comes from. Tests replace it to fix the date.
  DateTime Function() clock;

  /// Today's date (no time).
  DateTime get today {
    final n = clock();
    return DateTime(n.year, n.month, n.day);
  }

  // Settings
  bool onboarded = false;
  String currency = 'K';
  int decimals = 0;
  bool hideAmounts = false;
  ThemeMode themeMode = ThemeMode.system;
  BudgetDisplay budgetDisplay = BudgetDisplay.bars;

  /// Month whose "goal reached" glint already played this run. Memory only,
  /// not saved, and setting it does not notify listeners.
  DateTime? glintedMonth;

  List<Category> categories = [];
  Set<String> usedCategoryIds = {};

  /// First day of the month being viewed.
  late DateTime month;
  List<Entry> monthEntries = [];

  /// categoryId -> limit (minor units) in effect for [month].
  Map<String, int> limits = {};

  /// categoryId -> usual (base) amount in effect for [month]; null = none.
  Map<String, int?> bases = {};

  /// Ids of categories with a month-only amount for [month].
  Set<String> ownThisMonth = {};

  /// Total expected income for [month], or null when no income amount is set.
  int? expectedIn;

  /// Savings goal in effect for [month] (null = none).
  SavingsGoal? goal;

  /// [path] is only used by tests (e.g. an in-memory database).
  static Future<AppStore> open({String? path, DateTime Function()? clock}) async {
    final s = AppStore._(await openLucentDb(path: path), clock ?? DateTime.now);
    await s._loadSettings();
    await s._loadCategories();
    await s._loadMonth();
    return s;
  }

  // ---------- Settings ----------
  Future<void> _loadSettings() async {
    final rows = await _db.query('settings');
    final m = {for (final r in rows) r['key'] as String: r['value'] as String};
    onboarded = m['onboarded'] == '1';
    currency = m['currency'] ?? 'K';
    hideAmounts = m['hide_amounts'] == '1';
    decimals = int.tryParse(m['decimals'] ?? '') ?? 0;
    themeMode = ThemeMode.values.firstWhere(
      (t) => t.name == m['theme'],
      orElse: () => ThemeMode.system,
    );
    budgetDisplay = BudgetDisplay.values.firstWhere(
      (b) => b.name == m['budget_display'],
      orElse: () => BudgetDisplay.bars,
    );
  }

  Future<void> _setSetting(String key, String value) => _db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> setCurrency(String symbol) async {
    currency = symbol.trim();
    await _setSetting('currency', currency);
    notifyListeners();
  }

  /// Changes decimal places and converts every stored amount so values keep
  /// their meaning (2 -> 0 rounds to the nearest whole unit).
  Future<void> setDecimals(int d, {bool convert = true}) async {
    if (d == decimals) return;
    if (convert) {
      final sqlAmount = d > decimals ? 'amount * 100' : '(amount + 50) / 100';
      await _db.transaction((txn) async {
        await txn.rawUpdate('UPDATE entries SET amount = MAX(1, $sqlAmount)');
        await txn.rawUpdate('UPDATE budgets SET amount = $sqlAmount WHERE amount IS NOT NULL');
        await txn.rawUpdate('UPDATE budget_parts SET amount = MAX(1, $sqlAmount)');
        await txn.rawUpdate('UPDATE savings_moves SET amount = MAX(1, $sqlAmount)');
        await txn.rawUpdate(
          "UPDATE savings_goals SET value = MAX(1, ${sqlAmount.replaceAll('amount', 'value')}) "
          "WHERE kind = 'amount'",
        );
      });
    }
    decimals = d;
    await _setSetting('decimals', '$d');
    await _loadMonth();
  }

  Future<void> setHideAmounts(bool v) async {
    hideAmounts = v;
    await _setSetting('hide_amounts', v ? '1' : '0');
    notifyListeners();
  }

  Future<void> setBudgetDisplay(BudgetDisplay d) async {
    budgetDisplay = d;
    await _setSetting('budget_display', d.name);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode m) async {
    themeMode = m;
    await _setSetting('theme', m.name);
    notifyListeners();
  }

  Future<void> finishOnboarding() async {
    onboarded = true;
    await _setSetting('onboarded', '1');
    notifyListeners();
  }

  // ---------- Categories ----------
  Future<void> _loadCategories() async {
    final rows = await _db.query('categories', orderBy: 'created_at');
    categories = rows.map(Category.fromRow).toList();
    final used = await _db.rawQuery('SELECT DISTINCT category_id FROM entries');
    usedCategoryIds = used.map((r) => r['category_id'] as String).toSet();
  }

  Category? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<Category> activeCategories(Kind kind) =>
      categories.where((c) => c.kind == kind && !c.archived).toList();

  Future<Category> addCategory(String name, Kind kind, int color) async {
    final c = Category(id: _uuid.v4(), name: name.trim(), kind: kind, color: color);
    await _db.insert('categories', {
      ...c.toRow(),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    categories.add(c);
    notifyListeners();
    return c;
  }

  Future<void> updateCategory(Category c) async {
    await _db.update(
      'categories',
      {'name': c.name.trim(), 'color': c.color, 'archived': c.archived ? 1 : 0},
      where: 'id = ?',
      whereArgs: [c.id],
    );
    notifyListeners();
  }

  /// Only allowed when no entry uses the category.
  Future<bool> deleteCategory(Category c) async {
    if (usedCategoryIds.contains(c.id)) return false;
    await _db.transaction((txn) async {
      await txn.delete('budgets', where: 'category_id = ?', whereArgs: [c.id]);
      await txn.delete('categories', where: 'id = ?', whereArgs: [c.id]);
    });
    categories.removeWhere((x) => x.id == c.id);
    limits.remove(c.id);
    notifyListeners();
    return true;
  }

  // ---------- Month & entries ----------
  /// Home, Entries and Budgets always show the current calendar month.
  /// Called after changes and when the app comes back to the foreground, so a
  /// new month starts fresh on the 1st even if the app stayed open.
  Future<void> refreshMonth() async {
    final now = clock();
    month = DateTime(now.year, now.month);
    await _loadMonth();
  }

  Future<void> _loadMonth() async {
    await _loadSavings();
    final d = await monthData(month);
    monthEntries = d.entries;
    limits = d.limits;
    goal = d.goal;
    final r = await _resolve(monthKey(month));
    bases = r.bases;
    ownThisMonth = r.own.keys.toSet();
    monthExtras = d.extras;
    final plan = await monthPlan(month);
    expectedIn = plan.income.any((x) => x.amount != null) || (plan.carriedIn ?? 0) > 0
        ? plan.expectedIn
        : null;
    notifyListeners();
  }

  /// Entries and budget limits of any month (used by History, read-only).
  Future<MonthData> monthData(DateTime m) async {
    final key = monthKey(m);
    final rows = await _db.query(
      'entries',
      where: 'date LIKE ?',
      whereArgs: ['$key-%'],
      orderBy: 'date DESC, created_at DESC',
    );
    final r = await _resolve(key);
    final l = <String, int?>{
      ...r.bases,
      ...r.own, // a month-only amount beats the usual amount
    };
    final goal = await _goalFor(key);
    return MonthData(
      DateTime(m.year, m.month),
      rows.map(Entry.fromRow).toList(),
      {
        for (final e in l.entries)
          if (e.value != null) e.key: e.value!,
      },
      goal,
      book.extrasFor(m),
    );
  }

  /// Savings goal in effect for month [key]: latest row at or before it.
  Future<SavingsGoal?> _goalFor(String key) async {
    final g = await _db.query(
      'savings_goals',
      where: 'month <= ?',
      whereArgs: [key],
      orderBy: 'month DESC',
      limit: 1,
    );
    if (g.isEmpty || g.first['kind'] == 'none') return null;
    return SavingsGoal(
      g.first['kind'] == 'percent' ? GoalKind.percent : GoalKind.amount,
      g.first['value'] as int,
    );
  }

  /// Past months (before the current one) that have entries or had a budget
  /// set, most recent first, with their totals.
  Future<List<MonthSummary>> pastMonths() async {
    final now = clock();
    final current = monthKey(DateTime(now.year, now.month));
    final rows = await _db.rawQuery(
      "SELECT substr(date, 1, 7) AS m, "
      "SUM(CASE WHEN kind = 'income' THEN amount ELSE 0 END) AS inc, "
      "SUM(CASE WHEN kind = 'expense' THEN amount ELSE 0 END) AS exp "
      'FROM entries WHERE substr(date, 1, 7) < ? GROUP BY m',
      [current],
    );
    final byKey = <String, MonthSummary>{
      for (final r in rows)
        r['m'] as String: MonthSummary(
          _parseMonthKey(r['m'] as String),
          (r['inc'] as int?) ?? 0,
          (r['exp'] as int?) ?? 0,
        ),
    };
    final b = await _db.rawQuery(
      'SELECT DISTINCT b.month FROM budgets b JOIN categories c ON c.id = b.category_id '
      "WHERE b.month < ? AND b.amount IS NOT NULL AND c.kind = 'expense'",
      [current],
    );
    for (final r in b) {
      final k = r['month'] as String;
      byKey.putIfAbsent(k, () => MonthSummary(_parseMonthKey(k), 0, 0));
    }
    // Carry-overs and take-outs are money in too.
    for (final m in book.monthsWithExtras) {
      final k = monthKey(m);
      if (k.compareTo(current) >= 0) continue;
      final extra = book.extrasFor(m).fold(0, (s, x) => s + x.amount);
      final old = byKey[k];
      byKey[k] = MonthSummary(m, (old?.totalIn ?? 0) + extra, old?.totalOut ?? 0);
    }
    return byKey.values.toList()..sort((a, b) => b.month.compareTo(a.month));
  }

  static DateTime _parseMonthKey(String k) =>
      DateTime(int.parse(k.substring(0, 4)), int.parse(k.substring(5, 7)));

  Future<void> saveEntry({
    String? id,
    required Kind kind,
    required int amount,
    required String categoryId,
    required DateTime date,
    String? note,
  }) async {
    final e = Entry(
      id: id ?? _uuid.v4(),
      kind: kind,
      amount: amount,
      categoryId: categoryId,
      date: DateTime(date.year, date.month, date.day),
      note: (note == null || note.trim().isEmpty) ? null : note.trim(),
    );
    if (id == null) {
      await _db.insert('entries', {
        ...e.toRow(),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
    } else {
      await _db.update('entries', e.toRow(), where: 'id = ?', whereArgs: [id]);
    }
    usedCategoryIds.add(categoryId);
    await _loadCategories();
    await refreshMonth();
  }

  Future<void> deleteEntry(String id) async {
    await _db.delete('entries', where: 'id = ?', whereArgs: [id]);
    await _loadCategories();
    await refreshMonth();
  }

  // ---------- Budgets & plan ----------
  /// First day of the current calendar month.
  DateTime get currentMonth {
    final now = clock();
    return DateTime(now.year, now.month);
  }

  /// Per category for month [key]: the base in effect (latest base row at or
  /// before it, null row = none), the month-only rows at exactly [key], and
  /// the id of the row each category's amount resolves to (own beats base).
  Future<({Map<String, int?> bases, Map<String, int?> own, Map<String, String> rowIds})> _resolve(
    String key, [
    DatabaseExecutor? exec,
  ]) async {
    final rows = await (exec ?? _db).query(
      'budgets',
      where: 'month <= ?',
      whereArgs: [key],
      orderBy: 'month',
    );
    final bases = <String, int?>{};
    final own = <String, int?>{};
    final baseIds = <String, String>{};
    final ownIds = <String, String>{};
    for (final r in rows) {
      final id = r['category_id'] as String;
      if (r['scope'] == 'base') {
        bases[id] = r['amount'] as int?;
        baseIds[id] = r['id'] as String;
      } else if (r['month'] == key) {
        own[id] = r['amount'] as int?;
        ownIds[id] = r['id'] as String;
      }
    }
    return (bases: bases, own: own, rowIds: {...baseIds, ...ownIds});
  }

  Future<Map<String, List<BudgetPart>>> _partsByRow(
    DatabaseExecutor exec,
    Iterable<String> rowIds,
  ) async {
    final ids = rowIds.toList();
    final out = <String, List<BudgetPart>>{};
    if (ids.isEmpty) return out;
    final rows = await exec.query(
      'budget_parts',
      where: 'budget_id IN (${List.filled(ids.length, '?').join(',')})',
      whereArgs: ids,
      orderBy: 'position',
    );
    for (final r in rows) {
      (out[r['budget_id'] as String] ??= []).add((
        name: r['name'] as String,
        amount: r['amount'] as int,
      ));
    }
    return out;
  }

  /// The split in effect for [categoryId] in [month] ([] = none).
  Future<List<BudgetPart>> partsFor(String categoryId, DateTime month, [DatabaseExecutor? exec]) async {
    final e = exec ?? _db;
    final id = (await _resolve(monthKey(month), e)).rowIds[categoryId];
    if (id == null) return [];
    return (await _partsByRow(e, [id]))[id] ?? [];
  }

  /// The plan for any month: usual amounts, overridden by month-only ones.
  Future<MonthPlan> monthPlan(DateTime m) async {
    final key = monthKey(m);
    final r = await _resolve(key);
    final parts = await _partsByRow(_db, r.rowIds.values);
    List<PlanRow> rowsFor(Kind kind) => [
      for (final c in categories)
        if (c.kind == kind && (!c.archived || r.own.containsKey(c.id)))
          PlanRow(
            c,
            r.own.containsKey(c.id) ? r.own[c.id] : r.bases[c.id],
            own: r.own.containsKey(c.id),
            parts: parts[r.rowIds[c.id]] ?? const [],
          ),
    ];
    final g = await _goalFor(key);
    final prev = DateTime(m.year, m.month - 1);
    final carry = book.choiceFor(prev)?.choice == LeftoverChoice.carry ? book.leftover(prev) : 0;
    return MonthPlan(
      DateTime(m.year, m.month),
      rowsFor(Kind.income),
      rowsFor(Kind.expense),
      g,
      carriedIn: carry > 0 ? carry : null,
      carriedFrom: carry > 0 ? prev : null,
      carriedFinal: carry > 0 && prev.isBefore(currentMonth),
    );
  }

  /// The usual amount in effect for [month] (null if none).
  Future<int?> baseAmount(String categoryId, DateTime month) async =>
      (await _resolve(monthKey(month))).bases[categoryId];

  /// Every change of the usual amount after [from], oldest first.
  Future<List<({DateTime month, int? amount})>> laterBaseChanges(
      String categoryId, DateTime from) async {
    final rows = await _db.query(
      'budgets',
      where: "category_id = ? AND scope = 'base' AND month > ?",
      whereArgs: [categoryId, monthKey(from)],
      orderBy: 'month',
    );
    return [
      for (final r in rows)
        (month: _parseMonthKey(r['month'] as String), amount: r['amount'] as int?),
    ];
  }

  /// Sets (or clears with null) the usual amount from [from] (default: the
  /// current month) onwards. Later usual amounts are replaced, earlier months
  /// keep theirs, and a month-only amount at [from] is dropped.
  /// [parts]: null keeps the split in effect for that month, a list replaces
  /// it. No amount means no split.
  Future<void> setBase(
    String categoryId,
    int? amount, {
    DateTime? from,
    List<BudgetPart>? parts,
  }) async {
    final month = from ?? currentMonth;
    final key = monthKey(month);
    final clean = _cleanParts(parts);
    await _db.transaction((txn) async {
      List<BudgetPart>? keep;
      if (amount != null && clean == null) {
        // The usual split in effect at [from]; a month-only row there is
        // about to be dropped and must not become the usual split.
        final base = await txn.query(
          'budgets',
          columns: ['id'],
          where: "category_id = ? AND scope = 'base' AND month <= ?",
          whereArgs: [categoryId, key],
          orderBy: 'month DESC',
          limit: 1,
        );
        final baseId = base.isEmpty ? null : base.first['id'] as String;
        keep = baseId == null ? const [] : (await _partsByRow(txn, [baseId]))[baseId] ?? [];
      }
      await txn.delete(
        'budgets',
        where: "category_id = ? AND scope = 'base' AND month > ?",
        whereArgs: [categoryId, key],
      );
      final id = await _upsert(txn, categoryId, key, 'base', amount);
      await txn.delete(
        'budgets',
        where: "category_id = ? AND scope = 'month' AND month = ?",
        whereArgs: [categoryId, key],
      );
      await _writeParts(txn, id, amount == null ? const [] : (clean ?? keep!));
    });
    await _loadMonth();
  }

  /// This month's own amount (null = none that month). [parts] as in [setBase].
  Future<void> setMonthAmount(
    String categoryId,
    DateTime month,
    int? amount, {
    List<BudgetPart>? parts,
  }) async {
    final clean = _cleanParts(parts);
    await _db.transaction((txn) async {
      final keep = amount != null && clean == null ? await partsFor(categoryId, month, txn) : null;
      final id = await _upsert(txn, categoryId, monthKey(month), 'month', amount);
      await _writeParts(txn, id, amount == null ? const [] : (clean ?? keep!));
    });
    await _loadMonth();
  }

  /// Trims names and rejects invalid parts before anything is written.
  List<BudgetPart>? _cleanParts(List<BudgetPart>? parts) {
    if (parts == null) return null;
    for (final p in parts) {
      if (partNameError(p.name) != null || p.amount <= 0) {
        throw ArgumentError('Invalid part: ${p.name} ${p.amount}');
      }
    }
    return [for (final p in parts) (name: p.name.trim(), amount: p.amount)];
  }

  Future<void> _writeParts(DatabaseExecutor db, String budgetId, List<BudgetPart> parts) async {
    await db.delete('budget_parts', where: 'budget_id = ?', whereArgs: [budgetId]);
    for (var i = 0; i < parts.length; i++) {
      await db.insert('budget_parts', {
        'id': _uuid.v4(),
        'budget_id': budgetId,
        'name': parts[i].name,
        'amount': parts[i].amount,
        'position': i,
      });
    }
  }

  /// Back to the usual amount for [month].
  Future<void> clearMonthAmount(String categoryId, DateTime month) async {
    await _db.delete(
      'budgets',
      where: "category_id = ? AND scope = 'month' AND month = ?",
      whereArgs: [categoryId, monthKey(month)],
    );
    await _loadMonth();
  }

  /// Returns the id of the row written (existing or new).
  Future<String> _upsert(
    DatabaseExecutor db,
    String categoryId,
    String key,
    String scope,
    int? amount,
  ) async {
    final found = await db.query(
      'budgets',
      columns: ['id'],
      where: 'category_id = ? AND month = ? AND scope = ?',
      whereArgs: [categoryId, key, scope],
    );
    if (found.isNotEmpty) {
      final id = found.first['id'] as String;
      await db.update('budgets', {'amount': amount}, where: 'id = ?', whereArgs: [id]);
      return id;
    }
    final id = _uuid.v4();
    await db.insert('budgets', {
      'id': id,
      'category_id': categoryId,
      'month': key,
      'amount': amount,
      'scope': scope,
    });
    return id;
  }

  // ---------- Savings goal ----------
  /// Sets (or clears with null) the savings goal from the current month
  /// onwards. Earlier months keep the goal they had.
  Future<void> setGoal(SavingsGoal? g) async {
    final key = monthKey(month);
    await _db.transaction((txn) async {
      await txn.delete('savings_goals', where: 'month >= ?', whereArgs: [key]);
      await txn.insert('savings_goals', {
        'month': key,
        'kind': g?.kind.name ?? 'none',
        'value': g?.value ?? 0,
      });
    });
    await _loadMonth();
  }

  // ---------- Savings ----------
  /// Active parts, by position.
  List<SavingsPart> savingsParts = [];

  /// All moves, newest first.
  List<SavingsMove> savingsMoves = [];

  /// Every part, archived ones included (history still shows their names).
  List<SavingsPart> allSavingsParts = [];

  /// Balances, leftovers, extras, history and the card, worked out for today.
  SavingsBook book = SavingsBook.compute(
    entryTotals: const {},
    moves: const [],
    choices: const {},
    parts: const [],
    today: DateTime(2000),
  );

  /// Money in for [month] that isn't an entry (carried over, from savings).
  List<ExtraIn> monthExtras = [];

  /// Balance per active part; key `null` = not split yet. Includes the
  /// leftovers of ended months that were saved.
  Map<String?, int> get savingsBalances => book.balances;

  int get savingsTotal => savingsBalances.values.fold(0, (s, v) => s + v);
  bool get hasSavings => book.history.isNotEmpty;

  LeftoverCard? get leftoverCard => book.card;
  MonthChoice? choiceFor(DateTime month) => book.choiceFor(month);

  Future<void> _loadSavings() async {
    final parts = await _db.query('savings_parts', orderBy: 'position, created_at');
    allSavingsParts = parts.map(SavingsPart.fromRow).toList();
    savingsParts = allSavingsParts.where((p) => !p.archived).toList();
    final moves = await _db.query('savings_moves', orderBy: 'date DESC, created_at DESC, rowid DESC');
    savingsMoves = moves.map(SavingsMove.fromRow).toList();
    final choices = await _db.query('month_choices');
    final totals = await _db.rawQuery(
      "SELECT substr(date, 1, 7) AS m, "
      "SUM(CASE WHEN kind = 'income' THEN amount ELSE 0 END) AS inc, "
      "SUM(CASE WHEN kind = 'expense' THEN amount ELSE 0 END) AS out "
      'FROM entries GROUP BY m',
    );
    book = SavingsBook.compute(
      entryTotals: {
        for (final r in totals)
          r['m'] as String: (inc: (r['inc'] as int?) ?? 0, out: (r['out'] as int?) ?? 0),
      },
      moves: savingsMoves,
      choices: {for (final r in choices) r['month'] as String: MonthChoice.fromRow(r)},
      parts: allSavingsParts,
      today: today,
    );
  }

  /// Locks what happens to [month]'s leftover. Throws once the choice can no
  /// longer be made or changed (see [SavingsBook.canChange]).
  Future<void> chooseLeftover(DateTime month, LeftoverChoice c, {String? partId}) async {
    if (!book.canChange(month)) throw ArgumentError('This month\u2019s choice is fixed');
    if (c == LeftoverChoice.save) {
      _checkPart(partId);
    } else {
      partId = null;
    }
    final key = monthKey(month);
    await _db.transaction((txn) async {
      await txn.delete('month_choices', where: 'month = ?', whereArgs: [key]);
      await txn.insert('month_choices', {
        'month': key,
        'choice': c.name,
        'part_id': partId,
        'chosen_at': DateTime.now().millisecondsSinceEpoch,
      });
    });
    await _loadMonth();
  }

  Future<void> _insertMove(
    DatabaseExecutor db, {
    required MoveKind kind,
    required int amount,
    String? from,
    String? to,
    required DateTime date,
    String? note,
  }) {
    final n = note?.trim();
    return db.insert('savings_moves', {
      'id': _uuid.v4(),
      'date': dateKey(date),
      'kind': kind.name,
      'amount': amount,
      'from_part': from,
      'to_part': to,
      'note': (n == null || n.isEmpty) ? null : n,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  void _checkPart(String? partId) {
    if (partId != null && !savingsParts.any((p) => p.id == partId)) {
      throw ArgumentError('Unknown savings part');
    }
  }

  /// Puts money into savings (into [partId], or not split yet). Never
  /// changes a month's In or Out.
  Future<void> addSavings({
    required int amount,
    String? partId,
    required DateTime date,
    String? note,
  }) async {
    if (amount <= 0) throw ArgumentError('Amount must be above zero');
    _checkPart(partId);
    await _insertMove(_db, kind: MoveKind.add, amount: amount, to: partId, date: date, note: note);
    await _loadMonth();
  }

  /// Takes money out of savings. Throws if [partId] holds less than [amount].
  Future<void> takeSavings({
    required int amount,
    String? partId,
    required DateTime date,
    String? note,
  }) async {
    if (amount <= 0) throw ArgumentError('Amount must be above zero');
    _checkPart(partId);
    if (amount > (savingsBalances[partId] ?? 0)) {
      throw ArgumentError('More than the savings hold');
    }
    await _insertMove(_db, kind: MoveKind.take, amount: amount, from: partId, date: date, note: note);
    await _loadMonth();
  }

  /// Saves the split: creates, renames and orders parts, moves money between
  /// each part and "not split yet" (dated [today]), and archives parts that
  /// are missing from [rows] after returning their balance.
  Future<void> saveSplit(List<SplitRow> rows) async {
    var sum = 0;
    for (final r in rows) {
      final err = partNameError(r.name);
      if (err != null) throw ArgumentError(err);
      if (r.id != null && !savingsParts.any((p) => p.id == r.id)) {
        throw ArgumentError('Unknown savings part');
      }
      // A part left below zero by a late edit may stay as it is.
      if (r.amount < 0 && (r.id == null || r.amount != savingsBalances[r.id])) {
        throw ArgumentError('Amount can\u2019t be negative');
      }
      sum += r.amount;
    }
    // Over-split is only refused when it grows; shrinking it is always fine.
    final oldSum = savingsParts.fold(0, (s, p) => s + (savingsBalances[p.id] ?? 0));
    if (sum > savingsTotal && sum > oldSum) {
      throw ArgumentError('More than the savings hold');
    }
    final day = today;
    await _db.transaction((txn) async {
      final keep = {for (final r in rows) if (r.id != null) r.id!};
      for (final p in savingsParts.where((p) => !keep.contains(p.id))) {
        final bal = savingsBalances[p.id] ?? 0;
        if (bal > 0) {
          await _insertMove(txn, kind: MoveKind.move, amount: bal, from: p.id, date: day);
        }
        await txn.update('savings_parts', {'archived': 1}, where: 'id = ?', whereArgs: [p.id]);
      }
      for (var i = 0; i < rows.length; i++) {
        final r = rows[i];
        final name = r.name.trim();
        var id = r.id;
        var old = 0;
        if (id == null) {
          id = _uuid.v4();
          await txn.insert('savings_parts', {
            'id': id,
            'name': name,
            'position': i,
            'archived': 0,
            'created_at': DateTime.now().millisecondsSinceEpoch,
          });
        } else {
          old = savingsBalances[id] ?? 0;
          await txn.update('savings_parts', {'name': name, 'position': i},
              where: 'id = ?', whereArgs: [id]);
        }
        final delta = r.amount - old;
        if (delta > 0) {
          await _insertMove(txn, kind: MoveKind.move, amount: delta, to: id, date: day);
        } else if (delta < 0) {
          await _insertMove(txn, kind: MoveKind.move, amount: -delta, from: id, date: day);
        }
      }
    });
    await _loadMonth();
  }

  Future<void> deleteSavingsMove(String id) async {
    await _db.delete('savings_moves', where: 'id = ?', whereArgs: [id]);
    await _loadMonth();
  }

  // ---------- Computed totals (never stored) ----------
  MonthData get current => MonthData(month, monthEntries, limits, goal, monthExtras);
  GoalProgress? get goalProgress => current.goalProgress;
  int get totalIn => current.totalIn;
  int get totalOut => current.totalOut;
  int get net => totalIn - totalOut;
  int spentIn(String categoryId) => current.spentIn(categoryId);
  List<BudgetLine> budgetLines() => current.budgetLines(categories);
}

/// One month's entries and limits, with totals computed on the fly.
class MonthData {
  MonthData(this.month, this.entries, this.limits, [this.goal, this.extras = const []]);
  final DateTime month;
  final List<Entry> entries;
  final Map<String, int> limits;
  final SavingsGoal? goal;

  /// Money in that isn't an entry: carried over and from savings.
  final List<ExtraIn> extras;

  /// Saved against the goal, or null when no goal applies. Carried-over money
  /// doesn't count (it was already counted in the month it came from), and a
  /// percentage goal is a share of income entries only.
  GoalProgress? get goalProgress {
    final g = goal;
    return g == null ? null : GoalProgress(g, entryIncome, net - carried);
  }

  /// Income entries only.
  int get entryIncome =>
      entries.where((e) => e.kind == Kind.income).fold(0, (s, e) => s + e.amount);

  /// Carried over from the month before.
  int get carried =>
      extras.where((x) => x.kind == ExtraKind.carried).fold(0, (s, x) => s + x.amount);

  /// Income entries plus carried over and from savings.
  int get totalIn => entryIncome + extras.fold(0, (s, x) => s + x.amount);
  int get totalOut =>
      entries.where((e) => e.kind == Kind.expense).fold(0, (s, e) => s + e.amount);
  int get net => totalIn - totalOut;

  int spentIn(String categoryId) => entries
      .where((e) => e.kind == Kind.expense && e.categoryId == categoryId)
      .fold(0, (s, e) => s + e.amount);

  /// Expense categories to show: active ones, plus archived ones that still
  /// have spending or a limit this month.
  List<BudgetLine> budgetLines(List<Category> categories) => categories
      .where(
        (c) =>
            c.kind == Kind.expense &&
            (!c.archived || limits.containsKey(c.id) || spentIn(c.id) > 0),
      )
      .map((c) => BudgetLine(c, limits[c.id], spentIn(c.id)))
      .toList();
}

/// A past month's totals for the History list.
class MonthSummary {
  MonthSummary(this.month, this.totalIn, this.totalOut);
  final DateTime month;
  final int totalIn;
  final int totalOut;
  int get net => totalIn - totalOut;
}
