import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../version.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'category_editor.dart';
import 'goal_editor.dart';
import 'licenses.dart';

/// A tappable settings row: name in `item`, value or control on the right.
class _SettingRow extends StatelessWidget {
  const _SettingRow(this.title, {this.trailing, this.onTap, this.subtitle});
  final String title;
  final Widget? trailing;
  final VoidCallback? onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: t.item),
                    if (subtitle != null) Text(subtitle!, style: t.caption),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: Space.s2), Flexible(child: trailing!)],
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.only(bottom: 48),
      children: [
        const SectionTitle('Settings'),
        const SizedBox(height: 8),
        _SettingRow(
          'Currency symbol',
          trailing: Text(
            s.currency.isEmpty ? 'None' : s.currency,
            style: t.bodyAmount,
            textAlign: TextAlign.end,
          ),
          onTap: () => editCurrency(context),
        ),
        const Hairline(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(child: Text('Decimal places', style: t.item)),
              SizedBox(
                width: 140,
                child: ChoiceSegments<int>(
                  options: const [
                    ChoiceOption(0, label: '0'),
                    ChoiceOption(2, label: '2'),
                  ],
                  value: s.decimals,
                  onChanged: (v) => _changeDecimals(context, v),
                ),
              ),
            ],
          ),
        ),
        const Hairline(),
        _SettingRow(
          'Categories',
          trailing: const Align(
            alignment: Alignment.centerRight,
            child: PixelIcon(PixelIcons.chevronRight, size: 24),
          ),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
        ),
        const Hairline(),
        _SettingRow(
          'Savings goal',
          trailing: MaskedText(
            s.goal == null ? 'Off' : goalLabel(s, s.goal!),
            style: t.bodyAmount,
            textAlign: TextAlign.end,
          ),
          onTap: () => showGoalEditor(context),
        ),
        const SectionTitle('Appearance'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: ChoiceSegments<ThemeMode>(
            options: const [
              ChoiceOption(ThemeMode.system, label: 'System'),
              ChoiceOption(ThemeMode.light, label: 'Light'),
              ChoiceOption(ThemeMode.dark, label: 'Dark'),
            ],
            value: s.themeMode,
            onChanged: s.setThemeMode,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Text('Budget display', style: t.item),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: ChoiceSegments<BudgetDisplay>(
            options: const [
              ChoiceOption(BudgetDisplay.bars, label: 'Progress bars'),
              ChoiceOption(BudgetDisplay.ring, label: 'Ring chart'),
            ],
            value: s.budgetDisplay,
            onChanged: s.setBudgetDisplay,
          ),
        ),
        const SectionTitle('About'),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              const PixelCrystal(cell: 2),
              const SizedBox(width: Space.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('LUCENT', style: t.pixelDisplay),
                    Text('Version $appVersion', style: t.caption.copyWith(color: c.ink2)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Hairline(),
        _SettingRow(
          'Licenses',
          subtitle: 'Lucent $appVersion \u00b7 works fully offline',
          trailing: const Align(
            alignment: Alignment.centerRight,
            child: PixelIcon(PixelIcons.chevronRight, size: 24),
          ),
          onTap: () => Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const LicensesScreen())),
        ),
      ],
    );
  }

  Future<void> _changeDecimals(BuildContext context, int d) async {
    final s = StoreScope.read(context);
    final ok = await showLucentDialog<bool>(
      context,
      builder: (ctx) => LucentDialog(
        title: 'Use $d decimal places?',
        content: Text(
          d == 0
              ? 'Existing amounts will be rounded to whole numbers.'
              : 'Existing amounts keep their value (1,000 becomes 1,000.00).',
          style: ctx.text.body,
        ),
        actions: [
          LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx, false)),
          LucentButton(
            'Change',
            kind: KeycapKind.primary,
            haptic: Haptic.medium,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (ok == true) await s.setDecimals(d);
  }
}

Future<void> editCurrency(BuildContext context) async {
  final s = StoreScope.read(context);
  final ctl = TextEditingController(text: s.currency);
  final v = await showLucentDialog<String>(
    context,
    builder: (ctx) => LucentDialog(
      title: 'Currency symbol',
      content: LucentField(
        controller: ctl,
        autofocus: true,
        inputFormatters: [LengthLimitingTextInputFormatter(5)],
        hint: 'e.g. K, \$, \u20ac',
        onSubmitted: (x) => Navigator.pop(ctx, x),
      ),
      actions: [
        LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx)),
        LucentButton(
          'Save',
          kind: KeycapKind.primary,
          haptic: Haptic.none,
          onPressed: () => Navigator.pop(ctx, ctl.text),
        ),
      ],
    ),
  );
  if (v != null && v.trim() != s.currency) {
    fireHaptic(Haptic.medium);
    await s.setCurrency(v);
  }
}

/// Add, rename, recolor, archive (and delete unused) categories.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: IconKeycap(
          PixelIcons.chevronLeft,
          tooltip: 'Back',
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text('Categories'),
      ),
      body: Stack(
        children: [
          const MaxWidth(child: CategoryList()),
          Positioned(
            right: Space.s4,
            bottom: Space.s4,
            child: SafeArea(
              child: AddKeycap(
                tooltip: 'Add category',
                onPressed: () => showCategoryEditor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Categories grouped into Expense and Income sections.
class CategoryList extends StatelessWidget {
  const CategoryList({super.key, this.shrinkWrap = false});
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    List<Widget> section(Kind k, String title) {
      final list = s.categories.where((c) => c.kind == k).toList();
      return [
        SectionTitle(title,
            trailing: Align(
              alignment: Alignment.centerRight,
              child: LucentButton(
                'Add',
                kind: KeycapKind.ghost,
                icon: PixelIcons.plus,
                onPressed: () => showCategoryEditor(context, kind: k),
              ),
            )),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Text('None yet', style: t.caption),
          ),
        for (final c in list) ...[
          InkWell(
            onTap: () => showCategoryEditor(context, existing: c),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s4, vertical: Space.s2),
                child: Row(
                  children: [
                    CategoryDot(c, size: 12),
                    const SizedBox(width: Space.s3),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            style: c.archived ? t.item.copyWith(color: context.colors.ink2) : t.item,
                          ),
                          if (!c.archived && s.bases[c.id] != null)
                            MaskedText('Usually ${shownMoney(s, s.bases[c.id]!)} a month',
                                style: t.caption),
                        ],
                      ),
                    ),
                    if (c.archived) ...[
                      const SizedBox(width: Space.s2),
                      const Tag('Archived', kind: TagKind.archived),
                    ],
                    const SizedBox(width: Space.s2),
                    const PixelIcon(PixelIcons.edit, size: 24),
                  ],
                ),
              ),
            ),
          ),
          const Hairline(),
        ],
      ];
    }

    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        ...section(Kind.expense, 'Expense'),
        ...section(Kind.income, 'Income'),
      ],
    );
  }
}
