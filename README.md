# Alarme ESP32

Application Android Flutter pour piloter par SMS une centrale d'alarme ESP32 + SIM800L.

## Fonctionnalités prévues

- Communication SMS uniquement avec le numéro de la centrale ESP32.
- Commandes : ETAT, ACTIVER, DESACTIVER, SOLDE, R:<CODE>, HELP.
- Réception et affichage des alertes SMS de la centrale.
- Sélection SIM 1 / SIM 2 sur les téléphones double SIM.
- Verrouillage local par mot de passe, stockage sécurisé et biométrie.
- Historique des SMS et paramètres.
- Compilation APK et publication GitHub Release via GitHub Actions.

## Démarrage local

Installer Flutter stable et Android SDK, puis :

```bash
flutter create . --platforms=android --project-name alarm_system_app --org com.ouragini
flutter pub get
flutter run
```

> Le projet est en cours de mise en place. Les permissions SMS Android doivent être accordées explicitement sur le téléphone. L'application est destinée à un usage personnel / installation directe de l'APK.

## APK

Après le premier push sur `main`, GitHub Actions compile l'APK et publie une Release.
