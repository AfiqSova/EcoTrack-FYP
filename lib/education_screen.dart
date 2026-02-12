import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class EducationScreen extends StatelessWidget {
  const EducationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFF2DD4BF),
        appBar: AppBar(
          backgroundColor: const Color(0xFF2DD4BF),
          foregroundColor: Colors.white,
          title: const Text('Recycle Education'),
          centerTitle: true,
          elevation: 0,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            tabs: [
              Tab(icon: Icon(Icons.tips_and_updates), text: 'Tips'),
              Tab(icon: Icon(Icons.image), text: 'Infographics'),
              Tab(icon: Icon(Icons.quiz), text: 'Quiz'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_TipsTab(), _InfographicsTab(), _QuizTab()],
        ),
      ),
    );
  }
}

// Tips Tab — pulls from Firestore collection 'education_tips' (title, body)
class _TipsTab extends StatelessWidget {
  const _TipsTab();

  Stream<QuerySnapshot<Map<String, dynamic>>> _stream() {
    return FirebaseFirestore.instance
        .collection('education_tips')
        .orderBy('order', descending: false)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream(),
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? [];
          if (snapshot.connectionState == ConnectionState.waiting &&
              docs.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          // Fallback static tips if no Firestore content
          final tips = docs.isNotEmpty
              ? docs
                    .map(
                      (d) => {
                        'title': d.data()['title'] ?? 'Tip',
                        'body': d.data()['body'] ?? '',
                      },
                    )
                    .toList()
              : [
                  {
                    'title': 'Rinse before recycling',
                    'body':
                        'Clean containers to avoid contamination and odors.',
                  },
                  {
                    'title': 'Know your plastics',
                    'body': 'Only recycle plastics accepted by your facility.',
                  },
                  {
                    'title': 'Flatten cardboard',
                    'body':
                        'Save space and help processing by breaking down boxes.',
                  },
                ];
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemBuilder: (context, i) {
              final t = tips[i];
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.eco, color: Color(0xFF2DD4BF)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t['title'] as String,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t['body'] as String,
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemCount: tips.length,
          );
        },
      ),
    );
  }
}

// Infographics Tab — reads 'education_infographics' (imageUrl, title)
class _InfographicsTab extends StatelessWidget {
  const _InfographicsTab();

  Stream<QuerySnapshot<Map<String, dynamic>>> _stream() {
    return FirebaseFirestore.instance
        .collection('education_infographics')
        .orderBy('order', descending: false)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _stream(),
        builder: (context, snapshot) {
          final docs = snapshot.data?.docs ?? [];
          if (snapshot.connectionState == ConnectionState.waiting &&
              docs.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (docs.isEmpty) {
            // Fallback simple cards
            return GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              children: List.generate(4, (i) {
                return Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF9),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.image,
                      size: 48,
                      color: Color(0xFF2DD4BF),
                    ),
                  ),
                );
              }),
            );
          }
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final d = docs[i].data();
              final url = d['imageUrl'] as String?;
              final title = d['title'] as String? ?? '';
              return GestureDetector(
                onTap: () {
                  if (url != null && url.isNotEmpty) {
                    _showFullScreenImage(context, url, title);
                  }
                },
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (url != null && url.isNotEmpty)
                        Image.network(url, fit: BoxFit.cover)
                      else
                        Container(color: const Color(0xFFF0FDF9)),
                      Positioned(
                        left: 8,
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            title,
                            style: const TextStyle(color: Colors.white),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showFullScreenImage(
    BuildContext context,
    String imageUrl,
    String title,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(title, style: const TextStyle(color: Colors.white)),
            leading: IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.network(
                imageUrl,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                          : null,
                      color: const Color(0xFF2DD4BF),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.error, color: Colors.red, size: 48),
                        SizedBox(height: 8),
                        Text(
                          'Failed to load image',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Quiz Tab — simple 3-question quiz
class _QuizTab extends StatefulWidget {
  const _QuizTab();

  @override
  State<_QuizTab> createState() => _QuizTabState();
}

class _QuizTabState extends State<_QuizTab> {
  final _questions = const [
    {
      'q': 'Which items should be rinsed before recycling?',
      'a': [
        'Plastic bottles',
        'Cardboard boxes',
        'Newspapers',
        'All of the above',
      ],
      'correct': 0,
    },
    {
      'q': 'Which symbol indicates recyclability on plastics?',
      'a': ['Triangle of arrows', 'Skull icon', 'Wi‑Fi symbol', 'Battery icon'],
      'correct': 0,
    },
    {
      'q': 'What should you do with greasy pizza boxes?',
      'a': [
        'Recycle fully',
        'Trash or compost the greasy part',
        'Burn them',
        'Wash in sink',
      ],
      'correct': 1,
    },
  ];

  int _index = 0;
  int _score = 0;
  int? _selected;

  void _next() {
    if (_selected == null) return;
    if (_selected == _questions[_index]['correct']) _score++;
    if (_index < _questions.length - 1) {
      setState(() {
        _index++;
        _selected = null;
      });
    } else {
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Quiz Result'),
          content: Text('You scored $_score / ${_questions.length}!'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                setState(() {
                  _index = 0;
                  _score = 0;
                  _selected = null;
                });
              },
              child: const Text('Play Again'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _questions[_index];
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Question ${_index + 1}/${_questions.length}',
              style: const TextStyle(
                color: Color(0xFF2DD4BF),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              q['q'] as String,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            ...List.generate((q['a'] as List).length, (i) {
              final ans = (q['a'] as List)[i] as String;
              final isSel = _selected == i;
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton(
                  onPressed: () => setState(() => _selected = i),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: isSel
                          ? const Color(0xFF2DD4BF)
                          : Colors.grey.shade300,
                    ),
                    padding: const EdgeInsets.all(14),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isSel
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: isSel ? const Color(0xFF2DD4BF) : Colors.grey,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(ans)),
                    ],
                  ),
                ),
              );
            }),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _selected == null ? null : _next,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2DD4BF),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(_index < _questions.length - 1 ? 'Next' : 'Finish'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
