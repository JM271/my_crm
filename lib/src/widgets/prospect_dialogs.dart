import 'package:flutter/material.dart';

import '../crm_store.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import 'common.dart';
import 'consignment_forms.dart';
import 'forms.dart';

// Dialogs for approaching a shop: quick capture, "how did it go?", a "no",
// and the offer that turns an interested shop into a partner.

const _titleStyle = TextStyle(fontWeight: FontWeight.w700, color: ink);
const _labelStyle = TextStyle(
  color: ink,
  fontSize: 13,
  fontWeight: FontWeight.w700,
);

/// Choice chips for one value out of [options].
class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.selected,
    required this.label,
    required this.onSelected,
  });

  final List<T> options;
  final T? selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final o in options)
          ChoiceChip(
            label: Text(label(o)),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            selected: selected == o,
            showCheckmark: false,
            selectedColor: accentSoft,
            side: BorderSide(color: selected == o ? accent : line),
            labelStyle: TextStyle(
              color: selected == o ? accent : ink,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
            onSelected: (_) => onSelected(o),
          ),
      ],
    );
  }
}

// ------------------------------------------------------------ quick capture

/// A shop you just spotted: name, city, phone, how you found it and a first
/// note. It starts as "to approach".
Future<Contact?> showProspectForm(BuildContext context) {
  return showDialog<Contact>(
    context: context,
    builder: (_) => _ProspectForm(store: CrmScope.read(context)),
  );
}

class _ProspectForm extends StatefulWidget {
  const _ProspectForm({required this.store});

  final CrmStore store;

  @override
  State<_ProspectForm> createState() => _ProspectFormState();
}

class _ProspectFormState extends State<_ProspectForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  LeadSource? _source;

  @override
  void dispose() {
    for (final c in [_name, _city, _phone, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final store = widget.store;
    final contact = store.addContact(
      name: _name.text.trim(),
      city: _city.text.trim(),
      phone: _phone.text.trim(),
      email: '',
      source: _source,
    );
    final note = _note.text.trim();
    if (note.isNotEmpty) {
      store.logInteraction(
        contactId: contact.id,
        kind: ActivityKind.note,
        note: note,
      );
    }
    Navigator.pop(context, contact);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New prospect', style: _titleStyle),
      content: SizedBox(
        width: formDialogWidth,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: formScrollPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppFormField(
                  controller: _name,
                  label: 'Shop name',
                  hint: 'E.g. Velo Muster',
                  autofocus: true,
                  validator: (v) => (v ?? '').trim().isEmpty
                      ? 'Please enter a shop name'
                      : null,
                ),
                const SizedBox(height: formGap),
                Row(
                  children: [
                    Expanded(
                      child: AppFormField(controller: _city, label: 'City'),
                    ),
                    const SizedBox(width: formColumnGap),
                    Expanded(
                      child: AppFormField(
                        controller: _phone,
                        label: 'Phone',
                        keyboardType: TextInputType.phone,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: formSectionGap),
                const Text('How did you find them?', style: _labelStyle),
                const SizedBox(height: formLabelGap),
                _Choices<LeadSource>(
                  options: LeadSource.values,
                  selected: _source,
                  label: (s) => s.label,
                  onSelected: (s) =>
                      setState(() => _source = _source == s ? null : s),
                ),
                const SizedBox(height: formSectionGap),
                AppFormField(
                  controller: _note,
                  label: 'First note',
                  hint: 'E.g. sells e-bikes, owner is Marc',
                  maxLines: 3,
                ),
              ],
            ),
          ),
        ),
      ),
      titlePadding: dialogTitlePadding,
      contentPadding: dialogContentPadding,
      actionsPadding: dialogActionsPadding,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Add prospect')),
      ],
    );
  }
}

// ----------------------------------------------------------------- outcome

enum _Outcome {
  interested('Interested'),
  undecided('No decision yet'),
  notInterested('Not interested');

  const _Outcome(this.label);
  final String label;
}

/// After talking to a shop: did they bite, and what's the next step?
Future<void> showOutcomeDialog(BuildContext context, String contactId) {
  return showDialog<void>(
    context: context,
    builder: (_) =>
        _OutcomeDialog(store: CrmScope.read(context), contactId: contactId),
  );
}

class _OutcomeDialog extends StatefulWidget {
  const _OutcomeDialog({required this.store, required this.contactId});

  final CrmStore store;
  final String contactId;

  @override
  State<_OutcomeDialog> createState() => _OutcomeDialogState();
}

class _OutcomeDialogState extends State<_OutcomeDialog> {
  _Outcome? _outcome;
  final _step = TextEditingController();
  late DateTime _due = _inDays(3);
  NotInterestedReason? _reason;
  int? _tryAgainMonths;
  bool _missing = false;

  DateTime _inDays(int days) {
    final today = dateOnly(widget.store.now());
    return today.add(Duration(days: days, hours: 9));
  }

  @override
  void dispose() {
    _step.dispose();
    super.dispose();
  }

  void _pick(_Outcome o) {
    setState(() {
      _outcome = o;
      _missing = false;
      // A sensible next step to start from.
      switch (o) {
        case _Outcome.interested:
          _step.text = 'Send the offer';
          _due = _inDays(2);
        case _Outcome.undecided:
          _step.text = 'Call back';
          _due = _inDays(7);
        case _Outcome.notInterested:
          break;
      }
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: dateOnly(widget.store.now()),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _due = DateTime(picked.year, picked.month, picked.day, 9));
    }
  }

  void _save() {
    final store = widget.store;
    final id = widget.contactId;
    final outcome = _outcome;
    if (outcome == null ||
        (outcome == _Outcome.notInterested && _reason == null)) {
      setState(() => _missing = true);
      return;
    }
    if (outcome == _Outcome.notInterested) {
      store.markNotInterested(
        id,
        _reason!,
        tryAgainAt: _tryAgainMonths == null
            ? null
            : _addMonths(dateOnly(store.now()), _tryAgainMonths!),
      );
    } else if (outcome == _Outcome.interested) {
      store.setStatus(id, ContactStatus.interested);
    } else if (store.contactById(id)?.status == ContactStatus.lead) {
      // No decision yet: an interested shop stays interested.
      store.setStatus(id, ContactStatus.approached);
    }
    if (outcome != _Outcome.notInterested) {
      final step = _step.text.trim();
      if (step.isNotEmpty) {
        store.addTask(title: step, due: _due, contactId: id);
      }
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final contact = store.contactById(widget.contactId);
    final now = store.now();
    return AlertDialog(
      title: Text(
        'How did it go${contact == null ? '' : ' with ${contact.name}'}?',
        style: _titleStyle,
      ),
      content: SizedBox(
        width: formDialogWidth,
        child: SingleChildScrollView(
          padding: formScrollPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Choices<_Outcome>(
                options: _Outcome.values,
                selected: _outcome,
                label: (o) => o.label,
                onSelected: _pick,
              ),
              if (_missing)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _outcome == null ? 'Choose one' : 'Why not?',
                    style: const TextStyle(color: danger, fontSize: 12),
                  ),
                ),
              if (_outcome == _Outcome.notInterested) ...[
                const SizedBox(height: formSectionGap),
                const Text('Why not?', style: _labelStyle),
                const SizedBox(height: formLabelGap),
                _Choices<NotInterestedReason>(
                  options: NotInterestedReason.values,
                  selected: _reason,
                  label: (r) => r.label,
                  onSelected: (r) => setState(() {
                    _reason = r;
                    _missing = false;
                  }),
                ),
                const SizedBox(height: formSectionGap),
                const Text('Ask again?', style: _labelStyle),
                const SizedBox(height: formLabelGap),
                _Choices<int?>(
                  options: const [null, 3, 6, 12],
                  selected: _tryAgainMonths,
                  label: (m) => switch (m) {
                    null => 'No',
                    12 => 'In a year',
                    _ => 'In $m months',
                  },
                  onSelected: (m) => setState(() => _tryAgainMonths = m),
                ),
              ] else if (_outcome != null) ...[
                const SizedBox(height: formSectionGap),
                AppFormField(
                  controller: _step,
                  label: 'Next step',
                  hint: 'Leave empty for no next step',
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.event_rounded, size: 18),
                  label: Text(formatDay(_due, now)),
                ),
              ],
            ],
          ),
        ),
      ),
      titlePadding: dialogTitlePadding,
      contentPadding: dialogContentPadding,
      actionsPadding: dialogActionsPadding,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Skip'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// [d] plus [months], on the same day of the month where possible.
DateTime _addMonths(DateTime d, int months) {
  final target = DateTime(d.year, d.month + months, 1);
  final lastDay = DateTime(target.year, target.month + 1, 0).day;
  return DateTime(
    target.year,
    target.month,
    d.day > lastDay ? lastDay : d.day,
    9,
  );
}

// ---------------------------------------------------------- not interested

/// The shop said no: why, and whether to ask again later.
Future<void> showNotInterestedDialog(BuildContext context, String contactId) {
  return showDialog<void>(
    context: context,
    builder: (_) => _NotInterestedDialog(
      store: CrmScope.read(context),
      contactId: contactId,
    ),
  );
}

class _NotInterestedDialog extends StatefulWidget {
  const _NotInterestedDialog({required this.store, required this.contactId});

  final CrmStore store;
  final String contactId;

  @override
  State<_NotInterestedDialog> createState() => _NotInterestedDialogState();
}

class _NotInterestedDialogState extends State<_NotInterestedDialog> {
  NotInterestedReason? _reason;
  int? _tryAgainMonths;
  bool _missing = false;

  @override
  Widget build(BuildContext context) {
    final contact = widget.store.contactById(widget.contactId);
    return AlertDialog(
      title: Text(
        '${contact?.name ?? 'This shop'} is not interested',
        style: _titleStyle,
      ),
      content: SizedBox(
        width: formDialogWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Why not?', style: _labelStyle),
            const SizedBox(height: formLabelGap),
            _Choices<NotInterestedReason>(
              options: NotInterestedReason.values,
              selected: _reason,
              label: (r) => r.label,
              onSelected: (r) => setState(() {
                _reason = r;
                _missing = false;
              }),
            ),
            if (_missing)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Choose a reason',
                  style: TextStyle(color: danger, fontSize: 12),
                ),
              ),
            const SizedBox(height: formSectionGap),
            const Text('Ask again?', style: _labelStyle),
            const SizedBox(height: formLabelGap),
            _Choices<int?>(
              options: const [null, 3, 6, 12],
              selected: _tryAgainMonths,
              label: (m) => switch (m) {
                null => 'No',
                12 => 'In a year',
                _ => 'In $m months',
              },
              onSelected: (m) => setState(() => _tryAgainMonths = m),
            ),
          ],
        ),
      ),
      titlePadding: dialogTitlePadding,
      contentPadding: dialogContentPadding,
      actionsPadding: dialogActionsPadding,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (_reason == null) {
              setState(() => _missing = true);
              return;
            }
            final store = widget.store;
            store.markNotInterested(
              widget.contactId,
              _reason!,
              tryAgainAt: _tryAgainMonths == null
                  ? null
                  : _addMonths(dateOnly(store.now()), _tryAgainMonths!),
            );
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------------- offer

/// Dépôt-vente or own stock, at which margin. Then places the first bikes or
/// opens the order, which makes the shop a partner once done.
Future<void> showOfferDialog(BuildContext context, String contactId) async {
  final store = CrmScope.read(context);
  final depot = await showDialog<bool>(
    context: context,
    builder: (_) => _OfferDialog(store: store, contactId: contactId),
  );
  if (depot == null || !context.mounted) return;
  if (depot) {
    await showBikeForm(context, contactId: contactId);
  } else {
    await showDealForm(context, contactId: contactId);
  }
}

class _OfferDialog extends StatefulWidget {
  const _OfferDialog({required this.store, required this.contactId});

  final CrmStore store;
  final String contactId;

  @override
  State<_OfferDialog> createState() => _OfferDialogState();
}

class _OfferDialogState extends State<_OfferDialog> {
  final _formKey = GlobalKey<FormState>();
  late final Contact? _contact = widget.store.contactById(widget.contactId);
  bool? _depot;
  final _margin = TextEditingController();

  @override
  void dispose() {
    _margin.dispose();
    super.dispose();
  }

  void _pick(bool depot) {
    final c = _contact;
    final rate = depot
        ? c?.effectiveDepotMargin ?? Contact.defaultDepotMargin
        : c?.stockMargin;
    setState(() {
      _depot = depot;
      _margin.text = rate == null ? '' : formatMargin(rate).replaceAll('%', '');
    });
  }

  double? get _rate {
    final t = _margin.text.replaceAll('%', '').replaceAll(',', '.').trim();
    return double.tryParse(t);
  }

  @override
  Widget build(BuildContext context) {
    final depot = _depot;
    return AlertDialog(
      title: Text(
        'Offer to ${_contact?.name ?? 'this shop'}',
        style: _titleStyle,
      ),
      content: SizedBox(
        width: formDialogWidth,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Choices<bool>(
                options: const [true, false],
                selected: depot,
                label: (d) => d ? 'Dépôt-vente' : 'Own stock',
                onSelected: _pick,
              ),
              if (depot != null) ...[
                const SizedBox(height: formLabelGap),
                Text(
                  depot
                      ? 'We place bikes in the shop; they pay us when one '
                            'sells.'
                      : 'They buy bikes for their own stock.',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
                const SizedBox(height: formGap),
                AppFormField(
                  controller: _margin,
                  label: 'Their margin %',
                  hint: depot ? '20' : 'E.g. 30',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (_) {
                    final m = _rate;
                    if (m == null) return 'Enter their margin';
                    if (m < 0 || m >= 100) return 'Between 0 and 99';
                    return null;
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      titlePadding: dialogTitlePadding,
      contentPadding: dialogContentPadding,
      actionsPadding: dialogActionsPadding,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: depot == null
              ? null
              : () {
                  if (!_formKey.currentState!.validate()) return;
                  widget.store.makeOffer(
                    widget.contactId,
                    depot: depot,
                    margin: _rate!,
                  );
                  Navigator.pop(context, depot);
                },
          child: Text(
            depot == false ? 'Continue to order' : 'Continue to bikes',
          ),
        ),
      ],
    );
  }
}
