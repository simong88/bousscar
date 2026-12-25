# Bousscar

Une boussole pour Android et iPhone, avec une chasse au trésor.

- **Boussole** : cap, points cardinaux, nord magnétique ou géographique, coordonnées. Fonctionne sans réseau ni GPS.
- **Chasse au trésor** : on cache un trésor sur la carte, on passe le téléphone, et la boussole indique la direction. Pendant la chasse, le trésor n'apparaît plus sur la carte.

## Règles de la chasse

1. **Cacher** : onglet Carte, amener l'épingle sur la cachette, puis « Cacher le trésor ici ».
2. **Lancer** : choisir si le chercheur voit la distance ou seulement la direction, puis lui passer le téléphone.
3. **Trouver** : le trésor est trouvé à moins de 10 m, ou jusqu'à 25 m si le GPS est imprécis. À moins de 50 m, le chercheur peut aussi appuyer sur « Je l'ai trouvé ! ».

Une chasse lancée à côté du trésor n'est pas gagnée aussitôt : il faut d'abord s'en éloigner.

## Structure

```
lib/core/              Calculs et règles du jeu, sans interface ni capteur
lib/services/          Boussole, GPS et sauvegarde, derrière des interfaces
lib/app_controller.dart  Relie les capteurs, la chasse et l'interface
lib/ui/                Écrans
```

La boussole mesure le nord magnétique, alors que la carte utilise le nord géographique. L'écart est calculé avec le modèle WMM-2025, valable jusqu'à fin 2029.

## Lancer le projet

Flutter 3.47.7, comme dans la CI.

```bash
flutter pub get
flutter run            # téléphone branché en USB
flutter test
flutter analyze
```

## Tester sur un téléphone

- **Android** : l'APK est fabriqué sur demande. Sur GitHub : Actions, « APK Android », « Run workflow », puis télécharger « bousscar-apk » une fois l'exécution terminée. L'APK est signé avec une clé de test qui change à chaque fois : désinstaller l'ancienne version avant d'installer la nouvelle.
- **iPhone** : il faut un Mac avec Xcode.
- **Web** (pour les tests, avec Chrome) : <https://simong88.github.io/bousscar/>, mis à jour à chaque push.

## Avant une publication

- [ ] Icône de l'application (c'est encore celle de Flutter)
- [ ] Identifiant `dev.bousscar.bousscar` : définitif une fois publié
- [ ] Clé de signature Android et compte développeur Apple
- [ ] Fournisseur de cartes : les serveurs publics d'OpenStreetMap conviennent aux essais, pas à une application très diffusée ([conditions](https://operations.osmfoundation.org/policies/tiles/))
