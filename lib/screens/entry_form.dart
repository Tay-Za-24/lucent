import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/models.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'category_editor.dart';

Future<void> openEntryForm(BuildContext context, {Entry? entry}) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => EntryFormScreen(entry: entry)));

/// Add or edit one income/expense entry.
class EntryFormScreen extends StatefulWidget {
  const EntryFormScreen({super.key, this.entry});
  final Entry? entry;
  @override
  State<EntryFormScreen> createState() => _EntryFormScreenState();
}

class _EntryFormScreenState extends State<EntryFormScreen> {
  late Kind _kind;
  late DateTime _date;
  String? _categoryId;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _amountError;
  String? _categoryError;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    final now = StoreScope.read(context).today;
    _kind = e?.kind ?? Kind.expense;
    _date = e?.date ?? DateTime(now.year, now.month, now.day);
    _categoryId = e?.categoryId ?? _onlyCategory(_kind);
    _note.text = e?.note ?? '';
    if (e != null) {
      _amount.text = amountToInput(e.amount, StoreScope.read(context).decimals);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Pre-selects the category when there is exactly one to choose from.
  String? _onlyCategory(Kind kind) {
    final list = StoreScope.read(context).activeCategories(kind);
    return list.length == 1 ? list.first.id : null;
  }

  void _setKind(Kind k) {
    if (k == _kind) return;
    final s = StoreScope.read(context);
    final current = _categoryId == null ? null : s.categoryById(_categoryId!);
    setState(() {
      _kind = k;
      // Keep the typed amount; only drop the category if it's the other type.
      if (current == null || current.kind != k) _categoryId = _onlyCategory(k);
      _categoryError = null;
    });
  }

  Future<void> _newCategory() async {
    final s = StoreScope.read(context);
    final before = s.categories.map((c) => c.id).toSet();
    await showCategoryEditor(context, kind: _kind);
    if (!mounted) return;
    final added = s.categories.where((c) => !before.contains(c.id) && c.kind == _kind);
    if (added.isNotEmpty) {
      setState(() {
        _categoryId = added.first.id;
        _categoryError = null;
      });
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (_saving) return;
    final s = StoreScope.read(context);
    final amount = parseAmount(_amount.text, s.decimals);
    final cat = _categoryId == null ? null : s.categoryById(_categoryId!);
    final amountError = amount == null ? 'Enter an amount greater than zero' : null;
    final categoryError = (cat == null || cat.kind != _kind)
        ? 'Choose ${_kind == Kind.income ? 'an income' : 'an expense'} category'
        : null;
    setState(() {
      _amountError = amountError;
      _categoryError = categoryError;
    });
    // Shown above the keyboard so it is never hidden (it used to appear only
    // at the bottom of the form, out of sight while typing).
    if (amountError != null || categoryError != null) {
      fireHaptic(Haptic.heavy);
      _showError(amountError ?? categoryError!);
      return;
    }
    setState(() => _saving = true);
    try {
      await s.saveEntry(
        id: widget.entry?.id,
        kind: _kind,
        amount: amount!,
        categoryId: cat!.id,
        date: _date,
        note: _note.text,
      );
      fireHaptic(Haptic.medium);
    } catch (e) {
      fireHaptic(Haptic.heavy);
      if (mounted) {
        setState(() => _saving = false);
        _showError('Couldn\u2019t save: $e');
      }
      return;
    }
    if (!mounted) return;
    final now = StoreScope.read(context).today;
    if (_date.year != now.year || _date.month != now.month) {
      // Past months are only visible in History.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved to ${DateFormat('MMMM yyyy').format(_date)}. See History.')),
      );
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final ok = await showLucentDialog<bool>(
      context,
      builder: (ctx) => LucentDialog(
        title: 'Delete this entry?',
        content: Text('This can\u2019t be undone.', style: ctx.text.body),
        actions: [
          LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx, false)),
          LucentButton('Delete', kind: KeycapKind.primary, onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await StoreScope.read(context).deleteEntry(widget.entry!.id);
    if (mounted) Navigator.of(context).pop();
  }

  DateTime _latestDate() {
    final now = StoreScope.read(context).today;
    final end = DateTime(now.year, now.month + 1, 0);
    return _date.isAfter(end) ? _date : end;
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      // Home only shows the current month, so no future months.
      lastDate: _latestDate(),
    );
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final cats = s.categories
        .where((x) => x.kind == _kind && (!x.archived || x.id == _categoryId))
        .toList();
    final editing = widget.entry != null;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconKeycap(
          PixelIcons.chevronLeft,
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Text(editing ? 'Edit entry' : 'New entry', style: t.title),
        actions: [
          LucentButton(
            'Save',
            kind: KeycapKind.ghost,
            haptic: Haptic.none,
            onPressed: _saving ? null : _save,
          ),
          if (editing)
            Padding(
              padding: const EdgeInsets.only(right: Space.s2),
              child: IconKeycap(PixelIcons.trash, tooltip: 'Delete', onPressed: _delete),
            ),
        ],
      ),
      body: MaxWidth(
        child: ListView(
          padding: const EdgeInsets.all(Space.s4),
          children: [
            ChoiceSegments<Kind>(
              value: _kind,
              onChanged: _setKind,
              options: const [
                ChoiceOption(Kind.expense, label: 'Expense'),
                ChoiceOption(Kind.income, label: 'Income'),
              ],
            ),
            const SizedBox(height: Space.s5),
            LucentField(
              label: 'Amount',
              controller: _amount,
              autofocus: !editing,
              money: true,
              large: true,
              textColor: _kind == Kind.income ? c.accent : null,
              prefix: s.currency.isEmpty ? null : s.currency,
              hint: s.decimals > 0 ? '0.00' : '0',
              keyboardType: TextInputType.numberWithOptions(decimal: s.decimals > 0),
              inputFormatters: [AmountInputFormatter(s.decimals)],
              error: _amountError,
              onChanged: (_) {
                if (_amountError != null) setState(() => _amountError = null);
              },
            ),
            const SizedBox(height: Space.s5),
            const LabelText('Category'),
            const SizedBox(height: Space.s2),
            Wrap(
              spacing: Space.s2,
              runSpacing: Space.s2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final cat in cats)
                  Keycap(
                    selected: _categoryId == cat.id,
                    onPressed: () => setState(() {
                      _categoryId = cat.id;
                      _categoryError = null;
                    }),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CategoryDot(cat),
                        const SizedBox(width: Space.s2),
                        Flexible(child: Text(cat.name)),
                      ],
                    ),
                  ),
                LucentButton(
                  'Add category',
                  kind: KeycapKind.ghost,
                  icon: PixelIcons.plus,
                  onPressed: _newCategory,
                ),
              ],
            ),
            if (_categoryError != null) ...[
              const SizedBox(height: Space.s2),
              Text(_categoryError!, style: t.caption.copyWith(color: c.over)),
            ],
            const SizedBox(height: Space.s5),
            const LabelText('Date'),
            const SizedBox(height: Space.s2),
            Align(
              alignment: Alignment.centerLeft,
              child: LucentButton(
                DateFormat('EEE, d MMM yyyy').format(_date),
                icon: PixelIcons.calendar,
                onPressed: _pickDate,
              ),
            ),
            const SizedBox(height: Space.s5),
            LucentField(
              label: 'Note (optional)',
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 3,
            ),
            const SizedBox(height: Space.s6),
            LucentButton(
              'Save',
              kind: KeycapKind.primary,
              haptic: Haptic.none,
              expand: true,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
