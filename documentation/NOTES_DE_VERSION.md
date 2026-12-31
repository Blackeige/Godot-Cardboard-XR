> [!WARNING]
> **Cette version n'a jamais été testée sur un Redmi 9T, ni sur aucun autre téléphone.**
> C'est une préversion d'essai. Elle n'est ni stable ni validée : elle peut planter, afficher un écran noir ou un suivi de tête faux.
> Ne l'utilisez pas pour marcher avec le casque sur les yeux, et arrêtez au moindre inconfort.

## Fichiers

| Fichier | Contenu |
| --- | --- |
| `cardboard-demo.apk` | Application de test (Android 8.0 ou plus, arm64, signature de débogage) |
| `godot-cardboard-addon.zip` | Plugin à décompresser à la racine d'un projet Godot 4.7.2 |

## Installer l'APK

1. Téléchargez `cardboard-demo.apk` depuis le téléphone.
2. Ouvrez-le et autorisez l'installation depuis votre navigateur ou gestionnaire de fichiers.
3. Android ou Play Protect peut avertir que l'application vient d'une source inconnue : c'est un APK de débogage.
4. Si une ancienne version est installée, désinstallez-la d'abord (la clé de signature change à chaque compilation).

## Installer le plugin

1. Décompressez `godot-cardboard-addon.zip` à la racine du projet (cela crée `addons/cardboard/`).
2. Projet > Paramètres > Extensions : activez **Godot Cardboard XR**.
3. Réglages : rendu **Compatibility**, **XR > Shaders > Enabled**, **Import ETC2 ASTC**, orientation **Landscape**.
4. Projet > Installer le modèle de compilation Android.
5. Export Android : **Use Gradle Build**, Min SDK **26**, **arm64-v8a** seule, **Immersive Mode**.

Détails : `addons/cardboard/documentation/INSTALLATION.md` et `API.md`.

## Ce qui a été vérifié

- Sur PC : rendu des deux yeux, distorsion du SDK, entrée et sortie de VR, signaux (parties Android remplacées par des substituts).
- Sur les serveurs GitHub : compilation, contenu et signature de l'APK, export debug et release d'un projet neuf avec le plugin, installation sur un Android 11 émulé (x86_64 avec traduction ARM64).

## Ce qui n'a PAS été vérifié

Sur un vrai téléphone : lancement, affichage, correction optique, suivi de tête, recentrage, bouton du casque, QR code, interruptions, fluidité, chauffe.

## Limites connues

- Android **arm64** uniquement, rendu **Compatibility** uniquement.
- Le GPU doit gérer le multiview OpenGL (`OVR_multiview`) ; aucune solution de secours n'est codée.
- Modèle de fil de rendu « Separate » non pris en charge.
- Pas de correction chromatique (absente du SDK Cardboard).
- Un seul profil de casque mémorisé ; l'enregistrement par adresse bloque brièvement l'image.
- Le scan QR dépend de Play Services Vision, une bibliothèque obsolète.
- Le recentrage et la détection de perte du capteur sont des ajouts du plugin, à valider.
- Dans l'éditeur sur PC, un message « No GDExtension library found » apparaît ; l'export fonctionne.
