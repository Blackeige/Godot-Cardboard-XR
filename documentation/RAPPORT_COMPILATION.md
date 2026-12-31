# Rapport de compilation (31/12/2026)

| Élément | État |
| --- | --- |
| Extension C++ avec le code de distorsion du SDK, version PC x86_64 | Compilée |
| Sources Android (SDK + plugin), contrôle de syntaxe avec g++ | 27 fichiers sur 28 ; `jni_utils.cc` échoue avec le `jni.h` du JDK, dont la signature diffère de celle du NDK |
| `TrackingMonitor.java` (android.jar API 23) | Compilé |
| `GodotCardboardPlugin.java` | Compilé avec des substituts de Godot et sans le bloc « encoche » (API 28) |
| Classes Java du SDK | **Non compilées** |
| Bibliothèque arm64, AAR, APK | **Non compilés** : en attente de la première exécution GitHub Actions |

Le serveur de développement ne peut pas télécharger le NDK ni les dépendances Android.
