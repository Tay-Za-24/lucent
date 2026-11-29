import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/models.dart';
import '../money.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/controls.dart';
import '../widgets/pixel.dart';
import 'settings.dart';

/// First run: welcome -> currency & decimals -> create categories.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  late final TextEditingController _currency =
      TextEditingController(text: StoreScope.read(context).currency);

  @override
  void dispose() {
    _currency.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final t = context.text;
    final c = context.colors;
    Widget body;
    Widget button;
    switch (_step) {
      case 0:
        body = ListView(
          padding: const EdgeInsets.fromLTRB(16, 64, 16, 16),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: PixelCrystal(cell: 6),
            ),
            const SizedBox(height: 24),
            Text('LUCENT', style: t.pixelDisplay),
            const SizedBox(height: 16),
            Text('A calm, simple way to track what comes in and what goes out each month.',
                style: t.body.copyWith(color: c.ink2)),
            const SizedBox(height: 16),
            Text('Everything stays on this phone. No account, no internet.',
                style: t.body.copyWith(color: c.ink2)),
          ],
        );
        button = LucentButton(
          'Get started',
          kind: KeycapKind.primary,
          expand: true,
          onPressed: () => setState(() => _step = 1),
        );
      case 1:
        body = ListView(
          padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
          children: [
            Text('Your currency', style: t.title),
            const SizedBox(height: 8),
            Text('Type the symbol you want to see next to amounts.', style: t.caption),
            const SizedBox(height: 24),
            LucentField(
              label: 'Currency symbol',
              controller: _currency,
              hint: 'e.g. K, \$',
              inputFormatters: [LengthLimitingTextInputFormatter(5)],
              onChanged: (v) => s.setCurrency(v),
            ),
            const SizedBox(height: 24),
            Text('Decimal places', style: t.item),
            const SizedBox(height: 8),
            ChoiceSegments<int>(
              options: const [
                ChoiceOption(0, label: '0  (1,000)'),
                ChoiceOption(2, label: '2  (1,000.00)'),
              ],
              value: s.decimals,
              onChanged: (v) => s.setDecimals(v, convert: false),
            ),
            const SizedBox(height: 32),
            Text('Preview', style: t.caption),
            const SizedBox(height: 4),
            Text(formatMoney(s.decimals == 0 ? 12500 : 1250000, s.currency, s.decimals),
                style: t.headlineAmount),
          ],
        );
        button = LucentButton(
          'Continue',
          kind: KeycapKind.primary,
          expand: true,
          onPressed: () => setState(() => _step = 2),
        );
      default:
        final hasExpense = s.categories.any((x) => x.kind == Kind.expense);
        final hasIncome = s.categories.any((x) => x.kind == Kind.income);
        body = ListView(
          padding: const EdgeInsets.only(top: 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Your categories', style: t.title),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                  'Create the categories you use. You need at least one expense and one income category. '
                  'You can change them later in Settings.',
                  style: t.caption),
            ),
            const CategoryList(shrinkWrap: true),
          ],
        );
        button = LucentButton(
          hasExpense && hasIncome
              ? 'Start using Lucent'
              : 'Add ${!hasExpense ? 'an expense' : 'an income'} category',
          kind: KeycapKind.primary,
          expand: true,
          haptic: Haptic.medium,
          onPressed: hasExpense && hasIncome ? s.finishOnboarding : null,
        );
    }
    return Scaffold(
      appBar: _step > 0
          ? AppBar(
              automaticallyImplyLeading: false,
              leading: IconKeycap(
                PixelIcons.chevronLeft,
                tooltip: 'Back',
                onPressed: () => setState(() => _step--),
              ),
            )
          : null,
      body: SafeArea(child: MaxWidth(child: body)),
      bottomNavigationBar: SafeArea(
        child: Padding(padding: const EdgeInsets.all(16), child: button),
      ),
    );
  }
}
