import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/guest_guard.dart';
import '../../data/dataresource/local_database_service.dart';
import 'insights_page.dart';

class MealHistoryPage extends StatefulWidget {
  const MealHistoryPage({super.key});

  @override
  State<MealHistoryPage> createState() => _MealHistoryPageState();
}

class _MealHistoryPageState extends State<MealHistoryPage> {
  final _db = LocalDatabaseService.instance;
  List<Map<String, dynamic>> _logs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _db.mealLogsRevision.addListener(_onChanged);
    _load();
  }

  @override
  void dispose() {
    _db.mealLogsRevision.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) _load(silent: true);
  }

  Future<void> _load({bool silent = false}) async {
    if (isGuestUser()) {
      setState(() {
        _logs = [];
        _loading = false;
      });
      return;
    }
    if (!silent) setState(() => _loading = true);
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final result = await _db.getMealLogs(
      uid,
      start: DateTime(2020),
      end: DateTime.now(),
    );
    final rows = [...result]..sort((a, b) => _ts(b).compareTo(_ts(a)));
    if (!mounted) return;
    setState(() {
      _logs = rows;
      _loading = false;
    });
  }

  int _ts(Map<String, dynamic> r) => (r['loggedAt'] as num?)?.toInt() ?? 0;
  DateTime _date(Map<String, dynamic> r) =>
      DateTime.fromMillisecondsSinceEpoch(_ts(r));
  int _kcal(Map<String, dynamic> r) =>
      ((r['calories'] as num?)?.toDouble() ?? 0).round();

  String _mealType(DateTime d) {
    final h = d.hour;
    if (h >= 5 && h < 11) return 'Breakfast';
    if (h >= 11 && h < 15) return 'Lunch';
    if (h >= 17 && h < 22) return 'Dinner';
    return 'Snack';
  }

  int get _todayKcal {
    final now = DateTime.now();
    return _logs
        .where((r) {
          final d = _date(r);
          return d.year == now.year && d.month == now.month && d.day == now.day;
        })
        .fold(0, (sum, r) => sum + _kcal(r));
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final today = DateFormat('MMM d').format(DateTime.now());

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your meal history',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
            ),
            Text(
              'Consumed meals only',
              style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: () => Navigator.of(
                            context,
                          ).popUntil((route) => route.isFirst),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.onPrimary,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Log a meal',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const InsightsPage(),
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            backgroundColor: c.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Insights',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Recent meals',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: c.onSurface,
                      ),
                    ),
                    Text(
                      '$today · ${NumberFormat('#,###').format(_todayKcal)} kcal',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_logs.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      isGuestUser()
                          ? 'Sign in to keep a history of the meals you eat.'
                          : 'No meals logged yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.onSurfaceVariant),
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _logs.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.78,
                        ),
                    itemBuilder: (_, i) {
                      final row = _logs[i];
                      final d = _date(row);
                      return _MealCard(
                        name: (row['strMeal'] as String?) ?? 'Meal',
                        thumb: (row['strMealThumb'] as String?) ?? '',
                        kcal: _kcal(row),
                        subtitle:
                            '${DateFormat('MMM d').format(d)} · '
                            '${_mealType(d)} · '
                            '${DateFormat('h:mm a').format(d)}',
                      );
                    },
                  ),
                const SizedBox(height: 14),
                Text(
                  'Only meals marked "Log as eaten" appear here. '
                  'Planned meals and favorites are not included.',
                  style: TextStyle(fontSize: 11.5, color: c.onSurfaceVariant),
                ),
              ],
            ),
    );
  }
}

class _MealCard extends StatelessWidget {
  final String name, thumb, subtitle;
  final int kcal;

  const _MealCard({
    required this.name,
    required this.thumb,
    required this.kcal,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    Widget placeholder() => Container(
      color: c.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.restaurant)),
    );

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: thumb.isEmpty
                      ? placeholder()
                      : Image.network(
                          thumb,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => placeholder(),
                        ),
                ),
                Positioned(
                  left: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '$kcal kcal',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: c.onSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: c.onSurface,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
