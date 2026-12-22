import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backend.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Backend.init();
  await Notes.instance.load();
  runApp(const MothakiratApp());
}

class Note {
  String title;
  String body;
  String tag;
  DateTime date;
  bool pinned;
  Note(this.title, this.body, this.tag, this.date, {this.pinned = false});

  Map<String, dynamic> toJson() => {'t': title, 'b': body, 'g': tag, 'd': date.toIso8601String(), 'p': pinned};

  factory Note.fromJson(Map<String, dynamic> j) => Note(
        j['t'] as String,
        j['b'] as String,
        j['g'] as String,
        DateTime.parse(j['d'] as String),
        pinned: j['p'] as bool? ?? false,
      );
}

const List<String> kTags = ['شغل', 'شخصي', 'أفكار', 'دراسة'];

class Notes extends ChangeNotifier {
  Notes._();
  static final Notes instance = Notes._();
  final List<Note> items = [];

  Future<void> load() async {
    final saved = await Backend.load('mothakirat');
    if (saved != null) {
      final list = (saved['notes'] as List?) ?? [];
      items
        ..clear()
        ..addAll(list.map((e) => Note.fromJson(e as Map<String, dynamic>)));
      if (items.isNotEmpty) return;
    }
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('notes_v1');
    if (raw != null && raw.isNotEmpty) {
      final list = jsonDecode(raw) as List;
      items
        ..clear()
        ..addAll(list.map((e) => Note.fromJson(e as Map<String, dynamic>)));
    }
    if (items.isEmpty) {
      final now = DateTime.now();
      items.addAll([
        Note('أفكار للفيديو الجاي', 'مقدمة عن الفلتر مع ديمو سريع، بعدها إزاي تبني شاشة كاملة في ١٠ دقايق.', 'أفكار', now.subtract(const Duration(hours: 3)), pinned: true),
        Note('مهام النهاردة', '١. أخلص شاشة السلة\n٢. أظبط الألوان في الوضع الليلي\n٣. أرفع الديمو', 'شغل', now.subtract(const Duration(hours: 7))),
        Note('ملخص مذاكرة', 'State management: setState للشاشة الواحدة، وChangeNotifier لما الحالة تتشارك بين شاشات.', 'دراسة', now.subtract(const Duration(days: 1))),
        Note('قائمة مشتريات', 'بن، لبن، خبز، فواكه', 'شخصي', now.subtract(const Duration(days: 2))),
      ]);
      await save();
    }
  }

  Future<void> save() async {
    await Backend.save('mothakirat', {'notes': items.map((e) => e.toJson()).toList()});
  }

  Future<void> add(Note n) async {
    items.insert(0, n);
    notifyListeners();
    await save();
  }
}

class MothakiratApp extends StatelessWidget {
  const MothakiratApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'مذكراتي',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(P.teal),
      home: AuthGate(appName: 'مذكراتي', builder: (_) => const ListScreen()),
      routes: {
        '/edit': (_) => const EditScreen(),
      },
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
    );
  }
}

class ListScreen extends StatefulWidget {
  const ListScreen({super.key});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  String q = '';
  String tag = 'الكل';

  @override
  Widget build(BuildContext context) {
    final n = Notes.instance;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: n,
          builder: (context, _) {
            final items = n.items.where((e) {
              final okTag = tag == 'الكل' || e.tag == tag;
              final okQ = q.isEmpty || e.title.contains(q) || e.body.contains(q);
              return okTag && okQ;
            }).toList();
            items.sort((a, b) {
              if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
              return b.date.compareTo(a.date);
            });
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('مذكراتي', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800))),
                    Text('${n.items.length} ملاحظة', style: const TextStyle(color: P.muted, fontSize: 13)),
                  ],
                ),
                const SizedBox(height: 14),
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: TextField(
                    onChanged: (v) => setState(() => q = v),
                    decoration: const InputDecoration(
                      hintText: 'ابحث في المذكرات',
                      hintStyle: TextStyle(color: P.muted),
                      icon: Icon(Icons.search_rounded, color: P.muted),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: ['الكل', ...kTags].map((t) {
                      final on = t == tag;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: GestureDetector(
                          onTap: () => setState(() => tag = t),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: on ? P.teal.withValues(alpha: 0.16) : P.panel,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: on ? P.teal : P.line),
                            ),
                            child: Text(t, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? P.text : P.muted)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 16),
                ...items.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pushNamed('/edit'),
                        child: Panel(
                          padding: const EdgeInsets.all(16),
                          accent: e.pinned ? P.teal.withValues(alpha: 0.5) : null,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(child: Text(e.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
                                  if (e.pinned) const Icon(Icons.push_pin_rounded, size: 16, color: P.teal),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(e.body, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: P.muted, fontSize: 13, height: 1.5)),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                    decoration: BoxDecoration(color: P.teal.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(99)),
                                    child: Text(e.tag, style: const TextStyle(fontSize: 11, color: P.teal, fontWeight: FontWeight.w700)),
                                  ),
                                  const Spacer(),
                                  Text(ago(e.date), style: const TextStyle(color: P.muted, fontSize: 11)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    )),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: P.teal,
        foregroundColor: const Color(0xFF06101C),
        onPressed: () => Navigator.of(context).pushNamed('/edit'),
        icon: const Icon(Icons.edit_rounded),
        label: const Text('ملاحظة جديدة', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }
}

class EditScreen extends StatefulWidget {
  const EditScreen({super.key});

  @override
  State<EditScreen> createState() => _EditScreenState();
}

class _EditScreenState extends State<EditScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  String _tag = 'شغل';

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: P.bg,
        title: const Text('ملاحظة جديدة', style: TextStyle(fontWeight: FontWeight.w800)),
        leading: IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.of(context).maybePop()),
        actions: [
          TextButton(
            onPressed: () async {
              final t = _title.text.trim();
              final b = _body.text.trim();
              if (t.isEmpty && b.isEmpty) {
                Navigator.of(context).pop();
                return;
              }
              await Notes.instance.add(Note(t.isEmpty ? 'بدون عنوان' : t, b, _tag, DateTime.now()));
              if (context.mounted) Navigator.of(context).pop();
            },
            child: const Text('حفظ', style: TextStyle(color: P.teal, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
        children: [
          TextField(
            controller: _title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: const InputDecoration(hintText: 'العنوان', hintStyle: TextStyle(color: P.muted), border: InputBorder.none),
          ),
          const Divider(color: P.line),
          TextField(
            controller: _body,
            maxLines: 8,
            style: const TextStyle(fontSize: 15, height: 1.7),
            decoration: const InputDecoration(hintText: 'اكتب هنا...', hintStyle: TextStyle(color: P.muted), border: InputBorder.none),
          ),
          const SizedBox(height: 18),
          const Text('التصنيف', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kTags.map((t) {
              final on = t == _tag;
              return GestureDetector(
                onTap: () => setState(() => _tag = t),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: on ? P.teal.withValues(alpha: 0.16) : P.panel,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: on ? P.teal : P.line),
                  ),
                  child: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: on ? P.text : P.muted)),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

String ago(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 60) return 'من ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
  return 'من ${diff.inDays} يوم';
}
