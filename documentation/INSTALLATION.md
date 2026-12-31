# Installation

## Obtenir l'APK de démonstration (Redmi 9T)

1. Sur GitHub, onglet **Actions**, ouvrez la dernière exécution « build » réussie.
2. En bas de page, téléchargez l'artefact **godot-cardboard** (il faut être connecté à GitHub).
3. Décompressez-le et installez `cardboard-demo.apk` sur le téléphone (autorisez l'installation depuis cette source).

Chaque compilation signe l'APK avec une nouvelle clé de test : désinstallez l'ancienne version avant d'installer la nouvelle.

## Ajouter le plugin à votre projet

1. Téléchargez `godot-cardboard-addon.zip` depuis la page Releases du dépôt et décompressez-le à la racine de votre projet (cela crée `addons/cardboard/`).
2. Projet > Paramètres > Extensions : activez **Godot Cardboard XR** (crée l'autoload `Cardboard`).
3. Paramètres du projet :
   - Rendu : **Compatibility** ;
   - XR > Shaders > **Enabled** ;
   - Rendu > Textures > **Import ETC2 ASTC** ;
   - Affichage > Fenêtre > Orientation : **Landscape**.
4. Projet > Installer le modèle de compilation Android.
5. Export Android : **Use Gradle Build**, Min SDK **26**, architecture **arm64-v8a** seule, **Immersive Mode**.
6. Dans votre jeu :

```gdscript
func _ready() -> void:
    Cardboard.origin_target = $Player
    Cardboard.enter_vr()
```

La bibliothèque native n'existe que pour Android arm64. Sur PC, l'éditeur affiche une erreur « No GDExtension library found » : elle n'empêche pas l'export.

## Compiler soi-même

Le fichier `.github/workflows/build.yml` contient toutes les commandes : NDK 29.0.14206865, JDK 17, Gradle 8.11.1, CMake, Godot 4.7.2.
