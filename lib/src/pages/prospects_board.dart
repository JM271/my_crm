import 'package:flutter/material.dart';

import '../crm_store.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/forms.dart';
import '../widgets/interaction_dialog.dart';
import '../widgets/prospect_dialogs.dart';
import '../widgets/rows.dart';

/// Shops being approached, one column per stage (to approach, approached,
/// interested), with the next step on each card. Shops that said no are
/// listed underneath.
class ProspectsBoard extends StatelessWidget {
  const ProspectsBoard({super.key, required this.matches});

  /// Search filter: whether a shop matches what is typed in the top bar.
  final bool Function(Contact) matches;

  @override
  Widget build(BuildContext context) {
    final store = CrmScope.of(context);
    final shops = store.contacts.where(matches).toList();
    final declined = shops
        .where((c) => c.status == ContactStatus.notInterested)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = [
              for (final s in ContactStatus.prospectStages)
                _StageColumn(
                  status: s,
                  shops: shops.where((c) => c.status == s).toList(),
                ),
            ];
            if (constraints.maxWidth < 900) {
              return Column(
                children: [
                  for (final c in columns) ...[c, const SizedBox(height: 14)],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < columns.length; i++) ...[
                  if (i > 0) const SizedBox(width: 14),
                  Expanded(child: columns[i]),
                ],
              ],
            );
          },
        ),
        if (declined.isNotEmpty) ...[
          const SizedBox(height: 18),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                title: Text(
                  'Not interested (${declined.length})',
                  style: const TextStyle(
                    color: ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                children: [for (final c in declined) ProspectCard(contact: c)],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _StageColumn extends StatelessWidget {
  const _StageColumn({required this.status, required this.shops});

  final ContactStatus status;
  final List<Contact> shops;

  @override
  Widget build(BuildContext context) {
    final (_, color) = statusColors(status);
    return Panel(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                Icon(Icons.circle, size: 10, color: color),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    status.label,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Tag(
                  label: '${shops.length}',
                  background: canvas,
                  foreground: muted,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (shops.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              child: Text(
                'No shops here',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ),
          for (final c in shops) ProspectCard(contact: c),
        ],
      ),
    );
  }
}

/// One shop on the board: name, city, next step, and a menu to move it on.
class ProspectCard extends StatelessWidget {
  const ProspectCard({super.key, required this.contact});

  final Contact contact;

  @override
  Widget build(BuildContext context) {
    final store = CrmScope.of(context);
    final now = store.now();
    final c = contact;
    final next = store.nextStepFor(c.id);
    final declined = c.status == ContactStatus.notInterested;
    final overdue = next != null && next.due.isBefore(dateOnly(now));
    final (stepText, stepColor) = switch (next) {
      null when declined => (
        c.notInterestedReason?.label ?? 'Not interested',
        muted,
      ),
      null => ('No next step', critical),
      final t => (
        '${t.title} · ${formatDay(t.due, now)}',
        overdue ? danger : accent,
      ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: canvas,
        borderRadius: BorderRadius.circular(corner),
        child: InkWell(
          borderRadius: BorderRadius.circular(corner),
          onTap: () => openContact(context, c.id),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 2, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (c.city.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          c.city,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 11),
                        ),
                      ],
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            next == null
                                ? (declined
                                      ? Icons.block_rounded
                                      : Icons.error_outline_rounded)
                                : Icons.flag_outlined,
                            size: 14,
                            color: stepColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              stepText,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: stepColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                ProspectMenu(contact: c),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Actions for a shop being approached: log a contact, plan the next step,
/// move it to another stage, make an offer, mark it as not interested or
/// take it off the board.
class ProspectMenu extends StatelessWidget {
  const ProspectMenu({super.key, required this.contact});

  final Contact contact;

  @override
  Widget build(BuildContext context) {
    final store = CrmScope.read(context);
    final c = contact;
    return PopupMenuButton<String>(
      tooltip: 'Prospect actions',
      icon: const Icon(Icons.more_horiz_rounded, size: 20, color: muted),
      onSelected: (action) {
        switch (action) {
          case 'log':
            showLogInteraction(context, contactId: c.id);
          case 'step':
            showTaskForm(context, contactId: c.id);
          case 'offer':
            showOfferDialog(context, c.id);
          case 'no':
            showNotInterestedDialog(context, c.id);
          case 'open':
            openContact(context, c.id);
          default:
            final stage = ContactStatus.values.byName(action);
            store.setStatus(c.id, stage);
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'log', child: Text('Log call / visit')),
        const PopupMenuItem(value: 'step', child: Text('Plan next step')),
        const PopupMenuDivider(),
        for (final s in ContactStatus.prospectStages)
          if (s != c.status)
            PopupMenuItem(value: s.name, child: Text('Move to ${s.label}')),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'offer', child: Text('Make offer')),
        if (c.status != ContactStatus.notInterested)
          const PopupMenuItem(value: 'no', child: Text('Not interested')),
        PopupMenuItem(
          value: ContactStatus.onFile.name,
          child: const Text('Remove from prospects'),
        ),
        const PopupMenuItem(value: 'open', child: Text('Open')),
      ],
    );
  }
}
