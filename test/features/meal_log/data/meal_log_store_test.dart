import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/domain/meal_entry.dart';
import 'package:snapcal/features/meal_log/domain/meal_log_file.dart';
import 'package:snapcal/features/pro/domain/free_limits.dart';

import '../../../helpers/fakes.dart';

MealEntry entry(String id, {String dateKey = '2026-12-20', DateTime? at}) {
  final t = at ?? DateTime.utc(2026, 12, 20, 12);
  return MealEntry(
    id: id,
    eatenAt: t,
    dateKey: dateKey,
    meal: ScriptedMealEstimator.meal(),
    updatedAt: t,
  );
}

void main() {
  late Directory dir;
  late Directory root;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('snapcal_log_');
    root = Directory('${dir.path}/meal_log');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  List<String> names() =>
      [for (final f in root.listSync()) f.uri.pathSegments.last]..sort();

  test('a missing month is empty and nothing is created by reading', () async {
    expect(await MealLogStore(root).month('2026-12'), isEmpty);
    expect(root.existsSync(), isFalse);
  });

  test('add, edit and delete persist across a new store instance', () async {
    final store = MealLogStore(root);
    await store.upsert(entry('a'));
    await store.upsert(entry('b', at: DateTime.utc(2026, 12, 20, 18)));

    var again = await MealLogStore(root).month('2026-12');
    expect([for (final e in again) e.id], ['a', 'b']);

    final base = ScriptedMealEstimator.meal();
    final edited = entry(
      'a',
    ).copyWith(meal: base, updatedAt: DateTime.utc(2026, 12, 21));
    await store.upsert(edited);
    again = await MealLogStore(root).month('2026-12');
    expect(again, hasLength(2));
    expect(
      again.firstWhere((e) => e.id == 'a').updatedAt,
      DateTime.utc(2026, 12, 21),
    );

    await store.delete('a', '2026-12');
    again = await MealLogStore(root).month('2026-12');
    expect([for (final e in again) e.id], ['b']);
    // No temp file is left behind.
    expect(names(), ['2026-12.json']);
  });

  test(
    'deleting the last entry of a month leaves a valid empty month',
    () async {
      final store = MealLogStore(root);
      await store.upsert(entry('a'));
      await store.delete('a', '2026-12');
      expect(await MealLogStore(root).month('2026-12'), isEmpty);
      expect(
        decodeMonth(File('${root.path}/2026-12.json').readAsStringSync()),
        isA<MealLogOk>(),
      );
      expect(names(), ['2026-12.json']);
    },
  );

  test(
    'editing an entry of an earlier month rewrites only that month',
    () async {
      final store = MealLogStore(root);
      await store.upsert(entry('old', dateKey: '2026-11-30'));
      await store.upsert(entry('new'));
      final nov = File('${root.path}/2026-11.json');
      final dec = File('${root.path}/2026-12.json').readAsStringSync();
      await store.upsert(
        entry(
          'old',
          dateKey: '2026-11-30',
        ).copyWith(updatedAt: DateTime.utc(2026, 12, 20, 13)),
      );
      expect(File('${root.path}/2026-12.json').readAsStringSync(), dec);
      expect(nov.existsSync(), isTrue);
      expect(await store.month('2026-11'), hasLength(1));
    },
  );

  test('100 entries round-trip, interleaved with deletes', () async {
    final store = MealLogStore(root);
    await Future.wait([
      for (var i = 0; i < 100; i++)
        store.upsert(entry('e$i', at: DateTime.utc(2026, 12, 20, 0, 0, i))),
    ]);
    await Future.wait([
      for (var i = 0; i < 100; i += 2) store.delete('e$i', '2026-12'),
    ]);
    final left = await MealLogStore(root).month('2026-12');
    expect(left, hasLength(50));
    expect(left.first.id, 'e1');
  });

  test('deleting an unknown id changes nothing', () async {
    final store = MealLogStore(root);
    await store.upsert(entry('a'));
    final before = File('${root.path}/2026-12.json').lastModifiedSync();
    await store.delete('nope', '2026-12');
    await store.delete('a', '2026-11');
    expect(File('${root.path}/2026-12.json').lastModifiedSync(), before);
    expect(await store.month('2026-12'), hasLength(1));
  });

  test('entries are returned oldest first', () async {
    final store = MealLogStore(root);
    await store.upsert(entry('late', at: DateTime.utc(2026, 12, 20, 20)));
    await store.upsert(entry('early', at: DateTime.utc(2026, 12, 20, 8)));
    expect(
      [for (final e in await store.month('2026-12')) e.id],
      ['early', 'late'],
    );
  });

  group('month boundaries and time zone', () {
    test('each entry goes into the file of its own dateKey', () async {
      final store = MealLogStore(root);
      await store.upsert(entry('dec', dateKey: '2026-12-31'));
      await store.upsert(entry('jan', dateKey: '2027-01-01'));
      expect(names(), ['2026-12.json', '2027-01.json']);
      expect([for (final e in await store.month('2026-12')) e.id], ['dec']);
      expect([for (final e in await store.month('2027-01')) e.id], ['jan']);
    });

    test('a meal saved at 23:59 local stays on that local day', () async {
      final local = DateTime(2026, 12, 31, 23, 59);
      final saved = MealEntry(
        id: 'late',
        eatenAt: local.toUtc(),
        dateKey: localDateKey(local),
        meal: ScriptedMealEstimator.meal(),
        updatedAt: local.toUtc(),
      );
      expect(saved.dateKey, '2026-12-31');
      await MealLogStore(root).upsert(saved);
      final back = (await MealLogStore(root).month('2026-12')).single;
      // The day comes from the stored key, not from re-reading the UTC time
      // in whatever zone the phone is in now.
      expect(back.dateKey, '2026-12-31');
      expect(back.eatenAt, local.toUtc());
    });

    test('a UTC time on the next day keeps the saved local date', () async {
      // 23:30 UTC on 31 Dec is already 1 Jan in UTC+7.
      final e = entry(
        'tz',
        dateKey: '2027-01-01',
        at: DateTime.utc(2026, 12, 31, 23, 30),
      );
      final store = MealLogStore(root);
      await store.upsert(e);
      expect(await store.month('2026-12'), isEmpty);
      expect((await store.month('2027-01')).single.id, 'tz');
    });

    test('a month that is not yyyy-MM is refused (it names a file)', () async {
      final store = MealLogStore(root);
      for (final bad in ['../x', '2026-13', '2026-1', '2026-12.json', '']) {
        await expectLater(store.month(bad), throwsArgumentError);
      }
    });
  });

  group('all', () {
    test('a log that was never written is empty and stays absent', () async {
      final log = await MealLogStore(root).all();
      expect(log.entries, isEmpty);
      expect(log.complete, isTrue);
      expect(root.existsSync(), isFalse);
    });

    test('every month, oldest first, and no other file', () async {
      final store = MealLogStore(root);
      for (final (id, day) in [
        ('c', '2027-01-02'),
        ('a', '2026-11-30'),
        ('b', '2026-12-20'),
      ]) {
        await store.upsert(entry(id, dateKey: day));
      }
      for (final name in [
        'favourites.json',
        '2026-10.json.tmp',
      ]) {
        File('${root.path}/$name').writeAsStringSync('not a month');
      }
      final log = await store.all();
      expect([for (final e in log.entries) e.id], ['a', 'b', 'c']);
      expect(log.complete, isTrue);
    });

    test('a month from a newer app is reported as missing', () async {
      final store = MealLogStore(root);
      await store.upsert(entry('a'));
      const body = '{"v":2,"meals":[]}';
      final newer = File('${root.path}/2027-01.json')..writeAsStringSync(body);
      final log = await store.all();
      expect([for (final e in log.entries) e.id], ['a']);
      expect(log.complete, isFalse);
      expect(newer.readAsStringSync(), body);
    });

    test('a corrupt month is reported as missing, now and later', () async {
      final store = MealLogStore(root);
      await store.upsert(entry('a'));
      File('${root.path}/2026-11.json').writeAsStringSync('garbage');
      // The first read sets the file aside; the second only sees it there.
      for (var i = 0; i < 2; i++) {
        final log = await store.all();
        expect([for (final e in log.entries) e.id], ['a']);
        expect(log.complete, isFalse);
      }
      expect(names().where((n) => n.contains('corrupt')), hasLength(1));
    });

    test('a corrupt month that cannot be set aside costs no other', () async {
      await MealLogStore(root).upsert(entry('a'));
      File('${root.path}/2026-11.json').writeAsStringSync('garbage');
      final store = MealLogStore(
        root,
        rename: (from, to) async => throw const FileSystemException('no'),
      );
      final log = await store.all();
      expect([for (final e in log.entries) e.id], ['a']);
      expect(log.complete, isFalse);
    });

    test('a damaged entry is reported as missing', () async {
      final store = MealLogStore(root);
      await store.upsert(entry('a'));
      final file = File('${root.path}/2026-12.json');
      final whole = file.readAsStringSync();
      for (final junk in ['{"id":"junk"}', '7']) {
        file.writeAsStringSync(
          whole.replaceFirst('"meals":[', '"meals":[$junk,'),
        );
        final log = await store.all();
        expect([for (final e in log.entries) e.id], ['a']);
        expect(log.complete, isFalse);
      }
    });
  });

  test('20 concurrent upserts are all present', () async {
    final store = MealLogStore(root);
    await Future.wait([
      for (var i = 0; i < 20; i++)
        store.upsert(entry('m$i', at: DateTime.utc(2026, 12, 20, 6, i))),
    ]);
    final back = await MealLogStore(root).month('2026-12');
    expect(back.map((e) => e.id).toSet(), {for (var i = 0; i < 20; i++) 'm$i'});
  });

  group('atomic write', () {
    test('a failed write leaves the old file whole and no temp file', () async {
      final good = MealLogStore(root);
      await good.upsert(entry('a'));
      final before = File('${root.path}/2026-12.json').readAsStringSync();

      final failing = MealLogStore(
        root,
        rename: (from, to) async => throw const FileSystemException('disk'),
        renameRetryDelays: const [Duration.zero, Duration.zero],
      );
      await expectLater(
        failing.upsert(entry('b')),
        throwsA(isA<MealLogWriteException>()),
      );

      expect(File('${root.path}/2026-12.json').readAsStringSync(), before);
      expect(names(), ['2026-12.json']);
      expect([for (final e in await good.month('2026-12')) e.id], ['a']);
    });

    test('a failed write does not stop the queue', () async {
      var fail = true;
      final store = MealLogStore(
        root,
        rename: (from, to) async {
          if (fail) throw const FileSystemException('disk');
          await from.rename(to);
        },
        renameRetryDelays: const [Duration.zero],
      );
      await expectLater(
        store.upsert(entry('a')),
        throwsA(isA<MealLogWriteException>()),
      );
      fail = false;
      await store.upsert(entry('b'));
      expect([for (final e in await store.month('2026-12')) e.id], ['b']);
    });

    test('a rename that fails twice and then works is retried', () async {
      var calls = 0;
      final store = MealLogStore(
        root,
        rename: (from, to) async {
          if (++calls <= 2) {
            throw const PathAccessException(
              'x',
              OSError('Access is denied', 5),
            );
          }
          await from.rename(to);
        },
        renameRetryDelays: const [Duration.zero, Duration.zero],
      );
      await store.upsert(entry('a'));
      expect(calls, 3);
      expect([for (final e in await store.month('2026-12')) e.id], ['a']);
      expect(names(), ['2026-12.json']);
    });

    test('an unwritable directory fails cleanly', () async {
      // A file where the directory should be: create() cannot succeed.
      File(root.path).writeAsStringSync('x');
      await expectLater(
        MealLogStore(root).upsert(entry('a')),
        throwsA(isA<MealLogWriteException>()),
      );
    });
  });

  group('damaged files', () {
    void write(String name, String body) {
      root.createSync(recursive: true);
      File('${root.path}/$name').writeAsStringSync(body);
    }

    test(
      'a corrupt file is renamed aside and the month starts empty',
      () async {
        write('2026-12.json', '{"v":1,"meals":[');
        final store = MealLogStore(root);
        expect(await store.month('2026-12'), isEmpty);
        final aside = names().where((n) => n.startsWith('2026-12.corrupt-'));
        expect(aside, hasLength(1));
        expect(aside.single, endsWith('.json'));
        expect(
          File('${root.path}/${aside.single}').readAsStringSync(),
          '{"v":1,"meals":[',
        );
        // Recovered: the next save works and the aside copy is still there.
        await store.upsert(entry('a'));
        expect([for (final e in await store.month('2026-12')) e.id], ['a']);
        expect(names().where((n) => n.contains('corrupt')), hasLength(1));
      },
    );

    test('a file that is not UTF-8 is moved aside, not thrown', () async {
      const bytes = [0x7B, 0xC3, 0x28, 0x7D];
      root.createSync(recursive: true);
      File('${root.path}/2026-12.json').writeAsBytesSync(bytes);
      final store = MealLogStore(root);
      expect(await store.month('2026-12'), isEmpty);
      final aside = names().singleWhere(
        (n) => n.startsWith('2026-12.corrupt-'),
      );
      expect(File('${root.path}/$aside').readAsBytesSync(), bytes);
      await store.upsert(entry('a'));
      expect([for (final e in await store.month('2026-12')) e.id], ['a']);
    });

    test('a corrupt file never crashes a delete either', () async {
      write('2026-12.json', 'garbage');
      await MealLogStore(root).delete('a', '2026-12');
      expect(names().where((n) => n.contains('corrupt')), hasLength(1));
    });

    test('a failed rename-aside does not overwrite the corrupt file', () async {
      write('2026-12.json', 'garbage');
      final store = MealLogStore(
        root,
        rename: (from, to) async => throw const FileSystemException('no'),
      );
      await expectLater(store.upsert(entry('a')), throwsA(isA<Exception>()));
      expect(File('${root.path}/2026-12.json').readAsStringSync(), 'garbage');
    });

    test('a newer-version file reads empty and is never touched', () async {
      const body = '{"v":2,"meals":[{"future":true}]}';
      write('2026-12.json', body);
      final store = MealLogStore(root);
      expect(await store.month('2026-12'), isEmpty);
      await expectLater(
        store.upsert(entry('a')),
        throwsA(isA<MealLogWriteException>()),
      );
      await expectLater(
        store.delete('a', '2026-12'),
        throwsA(isA<MealLogWriteException>()),
      );
      expect(File('${root.path}/2026-12.json').readAsStringSync(), body);
      expect(names(), ['2026-12.json']);
    });

    test('a bad entry is dropped and the rest of the month survives', () async {
      final store = MealLogStore(root);
      await store.upsert(entry('a'));
      final path = '${root.path}/2026-12.json';
      final raw = File(
        path,
      ).readAsStringSync().replaceFirst('"meals":[', '"meals":[{"id":"junk"},');
      File(path).writeAsStringSync(raw);
      expect([for (final e in await store.month('2026-12')) e.id], ['a']);
      expect(decodeMonth(raw), isA<MealLogOk>());
    });
  });
}
