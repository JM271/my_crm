import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_crm/src/crm_store.dart';
import 'package:my_crm/src/models.dart';
import 'package:my_crm/src/widgets/consignment_forms.dart';

DateTime fixedNow() => DateTime(2026, 12, 1, 9);

/// Data as an app from before dealer margins saved it: bikes at Lago (the
/// standard 20% margin) with the full retail price, and no flag that the
/// margins were applied.
Future<String> oldData() async {
  final s = CrmStore(storage: MemoryStorage(), clock: fixedNow);
  await s.load();
  NewBike bike(String frame, String model, double price) =>
      (frameNumber: frame, model: model, productId: null, price: price);
  final placed = s.placeBikeBatch(
    contactId: 'c-lago',
    bikes: [
      bike('AT-RETAIL', 'Mooi', 2690),
      bike('UNPAID', 'Storm', 2690),
      bike('PAID', 'Brommer', 2490),
      bike('BY-HAND', 'Mooi', 2400),
      bike('BACK', 'Dapper Pro', 2490),
    ],
  );
  s.markBikeSold(placed[1].id);
  s.markBikeSold(placed[2].id);
  s.setBikePaid(placed[2].id, true);
  s.markBikeReturned(placed[4].id);
  final json = jsonDecode(s.exportBackup()) as Map<String, Object?>;
  (json['settings'] as Map).remove('depotMarginsApplied');
  return jsonEncode(json);
}

double priceOf(CrmStore s, String frame) => s.bikeByFrame(frame)!.price;

void main() {
  group('dealer margins on older consignment bikes', () {
    test('bikes still owed get retail minus the dealer margin, once', () async {
      final storage = MemoryStorage(await oldData());
      final s = CrmStore(storage: storage, clock: fixedNow);
      await s.load();

      expect(priceOf(s, 'AT-RETAIL'), 2152); // 2690 minus 20%
      expect(priceOf(s, 'UNPAID'), 2152);
      expect(priceOf(s, 'PAID'), 2490); // settled: left alone
      expect(priceOf(s, 'BY-HAND'), 2400); // agreed by hand: left alone
      expect(priceOf(s, 'BACK'), 2490); // returned: nothing owed
      expect(
        s.bikeByFrame('AT-RETAIL')!.history.last.text,
        'Dealer price set to CHF 2,152: retail CHF 2,690 minus their 20% '
        'margin',
      );
      expect(
        owedSummary(s.bikesFor('c-lago')),
        'owes CHF 4,552 if sold · CHF 2,152 due now',
      );

      // Saved straight away, with the flag, so it never runs again: a price
      // set back to retail by hand stays.
      expect(storage.data, contains('"depotMarginsApplied":true'));
      final bike = s.bikeByFrame('AT-RETAIL')!;
      s.updateBike(bike.copyWith(price: 2690));
      final again = CrmStore(storage: storage, clock: fixedNow);
      await again.load();
      expect(priceOf(again, 'AT-RETAIL'), 2690);
    });

    test('restoring an old backup applies them too', () async {
      final s = CrmStore(storage: MemoryStorage(), clock: fixedNow);
      await s.load();
      s.restoreBackup(await oldData());
      expect(priceOf(s, 'AT-RETAIL'), 2152);
      expect(priceOf(s, 'PAID'), 2490);
    });

    test('a dealer with its own rate gets that rate', () async {
      final json = jsonDecode(await oldData()) as Map<String, Object?>;
      for (final c in json['contacts'] as List) {
        if ((c as Map)['id'] == 'c-lago') c['depotMargin'] = 25.0;
      }
      final s = CrmStore(
        storage: MemoryStorage(jsonEncode(json)),
        clock: fixedNow,
      );
      await s.load();
      expect(priceOf(s, 'AT-RETAIL'), 2018); // 2690 minus 25%
    });
  });

  test('what a dealer owes: if the bikes sell, and now', () {
    ConsignedBike bike(
      double price, {
      ConsignmentStatus status = ConsignmentStatus.atDealer,
      bool paid = false,
    }) => ConsignedBike(
      id: '$price',
      frameNumber: 'F',
      model: 'Mooi',
      contactId: 'c-lago',
      placedAt: DateTime(2026, 11),
      price: price,
      status: status,
      paid: paid,
    );
    const sold = ConsignmentStatus.sold;
    expect(
      owedSummary([
        bike(2152),
        bike(2018),
        bike(1992, status: sold),
        bike(1000, status: sold, paid: true),
        bike(900, status: ConsignmentStatus.returned),
      ]),
      'owes CHF 4,170 if sold · CHF 1,992 due now',
    );
    expect(owedSummary([bike(1992, status: sold)]), 'CHF 1,992 due now');
    expect(owedSummary([bike(1000, status: sold, paid: true)]), '');
  });
}
