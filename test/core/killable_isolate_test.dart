import 'dart:isolate';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/killable_isolate.dart';

// Top-level on purpose: a closure sent to an isolate drags its whole scope along.
int _answer() => 42;

class _WorkerError implements Exception {
  const _WorkerError(this.code);

  final int code;
}

int _throwTyped() => throw const _WorkerError(7);

int _spinForever() {
  while (true) {}
}

int _exitWithoutResult() => Isolate.exit();

void main() {
  test('returns the computation\'s value', () async {
    expect(await runKillable(_answer), 42);
  });

  test('rethrows a typed exception with its type', () async {
    await expectLater(
      runKillable(_throwTyped),
      throwsA(isA<_WorkerError>().having((e) => e.code, 'code', 7)),
    );
  });

  test('cancel kills a busy synchronous loop within 2 s', () async {
    final token = CancelToken();
    final future = runKillable(_spinForever, token: token);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final watch = Stopwatch()..start();
    token.cancel();
    await expectLater(future, throwsA(isA<CancelledException>()));
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('cancel before the isolate has spawned still cancels', () async {
    final token = CancelToken();
    final future = runKillable(_spinForever, token: token);
    token.cancel();
    await expectLater(future, throwsA(isA<CancelledException>()));
  });

  test('an already cancelled token never starts', () async {
    final token = CancelToken()..cancel();
    await expectLater(
      runKillable(_answer, token: token),
      throwsA(isA<CancelledException>()),
    );
  });

  test(
    'an isolate that exits without a result is a WorkerDiedException',
    () async {
      await expectLater(
        runKillable(_exitWithoutResult),
        throwsA(isA<WorkerDiedException>()),
      );
    },
  );

  test('onCancel callbacks run once, and immediately on a cancelled token', () {
    final token = CancelToken();
    var calls = 0;
    token.onCancel(() => calls++);
    token.cancel();
    token.cancel();
    token.onCancel(() => calls++);
    expect(calls, 2);
  });
}
