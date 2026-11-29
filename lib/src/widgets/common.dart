import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    // A Material (not a decorated Container) so ink splashes of rows inside
    // the panel stay visible.
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: line),
      ),
      child: Container(width: double.infinity, padding: padding, child: child),
    );
  }
}

class PanelHeading extends StatelessWidget {
  const PanelHeading({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(color: muted, fontSize: 11),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// Big page title with subtitle and an optional action on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: const TextStyle(color: muted, fontSize: 13),
              ),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 12), action!],
      ],
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.add_rounded,
  });

  final String label;
  final VoidCallback onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 19),
      label: Text(label),
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      ),
    );
  }
}

class Tag extends StatelessWidget {
  const Tag({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

(Color, Color) statusColors(ContactStatus status) => switch (status) {
  ContactStatus.klant => (const Color(0xFFE8F1EB), const Color(0xFF397452)),
  ContactStatus.lead => (const Color(0xFFEEF0FA), const Color(0xFF5E6FA8)),
  ContactStatus.approached => (
    const Color(0xFFE6F2F4),
    const Color(0xFF3F7C88),
  ),
  ContactStatus.interested => (
    const Color(0xFFFBF3D9),
    const Color(0xFF8F6D12),
  ),
  ContactStatus.notInterested => (
    const Color(0xFFF0F0EE),
    const Color(0xFF7A7A74),
  ),
  ContactStatus.partner => (const Color(0xFFF3EDF5), const Color(0xFF8A5E99)),
  ContactStatus.depotVente => (
    const Color(0xFFF9EFE4),
    const Color(0xFFAE733B),
  ),
};

class StatusTag extends StatelessWidget {
  const StatusTag({
    super.key,
    required this.status,
    this.kind = ContactKind.dealer,
  });

  final ContactStatus status;
  final ContactKind kind;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = statusColors(status);
    return Tag(label: status.labelFor(kind), background: bg, foreground: fg);
  }
}

Color stageColor(DealStage stage) => switch (stage) {
  DealStage.nieuw => const Color(0xFF9EBD9C),
  DealStage.inGesprek => const Color(0xFF5D9274),
  DealStage.voorstel => const Color(0xFF3B7058),
  DealStage.gewonnen => forestDark,
  DealStage.verloren => const Color(0xFFC9B5AE),
};

class StageTag extends StatelessWidget {
  const StageTag({super.key, required this.stage});

  final DealStage stage;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (stage) {
      DealStage.gewonnen => (sage, forest),
      DealStage.verloren => (const Color(0xFFF6ECEA), danger),
      _ => (canvas, ink),
    };
    return Tag(label: stage.label, background: bg, foreground: fg);
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Column(
          children: [
            Icon(icon, size: 30, color: muted),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class AppFormField extends StatelessWidget {
  const AppFormField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.validator,
    this.keyboardType,
    this.maxLines = 1,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      autofocus: autofocus,
      decoration: inputDecoration(label, hint),
    );
  }
}

// ------------------------------------------------------------ entry forms

/// Space between the fields of an entry form.
const formGap = 20.0;

/// Space between fields side by side.
const formColumnGap = 16.0;

/// Space above a labelled group in a form, e.g. "How did you find them?".
const formSectionGap = 26.0;

/// Space between a group's label and its choices.
const formLabelGap = 10.0;

/// Width of a form dialog on a wide screen.
const formDialogWidth = 520.0;

/// Width of a dialog with only a field or two.
const compactDialogWidth = 460.0;

/// Padding of form dialogs: room around the title, fields and buttons.
const dialogTitlePadding = EdgeInsets.fromLTRB(28, 28, 28, 0);
const dialogContentPadding = EdgeInsets.fromLTRB(28, 22, 28, 8);
const dialogActionsPadding = EdgeInsets.fromLTRB(28, 16, 28, 24);

/// Top padding inside a form's scroll area: room for the first field's
/// floating label, which the scroll area would otherwise clip.
const formScrollPadding = EdgeInsets.only(top: 8);

InputDecoration inputDecoration(String label, [String? hint]) =>
    InputDecoration(
      labelText: label,
      hintText: hint,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      filled: true,
      fillColor: canvas,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(11),
        borderSide: const BorderSide(color: forest),
      ),
    );

Future<bool> confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
  String actionLabel = 'Delete',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: danger),
          onPressed: () => Navigator.pop(context, true),
          child: Text(actionLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
