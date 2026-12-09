import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ReleaseChange {
  final String type;
  final String text;

  const ReleaseChange({required this.type, required this.text});

  factory ReleaseChange.fromJson(Map<String, dynamic> json) {
    return ReleaseChange(
      type: (json['type'] ?? 'improvement').toString(),
      text: (json['text'] ?? '').toString(),
    );
  }
}

class ReleaseEntry {
  final String version;
  final String date;
  final String title;
  final String summary;
  final List<ReleaseChange> changes;

  const ReleaseEntry({
    required this.version,
    required this.date,
    required this.title,
    required this.summary,
    required this.changes,
  });

  factory ReleaseEntry.fromJson(Map<String, dynamic> json) {
    final rawChanges = (json['changes'] as List<dynamic>?) ?? const [];
    return ReleaseEntry(
      version: (json['version'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      changes: rawChanges
          .whereType<Map<String, dynamic>>()
          .map(ReleaseChange.fromJson)
          .toList(),
    );
  }

  String get formattedDate {
    final parts = date.split('-');
    if (parts.length == 3) {
      return '${parts[2]}.${parts[1]}.${parts[0]}';
    }
    return date;
  }
}

class ReleaseScreen extends StatefulWidget {
  final Future<List<ReleaseEntry>> Function()? loader;

  const ReleaseScreen({super.key, this.loader});

  static Future<List<ReleaseEntry>> loadFromAssets() async {
    final raw = await rootBundle.loadString('assets/md/releases.json');
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(ReleaseEntry.fromJson)
        .toList();
  }

  @override
  State<ReleaseScreen> createState() => _ReleaseScreenState();
}

class _ReleaseScreenState extends State<ReleaseScreen> {
  late final Future<List<ReleaseEntry>> _releasesFuture;

  @override
  void initState() {
    super.initState();
    _releasesFuture = (widget.loader ?? ReleaseScreen.loadFromAssets)();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Releases & Neuerungen',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: FutureBuilder<List<ReleaseEntry>>(
        future: _releasesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Release-Historie konnte nicht geladen werden:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          final releases = snapshot.data ?? const [];
          if (releases.isEmpty) {
            return const Center(child: Text('Keine Releases vorhanden.'));
          }

          final latest = releases.first;

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.new_releases_rounded,
                              color: colorScheme.onPrimaryContainer,
                              size: 28,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Aether Mail',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primary,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'v${latest.version}',
                                style: TextStyle(
                                  color: colorScheme.onPrimary,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Stand: ${latest.formattedDate} • ${releases.length} ${releases.length == 1 ? 'Release' : 'Releases'}',
                          style: TextStyle(
                            color: colorScheme.onPrimaryContainer.withValues(
                              alpha: 0.85,
                            ),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...releases.asMap().entries.map((entry) {
                    final index = entry.key;
                    final release = entry.value;
                    final isCurrent = index == 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _ReleaseCard(
                        release: release,
                        isCurrent: isCurrent,
                      ),
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  final ReleaseEntry release;
  final bool isCurrent;

  const _ReleaseCard({required this.release, required this.isCurrent});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'v${release.version}',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
                if (isCurrent) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Aktuell',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  release.formattedDate,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              release.title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              release.summary,
              style: TextStyle(
                fontSize: 13.5,
                color: colorScheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 14),
            ...release.changes.map((change) => _ChangeRow(change: change)),
          ],
        ),
      ),
    );
  }
}

class _ChangeRow extends StatelessWidget {
  final ReleaseChange change;

  const _ChangeRow({required this.change});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final (label, color) = switch (change.type) {
      'feature' => ('Neu', Colors.green),
      'fix' => ('Behoben', Colors.orange),
      _ => ('Verbessert', Colors.blue),
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 78,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              change.text,
              style: TextStyle(
                fontSize: 13.5,
                color: colorScheme.onSurface,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
