import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/swar_practice_words_data.dart';
import '../widgets/bottom_nav.dart';

class PracticeWordsScreen extends StatefulWidget {
  const PracticeWordsScreen({super.key});

  static const background = Color(0xFFFAF7EF);
  static const card = Color(0xFFFFFDF8);
  static const brown = Color(0xFF4D4033);
  static const blue = Color(0xFF354A82);
  static const gold = Color(0xFFC79B45);
  static const border = Color(0xFFE7DECD);

  @override
  State<PracticeWordsScreen> createState() => _PracticeWordsScreenState();
}

class _PracticeWordsScreenState extends State<PracticeWordsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  List<Map<String, dynamic>> get _allWords {
    final result = <Map<String, dynamic>>[];
    for (final category in ['swar', 'vyanjan']) {
      final entries = swarPracticeWordsData[category] as List;
      for (final rawEntry in entries) {
        final entry = Map<String, dynamic>.from(rawEntry as Map);
        for (final rawWord in entry['words'] as List) {
          result.add({
            ...Map<String, dynamic>.from(rawWord as Map),
            'sourceLetter': entry['letter'],
            'sourceTransliteration': entry['transliteration'],
            'sourceCategory': category,
            'level': entry['level'],
          });
        }
      }
    }
    return result;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allWords = _allWords;
    final filtered = allWords.where((word) {
      final q = _query.trim().toLowerCase();
      if (q.isEmpty) return true;
      return (word['sanskrit'] as String).toLowerCase().contains(q) ||
          (word['transliteration'] as String).toLowerCase().contains(q) ||
          (word['meaning'] as String).toLowerCase().contains(q) ||
          (word['sourceLetter'] as String).contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: PracticeWordsScreen.background,
      body: SafeArea(
        child: Column(
          children: [
            const _WordsHeader(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(19),
                    decoration: BoxDecoration(
                      color: PracticeWordsScreen.card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0x66C79B45)),
                      boxShadow: const [
                        BoxShadow(color: Color(0x10000000), blurRadius: 14, offset: Offset(0, 5)),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('शब्दाः', style: TextStyle(fontSize: 24, color: PracticeWordsScreen.blue, fontWeight: FontWeight.w600)),
                              SizedBox(height: 5),
                              Text('Explore Sanskrit words and their meanings', style: TextStyle(fontSize: 12, height: 1.4, color: Color(0xFF77716A))),
                            ],
                          ),
                        ),
                        Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(color: const Color(0x18C79B45), borderRadius: BorderRadius.circular(18)),
                          child: const Icon(Icons.menu_book_rounded, color: PracticeWordsScreen.gold, size: 27),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search Sanskrit words or meanings',
                      hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9A9185)),
                      prefixIcon: const Icon(Icons.search_rounded, color: PracticeWordsScreen.gold),
                      suffixIcon: _query.isEmpty ? null : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () { _searchController.clear(); setState(() => _query = ''); }),
                      filled: true,
                      fillColor: PracticeWordsScreen.card,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: PracticeWordsScreen.border)),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: PracticeWordsScreen.border)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: PracticeWordsScreen.gold)),
                    ),
                  ),
                  const SizedBox(height: 19),
                  Row(
                    children: [
                      const _WordsSectionLabel(title: 'सर्वे शब्दाः', subtitle: 'ALL SANSKRIT WORDS'),
                      const Spacer(),
                      Text('${filtered.length} WORDS', style: const TextStyle(fontSize: 9, letterSpacing: 1, color: Color(0xFF8A8175))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No words found', style: TextStyle(color: PracticeWordsScreen.brown))))
                  else
                    ...filtered.map((word) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _WordListCard(
                        word: word,
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => WordDetailScreen(word: word))),
                      ),
                    )),
                ],
              ),
            ),
            const BottomNav(currentIndex: 2),
          ],
        ),
      ),
    );
  }
}

class _WordsHeader extends StatelessWidget {
  const _WordsHeader();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
    decoration: const BoxDecoration(color: Color(0xFFFFFCF5), border: Border(bottom: BorderSide(color: PracticeWordsScreen.border))),
    child: Row(children: [
      IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded, color: PracticeWordsScreen.brown), style: IconButton.styleFrom(side: const BorderSide(color: PracticeWordsScreen.border))),
      const SizedBox(width: 7),
      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Learn Words', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: PracticeWordsScreen.brown)),
        Text('संस्कृत शब्दाः', style: TextStyle(fontSize: 11, color: Color(0xFF77716A))),
      ]),
    ]),
  );
}

class _WordsSectionLabel extends StatelessWidget {
  final String title;
  final String subtitle;
  const _WordsSectionLabel({required this.title, required this.subtitle});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [const Text('⌘', style: TextStyle(fontSize: 13, color: PracticeWordsScreen.gold)), const SizedBox(width: 8), Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: PracticeWordsScreen.brown))]),
    const SizedBox(height: 3),
    Text(subtitle, style: const TextStyle(fontSize: 9, letterSpacing: 1.2, color: Color(0xFF8A8175))),
  ]);
}

class _WordListCard extends StatelessWidget {
  final Map<String, dynamic> word;
  final VoidCallback onTap;
  const _WordListCard({required this.word, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(
    color: PracticeWordsScreen.card,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: PracticeWordsScreen.border), boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 8, offset: Offset(0, 3))]),
        child: Row(children: [
          Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0x14354A82), borderRadius: BorderRadius.circular(15)), alignment: Alignment.center, child: Text(word['sanskrit'] as String, style: const TextStyle(fontSize: 20, color: PracticeWordsScreen.blue))),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(word['sanskrit'] as String, style: const TextStyle(fontSize: 19, color: PracticeWordsScreen.brown, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(word['transliteration'] as String, style: const TextStyle(fontSize: 11, color: PracticeWordsScreen.blue)),
            const SizedBox(height: 4),
            Text(word['meaning'] as String, style: const TextStyle(fontSize: 12, color: Color(0xFF77716A))),
          ])),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('वर्ण · ${word['sourceLetter']}', style: const TextStyle(fontSize: 10, color: Color(0xFF8A8175))),
            const SizedBox(height: 8),
            const Icon(Icons.chevron_right_rounded, color: PracticeWordsScreen.gold),
          ]),
        ]),
      ),
    ),
  );
}

class WordDetailScreen extends StatelessWidget {
  final Map<String, dynamic> word;
  const WordDetailScreen({super.key, required this.word});

  @override
  Widget build(BuildContext context) {
    final sanskrit = word['sanskrit'] as String;
    final transliteration = word['transliteration'] as String;
    final meaning = word['meaning'] as String;
    return Scaffold(
      backgroundColor: PracticeWordsScreen.background,
      body: SafeArea(child: Column(children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(color: Color(0xFFFFFCF5), border: Border(bottom: BorderSide(color: PracticeWordsScreen.border))),
          child: Row(children: [
            IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back_rounded, color: PracticeWordsScreen.brown), style: IconButton.styleFrom(side: const BorderSide(color: PracticeWordsScreen.border))),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('शब्द · $sanskrit', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: PracticeWordsScreen.brown)),
              const Text('संस्कृत शब्दः', style: TextStyle(fontSize: 11, color: Color(0xFF77716A))),
            ]),
            const Spacer(),
            IconButton(onPressed: null, icon: const Icon(Icons.dark_mode_outlined, color: PracticeWordsScreen.brown), style: ButtonStyle(backgroundColor: const WidgetStatePropertyAll(PracticeWordsScreen.card), side: const WidgetStatePropertyAll(BorderSide(color: PracticeWordsScreen.border)))),
          ]),
        ),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _WordHeroCard(sanskrit: sanskrit, transliteration: transliteration),
          const SizedBox(height: 26),
          const _WordsSectionLabel(title: 'शुद्ध उच्चारणम्', subtitle: 'CORRECT PRONUNCIATION'),
          const SizedBox(height: 12),
          Material(
            color: const Color(0xFFF8F2E7),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('No audio available')),
              ),
              child: Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13), decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: PracticeWordsScreen.border)), child: Row(children: [
                Container(width: 40, height: 40, decoration: const BoxDecoration(color: PracticeWordsScreen.blue, shape: BoxShape.circle), child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 25)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Listen — $sanskrit', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: PracticeWordsScreen.brown)), const SizedBox(height: 3), Text(transliteration, style: const TextStyle(fontSize: 10, color: Color(0xFF77716A)))])),
                const Icon(Icons.volume_up_outlined, color: Color(0xFF8A8175), size: 17),
              ])),
            ),
          ),
          const SizedBox(height: 24),
          const _WordsSectionLabel(title: 'अर्थः', subtitle: 'MEANING'),
          const SizedBox(height: 12),
          Container(width: double.infinity, padding: const EdgeInsets.all(19), decoration: BoxDecoration(color: PracticeWordsScreen.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: PracticeWordsScreen.border), boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 12, offset: Offset(0, 4))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(meaning, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: PracticeWordsScreen.brown)),
            const SizedBox(height: 7),
            Text(sanskrit, style: const TextStyle(fontSize: 17, color: PracticeWordsScreen.blue)),
          ])),
          const SizedBox(height: 24),
          const _WordsSectionLabel(title: 'शब्द परिचयः', subtitle: 'WORD INFORMATION'),
          const SizedBox(height: 12),
          Container(width: double.infinity, padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: PracticeWordsScreen.card, borderRadius: BorderRadius.circular(20), border: Border.all(color: PracticeWordsScreen.border)), child: Column(children: [
            _InfoRow(label: 'Transliteration', value: transliteration),
            const Divider(height: 22, color: PracticeWordsScreen.border),
            _InfoRow(label: 'Associated sound', value: '${word['sourceLetter']} · ${word['sourceTransliteration']}'),
            if (word['level'] == 'rare_or_advanced') ...[
              const Divider(height: 22, color: PracticeWordsScreen.border),
              const _InfoRow(label: 'Level', value: 'Rare / Advanced'),
            ],
          ])),
          const SizedBox(height: 24),
          Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15), decoration: BoxDecoration(color: const Color(0x14E7A13B), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0x66C79B45)),), child: const Row(children: [Icon(Icons.lightbulb_outline_rounded, color: PracticeWordsScreen.gold, size: 20), SizedBox(width: 12), Expanded(child: Text('Explore the word, its transliteration and meaning.', style: TextStyle(fontSize: 13, color: PracticeWordsScreen.brown)))])),
        ]))),
        const BottomNav(currentIndex: 2),
      ])),
    );
  }
}

class _WordHeroCard extends StatelessWidget {
  final String sanskrit;
  final String transliteration;
  const _WordHeroCard({required this.sanskrit, required this.transliteration});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    height: 222,
    decoration: BoxDecoration(color: PracticeWordsScreen.card, borderRadius: BorderRadius.circular(28), border: Border.all(color: PracticeWordsScreen.border), boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 12, offset: Offset(0, 5))]),
    child: Stack(alignment: Alignment.center, children: [
      const SizedBox(width: 190, height: 190, child: CustomPaint(painter: _WordMandalaPainter())),
      Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(sanskrit, textAlign: TextAlign.center, style: const TextStyle(fontSize: 48, height: 1.15, color: PracticeWordsScreen.brown)),
        const SizedBox(height: 12),
        Text(transliteration, style: const TextStyle(fontSize: 13, color: PracticeWordsScreen.blue)),
        const SizedBox(height: 4),
        const Text('Sanskrit word', style: TextStyle(fontSize: 12, color: Color(0xFF77716A))),
      ]),
    ]),
  );
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Row(children: [Expanded(child: Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF8A8175)))), Flexible(child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13, color: PracticeWordsScreen.brown, fontWeight: FontWeight.w600)))]);
}

class _WordMandalaPainter extends CustomPainter {
  const _WordMandalaPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2 - 8;
    final paint = Paint()..color = const Color(0x20C79B45)..style = PaintingStyle.stroke..strokeWidth = 1;
    for (final ring in [radius * .35, radius * .65, radius * .92]) {
      canvas.drawCircle(center, ring, paint);
    }
    for (var i = 0; i < 12; i++) {
      final angle = i * math.pi / 6;
      canvas.drawLine(center, center + Offset(radius * math.cos(angle), radius * math.sin(angle)), paint);
    }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
