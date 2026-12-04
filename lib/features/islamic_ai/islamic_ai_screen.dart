import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_localization.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/failures.dart';
import '../../core/network/http_service.dart';
import '../../core/storage/prefs_store.dart';
import '../../core/widgets/ui.dart';
import '../universal_search/universal_search.dart';

class AiMessage {
  const AiMessage(
    this.fromUser,
    this.text, {
    this.hits = const [],
    this.remote = false,
  });
  final bool fromUser;
  final String text;
  final List<SearchHit> hits;
  final bool remote;
}

/// Strict system prompt used when (and only when) the user configures a
/// remote model. Retrieved sources are always passed as context.
const String aiSystemPrompt =
    'You are ALOUNI ISLAMIC AI, a study assistant. Answer ONLY from the numbered SOURCES provided. '
    'Always cite sources by number and name. Never invent Quran verses, hadith, gradings or fatwas. '
    'Clearly separate Quran, Hadith, Tafsir and your own explanation. Mention recognised scholarly differences. '
    'If the sources do not answer the question, say you are not sure and refer the user to qualified scholars. '
    'You are not a source of fatwa.';

/// ALOUNI ISLAMIC AI - retrieval first. Offline it lists cited sources only.
/// With an OpenAI-compatible endpoint configured by the user it drafts an
/// explanation constrained to those sources.
class IslamicAiScreen extends StatefulWidget {
  const IslamicAiScreen({super.key});

  @override
  State<IslamicAiScreen> createState() => _IslamicAiScreenState();
}

class _IslamicAiScreenState extends State<IslamicAiScreen> {
  final _c = TextEditingController();
  final List<AiMessage> _messages = [];
  bool _busy = false;

  Future<void> _ask() async {
    final q = _c.text.trim();
    if (q.isEmpty) return;
    _c.clear();
    setState(() {
      _messages.add(AiMessage(true, q));
      _busy = true;
    });
    final search = context.read<UniversalSearchService>();
    final prefs = context.read<PrefsStore>();
    final hits = (await search.search(q, {
      ...SearchType.values,
    }, perType: 4)).take(10).toList();
    if (!mounted) return;
    var answer = hits.isEmpty
        ? context.tr(
            'لم أجد مصادر مطابقة في المحتوى المتاح. لست متأكداً، فيُنصح بسؤال عالم مؤهل.',
            'I found no matching sources in the available content. I am not sure; please ask a qualified scholar.',
          )
        : context.tr(
            'هذه المصادر المطابقة لسؤالك (بدون توليد نصوص شرعية):',
            'These sources match your question (no religious text is generated):',
          );
    var remote = false;
    if (prefs.getBool(PrefKeys.aiRemoteEnabled) &&
        (prefs.getString(PrefKeys.aiKey) ?? '').isNotEmpty &&
        hits.isNotEmpty) {
      try {
        answer = await _askRemote(q, hits, prefs);
        remote = true;
      } on Failure catch (e) {
        if (!mounted) return;
        answer =
            '${context.tr('تعذر الاتصال بالنموذج', 'Could not reach the model')}: ${e.message}\n$answer';
      }
    }
    if (!mounted) return;
    setState(() {
      _messages.add(AiMessage(false, answer, hits: hits, remote: remote));
      _busy = false;
    });
  }

  Future<String> _askRemote(
    String q,
    List<SearchHit> hits,
    PrefsStore prefs,
  ) async {
    final http = context.read<HttpService>();
    final base =
        (prefs.getString(PrefKeys.aiBaseUrl) ?? 'https://api.openai.com/v1')
            .replaceAll(RegExp(r'/$'), '');
    final context0 = StringBuffer();
    for (var i = 0; i < hits.length; i++) {
      context0.writeln(
        '[${i + 1}] ${hits[i].title} (${hits[i].source}): ${hits[i].snippet}',
      );
    }
    final data = await http.postJson(
      '$base/chat/completions',
      headers: {'Authorization': 'Bearer ${prefs.getString(PrefKeys.aiKey)}'},
      body: {
        'model': prefs.getString(PrefKeys.aiModel) ?? 'gpt-4o-mini',
        'temperature': 0.2,
        'messages': [
          {'role': 'system', 'content': aiSystemPrompt},
          {'role': 'user', 'content': 'SOURCES:\n$context0\nQUESTION: $q'},
        ],
      },
    );
    return ((data['choices'] as List).first['message']['content'] as String)
        .trim();
  }

  Future<void> _configure() async {
    final prefs = context.read<PrefsStore>();
    final url = TextEditingController(
      text: prefs.getString(PrefKeys.aiBaseUrl) ?? 'https://api.openai.com/v1',
    );
    final model = TextEditingController(
      text: prefs.getString(PrefKeys.aiModel) ?? 'gpt-4o-mini',
    );
    final key = TextEditingController(
      text: prefs.getString(PrefKeys.aiKey) ?? '',
    );
    var enabled = prefs.getBool(PrefKeys.aiRemoteEnabled);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(ctx.tr('نموذج لغوي اختياري', 'Optional language model')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ctx.tr(
                    'بدون إعداد يعمل المساعد محلياً ويعرض المصادر فقط. إن فعّلت نموذجاً بعيداً فسيُرسل سؤالك والمقاطع المسترجعة إلى الخادم الذي تحدده، ويُحفظ المفتاح على جهازك بلا تشفير إضافي.',
                    'Without setup the assistant works locally and only lists sources. If you enable a remote model, your question and the retrieved passages are sent to the server you specify, and the key is stored on this device without extra encryption.',
                  ),
                  style: ctx.text.bodySmall,
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ctx.tr('تفعيل', 'Enable')),
                  value: enabled,
                  onChanged: (v) => setS(() => enabled = v),
                ),
                TextField(
                  controller: url,
                  decoration: const InputDecoration(
                    labelText: 'Base URL (OpenAI-compatible)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: model,
                  decoration: const InputDecoration(labelText: 'Model'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: key,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'API key'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.tr('إلغاء', 'Cancel')),
            ),
            FilledButton(
              onPressed: () async {
                await prefs.setString(PrefKeys.aiBaseUrl, url.text.trim());
                await prefs.setString(PrefKeys.aiModel, model.text.trim());
                await prefs.setString(PrefKeys.aiKey, key.text.trim());
                await prefs.setBool(PrefKeys.aiRemoteEnabled, enabled);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(ctx.tr('حفظ', 'Save')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('المساعد الإسلامي', 'Islamic AI')),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _configure,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: NoticeBanner(
              context.tr(
                'مساعد للبحث والدراسة وليس مرجعاً شرعياً ولا مفتياً. يذكر المصادر ولا يختلق آيات أو أحاديث، ويحيل المسائل الدقيقة إلى العلماء.',
                'A study and research helper, not an authoritative religious source or a mufti. It cites sources, never invents verses or hadith, and refers complex matters to scholars.',
              ),
              kind: NoticeKind.warning,
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        context.tr('جرّب أن تسأل:', 'Try asking:'),
                        style: context.text.titleSmall,
                      ),
                      for (final s
                          in context.isAr
                              ? [
                                  'ما أركان الصلاة؟',
                                  'ما حكم الزكاة؟',
                                  'ما معنى الصبر؟',
                                ]
                              : [
                                  'What are the pillars of prayer?',
                                  'What is the ruling on zakat?',
                                  'What does patience mean?',
                                ])
                        ListTile(
                          dense: true,
                          leading: const Icon(Icons.chat_bubble_outline),
                          title: Text(s),
                          onTap: () {
                            _c.text = s;
                            _ask();
                          },
                        ),
                    ],
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, i) {
                      final m = _messages[i];
                      return Align(
                        alignment: m.fromUser
                            ? AlignmentDirectional.centerEnd
                            : AlignmentDirectional.centerStart,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.all(12),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.9,
                          ),
                          decoration: BoxDecoration(
                            color: m.fromUser
                                ? context.cs.primaryContainer
                                : context.cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SelectableText(m.text),
                              if (m.remote)
                                Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    context.tr(
                                      'صياغة آلية مقيَّدة بالمصادر أدناه - تحقق منها.',
                                      'Machine-drafted wording constrained to the sources below - verify it.',
                                    ),
                                    style: context.text.labelSmall,
                                  ),
                                ),
                              for (var k = 0; k < m.hits.length; k++)
                                InkWell(
                                  onTap: () =>
                                      openSearchHit(context, m.hits[k]),
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      '[${k + 1}] ${searchTypeLabel(context, m.hits[k].type)} · ${m.hits[k].title}\n${m.hits[k].snippet}',
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.text.bodySmall,
                                    ),
                                  ),
                                ),
                              if (!m.fromUser)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    context.tr(
                                      'ليست فتوى. راجع أهل العلم.',
                                      'Not a fatwa. Consult scholars.',
                                    ),
                                    style: context.text.labelSmall?.copyWith(
                                      color: context.cs.error,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_busy) const LinearProgressIndicator(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _c,
                      onSubmitted: (_) => _ask(),
                      decoration: InputDecoration(
                        hintText: context.tr(
                          'اكتب سؤالك...',
                          'Ask a question...',
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _busy ? null : _ask,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(AppConstants.appNameEn, style: context.text.labelSmall),
          ),
        ],
      ),
    );
  }
}
