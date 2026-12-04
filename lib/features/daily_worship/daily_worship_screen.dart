import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/storage/app_database.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utilities/formatters.dart';
import '../../core/widgets/ui.dart';
import '../prayer_times/domain/prayer_models.dart';
import '../prayer_times/presentation/prayer_controller.dart';

/// Keys stored in `worship_log` (day, key, value).
class WorshipKeys {
  WorshipKeys._();
  static const prayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
  static const jamaah = 'jamaah_';
  static const sunnah = 'sunnah_rawatib';
  static const night = 'night_prayer';
  static const quranPages = 'quran_pages';
  static const morning = 'adhkar_morning';
  static const evening = 'adhkar_evening';
  static const fast = 'fast';
  static const charity = 'charity';
  static const memorization = 'memorized_ayahs';
}

/// Today's worship checklist, goals and personal reminders. Everything stays on
/// this device and is never ranked or shared.
class DailyWorshipScreen extends StatefulWidget {
  const DailyWorshipScreen({super.key});

  @override
  State<DailyWorshipScreen> createState() => _DailyWorshipScreenState();
}

class _DailyWorshipScreenState extends State<DailyWorshipScreen> {
  Map<String, int> _today = {};
  List<Map<String, Object?>> _reminders = [];
  int _pagesGoal = 5;

  AppDatabase get _db => context.read<AppDatabase>();
  String get _day => dayKey(DateTime.now());

  @override
  void initState() {
    super.initState();
    _pagesGoal =
        context.read<PrefsStore>().getJson(PrefKeys.worshipGoals)?['pages']
            as int? ??
        5;
    _load();
  }

  Future<void> _load() async {
    final rows = await _db.rows('worship_log', where: 'day = ?', args: [_day]);
    final rem = await _db.rows('reminders', orderBy: 'hour, minute');
    if (!mounted) return;
    setState(() {
      _today = {for (final r in rows) r['key'] as String: r['value'] as int};
      _reminders = rem;
    });
  }

  Future<void> _set(String key, int v) async {
    await _db.upsert('worship_log', {'day': _day, 'key': key, 'value': v});
    _load();
  }

  Widget _check(String key, String ar, String en, {IconData? icon}) =>
      CheckboxListTile(
        dense: true,
        secondary: icon == null ? null : Icon(icon),
        title: Text(context.tr(ar, en)),
        value: (_today[key] ?? 0) > 0,
        onChanged: (v) => _set(key, v == true ? 1 : 0),
      );

  Future<void> _addReminder() async {
    final prayer = context.read<PrayerController>();
    final title = await promptText(
      context,
      title: context.tr('نص التذكير', 'Reminder text'),
    );
    if (title == null || title.isEmpty || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 20, minute: 0),
    );
    if (t == null || !mounted) return;
    final id = await _db.raw.insert('reminders', {
      'title': title,
      'body': title,
      'hour': t.hour,
      'minute': t.minute,
      'enabled': 1,
    });
    await prayer.notifications.scheduleDailyReminder(
      id,
      'ALOUNI',
      title,
      t.hour,
      t.minute,
    );
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<PrayerController>();
    final prayed = WorshipKeys.prayers
        .where((p) => (_today[p] ?? 0) > 0)
        .length;
    final pages = _today[WorshipKeys.quranPages] ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('عبادات اليوم', "Today's worship")),
      ),
      body: PageList(
        children: [
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: context.tr('الصلوات', 'Prayers'),
                  value: '$prayed/5',
                  icon: Icons.mosque_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: context.tr('صفحات القرآن', 'Quran pages'),
                  value: '$pages/$_pagesGoal',
                  icon: Icons.menu_book_outlined,
                ),
              ),
            ],
          ),
          SectionHeader(context.tr('الصلوات الخمس', 'Five daily prayers')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final p in PrayerName.obligatory)
                  ListTile(
                    dense: true,
                    leading: Icon(p.icon),
                    title: Text(context.tr(p.ar, p.en)),
                    subtitle:
                        (_today[p.name] ?? 0) > 0 &&
                            (_today['${WorshipKeys.jamaah}${p.name}'] ?? 0) > 0
                        ? Text(context.tr('في جماعة', 'In congregation'))
                        : null,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: context.tr('جماعة', 'Congregation'),
                          icon: Icon(
                            (_today['${WorshipKeys.jamaah}${p.name}'] ?? 0) > 0
                                ? Icons.groups
                                : Icons.groups_outlined,
                          ),
                          onPressed: () async {
                            final on =
                                (_today['${WorshipKeys.jamaah}${p.name}'] ??
                                    0) ==
                                0;
                            await _db.upsert('worship_log', {
                              'day': _day,
                              'key': '${WorshipKeys.jamaah}${p.name}',
                              'value': on ? 1 : 0,
                            });
                            if (on) {
                              await _db.upsert('worship_log', {
                                'day': _day,
                                'key': p.name,
                                'value': 1,
                              });
                            }
                            _load();
                          },
                        ),
                        Checkbox(
                          value: (_today[p.name] ?? 0) > 0,
                          onChanged: (v) => _set(p.name, v == true ? 1 : 0),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          SectionHeader(context.tr('نوافل وأذكار', 'Voluntary acts & adhkar')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _check(
                  WorshipKeys.sunnah,
                  'السنن الرواتب',
                  'Sunnah prayers (rawatib)',
                  icon: Icons.repeat,
                ),
                _check(
                  WorshipKeys.night,
                  'قيام الليل',
                  'Night prayer',
                  icon: Icons.nights_stay_outlined,
                ),
                _check(
                  WorshipKeys.morning,
                  'أذكار الصباح',
                  'Morning adhkar',
                  icon: Icons.wb_sunny_outlined,
                ),
                _check(
                  WorshipKeys.evening,
                  'أذكار المساء',
                  'Evening adhkar',
                  icon: Icons.dark_mode_outlined,
                ),
                _check(
                  WorshipKeys.fast,
                  'صيام تطوع',
                  'Voluntary fast',
                  icon: Icons.no_food_outlined,
                ),
                _check(
                  WorshipKeys.charity,
                  'صدقة',
                  'Charity',
                  icon: Icons.volunteer_activism_outlined,
                ),
              ],
            ),
          ),
          SectionHeader(context.tr('القرآن والحفظ', 'Quran & memorization')),
          AppCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('صفحات مقروءة اليوم', 'Pages read today'),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: pages > 0
                          ? () => _set(WorshipKeys.quranPages, pages - 1)
                          : null,
                    ),
                    Text('$pages', style: context.text.titleMedium),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => _set(WorshipKeys.quranPages, pages + 1),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr(
                          'الهدف اليومي (صفحات)',
                          'Daily goal (pages)',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: _pagesGoal > 1
                          ? () => _goal(_pagesGoal - 1)
                          : null,
                    ),
                    Text('$_pagesGoal', style: context.text.titleMedium),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => _goal(_pagesGoal + 1),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr(
                          'آيات حفظتها اليوم',
                          'Ayahs memorized today',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: (_today[WorshipKeys.memorization] ?? 0) > 0
                          ? () => _set(
                              WorshipKeys.memorization,
                              _today[WorshipKeys.memorization]! - 1,
                            )
                          : null,
                    ),
                    Text(
                      '${_today[WorshipKeys.memorization] ?? 0}',
                      style: context.text.titleMedium,
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () => _set(
                        WorshipKeys.memorization,
                        (_today[WorshipKeys.memorization] ?? 0) + 1,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SectionHeader(
            context.tr('تذكيرات شخصية', 'Personal reminders'),
            actionLabel: context.tr('إضافة', 'Add'),
            onAction: _addReminder,
          ),
          if (_reminders.isEmpty)
            Text(
              context.tr(
                'لا توجد تذكيرات. تُجدول يومياً بدقة تقريبية لتوفير البطارية.',
                'No reminders yet. They repeat daily with battery-friendly timing.',
              ),
            ),
          for (final r in _reminders)
            ListTile(
              leading: const Icon(Icons.alarm),
              title: Text('${r['title']}'),
              subtitle: Text(
                '${two(r['hour'] as int)}:${two(r['minute'] as int)}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () async {
                  await c.notifications.cancelReminder(r['id'] as int);
                  await _db.remove(
                    'reminders',
                    where: 'id = ?',
                    args: [r['id']],
                  );
                  _load();
                },
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              '${context.tr('بياناتك خاصة ومحفوظة على جهازك فقط', 'Your data is private and stays on this device')} · ${AppConstants.appNameEn}',
              style: context.text.labelSmall,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _goal(int v) async {
    setState(() => _pagesGoal = v);
    await context.read<PrefsStore>().setJson(PrefKeys.worshipGoals, {
      'pages': v,
    });
  }
}
