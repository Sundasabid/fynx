// Audit reference: AUDIT_REPORT.md — H36. The feed's ordering used to be
// sorted inside the screen's build method, which ran again every time any
// budget changed. It is a getter on the state now, and these pin what it
// puts where.
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/domain/entities/insight.dart';
import 'package:penny/presentation/bloc/insight/insight_state.dart';

void main() {
  InsightEntity insight({
    required String id,
    InsightType type = InsightType.tip,
    InsightPriority priority = InsightPriority.low,
    int minutesAgo = 0,
  }) => InsightEntity(
    id: id,
    title: id,
    description: id,
    type: type,
    impact: InsightImpact.neutral,
    priority: priority,
    createdAt: DateTime(
      2026,
      12,
      20,
      12,
    ).subtract(Duration(minutes: minutesAgo)),
  );

  InsightLoaded loaded(
    List<InsightEntity> insights, {
    Set<String> dismissedIds = const {},
  }) => InsightLoaded(insights: insights, dismissedIds: dismissedIds);

  group('the feed', () {
    test('puts alerts above everything else', () {
      final state = loaded([
        insight(id: 'old-tip', minutesAgo: 60),
        insight(id: 'alert', priority: InsightPriority.high, minutesAgo: 120),
        insight(id: 'new-tip'),
      ]);

      // The alert first even though it is the oldest; the rest newest first.
      expect(state.feed.map((i) => i.id), ['alert', 'new-tip', 'old-tip']);
    });

    test('orders the rest newest first', () {
      final state = loaded([
        insight(id: 'oldest', minutesAgo: 90),
        insight(id: 'newest'),
        insight(id: 'middle', minutesAgo: 30),
      ]);

      expect(state.feed.map((i) => i.id), ['newest', 'middle', 'oldest']);
    });

    test('leaves the velocity reading out, because it has its own meter', () {
      final state = loaded([
        insight(id: 'velocity', type: InsightType.velocity),
        insight(id: 'tip'),
      ]);

      expect(state.feed.map((i) => i.id), ['tip']);
      expect(state.velocity?.id, 'velocity');
    });

    test('leaves out what the person has dismissed', () {
      final state = loaded(
        [insight(id: 'kept'), insight(id: 'gone')],
        dismissedIds: {'gone'},
      );

      expect(state.feed.map((i) => i.id), ['kept']);
    });
  });

  group('hasAlerts', () {
    test('is true while a high-priority insight is showing', () {
      final state = loaded([
        insight(id: 'alert', priority: InsightPriority.high),
      ]);

      expect(state.hasAlerts, isTrue);
    });

    test('is false once it has been dismissed', () {
      final state = loaded(
        [insight(id: 'alert', priority: InsightPriority.high)],
        dismissedIds: {'alert'},
      );

      expect(state.hasAlerts, isFalse);
    });

    test('is false with nothing to show', () {
      expect(loaded(const []).hasAlerts, isFalse);
      expect(loaded(const []).velocity, isNull);
      expect(loaded(const []).feed, isEmpty);
    });
  });
}
