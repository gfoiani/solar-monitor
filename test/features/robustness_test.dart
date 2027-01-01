import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:solar_monitor/core/api/api_exception.dart';
import 'package:solar_monitor/core/api/solar_edge/site_energy_reading.dart';
import 'package:solar_monitor/core/data/key_value_store.dart';
import 'package:solar_monitor/core/data/plant_repository.dart';

import '../fixtures.dart';
import 'helpers.dart';

const _nothing = PeriodReading(solar: SourceReading(), fox: SourceReading());

class _SlowPlant extends FakePlantRepository {
  _SlowPlant() : super(onPeriod: (_) => _nothing);

  final answer = Completer<LiveReading>();

  @override
  Future<LiveReading> live() => answer.future;
}

/// Encrypted storage that fails until told otherwise.
class _LockedStore extends InMemoryKeyValueStore {
  bool isLocked = true;

  @override
  Future<String?> read(String key) => isLocked ? throw const StorageException() : super.read(key);
}

void main() {
  testWidgets('while it reads, the live card says so instead of showing n.d.', (tester) async {
    final plant = _SlowPlant();
    await pumpApp(tester, settings: bothAccounts, repository: plant, settles: false);

    expect(find.textContaining('Leggo i dati'), findsOneWidget);
    expect(find.text('Batteria'), findsNothing);

    plant.answer.complete(
      LiveReading(
        solar: SourceReading(value: 2, savedAt: testNow),
        fox: const SourceReading(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Leggo i dati'), findsNothing);
    expect(find.text('2,0 kW'), findsOneWidget);
  });

  testWidgets('settings that cannot be read can be tried again before starting over', (tester) async {
    final store = _LockedStore();
    await pumpApp(
      tester,
      settings: bothAccounts,
      secureStore: store,
      repository: _SlowPlant()..answer.complete(const LiveReading(solar: SourceReading(), fox: SourceReading())),
    );
    expect(find.text('Ricomincia da capo'), findsOneWidget);

    store.isLocked = false;
    await tester.tap(find.text('Riprova'));
    await tester.pumpAndSettle();

    expect(find.text('Oggi'), findsOneWidget);
  });

  testWidgets('an ongoing month says up to which day it goes', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(
        onPeriod: (period) => PeriodReading(
          solar: SourceReading(
            savedAt: testNow,
            value: [for (final b in period.buckets) SiteEnergyReading(start: b, production: 1)],
          ),
          fox: SourceReading(
            savedAt: DateTime(2026, 7, 10, 8),
            error: const RateLimitApiException(ApiService.foxEss),
            value: foxReport(length: period.length, unknown: {for (var i = 9; i < 31; i++) i}),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Storico'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mese'));
    await tester.pumpAndSettle();

    expect(find.textContaining('I totali arrivano fino al 9 luglio'), findsOneWidget);
  });

  testWidgets('a message and its buttons can be scrolled on a small phone with large text', (tester) async {
    await pumpApp(
      tester,
      settings: bothAccounts,
      repository: FakePlantRepository(onPeriod: (_) => _nothing),
      textScale: 2,
      size: const Size(340, 560),
    );
    await tester.tap(find.text('Risparmio'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Imposta i prezzi'));
    await tester.tap(find.text('Imposta i prezzi'));
    await tester.pumpAndSettle();
    expect(find.text('Quanto paghi'), findsOneWidget);
  });
}
