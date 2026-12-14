import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tontine.dart';

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.color,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: color ?? theme.colorScheme.primary),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(label,
                    style: theme.textTheme.labelMedium,
                    overflow: TextOverflow.ellipsis),
              ),
            ]),
            const SizedBox(height: 6),
            Text(value,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}

/// Deux cartes côte à côte.
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final c in children) Expanded(child: c)],
      );
}

Color statusColor(WeekStatus s) => switch (s) {
      WeekStatus.paye => Colors.green.shade700,
      WeekStatus.payeEnRetard => Colors.orange.shade800,
      WeekStatus.partiel => Colors.blue.shade700,
      WeekStatus.aPayer => Colors.grey.shade700,
      WeekStatus.enRetard => Colors.red.shade700,
      WeekStatus.nonConcerne => Colors.grey,
    };

class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final WeekStatus status;

  @override
  Widget build(BuildContext context) {
    final c = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status.label,
          style: TextStyle(color: c, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium),
      );
}

/// Champ de saisie d'un montant entier.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.label,
    this.suffix = 'GNF',
    this.allowZero = false,
    this.helper,
  });

  final TextEditingController controller;
  final String label;
  final String suffix;
  final bool allowZero;
  final String? helper;

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: label,
          suffixText: suffix,
          helperText: helper,
          border: const OutlineInputBorder(),
        ),
        validator: (v) {
          final n = int.tryParse(v ?? '');
          if (n == null) return 'Montant obligatoire';
          if (!allowZero && n <= 0) return 'Le montant doit être supérieur à 0';
          return null;
        },
      );
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(BuildContext context, String title, String message,
    {String ok = 'Confirmer'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}
