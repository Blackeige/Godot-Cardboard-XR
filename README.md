# Godot-Cardboard-XR

Plugin Google Cardboard pour **Godot 4.7.2**, Android arm64, moteur de rendu **Compatibility** (OpenGL ES 3), avec le SDK Cardboard natif.

> **État : version 0.2.0 (panneau éditeur « Cardboard XR », voir [son mode d'emploi](documentation/PANNEAU_EDITEUR.md)). Démarrage de la 0.1.0 validé sur Redmi 9T, fonctions VR pas encore validées.** Voir [le rapport de tests](documentation/RAPPORT_TESTS.md).

- [Installation et APK de démonstration](documentation/INSTALLATION.md)
- [API GDScript](documentation/API.md)
- [Rapport de compilation](documentation/RAPPORT_COMPILATION.md)
- [Rapport de tests](documentation/RAPPORT_TESTS.md)

| Dossier | Contenu |
| --- | --- |
| `addons/cardboard/` | Le plugin Godot à copier dans un projet (les binaires sont produits par GitHub Actions) |
| `src/` | Extension C++ (interface XR, OpenGL, JNI) |
| `android/plugin/` | Partie Java (AAR) |
| `android/native/` | CMake et copie non modifiée des fichiers utiles du SDK Cardboard |
| `demo/` | Projet Godot de test pour le téléphone |
| `tests/host/` | Test du rendu sur PC |

Licences : voir [LICENSE](LICENSE) (Apache 2.0) et [THIRD_PARTY.md](THIRD_PARTY.md). Aucun fichier sous licence Unity n'est inclus.
