# Rapport de compilation (31/12/2026)

Compilation par GitHub Actions (`.github/workflows/build.yml`), exécution [52939090794](https://github.com/Blackeige/Godot-Cardboard-XR/actions/runs/52939090794) : réussie.

| Élément | État |
| --- | --- |
| `libgodot_cardboard.so` arm64-v8a, debug et release (NDK 29.0.14206865) | Compilée |
| `godot-cardboard-debug.aar` et `-release.aar` (plugin Java et classes du SDK) | Compilés |
| APK de démonstration (export Godot 4.7.2, Gradle, debug) | Exporté |
| Contenu de l'APK : bibliothèque, extension enregistrée, classes Java, manifeste, points d'entrée natifs | Vérifié automatiquement |
| Test du rendu sur PC (`tests/host`) | Réussi |

Messages sans conséquence dans le journal d'export : « No GDExtension library found for current OS » (pas de bibliothèque pour l'éditeur Linux) et « No project icon specified ».

La démo est un APK de débogage, signé avec une clé de test nouvelle à chaque compilation.
