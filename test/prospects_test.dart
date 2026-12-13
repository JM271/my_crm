import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_crm/main.dart';
import 'package:my_crm/src/contact_import.dart';
import 'package:my_crm/src/crm_store.dart';
import 'package:my_crm/src/models.dart';
import 'package:my_crm/src/pages/prospects_board.dart';
import 'package:my_crm/src/widgets/forms.dart';

DateTime fixedNow() => DateTime(2026, 11, 23, 9);

Future<CrmStore> loadStore([MemoryStorage? storage]) async {
  final store = CrmStore(storage: storage ?? MemoryStorage(), clock: fixedNow);
  await store.load();
  return store;
}

void main() {
  group('prospect stages in the store', () {
    test('a new shop is to approach; a private lead stays a lead', () async {
      final store = await loadStore();
      final shop = store.addContact(name: 'Velo Neu');
      expect(shop.status, ContactStatus.lead);
      expect(shop.status.labelFor(shop.kind), 'To approach');
      expect(ContactStatus.lead.labelFor(ContactKind.person), 'Lead');
      expect(store.prospects, contains(shop));
    });

    test('logging a call or visit means the shop was approached', () async {
      final store = await loadStore();
      final shop = store.addContact(name: 'Velo Neu');

      store.logInteraction(
        contactId: shop.id,
        kind: ActivityKind.note,
        note: 'Saw their shop window',
      );
      expect(store.contactById(shop.id)!.status, ContactStatus.lead);

      store.logInteraction(
        contactId: shop.id,
        kind: ActivityKind.visit,
        note: 'Talked to the owner',
      );
      expect(store.contactById(shop.id)!.status, ContactStatus.approached);
      expect(store.activities.first.message, 'was approached');
    });

    test('leads with a logged contact load as approached', () async {
      final storage = MemoryStorage();
      await storage.save(
        jsonEncode({
          'contacts': [
            for (final (id, kind) in [
              ('c-called', 'dealer'),
              ('c-noted', 'dealer'),
              ('c-new', 'dealer'),
              ('p-anna', 'person'),
            ])
              {
                'id': id,
                'kind': kind,
                'name': id,
                'status': 'lead',
                'createdAt': '2026-01-01T00:00:00.000',
              },
          ],
          'activities': [
            for (final (id, contact, kind) in [
              ('a1', 'c-called', 'call'),
              ('a2', 'c-noted', 'note'),
              ('a3', 'p-anna', 'call'),
            ])
              {
                'id': id,
                'contactId': contact,
                'kind': kind,
                'message': 'x',
                'at': '2026-02-01T00:00:00.000',
              },
          ],
        }),
      );

      final store = await loadStore(storage);
      ContactStatus status(String id) => store.contactById(id)!.status;
      expect(status('c-called'), ContactStatus.approached);
      expect(status('c-noted'), ContactStatus.lead);
      // Never worked on: not a prospect (see the test below).
      expect(status('c-new'), ContactStatus.onFile);
      expect(status('p-anna'), ContactStatus.lead);
      // Saved straight away.
      expect(await storage.load(), contains('"approached"'));
    });

    test('untouched shops to approach load as not a prospect, once', () async {
      final storage = MemoryStorage();
      Map<String, Object?> shop(String id, [String status = 'lead']) => {
        'id': id,
        'name': id,
        'status': status,
        'createdAt': '2026-01-01T00:00:00.000',
      };
      await storage.save(
        jsonEncode({
          'contacts': [
            shop('c-untouched'),
            shop('c-noted'),
            shop('c-task'),
            shop('c-done-task'),
            shop('c-deal'),
            shop('c-partner', 'partner'),
            {...shop('p-anna'), 'kind': 'person'},
          ],
          'activities': [
            {
              'id': 'a1',
              'contactId': 'c-noted',
              'kind': 'note',
              'message': 'Nice shop window',
              'at': '2026-02-01T00:00:00.000',
            },
            {
              'id': 'a2',
              'contactId': 'c-untouched',
              'kind': 'system',
              'message': 'was added as a dealer',
              'at': '2026-01-01T00:00:00.000',
            },
          ],
          'tasks': [
            for (final (id, contact, done) in [
              ('t1', 'c-task', false),
              ('t2', 'c-done-task', true),
            ])
              {
                'id': id,
                'title': 'Call',
                'due': '2026-12-01T00:00:00.000',
                'contactId': contact,
                'done': done,
              },
          ],
          'deals': [
            {
              'id': 'd1',
              'title': 'Fatbikes',
              'contactId': 'c-deal',
              'value': 1000,
              'stage': 'nieuw',
              'createdAt': '2026-01-01T00:00:00.000',
            },
          ],
        }),
      );

      final store = await loadStore(storage);
      ContactStatus status(String id) => store.contactById(id)!.status;
      expect(status('c-untouched'), ContactStatus.onFile);
      expect(status('c-done-task'), ContactStatus.onFile);
      expect(status('c-noted'), ContactStatus.lead);
      expect(status('c-task'), ContactStatus.lead);
      expect(status('c-deal'), ContactStatus.lead);
      expect(status('c-partner'), ContactStatus.partner);
      expect(status('p-anna'), ContactStatus.lead);
      expect(
        store.prospects.map((c) => c.id),
        unorderedEquals(['c-noted', 'c-task', 'c-deal']),
      );

      // Only once: a shop put back on the board stays there.
      store.setStatus('c-untouched', ContactStatus.lead);
      final again = await loadStore(storage);
      expect(again.contactById('c-untouched')!.status, ContactStatus.lead);
    });

    test('a new dealer from the form is not a prospect', () async {
      final store = await loadStore();
      final c = store.addContact(
        name: 'Velo Liste',
        status: ContactStatus.onFile,
      );
      expect(store.prospects, isNot(contains(c)));
      expect(store.activities.first.message, 'was added as a dealer');

      // Taking bikes or an offer still moves it on.
      store.makeOffer(c.id, depot: true, margin: 25);
      expect(store.contactById(c.id)!.status, ContactStatus.interested);
    });

    test('a shop can be taken off the prospects board', () async {
      final store = await loadStore();
      final shop = store.addContact(name: 'Velo Neu');
      expect(store.prospects, contains(shop));
      store.setStatus(shop.id, ContactStatus.onFile);
      expect(store.prospects.map((c) => c.id), isNot(contains(shop.id)));
      expect(store.activities.first.message, 'is no longer a prospect');
    });

    test('a "no" keeps its reason and can set a reminder', () async {
      final storage = MemoryStorage();
      final store = await loadStore(storage);
      final shop = store.addContact(name: 'Velo Neu');

      store.markNotInterested(
        shop.id,
        NotInterestedReason.otherBrand,
        tryAgainAt: DateTime(2027, 5, 23, 9),
      );

      final no = store.contactById(shop.id)!;
      expect(no.status, ContactStatus.notInterested);
      expect(no.notInterestedReason, NotInterestedReason.otherBrand);
      expect(store.prospects, isNot(contains(no)));
      expect(
        store.activities.first.message,
        'is not interested (sells another brand)',
      );
      final reminder = store.nextStepFor(shop.id)!;
      expect(reminder.title, 'Ask Velo Neu again about our bikes');
      expect(reminder.due, DateTime(2027, 5, 23, 9));

      await Future<void>.delayed(Duration.zero);
      final reloaded = await loadStore(storage);
      expect(
        reloaded.contactById(shop.id)!.notInterestedReason,
        NotInterestedReason.otherBrand,
      );

      // Interested after all: the reason no longer applies.
      reloaded.setStatus(shop.id, ContactStatus.interested);
      expect(reloaded.contactById(shop.id)!.notInterestedReason, isNull);
    });

    test('an offer records the margin and makes the shop interested', () async {
      final store = await loadStore();
      final shop = store.addContact(name: 'Velo Neu');

      store.makeOffer(shop.id, depot: true, margin: 25);
      var c = store.contactById(shop.id)!;
      expect(c.status, ContactStatus.interested);
      expect(c.depotMargin, 25);
      expect(
        store.activities.first.message,
        'was offered dépôt-vente at 25% margin',
      );

      store.makeOffer(shop.id, depot: false, margin: 30);
      c = store.contactById(shop.id)!;
      expect(c.stockMargin, 30);
      expect(c.depotMargin, 25);
    });

    test('taking bikes makes a prospect a dépôt-vente dealer', () async {
      final store = await loadStore();
      final shop = store.addContact(name: 'Velo Neu');
      store.placeBikeBatch(
        contactId: shop.id,
        bikes: [(frameNumber: 'N-1', model: 'Mooi', productId: null, price: 1)],
      );
      expect(store.contactById(shop.id)!.status, ContactStatus.depotVente);

      // A partner buying for its own stock stays a partner.
      store.placeBikeBatch(
        contactId: 'c-lago',
        bikes: [(frameNumber: 'N-2', model: 'Mooi', productId: null, price: 1)],
      );
      expect(store.contactById('c-lago')!.status, ContactStatus.partner);
    });

    test('a won deal makes a private lead a customer', () async {
      final store = await loadStore();
      final anna = store.addContact(
        name: 'Anna Keller',
        kind: ContactKind.person,
      );
      store.addDeal(
        contactId: anna.id,
        title: 'Fatbike',
        value: 2690,
        stage: DealStage.gewonnen,
      );
      expect(store.contactById(anna.id)!.status, ContactStatus.klant);
    });

    test('the next step is the earliest open task', () async {
      final store = await loadStore();
      final shop = store.addContact(name: 'Velo Neu');
      expect(store.nextStepFor(shop.id), isNull);
      final later = store.addTask(
        title: 'Visit',
        due: DateTime(2026, 12, 5),
        contactId: shop.id,
      );
      final sooner = store.addTask(
        title: 'Call',
        due: DateTime(2026, 11, 25),
        contactId: shop.id,
      );
      expect(store.nextStepFor(shop.id)!.id, sooner.id);
      store.toggleTask(sooner.id, true);
      expect(store.nextStepFor(shop.id)!.id, later.id);
    });

    test('source and reason are only stored when set', () {
      final c = Contact(
        id: 'c',
        name: 'x',
        email: '',
        phone: '',
        status: ContactStatus.lead,
        createdAt: DateTime(2026),
      );
      expect(c.toJson().containsKey('source'), isFalse);
      expect(c.toJson().containsKey('notInterestedReason'), isFalse);
      final back = Contact.fromJson(
        c.copyWith(source: () => LeadSource.fair).toJson(),
      );
      expect(back.source, LeadSource.fair);
    });

    test('a reason is only kept for a shop that said no', () async {
      final store = await loadStore();
      final no = store.addContact(
        name: 'Velo Nein',
        status: ContactStatus.notInterested,
        notInterestedReason: NotInterestedReason.noSpace,
      );
      final yes = store.addContact(
        name: 'Velo Ja',
        status: ContactStatus.interested,
        notInterestedReason: NotInterestedReason.noSpace,
      );
      expect(no.notInterestedReason, NotInterestedReason.noSpace);
      expect(yes.notInterestedReason, isNull);
    });

    test('the dealers CSV keeps stages, source and reason', () async {
      final store = await loadStore();
      final approached = store.addContact(
        name: 'Velo Eins',
        source: LeadSource.fair,
      );
      store.setStatus(approached.id, ContactStatus.approached);
      final interested = store.addContact(
        name: 'Velo Zwei',
        source: LeadSource.referral,
      );
      store.setStatus(interested.id, ContactStatus.interested);
      final declined = store.addContact(name: 'Velo Drei');
      store.markNotInterested(declined.id, NotInterestedReason.otherBrand);

      final fresh = CrmStore(storage: MemoryStorage(), clock: fixedNow);
      fresh.importContacts(
        contactsFromCsv(utf8.encode(store.exportDealersCsv())),
      );
      Contact named(String n) => fresh.contacts.firstWhere((c) => c.name == n);
      expect(named('Velo Eins').status, ContactStatus.approached);
      expect(named('Velo Eins').source, LeadSource.fair);
      expect(named('Velo Zwei').status, ContactStatus.interested);
      expect(named('Velo Zwei').source, LeadSource.referral);
      expect(named('Velo Drei').status, ContactStatus.notInterested);
      expect(
        named('Velo Drei').notInterestedReason,
        NotInterestedReason.otherBrand,
      );
      expect(named('Velo Drei').source, isNull);
    });
  });

  group('prospect screens', () {
    Future<CrmStore> pump(WidgetTester tester, {Size? size}) async {
      tester.view.physicalSize = size ?? const Size(1400, 1000);
      tester.view.devicePixelRatio = size == null ? 1 : 2.625;
      addTearDown(tester.view.reset);
      final store = await loadStore();
      await tester.pumpWidget(MolenstraatApp(store: store));
      return store;
    }

    Future<void> openProspects(WidgetTester tester) async {
      await tester.tap(find.text('Dealers').first);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Prospects ('));
      await tester.pumpAndSettle();
    }

    testWidgets('the board shows each stage and the next step', (tester) async {
      final store = await pump(tester);
      store.addContact(name: 'Velo Neu', city: 'Biel');
      await openProspects(tester);

      expect(find.text('To approach'), findsWidgets);
      expect(find.text('Approached'), findsWidgets);
      expect(find.text('Interested'), findsWidgets);
      expect(find.text('Velo Neu'), findsOneWidget);
      expect(find.text('No next step'), findsOneWidget);
      // Alpenrad has a call planned today.
      expect(
        find.textContaining('Call Martina about the demo fleet'),
        findsOneWidget,
      );
      // Partners are not on the board.
      expect(find.text('Lago Scooters Lugano'), findsNothing);
    });

    testWidgets('quick capture adds a shop to approach', (tester) async {
      final store = await pump(tester);
      await openProspects(tester);
      await tester.tap(find.text('New prospect'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Shop name'),
        'Velo Biel',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'City'),
        'Biel',
      );
      await tester.tap(find.text('Walking by'));
      await tester.enterText(
        find.widgetWithText(TextFormField, 'First note'),
        'Sells e-bikes, owner Marc',
      );
      await tester.tap(find.text('Add prospect'));
      await tester.pumpAndSettle();

      final shop = store.contacts.firstWhere((c) => c.name == 'Velo Biel');
      expect(shop.status, ContactStatus.lead);
      expect(shop.source, LeadSource.walkIn);
      expect(
        store.activitiesFor(shop.id).map((a) => a.message),
        containsAll(['was added as a prospect', 'Sells e-bikes, owner Marc']),
      );
      expect(
        find.text('Velo Biel was added to your prospects.'),
        findsOneWidget,
      );
    });

    testWidgets('after a call: interested, with the next step planned', (
      tester,
    ) async {
      final store = await pump(tester);
      final shop = store.addContact(name: 'Velo Neu');
      await openProspects(tester);

      await tester.tap(find.byTooltip('Prospect actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log call / visit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'What happened?'),
        'Likes the Mooi, wants prices',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(find.text('How did it go with Velo Neu?'), findsOneWidget);
      await tester.tap(find.text('Interested').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(store.contactById(shop.id)!.status, ContactStatus.interested);
      final next = store.nextStepFor(shop.id)!;
      expect(next.title, 'Send the offer');
      expect(next.due, DateTime(2026, 11, 25, 9));
    });

    testWidgets('after a call: no decision yet keeps an interested shop', (
      tester,
    ) async {
      final store = await pump(tester);
      final shop = store.addContact(name: 'Velo Neu');
      store.setStatus(shop.id, ContactStatus.interested);
      await openProspects(tester);

      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ProspectCard, 'Velo Neu'),
          matching: find.byTooltip('Prospect actions'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log call / visit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'What happened?'),
        'Still thinking about the offer',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No decision yet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(store.contactById(shop.id)!.status, ContactStatus.interested);
      expect(store.nextStepFor(shop.id)!.title, 'Call back');
    });

    testWidgets('the dealer form asks why a shop is not interested', (
      tester,
    ) async {
      final store = await pump(tester);
      final shop = store.addContact(name: 'Velo Neu');
      final context = tester.element(find.byType(Scaffold).first);
      showContactForm(context, existing: shop);
      await tester.pumpAndSettle();

      await tester.tap(
        find.widgetWithText(
          DropdownButtonFormField<ContactStatus>,
          'To approach',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not interested').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a reason'), findsOneWidget);
      expect(store.contactById(shop.id)!.status, ContactStatus.lead);

      await tester.tap(
        find.widgetWithText(
          DropdownButtonFormField<NotInterestedReason>,
          'Why not?',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Price or margin').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final saved = store.contactById(shop.id)!;
      expect(saved.status, ContactStatus.notInterested);
      expect(saved.notInterestedReason, NotInterestedReason.margin);
    });

    testWidgets('after a call: not interested, ask again in 6 months', (
      tester,
    ) async {
      final store = await pump(tester);
      final shop = store.addContact(name: 'Velo Neu');
      await openProspects(tester);

      await tester.tap(find.byTooltip('Prospect actions').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log call / visit'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'What happened?'),
        'Has another brand',
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Not interested').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Why not?'), findsNWidgets(2));

      await tester.tap(find.text('Sells another brand'));
      await tester.tap(find.text('In 6 months'));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      final no = store.contactById(shop.id)!;
      expect(no.status, ContactStatus.notInterested);
      expect(no.notInterestedReason, NotInterestedReason.otherBrand);
      expect(store.nextStepFor(shop.id)!.due, DateTime(2027, 5, 23, 9));
      expect(find.text('Not interested (1)'), findsOneWidget);
    });

    testWidgets('make offer: dépôt-vente goes on to placing bikes', (
      tester,
    ) async {
      final store = await pump(tester);
      final shop = store.addContact(name: 'Velo Neu');
      await openProspects(tester);
      await tester.tap(find.text('Velo Neu'));
      await tester.pumpAndSettle();

      expect(find.text('Prospect'), findsOneWidget);
      expect(find.text('No next step'), findsOneWidget);
      await tester.tap(find.text('Make offer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dépôt-vente').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Their margin %'),
        '25',
      );
      await tester.tap(find.text('Continue to bikes'));
      await tester.pumpAndSettle();

      expect(find.text('Place bikes on consignment'), findsOneWidget);
      expect(find.textContaining('their 25% margin'), findsOneWidget);
      await tester.tap(find.byKey(const Key('add-Mooi')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Frame number'),
        'VN-1',
      );
      await tester.tap(find.text('Place bike'));
      await tester.pumpAndSettle();

      final c = store.contactById(shop.id)!;
      expect(c.status, ContactStatus.depotVente);
      expect(c.depotMargin, 25);
      expect(store.bikesAt(shop.id).single.price, 2018);
      // No longer a prospect: the panel is gone.
      expect(find.text('Prospect'), findsNothing);
    });

    testWidgets('the dashboard flags prospects without a next step', (
      tester,
    ) async {
      final store = await pump(tester);
      final shop = store.addContact(name: 'Velo Neu');
      store.setStatus(shop.id, ContactStatus.interested);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('1 prospect without a next step'),
        findsOneWidget,
      );
      expect(find.text('Interested · no next step'), findsOneWidget);
    });

    testWidgets('reports show the funnel, reasons and sources', (tester) async {
      final store = await pump(tester);
      final shop = store.addContact(name: 'Velo Neu', source: LeadSource.fair);
      store.markNotInterested(shop.id, NotInterestedReason.noSpace);
      await tester.tap(find.text('Reports').first);
      await tester.pumpAndSettle();

      expect(find.text('Prospect funnel'), findsOneWidget);
      expect(find.text('Why shops say no'), findsOneWidget);
      expect(find.text('No space'), findsOneWidget);
      expect(find.text('Where shops come from'), findsOneWidget);
      expect(find.text('Fair or event'), findsOneWidget);
    });

    testWidgets('the board fits a phone', (tester) async {
      await pump(tester, size: const Size(1080, 2400));
      await tester.tap(find.byIcon(Icons.storefront_outlined).last);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Prospects ('));
      await tester.pumpAndSettle();
      expect(find.text('Alpenrad Velos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
