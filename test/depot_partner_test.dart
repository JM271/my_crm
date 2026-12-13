import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_crm/src/contact_import.dart';
import 'package:my_crm/src/crm_store.dart';
import 'package:my_crm/src/models.dart';
import 'package:my_crm/src/pages/contacts_page.dart';

DateTime fixedNow() => DateTime(2026, 12, 13, 9);

Future<CrmStore> loadStore([MemoryStorage? storage]) async {
  final store = CrmStore(storage: storage ?? MemoryStorage(), clock: fixedNow);
  await store.load();
  return store;
}

void main() {
  group('partner and dépôt-vente together', () {
    test('status chips add and remove dépôt-vente next to Partner', () async {
      final store = await loadStore();
      final shop = store.addContact(
        name: 'Velo Beides',
        status: ContactStatus.partner,
      );
      Contact c() => store.contactById(shop.id)!;

      store.toggleStatus(shop.id, ContactStatus.depotVente);
      expect(c().statuses, [ContactStatus.partner, ContactStatus.depotVente]);
      expect(c().hasStatus(ContactStatus.partner), isTrue);
      expect(c().hasStatus(ContactStatus.depotVente), isTrue);
      expect(store.activities.first.message, 'now also sells on dépôt-vente');

      store.toggleStatus(shop.id, ContactStatus.depotVente);
      expect(c().statuses, [ContactStatus.partner]);
      expect(store.activities.first.message, 'no longer sells on dépôt-vente');

      // From dépôt-vente only, tapping Partner gives both.
      store.updateContact(c().copyWith(status: ContactStatus.depotVente));
      expect(c().statuses, [ContactStatus.depotVente]);
      store.toggleStatus(shop.id, ContactStatus.partner);
      expect(c().statuses, [ContactStatus.partner, ContactStatus.depotVente]);

      // Tapping Partner again drops it and keeps dépôt-vente.
      store.toggleStatus(shop.id, ContactStatus.partner);
      expect(c().statuses, [ContactStatus.depotVente]);

      // Customer keeps dépôt-vente; a prospect stage clears it.
      store.toggleStatus(shop.id, ContactStatus.partner);
      store.toggleStatus(shop.id, ContactStatus.klant);
      expect(c().statuses, [ContactStatus.klant, ContactStatus.depotVente]);
      store.toggleStatus(shop.id, ContactStatus.interested);
      expect(c().statuses, [ContactStatus.interested]);
    });

    test('a shop with both counts and filters under both', () async {
      final store = await loadStore();
      final partnersBefore = store.countWithStatus(ContactStatus.partner);
      final depotBefore = store.countWithStatus(ContactStatus.depotVente);
      final both = store.addContact(
        name: 'Velo Beides',
        status: ContactStatus.partner,
        alsoDepot: true,
      );
      expect(store.countWithStatus(ContactStatus.partner), partnersBefore + 1);
      expect(store.countWithStatus(ContactStatus.depotVente), depotBefore + 1);

      ContactFilter filter(ContactStatus s) =>
          ContactFilter(query: '', status: s, onStatusChanged: (_) {});
      expect(
        filter(ContactStatus.depotVente).apply(store.contacts),
        contains(both),
      );
      expect(
        filter(ContactStatus.partner).apply(store.contacts),
        contains(both),
      );
    });

    test('a partner taking bikes also sells on dépôt-vente', () async {
      final store = await loadStore();
      final shop = store.addContact(
        name: 'Velo Lager',
        status: ContactStatus.partner,
      );
      store.placeBikes(
        contactId: shop.id,
        frameNumbers: ['F-1'],
        model: 'Mooi',
      );
      final c = store.contactById(shop.id)!;
      expect(c.status, ContactStatus.partner);
      expect(c.alsoDepot, isTrue);
    });

    test('a won deal makes a dépôt-vente dealer a partner too', () async {
      final store = await loadStore();
      final shop = store.addContact(
        name: 'Velo Depot',
        status: ContactStatus.depotVente,
      );
      final deal = store.addDeal(
        contactId: shop.id,
        title: 'Own stock',
        value: 5000,
      );
      store.moveDeal(deal.id, DealStage.gewonnen);
      expect(store.contactById(shop.id)!.statuses, [
        ContactStatus.partner,
        ContactStatus.depotVente,
      ]);
    });

    test('a private customer never gets dépôt-vente', () async {
      final store = await loadStore();
      final anna = store.addContact(
        name: 'Anna Keller',
        kind: ContactKind.person,
        status: ContactStatus.klant,
        alsoDepot: true,
      );
      expect(anna.alsoDepot, isFalse);
    });

    test(
      'partners holding bikes load as dépôt-vente too, and it is saved',
      () async {
        final storage = MemoryStorage();
        Map<String, Object?> shop(String id) => {
          'id': id,
          'name': id,
          'status': 'partner',
          'createdAt': '2026-01-01T00:00:00.000',
        };
        Map<String, Object?> bike(String id, String contact, String status) => {
          'id': id,
          'frameNumber': id,
          'model': 'Mooi',
          'contactId': contact,
          'placedAt': '2026-02-01T00:00:00.000',
          'status': status,
        };
        await storage.save(
          jsonEncode({
            'contacts': [shop('c-holding'), shop('c-returned'), shop('c-none')],
            'bikes': [
              bike('b1', 'c-holding', 'atDealer'),
              bike('b2', 'c-returned', 'returned'),
            ],
          }),
        );
        final store = await loadStore(storage);
        expect(store.contactById('c-holding')!.alsoDepot, isTrue);
        expect(store.contactById('c-returned')!.alsoDepot, isFalse);
        expect(store.contactById('c-none')!.alsoDepot, isFalse);
        expect(await storage.load(), contains('"alsoDepot":true'));
      },
    );

    test('CSV export and import keep both', () async {
      final store = await loadStore();
      store.addContact(
        name: 'Velo Beides',
        status: ContactStatus.partner,
        alsoDepot: true,
      );
      final csv = store.exportDealersCsv();
      expect(csv, contains('Partner + Dépôt-vente'));
      final draft = contactsFromCsv(utf8.encode(csv))
          .firstWhere((d) => d.name == 'Velo Beides');
      expect(draft.status, ContactStatus.partner);
      expect(draft.alsoDepot, isTrue);
    });
  });
}
