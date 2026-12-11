# Configuration Android

Le workflow CI génère le dossier Android avec `flutter create`, puis exécute :

```bash
python3 tool/configure_android.py
```

Le script installe le pont Kotlin pour l'envoi SMS, la liste des SIM actives et la réception des SMS.

Important :
- Android demande explicitement les permissions SMS et téléphone.
- L'envoi par SIM sélectionnée dépend du support dual-SIM du fabricant.
- Les SMS reçus sont transmis à l'application lorsque son flux d'événements est actif. La persistance et les notifications en arrière-plan restent à compléter.
- Tester sur un vrai téléphone Android avec une SIM de test avant toute utilisation réelle.
