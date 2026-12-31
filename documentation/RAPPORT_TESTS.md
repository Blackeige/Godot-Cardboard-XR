# Rapport de tests (31/12/2026)

## Effectués sur PC (Godot 4.7.2, OpenGL ES logiciel, sans téléphone)

`tests/host/run.sh` : 24 contrôles sur 24 réussis, avec le vrai `cardboard.gd`, le vrai C++ et le vrai code de distorsion du SDK. Les parties Android (plugin Java, profil du casque, capteurs) sont remplacées par des substituts.

- Entrée et sortie de VR, deux fois de suite.
- Deux yeux, repères dans le bon sens, avec et sans distorsion, et à `render_scale` 0,5.
- Aucune image en échec ; état 3D du projet restauré.
- Signaux : bouton (appui et maintien), perte et reprise du suivi (simulées), bouton fermer.

La démo se lance sur PC sans erreur de script (menu seulement). L'APK compile et son contenu est vérifié, Sur téléphone, seul le démarrage a été validé à ce jour (voir ci-dessous).

## Sur le Redmi 9T

Le 31/12/2026, l'utilisateur a installé l'APK de démonstration sur son Redmi 9T et rapporte que l'application démarre et fonctionne correctement. Le **démarrage est validé**. Les fonctions VR (tests 2 à 12) restent à essayer une par une.

| Test | Réussi si | Résultat |
| --- | --- | --- |
| 1. Démarrage | Lancement sans plantage | **Réussi** (31/12/2026, rapporté par l'utilisateur) |
| 2. Deux yeux | Rouge en haut, vert en bas, bleu à gauche, jaune à droite | |
| 3. Multiview | Aucun message d'erreur sous le compteur | |
| 4. Cadence | 60 images/s pendant 10 min | |
| 5. Coût | Comparer avec et sans distorsion (appui court) | |
| 6. Optique | Grille droite à travers les lentilles | |
| 7. Suivi de tête | Tourner à droite montre « DROITE », lever la tête montre « HAUT » ; dérive sur 5 min | |
| 8. Recentrage | Appui de 3 s puis relâcher : la vue revient, horizon droit | |
| 9. Interruptions | Accueil, verrouillage, appel : retour sans écran noir | |
| 10. QR code | Scan, profil conservé après redémarrage | |
| 11. Bouton | Le bouton du casque agit | |
| 12. Chauffe | Cadence après 30 min | |

La démo écrit un journal `cardboard_test_*.csv` dans Téléchargements (sinon dans les données de l'application ; le chemin est affiché sur le menu). Envoyez-le avec vos observations.

## Vérifications sur les serveurs GitHub avant la préversion

| Vérification | Résultat |
| --- | --- |
| Installation de l'APK sur Android 11 émulé (x86_64, traduction ARM64) | Réussie |
| Lancement dans ce même émulateur | **Échec** : `SIGILL` dans `libndk_translation` |
| Témoin : application Godot sans le plugin | Même échec |
| Témoin : projet neuf avec le plugin | Même échec |
| Archive du plugin dans un projet neuf, export debug et release | Réussi |

L'émulateur ne permet donc de valider aucun comportement à l'exécution. Le plantage au lancement ne s'est pas reproduit sur le Redmi 9T.

## Version 0.2.0 : panneau éditeur

| Vérification (sur PC) | Résultat |
| --- | --- |
| `tests/editor/run.sh` : panneau piloté dans un éditeur Godot 4.7.2 (liste, application, annuler/rétablir, activation, création de caméra, réglages) | 21 contrôles réussis |
| `tests/host/run.sh` : rendu stéréo, y compris via `CardboardRig` (Android simulé) | Tous réussis |

Rien de la 0.2.0 n'a été essayé sur téléphone. La liaison en direct entre le panneau et l'application (débogage à distance) n'a pas été essayée.
