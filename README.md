# Ma Tontine

Application de gestion d'une tontine hebdomadaire (épargne) pour l'administrateur :
membres, cotisations, adhésions, pénalités de retard, paiements Orange Money,
rapports d'activités (PDF / texte) et sauvegarde.

- Cahier des charges : [CAHIER_DES_CHARGES.md](CAHIER_DES_CHARGES.md)
- Code Flutter (Android + web) : [tontine_app/](tontine_app/)

## Version web (GitHub Pages)

Chaque `push` sur `main` compile et publie le site
(`.github/workflows/deploy-web.yml`) à l'adresse
`https://<compte>.github.io/<dépôt>/`.

Dans **Settings > Pages** du dépôt, la source doit être **GitHub Actions**.

### Installer sur l'écran d'accueil du téléphone
- **Android (Chrome)** : ouvrir le site > menu ⋮ > *Ajouter à l'écran d'accueil* / *Installer l'application*.
- **iPhone (Safari)** : ouvrir le site > bouton Partager > *Sur l'écran d'accueil*.

Les données restent **dans le navigateur de l'appareil** (rien n'est envoyé
sur Internet). Chaque appareil a ses propres données : utilisez
*Menu ⋮ > Sauvegarde* pour les copier d'un appareil à l'autre.

## Compiler en local

```bash
cd tontine_app
flutter test
flutter build apk --release          # Android
flutter build web --release --no-web-resources-cdn   # Web
```
