import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/storage/app_database.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';

/// Digital tasbeeh: several counters, targets, favourites, daily history and
/// statistics. Silent by design: no vibration on taps or when a target is met.
class TasbeehScreen extends StatefulWidget {
  const TasbeehScreen({super.key});

  @override
  State<TasbeehScreen> createState() => _TasbeehScreenState();
}

class _TasbeehScreenState extends State<TasbeehScreen> {
  List<Map<String, Object?>> _counters = [];
  int? _selected;
  Map<String, int> _week = {};
  int _total = 0;

  AppDatabase get _db => context.read<AppDatabase>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var rows = await _db.rows(
      'tasbeeh_counters',
      orderBy: 'favorite DESC, id ASC',
    );
    if (rows.isEmpty) {
      const defaults = [
        ['سبحان الله', 33],
        ['الحمد لله', 33],
        ['الله أكبر', 34],
        ['لا إله إلا الله', 100],
        ['أستغفر الله', 100],
        ['اللهم صل وسلم على نبينا محمد', 100],
      ];
      for (final d in defaults) {
        await _db.upsert('tasbeeh_counters', {
          'name': d[0],
          'target': d[1],
          'count': 0,
          'favorite': 0,
          'custom': 0,
          'created_at': DateTime.now().millisecondsSinceEpoch,
        });
      }
      rows = await _db.rows(
        'tasbeeh_counters',
        orderBy: 'favorite DESC, id ASC',
      );
    }
    final since = dayKey(DateTime.now().subtract(const Duration(days: 6)));
    final log = await _db.raw.rawQuery(
      'SELECT day, SUM(count) AS c FROM tasbeeh_log WHERE day >= ? GROUP BY day',
      [since],
    );
    final total = await _db.raw.rawQuery(
      'SELECT COALESCE(SUM(count),0) AS c FROM tasbeeh_log',
    );
    if (!mounted) return;
    setState(() {
      _counters = rows;
      _selected ??= rows.first['id'] as int;
      _week = {
        for (final r in log) r['day'] as String: (r['c'] as num).toInt(),
      };
      _total = (total.first['c'] as num).toInt();
    });
  }

  Map<String, Object?>? get _current =>
      _counters.where((c) => c['id'] == _selected).firstOrNull;

  Future<void> _tap() async {
    final c = _current;
    if (c == null) return;
    final id = c['id'] as int;
    final today = dayKey(DateTime.now());
    await _db.raw.rawUpdate(
      'UPDATE tasbeeh_counters SET count = count + 1 WHERE id = ?',
      [id],
    );
    await _db.raw.rawInsert(
      'INSERT INTO tasbeeh_log(day, counter_id, count) VALUES(?, ?, 1) ON CONFLICT(day, counter_id) DO UPDATE SET count = count + 1',
      [today, id],
    );
    await _load();
  }

  Future<void> _add() async {
    final name = await promptText(
      context,
      title: context.tr('اسم الذكر', 'Dhikr text'),
    );
    if (name == null || name.isEmpty || !mounted) return;
    final target = await promptText(
      context,
      title: context.tr('الهدف', 'Target count'),
      initial: '100',
      keyboard: TextInputType.number,
    );
    if (target == null) return;
    await _db.upsert('tasbeeh_counters', {
      'name': name,
      'target': int.tryParse(target) ?? 100,
      'count': 0,
      'favorite': 0,
      'custom': 1,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = _current;
    final count = (c?['count'] as int?) ?? 0;
    final target = (c?['target'] as int?) ?? 33;
    final fraction = target == 0 ? 0.0 : (count / target).clamp(0.0, 1.0);
    final maxWeek = _week.values.fold<int>(1, (a, b) => b > a ? b : a);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('المسبحة', 'Tasbeeh')),
        actions: [IconButton(icon: const Icon(Icons.add), onPressed: _add)],
      ),
      body: PageList(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final k in _counters)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      avatar: (k['favorite'] as int) == 1
                          ? const Icon(Icons.star, size: 16)
                          : null,
                      label: Text('${k['name']}'),
                      selected: k['id'] == _selected,
                      onSelected: (_) =>
                          setState(() => _selected = k['id'] as int),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: GestureDetector(
              onTap: _tap,
              child: SizedBox(
                width: 240,
                height: 240,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: fraction,
                        strokeWidth: 10,
                        backgroundColor: context.cs.primaryContainer,
                      ),
                    ),
                    Container(
                      width: 190,
                      height: 190,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: context.cs.primaryContainer.withValues(
                          alpha: 0.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$count',
                            style: context.text.displayMedium?.copyWith(
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                          Text('/ $target', style: context.text.titleMedium),
                          if (count >= target)
                            Icon(Icons.check_circle, color: context.cs.primary),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              '${c?['name'] ?? ''}',
              style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 26),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.restart_alt),
                label: Text(context.tr('تصفير', 'Reset')),
                onPressed: c == null
                    ? null
                    : () async {
                        await _db.raw.update(
                          'tasbeeh_counters',
                          {'count': 0},
                          where: 'id = ?',
                          whereArgs: [c['id']],
                        );
                        _load();
                      },
              ),
              TextButton.icon(
                icon: Icon(
                  (c?['favorite'] as int?) == 1
                      ? Icons.star
                      : Icons.star_border,
                ),
                label: Text(context.tr('مفضل', 'Favorite')),
                onPressed: c == null
                    ? null
                    : () async {
                        await _db.raw.update(
                          'tasbeeh_counters',
                          {'favorite': (c['favorite'] as int) == 1 ? 0 : 1},
                          where: 'id = ?',
                          whereArgs: [c['id']],
                        );
                        _load();
                      },
              ),
              TextButton.icon(
                icon: const Icon(Icons.flag_outlined),
                label: Text(context.tr('الهدف', 'Target')),
                onPressed: c == null
                    ? null
                    : () async {
                        final t = await promptText(
                          context,
                          title: context.tr('الهدف', 'Target'),
                          initial: '$target',
                          keyboard: TextInputType.number,
                        );
                        final n = int.tryParse(t ?? '');
                        if (n != null && n > 0) {
                          await _db.raw.update(
                            'tasbeeh_counters',
                            {'target': n},
                            where: 'id = ?',
                            whereArgs: [c['id']],
                          );
                          _load();
                        }
                      },
              ),
              if (c != null && (c['custom'] as int) == 1)
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    await _db.remove(
                      'tasbeeh_counters',
                      where: 'id = ?',
                      args: [c['id']],
                    );
                    _selected = null;
                    _load();
                  },
                ),
            ],
          ),
          SectionHeader(context.tr('الإحصاءات', 'Statistics')),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: context.tr('اليوم', 'Today'),
                  value: '${_week[dayKey(DateTime.now())] ?? 0}',
                  icon: Icons.today,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: context.tr('الإجمالي', 'All time'),
                  value: '$_total',
                  icon: Icons.all_inclusive,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppCard(
            child: SizedBox(
              height: 110,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 6; i >= 0; i--)
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final d = DateTime.now().subtract(Duration(days: i));
                          final v = _week[dayKey(d)] ?? 0;
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text('$v', style: context.text.labelSmall),
                              Container(
                                height: 8 + 60 * v / maxWeek,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: context.cs.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              Text(
                                '${d.day}/${d.month}',
                                style: context.text.labelSmall,
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.tr(
                'بدون اهتزاز: تجربة هادئة وبصرية فقط. التقدم يُحفظ تلقائياً على جهازك.',
                'No vibration: a calm, visual-only experience. Progress is saved automatically on your device.',
              ),
              style: context.text.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
