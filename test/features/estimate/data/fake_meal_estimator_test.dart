import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snapcal/core/killable_isolate.dart';
import 'package:snapcal/features/capture/domain/prepared_photo.dart';
import 'package:snapcal/features/estimate/data/fake_meal_estimator.dart';
import 'package:snapcal/features/estimate/data/unavailable_meal_estimator.dart';
import 'package:snapcal/features/estimate/domain/estimate_failure.dart';

import '../../../helpers/fakes.dart';

void main() {
  final photo = PreparedPhoto(jpeg: kTinyJpeg, width: 1, height: 1);

  test('the inlined JSON is exactly contract/estimate/ok_pho.json', () {
    final file = File('contract/estimate/ok_pho.json').readAsStringSync();
    expect(jsonDecode(kFakeEstimateJson), jsonDecode(file));
  });

  test('returns the parsed meal after the delay', () async {
    final m = await const FakeMealEstimator(
      delay: Duration.zero,
    ).estimate(photo, locale: 'vi');
    expect(m.items.map((i) => i.name), ['Phở bò', 'Quẩy']);
  });

  test('failing(kind) throws that kind', () async {
    for (final kind in EstimateFailureKind.values) {
      await expectLater(
        FakeMealEstimator.failing(
          kind,
          delay: Duration.zero,
        ).estimate(photo, locale: 'en'),
        throwsA(isA<EstimateFailure>().having((e) => e.kind, 'kind', kind)),
      );
    }
  });

  test('cancel ends the wait with CancelledException', () {
    fakeAsync((async) {
      final token = CancelToken();
      Object? error;
      const FakeMealEstimator()
          .estimate(photo, locale: 'en', cancel: token)
          .catchError((Object e) {
            error = e;
            throw e;
          })
          .ignore();
      async.elapse(const Duration(milliseconds: 100));
      token.cancel();
      async.flushMicrotasks();
      expect(error, isA<CancelledException>());
    });
  });

  test('the unavailable estimator always says unavailable', () {
    expect(
      const UnavailableMealEstimator().estimate(photo, locale: 'en'),
      throwsA(
        isA<EstimateFailure>().having(
          (e) => e.kind,
          'kind',
          EstimateFailureKind.unavailable,
        ),
      ),
    );
  });
}
