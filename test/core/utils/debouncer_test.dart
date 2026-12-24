// Audit H7: search goes to the backend, so the history screen waited for a
// pause in typing instead of querying once per character.
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:penny/core/utils/debouncer.dart';

void main() {
  test('eight keystrokes in a row produce one call, not eight', () {
    fakeAsync((async) {
      final debouncer = Debouncer(duration: const Duration(milliseconds: 300));
      addTearDown(debouncer.dispose);

      var calls = 0;
      for (var i = 0; i < 8; i++) {
        debouncer.run(() => calls++);
        async.elapse(const Duration(milliseconds: 50));
      }
      expect(calls, 0, reason: 'still typing');

      async.elapse(const Duration(milliseconds: 300));
      expect(calls, 1);
    });
  });

  test('a pause longer than the window runs each time', () {
    fakeAsync((async) {
      final debouncer = Debouncer(duration: const Duration(milliseconds: 300));
      addTearDown(debouncer.dispose);

      var calls = 0;
      debouncer.run(() => calls++);
      async.elapse(const Duration(milliseconds: 400));
      debouncer.run(() => calls++);
      async.elapse(const Duration(milliseconds: 400));

      expect(calls, 2);
    });
  });

  test('cancel drops the pending call, so a disposed screen is not woken', () {
    fakeAsync((async) {
      final debouncer = Debouncer(duration: const Duration(milliseconds: 300));

      var calls = 0;
      debouncer.run(() => calls++);
      expect(debouncer.isPending, isTrue);

      debouncer.dispose();
      async.elapse(const Duration(seconds: 1));

      expect(calls, 0);
      expect(debouncer.isPending, isFalse);
    });
  });

  test('flush runs it now and clears what was waiting', () {
    fakeAsync((async) {
      final debouncer = Debouncer(duration: const Duration(milliseconds: 300));
      addTearDown(debouncer.dispose);

      var calls = 0;
      debouncer.run(() => calls++);
      debouncer.flush(() => calls++);

      expect(calls, 1);
      async.elapse(const Duration(seconds: 1));
      expect(calls, 1, reason: 'the queued call was replaced, not added to');
    });
  });
}
