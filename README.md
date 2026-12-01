# Molenstraat CRM

A small Flutter CRM for Molenstraat to manage its e-bike and trottinette dealers and private customers.
Runs on Android, on iPhone (through TestFlight) and on the web at **https://crm-molenstraat.web.app**.

## Features

- **Overview:** live stats, sales pipeline, recent activity, today's tasks
- **Dealers:** shops with type (e-bikes / trottinettes / both), status (To approach / Approached / Interested /
  Not interested / Customer / Partner / Dépôt-vente), how they were found,
  contact person, city, phone, email and website.
- **Partner margins:** each dealer has its own margin in percent of the retail price, one for
  dépôt-vente bikes (20% when not set) and one for bikes they buy for their own stock (none when
  not set). Placing a bike pre-fills what the dealer pays: retail minus their dépôt-vente margin,
  in whole francs. Order lines on a dealer's deal start at retail minus their own-stock margin;
  private customers pay retail. Prices typed by hand are kept. Moving a bike to a dealer with
  another rate updates its price, unless it was agreed by hand.
  Search, filter by type and status, add/edit/delete, and a detail page with clickable phone/email/website,
  notes, deals, tasks and a timeline.
- **Import (CSV):** HubSpot *companies* export (each company becomes a dealer) or *contacts* export
  (company becomes the dealer, the person its contact person). Dealers are matched by email or shop name,
  so re-importing never creates duplicates and never overwrites edits made in the app.
- **Private customers:** people buying directly. Add one from the Dealers page (toggle *Private*) or straight
  from the *New deal* form, or just type a new name in the deal's *Customer* field: saving the deal
  also saves that person as a private customer. They have deals, tasks and a timeline, but stay out of dealer lists, stats,
  imports, exports and consignment. Stored as contacts with `kind: person`.
- **Prospects:** shops you are approaching, on a board (Dealers → *Prospects*) with one column per stage:
  To approach → Approached → Interested. *New prospect* captures a shop in seconds (name, city, phone, how you
  found it, a first note). Logging a call, visit or email moves a shop to *Approached* and asks how it went:
  interested (with a next step, e.g. "Send the offer" in 2 days), no decision yet (e.g. "Call back" in a week) or
  not interested (with the reason, and optionally a reminder to ask again in 3, 6 or 12 months). The next step is
  the shop's earliest open task and shows on the card and the shop's page. *Make offer* records dépôt-vente or own
  stock with the partner's margin, then goes on to placing the first bikes or the order. Taking dépôt-vente bikes
  makes a shop a *Dépôt-vente* dealer; a won deal makes it a *Partner*. Shops that were leads before the stages
  existed and already have a logged call, visit or email load as *Approached*.
- **Activity log:** log calls, visits, emails and notes per dealer. The app tracks the last contact date and sorts
  dealers by "longest since contact". The dashboard's *Needs follow-up* lists approached and interested shops without
  a next step, and partners and customers without contact for 30+ days.
- **Products:** catalog of models with dealer prices (avatar menu → Products). Deals can have order lines
  (quantity × price); the deal value is calculated from them.
- **Deals:** pipeline board per stage; move a deal through New → In talks → Proposal → Won/Lost.
  Winning a deal makes a shop still being approached a *Partner* and a private lead a *Customer*.
- **Consignment (dépôt-vente):** bikes placed at dealers, tracked by frame number and model.
  Place several bikes at once (one frame number per line), mark as sold (with paid / not paid), returned,
  or move to another dealer; every bike keeps a history. Search by frame number, filter by status or dealer,
  see value at dealers and amounts still owed, export as CSV. Each bike shows what the dealer owes us:
  "owes CHF 2,152 if sold" while it is in depot, "owes" once sold and not paid, "paid" once settled. The list
  is grouped per dealer (A–Z) with each dealer's bike count, what they owe if all sell and what is due now.
  Bikes placed before dealer margins existed (saved at full retail) get retail minus the dealer's margin once,
  on first load; paid, returned and hand-priced bikes are left alone. *PDF report* saves what the list shows as an A4 report: a summary
  (at dealers, sold not paid, sold and paid, returned), then one section per dealer with contact, their
  dépôt-vente margin, and per bike the days at the dealer, status, retail price, margin and what the
  dealer owes, with a subtotal. Long sections continue over several pages. Pick one dealer first for a statement to hand to that dealer.
  Dealers holding bikes can't be deleted.
- **Tasks:** to-dos with due date/time, optionally linked to a dealer or private customer, grouped as
  Overdue / Today / Upcoming / Completed. A new name typed in the task's *Customer* field is saved as a
  private customer with the task.
- **Reports:** dealers per status and type, prospect funnel (approached → interested → partner), why shops say no,
  where shops come from, top cities, value per stage, products sold, top customers, task progress

- **Settings:** your name and currency (CHF or EUR).
- **Export & backup:** export dealers as CSV (re-importable with their stage, how they were found and why they said no; opens in Excel), save a full JSON backup and restore it.

The CRM is an **Android app** (tested on a Pixel 8a), an **iPhone app** (TestFlight, below) and a **web app** at https://crm-molenstraat.web.app.
Both sign in to the same online database. The macOS build is for development only and keeps demo
data locally on the Mac (`shared_preferences`), with no access to the online database.

## Run

```sh
flutter pub get
flutter devices                     # phone connected by USB, or an emulator
flutter run -d <device-id>          # debug build on the phone
flutter build apk --release         # Android: build/app/outputs/flutter-apk/app-release.apk
flutter test
```

**Web app:** build and publish with

```sh
flutter build web --release
firebase deploy --only hosting --project inventory-molenstraat
```

`firebase.json` only describes the hosting site `crm-molenstraat`, so this never touches the
Inventory site (`inventory-molenstraat.web.app`) or the shared Firestore rules.

- **App ID:** `ch.molenstraat.crm`.
- **Install on the phone** (USB debugging on): `flutter build apk --release` then
  `adb install -r build/app/outputs/flutter-apk/app-release.apk`.
  If the phone has a debug build from `flutter run` (signed with the debug key), Android refuses
  the release APK (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`): keep using `flutter run`, or uninstall
  the app once first, which signs you out on the phone.
- **Signing:** release builds are signed with `~/.molenstraat-keys/molenstraat-crm.jks`. Its
  passwords are in `android/key.properties`, which is git-ignored. Keep a copy of both somewhere
  safe: updates must be signed with the same key, or the app has to be uninstalled and reinstalled.
  Without key.properties the build falls back to the debug key.
- **Backups:** Android backups are turned off for this app (`allowBackup="false"`), so dealer data
  cached on the phone never ends up in device or Google backups.
- **Dev aid:** `--dart-define=START_PAGE=2` opens a specific page (0–5) on launch.

## iPhone (TestFlight)

The iPhone app is **Molenstraat CRM** in App Store Connect (bundle ID `ch.molenstraat.crm`, team `3SDUN5C699`, iPhone only)
and is handed out through **TestFlight** to internal testers, as Molenstraat Inventory is: people invited in App
Store Connect → Users and Access and added under TestFlight → Internal Testing. They install the TestFlight app and
then Molenstraat CRM; internal builds need no Apple review but expire after 90 days. It signs in to the same online
database as the Android and web app, with the Firebase app "Molenstraat CRM iOS".

To upload a new build, raise the build number in `pubspec.yaml` (`version: 1.0.0+2`, `+3`, …; App Store Connect
refuses a number it already has) and run:

```sh
tool/ios_testflight.sh              # build, sign, upload
tool/ios_testflight.sh --no-upload  # only build the signed .ipa in build/ios_release/ipa
```

The build appears under TestFlight after Apple's processing (10–30 minutes). The script needs Xcode with the iOS
platform (Xcode → Settings → Components) and Xcode signed in to the Apple account of the team. It works like the one
in the Inventory repository: the archive is built unsigned and signed for distribution on export, because the team has
no registered devices; the script explains the details. The app declares that it uses no non-exempt encryption
(`ITSAppUsesNonExemptEncryption`), so App Store Connect doesn't ask about export compliance for each build.

## Online database

The CRM shares the Firebase project **inventory-molenstraat** with the Inventory and Offers
apps: the same accounts, and the same approval.

- **Sign-in:** email + password in the mobile and web app, using the same account as Inventory. A new account sees
  "Waiting for approval" until an admin approves it in the Inventory app
  (account icon → Manage users, role Mitarbeiter/Admin).
- **Data:** stored under `workshops/molenstraat/`, one document per record, in `crmContacts`,
  `crmDeals`, `crmTasks`, `crmActivities`, `crmProducts` and `crmBikes`. Shared settings are in
  `crmConfig/settings`, and each person's display name is in `crmProfiles/{uid}`. Changes
  appear live for everyone signed in.
- **Security rules:** these live **only** in the Inventory repository (`Inventory/firestore.rules`,
  section "Molenstraat CRM"), with tests in `Inventory/tool/firebase_rules` (`npm test`, needs Java 21+).
  Publish them from there with `firebase deploy --only firestore:rules`. This project has no
  rules file on purpose: publishing one from here would replace the rules of all three apps.
- **First data:** on the phone, use avatar menu → Restore a backup and pick
  `imports/molenstraat-crm-hubspot-2026-11-23.json` (copy it to the phone first).
- **Firebase apps:** "Molenstraat CRM Android", "Molenstraat CRM Web" (hosting site `crm-molenstraat`)
  and "Molenstraat CRM iOS" in project inventory-molenstraat.

## Structure

```
lib/
  main.dart                 app entry, loads the store
  src/
    models.dart             Contact (dealer), ShopType, Deal, Task, Activity
    contact_import.dart     CSV parsing + HubSpot column mapping
    crm_store.dart          state + persistence + stats (CrmStore, CrmScope)
    shell.dart              navigation, top bar, search
    theme.dart / format.dart
    brand.dart              Molenstraat logo widgets (artwork in assets/brand/)
    pages/                  dashboard, contacts, prospects board, contact detail, deals, tasks, reports
    widgets/                shared panels, rows and form dialogs (prospect_dialogs.dart: approach flow)
```

**Branding:** the logo and wheel in `assets/brand/` are the same artwork as in the Inventory and Offers apps. The
app icons (Android, iPhone, web) are made from the wheel with `swift tool/app_icon/generate_icons.swift`, run from
the project root.

CSV files with real dealer data go in `imports/`, which is git-ignored.
