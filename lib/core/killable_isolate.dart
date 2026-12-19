import 'dart:async';
import 'dart:isolate';

/// Thrown by [runKillable] (and anything that checks a [CancelToken]) when the
/// job was cancelled.
class CancelledException implements Exception {
  const CancelledException();
}

/// The worker isolate exited without delivering a result (e.g. out of memory).
class WorkerDiedException implements Exception {
  const WorkerDiedException();
}

class CancelToken {
  bool _cancelled = false;
  final List<void Function()> _callbacks = [];

  bool get isCancelled => _cancelled;

  /// Idempotent: callbacks run once.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final callbacks = List.of(_callbacks);
    _callbacks.clear();
    for (final callback in callbacks) {
      callback();
    }
  }

  /// Runs immediately when the token is already cancelled.
  void onCancel(void Function() callback) {
    if (_cancelled) {
      callback();
    } else {
      _callbacks.add(callback);
    }
  }

  void throwIfCancelled() {
    if (_cancelled) throw const CancelledException();
  }
}

class _Job<R> {
  _Job(this.computation, this.port);
  final FutureOr<R> Function() computation;
  final SendPort port;
}

Future<void> _worker<R>(_Job<R> job) async {
  try {
    final value = await job.computation();
    Isolate.exit(job.port, [true, value]);
  } catch (error, stack) {
    try {
      Isolate.exit(job.port, [false, error, stack.toString()]);
    } on ArgumentError {
      // The error object itself cannot cross the isolate boundary.
      Isolate.exit(job.port, [
        false,
        RemoteError(error.toString(), stack.toString()),
      ]);
    }
  }
}

/// Like `Isolate.run`, but [token] can kill the isolate mid-computation.
///
/// `Isolate.run` cannot be cancelled, so superseded jobs would keep burning CPU
/// and holding decoded pixels. The closure may capture only plain data (never a
/// provider, `ref` or anything holding a platform channel).
Future<R> runKillable<R>(
  FutureOr<R> Function() computation, {
  CancelToken? token,
}) {
  if (token?.isCancelled ?? false) {
    return Future.error(const CancelledException());
  }

  final completer = Completer<R>();
  final port = RawReceivePort();
  Isolate? isolate;

  port.handler = (Object? message) {
    port.close();
    if (completer.isCompleted) return;
    if (message is List && message.isNotEmpty && message[0] == true) {
      completer.complete(message[1] as R);
    } else if (message is List && message.length == 3) {
      completer.completeError(
        message[1]!,
        StackTrace.fromString(message[2] as String),
      );
    } else if (message is List && message.length == 2) {
      completer.completeError(message[1]!);
    } else {
      completer.completeError(const WorkerDiedException());
    }
  };

  token?.onCancel(() {
    isolate?.kill(priority: Isolate.immediate);
    port.close();
    if (!completer.isCompleted) {
      completer.completeError(const CancelledException());
    }
  });

  Isolate.spawn(
    _worker<R>,
    _Job<R>(computation, port.sendPort),
    onExit: port.sendPort,
    errorsAreFatal: true,
  ).then(
    (spawned) {
      isolate = spawned;
      // Cancelled while the spawn was still in flight: the callback above had no
      // isolate to kill yet.
      if (token?.isCancelled ?? false) {
        spawned.kill(priority: Isolate.immediate);
      }
    },
    onError: (Object error, StackTrace stack) {
      port.close();
      if (!completer.isCompleted) completer.completeError(error, stack);
    },
  );

  return completer.future;
}
