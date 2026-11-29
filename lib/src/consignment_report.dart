import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'crm_store.dart';
import 'format.dart';
import 'models.dart';

// The consignment (dépôt-vente) report as a PDF: a summary, then one section
// per dealer, A to Z, with its bikes and a subtotal. Black and white, A4.

const _grey = PdfColor.fromInt(0xFF6A6D70);
const _line = PdfColor.fromInt(0xFFD9D9D9);
const _band = PdfColor.fromInt(0xFFF2F2F2);

/// Builds the report for [bikes] (usually what the Consignment page shows).
/// [scope] names that view, e.g. "At dealers · all dealers". [logo] is the
/// Molenstraat wordmark (PNG), left out when null.
Future<Uint8List> buildConsignmentReport({
  required CrmStore store,
  required List<ConsignedBike> bikes,
  required String scope,
  Uint8List? logo,
}) {
  final now = store.now();
  final doc = pw.Document(
    title: 'Consignment report',
    author: 'Molenstraat CRM',
    creator: 'Molenstraat CRM',
  );

  // One group per dealer, dealers A–Z, oldest bike first within each.
  final byDealer = <String, List<ConsignedBike>>{};
  for (final b in [...bikes]..sort(byPlacedThenFrame)) {
    byDealer.putIfAbsent(b.contactId, () => []).add(b);
  }
  String nameOf(String id) => store.contactById(id)?.name ?? 'Unknown dealer';
  final groups = byDealer.entries.toList()
    ..sort(
      (a, b) =>
          nameOf(a.key).toLowerCase().compareTo(nameOf(b.key).toLowerCase()),
    );

  double sum(Iterable<ConsignedBike> list) =>
      list.fold(0, (total, b) => total + b.price);
  final atDealer = bikes.where((b) => b.isAtDealer).toList();
  final unpaid = bikes.where((b) => b.awaitingPayment).toList();
  final paid = bikes
      .where((b) => b.status == ConsignmentStatus.sold && b.paid)
      .toList();
  final returned = bikes
      .where((b) => b.status == ConsignmentStatus.returned)
      .length;

  final logoImage = logo == null ? null : pw.MemoryImage(logo);

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
      theme: pw.ThemeData.withFont(
        base: pw.Font.helvetica(),
        bold: pw.Font.helveticaBold(),
      ),
      header: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 18),
        padding: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _line)),
        ),
        child: pw.Row(
          children: [
            if (logoImage != null)
              pw.Image(logoImage, height: 16)
            else
              pw.Text('MOLENSTRAAT', style: _bold(10)),
            pw.Spacer(),
            pw.Text(_t('Consignment report · ${_date(now)}'), style: _small()),
          ],
        ),
      ),
      footer: (context) => pw.Row(
        children: [
          pw.Text(_t('Molenstraat CRM'), style: _small()),
          pw.Spacer(),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: _small(),
          ),
        ],
      ),
      build: (context) => [
        pw.Text('Consignment report', style: _bold(20)),
        pw.SizedBox(height: 4),
        pw.Text(
          _t('$scope · as of ${_date(now)}'),
          style: const pw.TextStyle(fontSize: 10, color: _grey),
        ),
        pw.SizedBox(height: 16),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _figure('At dealers', atDealer.length, sum(atDealer)),
            pw.SizedBox(width: 10),
            _figure('Sold, not paid', unpaid.length, sum(unpaid)),
            pw.SizedBox(width: 10),
            _figure('Sold and paid', paid.length, sum(paid)),
            pw.SizedBox(width: 10),
            _figure('Returned', returned, null),
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Text(
          _t(
            '${bikes.length} ${bikes.length == 1 ? 'bike' : 'bikes'} at '
            '${groups.length} ${groups.length == 1 ? 'dealer' : 'dealers'}, '
            '${formatMoney(sum(bikes))} in total. '
            'Dealer price = retail minus the dealer\'s margin; it is what '
            'they pay us when a bike sells.',
          ),
          style: _small(),
        ),
        for (final g in groups) ...[
          pw.SizedBox(height: 18),
          ..._dealerSection(store, g.key, g.value, now),
        ],
      ],
    ),
  );
  return doc.save();
}

/// One dealer: name, city and contact on a grey band, then its bikes.
/// Returned as separate widgets (not one Column) so the page flow can
/// break a long table across pages, repeating its headings.
List<pw.Widget> _dealerSection(
  CrmStore store,
  String dealerId,
  List<ConsignedBike> bikes,
  DateTime now,
) {
  final dealer = store.contactById(dealerId);
  final contact = [
    if (dealer != null && dealer.contactPerson.isNotEmpty) dealer.contactPerson,
    if (dealer != null && dealer.phone.isNotEmpty) dealer.phone,
  ].join(' · ');
  final total = bikes.fold<double>(0, (t, b) => t + b.price);
  return [
    pw.Container(
      color: _band,
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              pw.Text(_t(dealer?.name ?? 'Unknown dealer'), style: _bold(11)),
              if (dealer != null && dealer.city.isNotEmpty) ...[
                pw.SizedBox(width: 8),
                pw.Text(
                  _t(dealer.city),
                  style: const pw.TextStyle(fontSize: 10, color: _grey),
                ),
              ],
              pw.Spacer(),
              if (contact.isNotEmpty) pw.Text(_t(contact), style: _small()),
            ],
          ),
          if (dealer != null) ...[
            pw.SizedBox(height: 3),
            pw.Text(
              _t(
                'Dépôt-vente margin ${formatMargin(dealer.effectiveDepotMargin)}'
                '${dealer.depotMargin == null ? ' (standard)' : ''}'
                ' · they pay retail minus this margin',
              ),
              style: const pw.TextStyle(fontSize: 8.5),
            ),
          ],
        ],
      ),
    ),
    pw.TableHelper.fromTextArray(
      headers: [
        'Frame number',
        'Model',
        'Placed',
        'Days',
        'Status',
        'Retail',
        'Margin',
        'Dealer price',
      ],
      data: [
        for (final b in bikes)
          [
            _t(b.frameNumber),
            _t(b.model),
            _date(b.placedAt),
            '${_days(b, now)}',
            _t(_status(b)),
            switch (consignmentRetail(b.model)) {
              null => '-',
              final retail => _t(formatAmount(retail)),
            },
            switch (bikeMargin(b)) {
              null => '-',
              final m => formatMargin(m),
            },
            _t(formatMoney(b.price)),
          ],
      ],
      border: null,
      headerStyle: _bold(8.5).copyWith(color: _grey),
      headerDecoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line)),
      ),
      cellStyle: const pw.TextStyle(fontSize: 8.5),
      rowDecoration: const pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _line, width: 0.5)),
      ),
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      headerPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      columnWidths: const {
        0: pw.FlexColumnWidth(2.1),
        1: pw.FlexColumnWidth(1.7),
        2: pw.FlexColumnWidth(1.4),
        3: pw.FlexColumnWidth(0.8),
        4: pw.FlexColumnWidth(2.6),
        5: pw.FlexColumnWidth(1),
        6: pw.FlexColumnWidth(1),
        7: pw.FlexColumnWidth(1.5),
      },
      cellAlignments: const {
        3: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
        6: pw.Alignment.centerRight,
        7: pw.Alignment.centerRight,
      },
      cellAlignment: pw.Alignment.centerLeft,
      headerAlignment: pw.Alignment.centerLeft,
      headerAlignments: const {
        3: pw.Alignment.centerRight,
        5: pw.Alignment.centerRight,
        6: pw.Alignment.centerRight,
        7: pw.Alignment.centerRight,
      },
    ),
    pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(8, 5, 8, 0),
      child: pw.Row(
        children: [
          pw.Spacer(),
          pw.Text(
            _t(
              '${bikes.length} ${bikes.length == 1 ? 'bike' : 'bikes'}'
              ' · ${formatMoney(total)}',
            ),
            style: _bold(9.5),
          ),
        ],
      ),
    ),
  ];
}

/// A summary box: label, number of bikes and (when given) their value.
pw.Widget _figure(String label, int count, double? value) => pw.Expanded(
  child: pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _line),
      borderRadius: pw.BorderRadius.circular(3),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(_t(label), style: _small()),
        pw.SizedBox(height: 4),
        pw.Text('$count', style: _bold(16)),
        if (value != null) ...[
          pw.SizedBox(height: 2),
          pw.Text(
            _t(formatMoney(value)),
            style: const pw.TextStyle(fontSize: 9),
          ),
        ],
      ],
    ),
  ),
);

pw.TextStyle _bold(double size) =>
    pw.TextStyle(fontSize: size, fontWeight: pw.FontWeight.bold);

pw.TextStyle _small() => const pw.TextStyle(fontSize: 8, color: _grey);

/// `24.11.2026`, the usual Swiss way of writing a date.
String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.'
    '${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Oldest first; bikes placed the same day by frame number.
int byPlacedThenFrame(ConsignedBike a, ConsignedBike b) {
  final byDay = dateOnly(a.placedAt).compareTo(dateOnly(b.placedAt));
  return byDay != 0 ? byDay : a.frameNumber.compareTo(b.frameNumber);
}

/// The margin the dealer gets on [b], from its agreed price and the
/// model's retail price (rounded to 0.1%). Null when the retail price is not
/// known, e.g. a model that is not on the consignment price list.
double? bikeMargin(ConsignedBike b) {
  final retail = consignmentRetail(b.model);
  if (retail == null || retail <= 0) return null;
  return ((1 - b.price / retail) * 1000).round() / 10;
}

/// Days the bike was (or has been) at the dealer.
int _days(ConsignedBike b, DateTime now) {
  final end = b.soldAt ?? b.returnedAt ?? now;
  return dateOnly(end).difference(dateOnly(b.placedAt)).inDays;
}

String _status(ConsignedBike b) => switch (b.status) {
  ConsignmentStatus.atDealer => 'At dealer',
  ConsignmentStatus.sold =>
    'Sold ${_date(b.soldAt!)} · ${b.paid ? 'paid' : 'unpaid'}',
  ConsignmentStatus.returned => 'Returned ${_date(b.returnedAt!)}',
};

/// Text the PDF's built-in Helvetica can draw: it only has Latin-1 glyphs
/// (accents like é, ô, ä are fine). Spells out the euro sign, straightens
/// dashes, quotes and inch marks, and drops anything else (e.g. emoji).
String pdfSafe(String s) {
  final out = StringBuffer();
  for (final r in s.runes) {
    switch (r) {
      case 0x20AC:
        out.write('EUR ');
      case 0x2013 || 0x2014 || 0x2212:
        out.write('-');
      case 0x2018 || 0x2019 || 0x2032:
        out.write("'");
      case 0x201C || 0x201D || 0x2033:
        out.write('"');
      case 0x2026:
        out.write('...');
      case 0x2192:
        out.write('->');
      case 0x2265:
        out.write('>=');
      case 0x2264:
        out.write('<=');
      default:
        if (r <= 0xFF) out.writeCharCode(r);
    }
  }
  return out.toString();
}

String _t(String s) => pdfSafe(s);
