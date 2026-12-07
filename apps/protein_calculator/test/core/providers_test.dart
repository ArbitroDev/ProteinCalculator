import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:protein_calculator/core/providers.dart';

void main() {
  test('Open Food Facts is asked in the name of Protein Calculator', () async {
    final container = ProviderContainer(
      overrides: [appVersionProvider.overrideWith((ref) => '1.3.0')],
    );
    addTearDown(container.dispose);
    final requests = <http.Request>[];
    await http.runWithClient(
      () => container
          .read(openFoodFactsProvider)
          .lookUp('3017620422003', language: 'fr'),
      () => MockClient((request) async {
        requests.add(request);
        return http.Response('{}', 404);
      }),
    );

    expect(
      requests.single.headers['User-Agent'],
      'ProteinCalculator/1.3.0 (arbitro.contact@gmail.com)',
    );
  });

  testWidgets('current day key switches at 3 a.m. and on resume', (
    tester,
  ) async {
    var now = DateTime(2026, 10, 1, 23);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    final keys = <int>[];
    container.listen(currentDayKeyProvider, (_, next) {
      if (next.hasValue) keys.add(next.value!);
    }, fireImmediately: true);

    await tester.pump();
    expect(keys, [20261001]);

    // 3 a.m. the next calendar day: a new app day starts.
    now = DateTime(2026, 10, 2, 3);
    await tester.pump(const Duration(hours: 4));
    expect(keys, [20261001, 20261002]);

    // The app was in the background for a whole day.
    now = DateTime(2026, 10, 3, 10);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(keys, [20261001, 20261002, 20261003]);

    container.dispose();
  });
}
