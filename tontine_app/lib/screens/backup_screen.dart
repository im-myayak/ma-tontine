import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../store.dart';
import '../widgets.dart';

Future<String?> _askBackupText(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Coller la sauvegarde'),
      content: TextField(
        controller: controller,
        maxLines: 8,
        decoration: const InputDecoration(
          hintText: 'Collez ici le texte de la sauvegarde',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Annuler')),
        FilledButton(
            onPressed: () => Navigator.pop(c, controller.text),
            child: const Text('Continuer')),
      ],
    ),
  );
}

/// Les données ne sont que sur ce téléphone : il faut les sauvegarder
/// régulièrement (par exemple en les envoyant à soi-même sur WhatsApp).
class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Sauvegarde')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Toutes les données de la tontine sont enregistrées uniquement sur '
            "cet appareil (téléphone ou navigateur). S'il est perdu, réinitialisé "
            "ou si l'historique du navigateur est effacé, elles sont "
            'perdues.\n\n'
            'Faites une sauvegarde chaque semaine : copiez-la, puis collez-la '
            'dans un message WhatsApp ou un e-mail que vous vous envoyez à '
            'vous-même.',
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: store.exportJson()));
              if (context.mounted) {
                showMessage(context,
                    'Sauvegarde copiée : collez-la dans un message et envoyez-la-vous.');
              }
            },
            icon: const Icon(Icons.backup),
            label: const Text('Copier la sauvegarde'),
          ),
          const SizedBox(height: 32),
          const Text(
            'Restaurer : copiez le texte complet d\'une sauvegarde, appuyez '
            'ci-dessous et collez-le. Attention : les données actuelles seront '
            'remplacées.\n\n'
            'Astuce : c\'est aussi comme ça qu\'on transfère les données du '
            'téléphone vers le navigateur (ou l\'inverse).',
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              final text = (await _askBackupText(context))?.trim() ?? '';
              if (!context.mounted || text.isEmpty) return;
              final ok = await confirm(
                context,
                'Restaurer la sauvegarde ?',
                'Toutes les données actuelles seront remplacées par celles '
                    'de la sauvegarde copiée.',
                ok: 'Restaurer',
              );
              if (!ok) return;
              try {
                await store.importJson(text);
                if (context.mounted) showMessage(context, 'Sauvegarde restaurée.');
              } catch (_) {
                if (context.mounted) {
                  showMessage(context,
                      'Ce texte n\'est pas une sauvegarde valide. Rien n\'a été modifié.');
                }
              }
            },
            icon: const Icon(Icons.restore),
            label: const Text('Restaurer une sauvegarde'),
          ),
        ],
      ),
    );
  }
}
