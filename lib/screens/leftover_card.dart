import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/savings.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'savings.dart';

/// The month-end card on Home: what's left of a month and what happens to
/// it (carry over, put into savings, or discard). Shows in a month's last 7
/// days and the first 7 days after it ends.
class LeftoverCardView extends StatefulWidget {
  const LeftoverCardView({super.key, required this.card});
  final LeftoverCard card;

  @override
  State<LeftoverCardView> createState() => _LeftoverCardViewState();
}

class _LeftoverCardViewState extends State<LeftoverCardView> {
  /// The owner tapped Change: show the three choices again.
  bool _changing = false;

  @override
  void didUpdateWidget(LeftoverCardView old) {
    super.didUpdateWidget(old);
    if (old.card.month != widget.card.month) _changing = false;
  }

  String _month(DateTime m) => DateFormat('MMMM').format(m);

  Future<void> _choose(LeftoverChoice choice) async {
    final s = StoreScope.read(context);
    final card = widget.card;
    String? part;
    if (choice == LeftoverChoice.save && s.savingsParts.isNotEmpty) {
      final picked = await _pickPart(context, s, card.choice?.partId);
      if (picked == null || !mounted) return;
      part = picked.id;
    }
    if (!await _confirmBelowZero(s, card, choice, part) || !mounted) return;
    fireHaptic(Haptic.medium);
    await s.chooseLeftover(card.month, choice, partId: part);
    if (mounted) setState(() => _changing = false);
  }

  /// Changing a settled "save" can leave its part below zero. Asks first.
  Future<bool> _confirmBelowZero(
    AppStore s,
    LeftoverCard card,
    LeftoverChoice choice,
    String? part,
  ) async {
    final old = card.choice;
    if (card.phase != CardPhase.after || old?.choice != LeftoverChoice.save) return true;
    if (choice == LeftoverChoice.save && part == old!.partId) return true;
    final key = s.savingsParts.any((p) => p.id == old!.partId) ? old!.partId : null;
    final after = (s.savingsBalances[key] ?? 0) - card.amount;
    if (after >= 0) return true;
    final name = savingsPartName(s, key);
    final cap = name[0].toUpperCase() + name.substring(1);
    final ok = await showLucentDialog<bool>(
      context,
      builder: (ctx) => LucentDialog(
        title: 'Change ${_month(card.month)}?',
        content: MaskedText(
          '$cap will be ${shownMoney(s, -after)} below zero.',
          style: ctx.text.body.copyWith(color: ctx.colors.over),
        ),
        actions: [
          LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx, false)),
          LucentButton(
            _label(choice),
            key: const Key('confirm-below-zero'),
            kind: KeycapKind.primary,
            haptic: Haptic.none,
            onPressed: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  static String _label(LeftoverChoice c) => switch (c) {
        LeftoverChoice.carry => 'Carry over',
        LeftoverChoice.save => 'Put into savings',
        LeftoverChoice.discard => 'Discard',
      };

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    final card = widget.card;
    final month = _month(card.month);
    final next = _month(DateTime(card.month.year, card.month.month + 1));
    final amount = shownMoney(s, card.amount);
    final choice = card.choice;
    final before = card.phase == CardPhase.before;
    String part(String? id) =>
        id == null || !s.savingsParts.any((p) => p.id == id) ? 'savings' : savingsPartName(s, id);

    final String title;
    String? caption;
    if (before) {
      final days = switch (card.daysToGo) {
        0 => 'last day',
        1 => '1 day to go',
        final n => '$n days to go',
      };
      title = '$month: $amount left, $days';
      if (choice != null && !_changing) {
        caption = switch (choice.choice) {
          LeftoverChoice.carry => 'Carrying over about $amount to $next',
          LeftoverChoice.save => 'Putting about $amount into ${part(choice.partId)}',
          LeftoverChoice.discard => 'Discarding $month’s leftover',
        };
      } else {
        caption = 'What happens to it when the month ends?';
      }
    } else if (choice != null && !_changing) {
      title = switch (choice.choice) {
        LeftoverChoice.carry => '$month: $amount carried over to $next',
        LeftoverChoice.save => '$month: $amount saved to ${part(choice.partId)}',
        LeftoverChoice.discard => '$month: $amount discarded',
      };
      caption = 'You can change this until ${DateFormat('d MMM').format(DateTime(card.month.year, card.month.month + 1, 7))}.';
    } else {
      title = '$month: $amount left';
      caption = 'Choose by ${DateFormat('d MMM').format(DateTime(card.month.year, card.month.month + 1, 7))}, '
          'or it’s discarded.';
    }
    final locked = choice != null && !_changing;
    final lockedBefore = locked && before;

    return Padding(
      key: const Key('leftover-card'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: HardShadow(
        color: c.keycap,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: c.surface,
            shape: PixelNotchBorder(notch: 2, side: BorderSide(color: c.line)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: PixelIcon(PixelIcons.savings, size: 16, color: c.accent),
                    ),
                    const SizedBox(width: Space.s2),
                    Expanded(child: MaskedText(title, style: t.item)),
                  ],
                ),
                const SizedBox(height: Space.s2),
                MaskedText(
                  caption,
                  style: lockedBefore ? t.body.copyWith(color: c.accent) : t.caption,
                ),
                const SizedBox(height: Space.s3),
                if (locked)
                  LucentButton(
                    'Change',
                    key: const Key('leftover-change'),
                    kind: KeycapKind.ghost,
                    haptic: Haptic.selection,
                    onPressed: () => setState(() => _changing = true),
                  )
                else
                  Wrap(
                    spacing: Space.s2,
                    runSpacing: Space.s2,
                    children: [
                      LucentButton(
                        'Carry over',
                        key: const Key('leftover-carry'),
                        haptic: Haptic.selection,
                        onPressed: () => _choose(LeftoverChoice.carry),
                      ),
                      LucentButton(
                        'Put into savings',
                        key: const Key('leftover-save'),
                        haptic: Haptic.selection,
                        onPressed: () => _choose(LeftoverChoice.save),
                      ),
                      LucentButton(
                        'Discard',
                        key: const Key('leftover-discard'),
                        kind: KeycapKind.ghost,
                        haptic: Haptic.selection,
                        onPressed: () => _choose(LeftoverChoice.discard),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Picks the part a leftover goes into ("Not split yet" by default).
/// Returns null when cancelled.
Future<({String? id})?> _pickPart(BuildContext context, AppStore s, String? current) {
  String? part = s.savingsParts.any((p) => p.id == current) ? current : null;
  return showLucentDialog<({String? id})>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Widget option(String? id, String label) => Keycap(
              selected: part == id,
              haptic: Haptic.selection,
              onPressed: () => setState(() => part = id),
              child: Text(label),
            );
        return LucentDialog(
          title: 'Put into savings',
          content: Wrap(
            key: const Key('savings-part-picker'),
            spacing: Space.s2,
            runSpacing: Space.s2,
            children: [
              for (final p in s.savingsParts) option(p.id, p.name),
              option(null, 'Not split yet'),
            ],
          ),
          actions: [
            LucentButton('Cancel', kind: KeycapKind.ghost, onPressed: () => Navigator.pop(ctx)),
            LucentButton(
              'Save',
              kind: KeycapKind.primary,
              haptic: Haptic.none,
              onPressed: () => Navigator.pop(ctx, (id: part)),
            ),
          ],
        );
      },
    ),
  );
}
