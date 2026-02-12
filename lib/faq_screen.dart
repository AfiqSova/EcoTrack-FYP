import 'package:flutter/material.dart';

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  List<Map<String, String>> get _faqs => const [
    {
      'q': 'How does the bin open by itself?',
      'a':
          'A small distance sensor notices when your hand is close. The bin’s controller then moves a small motor to lift the lid.',
    },
    {
      'q': 'Can I still use the bin if there’s no internet?',
      'a':
          'Yes. The lid will still open/close using the sensor even if the bin’s Wi‑Fi is down. The app/dashboard just won’t get updates until the connection comes back.',
    },
    {
      'q': 'How does the app open the lid?',
      'a':
          'In the user flow, the lid opens automatically after you scan the bin QR and start a disposal (e.g., choose item type). The app sends an “OPEN” lid command to the cloud, the bin polls for it, opens the lid, then clears the command. (Admins can also trigger the same command from the dashboard via “Open Lid”.)',
    },
    {
      'q': 'How does the app know a bin is online?',
      'a':
          'The bin sends a quick “I’m online” update to the cloud about every 10 seconds. If those updates stop, the app shows the bin as offline.',
    },
    {
      'q': 'Do I still earn points if the bin is offline?',
      'a':
          'Points are added only when your phone/app can upload the disposal. If the bin’s Wi‑Fi is down, you can still throw items in, but points can’t be recorded at that moment.',
    },
    {
      'q': 'Who maintains the bins?',
      'a':
          'Facilities staff or admins check the dashboard and arrange servicing when a bin is full, has a problem, or goes offline.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF2DD4BF),
        foregroundColor: Colors.white,
        title: const Text('FAQ'),
      ),
      body: Container(
        color: const Color(0xFFF8FAFC),
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _faqs.length,
          itemBuilder: (context, index) {
            final item = _faqs[index];
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Theme(
                data: Theme.of(context).copyWith(
                  dividerColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                ),
                child: ExpansionTile(
                  shape: const Border(),
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  childrenPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Text(
                    item['q']!,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        item['a']!,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
