import 'package:flutter/material.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  static const _steps = [
    (
      Icons.settings,
      '1. Régler la tontine',
      'Chaque tontine a un nom et un code unique. Choisissez le rythme '
          '(journalier, hebdomadaire, mensuel ou trimestriel), le montant d\'une '
          'main, les frais d\'adhésion, la pénalité et le délai de remise '
          '(2 jours après la collecte par défaut).\n'
          'Pendant un cycle, les montants changés s\'appliquent au cycle suivant.'
    ),
    (
      Icons.person_add,
      '2. Inscrire les membres',
      'Onglet Membres > Ajouter, dans l\'ordre de passage souhaité : l\'ordre '
          'd\'inscription donne l\'ordre de passage. Choisissez ½, 1, 1½ ou 2 '
          'mains. Les demi-mains sont associées deux par deux.'
    ),
    (
      Icons.badge,
      '3. Encaisser l\'adhésion',
      'Ouvrez la fiche du membre > « Encaisser l\'adhésion ».'
    ),
    (
      Icons.phone_android,
      '4. À chaque collecte : encaisser les cotisations',
      'Chacun cotise selon ses mains, par Orange Money ou en espèces. '
          'Touchez son nom dans Accueil et recopiez la référence du SMS.'
    ),
    (
      Icons.gavel,
      '5. Pénalités automatiques',
      'Si la cotisation n\'est pas complète après l\'échéance + le délai, '
          'l\'application compte une pénalité. Dans la fiche du membre, vous '
          'pouvez l\'encaisser ou l\'annuler (cas exceptionnel).'
    ),
    (
      Icons.payments,
      '6. Remettre la cagnotte',
      'Quand tout le monde a payé, la remise est prête (Accueil > Remises '
          'prêtes). On attend que la collecte soit complète. Le tour remis '
          'devient grisé dans l\'onglet Ordre et ne peut plus bouger. '
          'Les adhésions et pénalités vont à la caisse de l\'administrateur.'
    ),
    (
      Icons.summarize,
      '7. Rapport d\'activités',
      'Onglet Rapports : choisissez la période, puis partagez le rapport en '
          'PDF ou copiez le texte pour le groupe WhatsApp.'
    ),
    (
      Icons.backup,
      '8. Sauvegarder',
      'Les données sont uniquement sur cet appareil. Chaque semaine : '
          'menu ⋮ > Sauvegarde > Copier, puis envoyez-vous le texte.'
    ),
    (
      Icons.edit_note,
      'Corriger une erreur',
      'Dans la fiche du membre, faites un appui long sur un paiement pour '
          'le supprimer, puis ressaisissez-le.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mode d\'emploi')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          for (final (icon, title, text) in _steps)
            Card(
              child: ListTile(
                leading: Icon(icon),
                title: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(text),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
