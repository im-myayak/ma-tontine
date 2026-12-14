# Cahier des charges : Application Tontine (v1)

## 1. Principe
Tontine **hebdomadaire** fonctionnant en **épargne** : chaque membre cotise chaque semaine et son épargne s'accumule.

## 2. Paramètres configurables (par l'administrateur)
Rien n'est figé dans le code : tout se règle dans l'écran **Paramètres de la tontine**.

| Paramètre | Valeur de départ proposée | Modifiable |
|---|---|---|
| Nombre maximum de membres | 20 | Oui (ajout / retrait de membres) |
| Cotisation hebdomadaire | 50 000 GNF | Oui |
| Frais d'adhésion (une seule fois) | 20 000 GNF | Oui |
| Montant de la pénalité de retard | 10 000 GNF | Oui |
| Délai avant pénalité | 48 h après l'échéance | Oui |
| Jour d'échéance de la semaine | à définir | Oui |
| Devise | GNF | Oui |

Règle : une modification de montant s'applique **à partir de la semaine suivante** ; l'historique garde les montants de l'époque.

## 3. Rôles (accès « both »)
- **Administrateur** : configure la tontine, gère les membres, valide les paiements, applique ou annule les pénalités, édite les rapports.
- **Membre** : voit son solde, ses cotisations, ses pénalités, déclare un paiement Orange Money, reçoit des rappels.

## 4. Fonctions
1. **Membres** : inscription, adhésion payée ou non, statut actif/inactif, téléphone Orange Money.
2. **Cotisations** : une échéance par membre et par semaine, avec le statut *à payer*, *payé* ou *en retard*.
3. **Paiement Orange Money** : en v1, le membre paie puis saisit la référence de la transaction, et l'administrateur valide. En v2, l'API Orange Money (compte marchand) automatise ce paiement.
4. **Pénalités** : générées automatiquement quand une échéance n'est pas réglée dans le délai configuré.
5. **Épargne** : solde par membre = adhésion exclue + cotisations validées. Les règles de retrait sont **à définir**.
6. **Rapport d'activités** : par semaine, par mois ou pour toute la période. Il contient le total collecté, les adhésions, les pénalités, les retards et le solde par membre. Il est exportable en PDF ou partageable.
7. **Rappels** : notification avant l'échéance et à l'application d'une pénalité.

## 5. Technique proposée
- Application **Android** en **Flutter** (installée sur ce poste). L'iPhone sera possible plus tard.
- Données partagées entre administrateur et membres : **Firebase** (connexion par téléphone, base Firestore, notifications).

## 6. Questions ouvertes
- Règles de **retrait de l'épargne** : fin de cycle, date fixe ou à la demande.
- Jour et heure de l'échéance hebdomadaire.
- Les pénalités vont-elles dans la caisse commune ou dans l'épargne du membre ?
