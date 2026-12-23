import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/features/estimate/domain/estimate_bounds.dart';
import 'package:snapcal/features/meal_log/data/favourites_store.dart';
import 'package:snapcal/features/meal_log/data/meal_log_store.dart';
import 'package:snapcal/features/meal_log/domain/favourite.dart';

import '../../../helpers/fakes.dart';

Favourite favourite(String id, [String name = 'Phở']) =>
    Favourite(id: id, name: name, meal: ScriptedMealEstimator.meal());

void main() {
  late Directory dir;
  late Directory root;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('snapcal_fav_');
    root = Directory('${dir.path}/meal_log');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  File file() => File('${root.path}/favourites.json');
  List<String> names() =>
      [for (final f in root.listSync()) f.uri.pathSegments.last]..sort();

  test('a missing file is empty and reading creates nothing', () async {
    expect(await FavouritesStore(root).list(), isEmpty);
    expect(root.existsSync(), isFalse);
  });

  test('add, rename and remove persist across a new instance', () async {
    final store = FavouritesStore(root);
    await store.add(favourite('a'));
    await store.add(favourite('b'));
    await store.rename('a', '  Lunch \u202E ');
    var again = await FavouritesStore(root).list();
    expect([for (final f in again) f.name], ['Lunch', 'Phở']);
    expect(again.first.meal.toJson(), ScriptedMealEstimator.meal().toJson());

    await store.rename('a', '   ');
    await store.remove('b');
    again = await FavouritesStore(root).list();
    expect([for (final f in again) (f.id, f.name)], [('a', 'Lunch')]);
    expect(names(), ['favourites.json']);
  });

  test('the list is capped', () async {
    final store = FavouritesStore(root);
    for (var i = 0; i < kMaxFavourites; i++) {
      await store.add(favourite('f$i'));
    }
    await expectLater(
      store.add(favourite('one-more')),
      throwsA(isA<FavouritesFullException>()),
    );
    expect(await store.list(), hasLength(kMaxFavourites));
    await store.remove('f0');
    await store.add(favourite('one-more'));
    expect(await store.list(), hasLength(kMaxFavourites));
  });

  test('a corrupt file is moved aside and the list starts empty', () async {
    root.createSync(recursive: true);
    file().writeAsStringSync('{not json');
    final store = FavouritesStore(root);
    expect(await store.list(), isEmpty);
    final aside = names().single;
    expect(aside, startsWith('favourites.corrupt-'));
    expect(File('${root.path}/$aside').readAsStringSync(), '{not json');
    await store.add(favourite('a'));
    expect(await store.list(), hasLength(1));
  });

  test('a file that is not UTF-8 is moved aside, not thrown', () async {
    root.createSync(recursive: true);
    const bytes = [0x7B, 0xC3, 0x28, 0x7D];
    file().writeAsBytesSync(bytes);
    final store = FavouritesStore(root);
    expect(await store.list(), isEmpty);
    final aside = names().single;
    expect(aside, startsWith('favourites.corrupt-'));
    expect(File('${root.path}/$aside').readAsBytesSync(), bytes);
    await store.add(favourite('a'));
    expect(await store.list(), hasLength(1));
  });

  test('a newer version is reported and never written', () async {
    root.createSync(recursive: true);
    const raw = '{"v":2,"favourites":[]}';
    file().writeAsStringSync(raw);
    final store = FavouritesStore(root);
    await expectLater(
      store.list(),
      throwsA(isA<FavouritesNewerVersionException>()),
    );
    for (final write in [
      () => store.add(favourite('a')),
      () => store.rename('a', 'x'),
      () => store.remove('a'),
    ]) {
      await expectLater(write(), throwsA(isA<MealLogWriteException>()));
    }
    expect(file().readAsStringSync(), raw);
  });

  test('an entry that fails validation is dropped, the others kept', () {
    final good = encodeFavourites([favourite('a')]);
    final raw = good.replaceFirst(
      '"favourites":[',
      '"favourites":[{"id":"bad","name":"x","meal":{"items":[]}},',
    );
    final decoded = decodeFavourites(raw) as FavouritesOk;
    expect([for (final f in decoded.favourites) f.id], ['a']);
  });

  test('a failed write leaves the old file and no temp file', () async {
    await FavouritesStore(root).add(favourite('a'));
    final store = FavouritesStore(
      root,
      rename: (from, to) async => throw const FileSystemException('denied'),
      renameRetryDelays: const [],
    );
    await expectLater(
      store.add(favourite('b')),
      throwsA(isA<MealLogWriteException>()),
    );
    expect(await FavouritesStore(root).list(), hasLength(1));
    expect(names(), ['favourites.json']);
  });

  test('rename cleans and caps the name like a dish name', () async {
    final store = FavouritesStore(root);
    await store.add(favourite('a'));
    final long = '\u{1F35C}' * (kMaxNameLength + 5);
    await store.rename('a', '\u200B$long\n');
    final name = (await store.list()).single.name;
    expect(name, '\u{1F35C}' * kMaxNameLength);
  });

  test('concurrent adds never pass the cap', () async {
    final store = FavouritesStore(root);
    for (var i = 0; i < kMaxFavourites - 1; i++) {
      await store.add(favourite('f$i'));
    }
    var full = 0;
    await Future.wait([
      for (var i = 0; i < 3; i++)
        store
            .add(favourite('x$i'))
            .catchError(
              (Object _) => full++,
              test: (e) => e is FavouritesFullException,
            ),
    ]);
    expect(full, 2);
    expect(await store.list(), hasLength(kMaxFavourites));
  });

  test('wrong shapes are corrupt, repeated ids are dropped', () {
    for (final raw in [
      '',
      '[]',
      '{}',
      '{"v":0,"favourites":[]}',
      '{"v":"1","favourites":[]}',
      '{"v":1}',
      '{"v":1,"favourites":{}}',
    ]) {
      expect(decodeFavourites(raw), isA<FavouritesCorrupt>(), reason: raw);
    }
    final twice = encodeFavourites([favourite('a'), favourite('a', 'Two')]);
    final decoded = decodeFavourites(twice) as FavouritesOk;
    expect([for (final f in decoded.favourites) f.name], ['Phở']);
  });
}
