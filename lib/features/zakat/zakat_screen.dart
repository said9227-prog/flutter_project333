import 'package:material_ui/material_ui.dart';

import '../../app/app_localization.dart';
import '../../core/widgets/ui.dart';

/// Pure calculation so it can be unit-tested.
class ZakatResult {
  const ZakatResult({
    required this.netWealth,
    required this.nisab,
    required this.due,
    required this.amount,
  });
  final double netWealth;
  final double nisab;
  final bool due;
  final double amount;
}

class ZakatCalculator {
  static const double rate = 0.025;
  static const double goldNisabGrams = 85;
  static const double silverNisabGrams = 595;

  static ZakatResult calculate({
    required double cash,
    required double goldGrams,
    required double silverGrams,
    required double goldPricePerGram,
    required double silverPricePerGram,
    required double tradeGoods,
    required double investments,
    required double debts,
    required bool useGoldNisab,
  }) {
    final net =
        cash +
        goldGrams * goldPricePerGram +
        silverGrams * silverPricePerGram +
        tradeGoods +
        investments -
        debts;
    final nisab = useGoldNisab
        ? goldNisabGrams * goldPricePerGram
        : silverNisabGrams * silverPricePerGram;
    final due = nisab > 0 && net >= nisab;
    return ZakatResult(
      netWealth: net,
      nisab: nisab,
      due: due,
      amount: due ? net * rate : 0,
    );
  }
}

/// Zakat calculator: prices are entered by the user (never invented).
class ZakatScreen extends StatefulWidget {
  const ZakatScreen({super.key});

  @override
  State<ZakatScreen> createState() => _ZakatScreenState();
}

class _ZakatScreenState extends State<ZakatScreen> {
  final Map<String, TextEditingController> _c = {
    for (final k in [
      'cash',
      'gold',
      'silver',
      'goldPrice',
      'silverPrice',
      'trade',
      'invest',
      'debts',
    ])
      k: TextEditingController(),
  };
  bool _goldNisab = true;
  ZakatResult? _result;

  double _v(String k) =>
      double.tryParse(_c[k]!.text.trim().replaceAll(',', '.')) ?? 0;

  void _calc() => setState(() {
    _result = ZakatCalculator.calculate(
      cash: _v('cash'),
      goldGrams: _v('gold'),
      silverGrams: _v('silver'),
      goldPricePerGram: _v('goldPrice'),
      silverPricePerGram: _v('silverPrice'),
      tradeGoods: _v('trade'),
      investments: _v('invest'),
      debts: _v('debts'),
      useGoldNisab: _goldNisab,
    );
  });

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(String key, String ar, String en) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: _c[key],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(labelText: context.tr(ar, en)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = _result;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('حاسبة الزكاة', 'Zakat calculator')),
      ),
      body: PageList(
        children: [
          NoticeBanner(
            context.tr(
              'ربع العشر (2.5%) إذا بلغ صافي المال النصاب وحال عليه الحول. النصاب: 85 غراماً من الذهب أو 595 غراماً من الفضة. أدخل أسعار اليوم بعملتك. يختلف العلماء في أي النصابين يُعتمد للنقود وفي زكاة الحلي.',
              '2.5% is due when net wealth reaches the nisab and a lunar year has passed. Nisab: 85 g of gold or 595 g of silver. Enter today\'s prices in your currency. Scholars differ on which nisab applies to cash and on zakat for jewellery.',
            ),
          ),
          const SizedBox(height: 12),
          _field('cash', 'النقد والأرصدة', 'Cash and bank balances'),
          _field('gold', 'الذهب (غرام)', 'Gold (grams)'),
          _field('silver', 'الفضة (غرام)', 'Silver (grams)'),
          _field('goldPrice', 'سعر غرام الذهب', 'Gold price per gram'),
          _field('silverPrice', 'سعر غرام الفضة', 'Silver price per gram'),
          _field('trade', 'عروض التجارة', 'Trade goods'),
          _field(
            'invest',
            'استثمارات وديون مستحقة لك',
            'Investments and debts owed to you',
          ),
          _field('debts', 'ديون عليك (حالّة)', 'Debts you owe (due now)'),
          SegmentedButton<bool>(
            segments: [
              ButtonSegment(
                value: true,
                label: Text(context.tr('نصاب الذهب', 'Gold nisab')),
              ),
              ButtonSegment(
                value: false,
                label: Text(context.tr('نصاب الفضة', 'Silver nisab')),
              ),
            ],
            selected: {_goldNisab},
            onSelectionChanged: (s) => setState(() => _goldNisab = s.first),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _calc,
            icon: const Icon(Icons.calculate),
            label: Text(context.tr('احسب', 'Calculate')),
          ),
          if (r != null) ...[
            const SizedBox(height: 16),
            AppCard(
              color: r.due ? context.cs.primaryContainer : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InfoRow(
                    context.tr('صافي المال', 'Net wealth'),
                    r.netWealth.toStringAsFixed(2),
                  ),
                  InfoRow(
                    context.tr('النصاب', 'Nisab'),
                    r.nisab == 0
                        ? context.tr('أدخل سعر المعدن', 'Enter the metal price')
                        : r.nisab.toStringAsFixed(2),
                  ),
                  const Divider(),
                  Text(
                    r.due
                        ? '${context.tr('الزكاة الواجبة', 'Zakat due')}: ${r.amount.toStringAsFixed(2)}'
                        : context.tr(
                            'لا زكاة واجبة (دون النصاب أو لم تُدخل الأسعار).',
                            'No zakat due (below nisab or prices not entered).',
                          ),
                    style: context.text.titleLarge,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          NoticeBanner(
            context.tr(
              'مصارف الزكاة ثمانية (التوبة 60). استشر عالماً في المسائل المعقدة كالأسهم والمستحقات.',
              'There are eight categories of recipients (9:60). Consult a scholar for complex cases such as shares and receivables.',
            ),
          ),
        ],
      ),
    );
  }
}
