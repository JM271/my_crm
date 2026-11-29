import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_crm/main.dart';
import 'package:my_crm/src/consignment_report.dart';
import 'package:my_crm/src/crm_store.dart';
import 'package:my_crm/src/models.dart';

DateTime fixedNow() => DateTime(2026, 11, 29, 9);

Future<CrmStore> loadStore() async {
  final s = CrmStore(storage: MemoryStorage(), clock: fixedNow);
  await s.load();
  return s;
}

void main() {
  group('pdfSafe', () {
    test('keeps accents, spells out what Helvetica cannot draw', () {
      expect(pdfSafe('Dépôt-vente Zürich'), 'Dépôt-vente Zürich');
      expect(pdfSafe('€2,152'), 'EUR 2,152');
      expect(pdfSafe('E-Fatbike 26″ – Storm'), 'E-Fatbike 26" - Storm');
      expect(pdfSafe('Done 🎉'), 'Done ');
      expect(pdfSafe('a → b…'), 'a -> b...');
    });
  });

  group('consignment report', () {
    test(
      'builds a PDF with every kind of bike, in EUR, without a logo',
      () async {
        final store = await loadStore();
        final placed = store.placeBikes(
          contactId: 'c-lago',
          frameNumbers: ['LG-1', 'LG-2'],
          model: 'Storm 26″',
          price: 2152,
          placedAt: DateTime(2026, 10, 2),
        );
        store.markBikeSold(placed[0].id, at: DateTime(2026, 11, 12));
        store.markBikeSold(placed[1].id, at: DateTime(2026, 11, 2));
        store.setBikePaid(placed[1].id, true);
        store.updateSettings(currency: 'EUR');
        addTearDown(() => store.updateSettings(currency: 'CHF'));

        final bytes = await buildConsignmentReport(
          store: store,
          bikes: store.bikes,
          scope: 'All bikes – all dealers',
        );
        expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
        expect(bytes.length, greaterThan(2000));
      },
    );

    test('the margin per bike comes from its price and the retail price', () {
      ConsignedBike bike(String model, double price) => ConsignedBike(
        id: 'b',
        frameNumber: 'F-1',
        model: model,
        contactId: 'c-lago',
        placedAt: DateTime(2026, 11),
        price: price,
      );
      expect(consignmentRetail('Mooi'), 2690);
      expect(bikeMargin(bike('Mooi', 2152)), 20); // the standard rate
      expect(bikeMargin(bike('Storm', 2018)), 25);
      expect(bikeMargin(bike('Brommer', 2100)), 15.7); // agreed by hand
      expect(bikeMargin(bike('E-Fatbike 26″', 2500)), isNull); // not listed
    });

    test('a dealer with many bikes runs over several pages', () async {
      final store = await loadStore();
      store.placeBikes(
        contactId: 'c-lago',
        frameNumbers: [for (var i = 0; i < 120; i++) 'LG-$i'],
        model: 'Mooi',
        price: 2152,
      );
      final bytes = await buildConsignmentReport(
        store: store,
        bikes: store.bikes,
        scope: 'All bikes · all dealers',
      );
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    test('an empty report still builds', () async {
      final store = await loadStore();
      final bytes = await buildConsignmentReport(
        store: store,
        bikes: const [],
        scope: 'Returned · all dealers',
      );
      expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    });

    testWidgets('the button says so when there is nothing to report', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final store = await loadStore();
      await tester.pumpWidget(MolenstraatApp(store: store));
      await tester.tap(find.text('Consignment').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('frame-search')), 'nothing');
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('PDF report'));
      await tester.pumpAndSettle();
      expect(
        find.text('No bikes in this view to put in a report.'),
        findsOneWidget,
      );
    });
  });
}
