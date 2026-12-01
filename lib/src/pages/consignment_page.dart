import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../brand.dart';
import '../consignment_report.dart';
import '../crm_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/consignment_forms.dart';
import '../widgets/rows.dart';

enum _BikeFilter {
  atDealer('At dealers'),
  unpaid('Sold · unpaid'),
  sold('Sold'),
  returned('Returned'),
  all('All bikes');

  const _BikeFilter(this.label);
  final String label;

  bool matches(ConsignedBike b) => switch (this) {
    atDealer => b.isAtDealer,
    unpaid => b.awaitingPayment,
    sold => b.status == ConsignmentStatus.sold,
    returned => b.status == ConsignmentStatus.returned,
    all => true,
  };
}

/// Bikes placed at dealers on consignment (dépôt-vente), by frame number.
class ConsignmentPage extends StatefulWidget {
  const ConsignmentPage({super.key});

  @override
  State<ConsignmentPage> createState() => _ConsignmentPageState();
}

class _ConsignmentPageState extends State<ConsignmentPage> {
  final _search = TextEditingController();
  _BikeFilter _filter = _BikeFilter.atDealer;
  String? _dealerId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _export(CrmStore store) async {
    try {
      final now = store.now();
      final uri = await FilePicker.saveFile(
        fileName:
            'molenstraat-consignment-${now.year}-'
            '${now.month.toString().padLeft(2, '0')}-'
            '${now.day.toString().padLeft(2, '0')}.csv',
        bytes: Uint8List.fromList(utf8.encode('﻿${store.exportBikesCsv()}')),
      );
      if (uri == null && !kIsWeb) return;
      if (mounted) {
        showMessage(context, 'Exported ${store.bikes.length} bikes.');
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Could not save the file: $e');
    }
  }

  /// Which bikes the list shows, for the report's subtitle.
  String _scope(CrmStore store) {
    final dealer = _dealerId == null
        ? 'all dealers'
        : store.contactById(_dealerId)?.name ?? 'one dealer';
    final view = _search.text.trim().isNotEmpty
        ? 'Search "${_search.text.trim()}"'
        : _filter.label;
    return '$view · $dealer';
  }

  /// Saves the bikes on screen as a PDF report, grouped per dealer.
  Future<void> _report(CrmStore store, List<ConsignedBike> bikes) async {
    if (bikes.isEmpty) {
      showMessage(context, 'No bikes in this view to put in a report.');
      return;
    }
    try {
      Uint8List? logo;
      try {
        logo = (await rootBundle.load(logoAsset)).buffer.asUint8List();
      } catch (_) {
        // The report falls back to a text heading.
      }
      final bytes = await buildConsignmentReport(
        store: store,
        bikes: bikes,
        scope: _scope(store),
        logo: logo,
      );
      final now = store.now();
      final uri = await FilePicker.saveFile(
        fileName:
            'molenstraat-consignment-report-${now.year}-'
            '${now.month.toString().padLeft(2, '0')}-'
            '${now.day.toString().padLeft(2, '0')}.pdf',
        bytes: bytes,
      );
      if (uri == null && !kIsWeb) return;
      if (mounted) {
        showMessage(
          context,
          'Saved the report with ${bikes.length} '
          '${bikes.length == 1 ? 'bike' : 'bikes'}.',
        );
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Could not save the report: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = CrmScope.of(context);
    final q = ConsignedBike.normalizeFrame(_search.text);
    final text = _search.text.trim().toLowerCase();
    final bikes = store.bikes.where((b) {
      if (_dealerId != null && b.contactId != _dealerId) return false;
      if (text.isNotEmpty) {
        final dealer = store.contactById(b.contactId);
        final hit =
            ConsignedBike.normalizeFrame(b.frameNumber).contains(q) ||
            '${b.model} ${dealer?.name ?? ''} ${dealer?.city ?? ''}'
                .toLowerCase()
                .contains(text);
        if (!hit) return false;
        // A frame-number search finds the bike whatever its status.
        return true;
      }
      return _filter.matches(b);
    }).toList()..sort(byPlacedThenFrame);

    // One group per dealer, dealers A–Z, oldest bike first within each.
    final byDealer = <String, List<ConsignedBike>>{};
    for (final b in bikes) {
      byDealer.putIfAbsent(b.contactId, () => []).add(b);
    }
    String dealerName(String id) =>
        (store.contactById(id)?.name ?? '').toLowerCase();
    final groups = byDealer.entries.toList()
      ..sort((a, b) => dealerName(a.key).compareTo(dealerName(b.key)));

    final atDealers = store.bikesAtDealers;
    final dealersWithBikes = <String, List<ConsignedBike>>{};
    for (final b in atDealers) {
      dealersWithBikes.putIfAbsent(b.contactId, () => []).add(b);
    }
    final dealerSummary = dealersWithBikes.entries.toList()
      ..sort((a, b) => b.value.length.compareTo(a.value.length));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeader(
          title: 'Consignment',
          subtitle: 'Bikes in dépôt-vente at your dealers, by frame number.',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Export as CSV',
                onPressed: () => _export(store),
                icon: const Icon(Icons.download_rounded, color: accent),
              ),
              IconButton(
                tooltip: 'PDF report',
                onPressed: () => _report(store, bikes),
                icon: const Icon(Icons.picture_as_pdf_outlined, color: accent),
              ),
              const SizedBox(width: 6),
              PrimaryButton(
                label: 'Place bikes',
                onPressed: () => showBikeForm(context, contactId: _dealerId),
              ),
            ],
          ),
        ),
        if (dealerSummary.isNotEmpty) ...[
          const SizedBox(height: 18),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in dealerSummary)
                FilterChip(
                  label: Text(
                    '${store.contactById(e.key)?.name ?? '?'} · ${e.value.length}',
                  ),
                  selected: _dealerId == e.key,
                  showCheckmark: false,
                  selectedColor: accentSoft,
                  side: const BorderSide(color: line),
                  backgroundColor: Colors.white,
                  labelStyle: TextStyle(
                    color: _dealerId == e.key ? accent : ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (on) =>
                      setState(() => _dealerId = on ? e.key : null),
                ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(
                        width: 280,
                        height: 40,
                        child: TextField(
                          key: const Key('frame-search'),
                          controller: _search,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            hintText: 'Frame number, model or dealer',
                            hintStyle: const TextStyle(
                              color: muted,
                              fontSize: 13,
                            ),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              size: 19,
                            ),
                            filled: true,
                            fillColor: canvas,
                            contentPadding: EdgeInsets.zero,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(corner),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      for (final f in _BikeFilter.values)
                        ChoiceChip(
                          label: Text(f.label),
                          selected: _filter == f && _search.text.isEmpty,
                          showCheckmark: false,
                          selectedColor: accentSoft,
                          side: const BorderSide(color: line),
                          backgroundColor: Colors.white,
                          labelStyle: TextStyle(
                            color: _filter == f ? accent : muted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => setState(() {
                            _filter = f;
                            _search.clear();
                          }),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: line),
              if (bikes.isEmpty)
                EmptyState(
                  icon: Icons.pedal_bike_rounded,
                  message: store.bikes.isEmpty
                      ? 'No consignment bikes yet. Use "Place bikes" to record '
                            'bikes you leave at a dealer.'
                      : _search.text.isNotEmpty
                      ? 'No bike matches "${_search.text}".'
                      : 'No bikes in this view.',
                )
              else
                for (final g in groups) ...[
                  _DealerHeader(dealerId: g.key, bikes: g.value),
                  for (final b in g.value) BikeRow(bike: b, showDealer: false),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Heading above a dealer's bikes: shop, city, how many bikes and what the
/// dealer owes for them if they sell (or now, for sold ones). Tapping it
/// opens the shop.
class _DealerHeader extends StatelessWidget {
  const _DealerHeader({required this.dealerId, required this.bikes});

  final String dealerId;
  final List<ConsignedBike> bikes;

  @override
  Widget build(BuildContext context) {
    final dealer = CrmScope.of(context).contactById(dealerId);
    final owed = owedSummary(bikes);
    return Material(
      color: canvas,
      child: InkWell(
        onTap: dealer == null ? null : () => openContact(context, dealerId),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: line)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final name = Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: dealer?.name ?? 'Unknown dealer',
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (dealer != null && dealer.city.isNotEmpty)
                      TextSpan(
                        text: '  ${dealer.city}',
                        style: const TextStyle(color: muted),
                      ),
                  ],
                ),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              );
              final summary = Text(
                '${bikes.length} ${bikes.length == 1 ? 'bike' : 'bikes'}'
                '${owed.isEmpty ? '' : ' · $owed'}',
                style: const TextStyle(
                  color: muted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              );
              // On phones the summary goes under the dealer's name.
              if (constraints.maxWidth < 560) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [name, const SizedBox(height: 2), summary],
                );
              }
              return Row(
                children: [
                  Expanded(child: name),
                  const SizedBox(width: 12),
                  summary,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
