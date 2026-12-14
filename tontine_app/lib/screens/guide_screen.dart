import 'package:flutter/material.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  static const _steps = [
    (
      Icons.settings,
      '1. Régler la tontine',
      'Chaque tontine a un nom et un code unique. Choisissez le rythme : '
          'journalier, hebdomadaire, mensuel ou trimestriel, puis le montant, '
          'les frais d\'adhésion, la pénalité et le délai avant pénalité.\n'
          'Tout reste modifiable (menu ⋮ > Paramètres). Un changement de '
          'cotisation ou de pénalité s\'applique à partir de la période suivante.'
    ),
    (
      Icons.person_add,
      '2. Inscrire les membres',
      'Onglet Membres > Ajouter. Indiquez le nom, le numéro Orange Money et '
          'l\'échéance à partir de laquelle la personne cotise.'
    ),
    (
      Icons.badge,
      '3. Encaisser l\'adhésion',
      'Ouvrez la fiche du membre > « Encaisser l\'adhésion ».'
    ),
    (
      Icons.phone_android,
      '4. À chaque échéance : encaisser les cotisations',
      'Le membre envoie sa cotisation par Orange Money au numéro de '
          'l\'administrateur. À la réception du SMS de confirmation, '
          'touchez son nom dans Accueil (ou Échéances) et recopiez la '
          'référence de la transaction. Les paiements en espèces sont aussi '
          'possibles.'
    ),
    (
      Icons.gavel,
      '5. Pénalités automatiques',
      'Si la cotisation n\'est pas complète après l\'échéance + le délai, '
          'l\'application compte une pénalité. Dans la fiche du membre, vous '
          'pouvez l\'encaisser ou l\'annuler (cas exceptionnel).'
    ),
    (
      Icons.savings,
      '6. Épargne et retraits',
      'Les cotisations forment l\'épargne de chaque membre. Les adhésions et '
          'pénalités vont dans la caisse commune. Pour rendre de l\'argent, '
          'enregistrez un « Retrait d\'épargne » dans la fiche du membre.'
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
