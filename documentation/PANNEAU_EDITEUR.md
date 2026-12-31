# Le panneau « Cardboard XR »

Version 0.2.0. Testé dans l'éditeur Godot 4.7.2 sur PC. **Pas encore testé sur téléphone.**

## Démarrer

1. Sauvegardez votre projet (copie ou commit).
2. Décompressez `godot-cardboard-addon.zip` à la racine du projet.
3. Projet > Paramètres du projet > Extensions : activez **Godot Cardboard XR**.
4. Le panneau **Cardboard XR** apparaît à droite. Ouvrez votre scène.

## Configurer une caméra

1. Choisissez la caméra dans la liste (↻ actualise la liste).
2. Cliquez sur **Configurer ma scène**. Les changements prévus sont affichés avant d'être appliqués.
3. Enregistrez la scène, puis redémarrez l'éditeur si le panneau le propose.

**Appliquer à cette caméra** ne change que la scène, pas les réglages du projet. S'il n'y a aucune caméra, **Configurer ma scène** en crée une à 1,6 m.

## Ce que le plugin fait à votre scène

Il ajoute un nœud `CardboardRig` sous la caméra choisie, et rien d'autre. Votre caméra et vos scripts ne sont pas modifiés ; l'ajout s'annule avec Ctrl+Z.

Une `Camera3D` ne devient pas une `XRCamera3D` : au lancement, le plugin crée sa propre `XROrigin3D` + `XRCamera3D` à l'emplacement de votre caméra, avec ses plans near/far, son masque de calques et son environnement. Vos scripts continuent de déplacer votre caméra.

Une caméra placée dans une sous-scène instanciée n'apparaît pas dans la liste : ouvrez la sous-scène.

## Réglages du nœud CardboardRig (inspecteur)

| Propriété | Effet |
| --- | --- |
| `enabled` | Démarrer la VR au lancement sur Android (boutons Activer / Désactiver) |
| `render_scale` | Résolution par œil |
| `distortion` | Correction des lentilles |
| `keep_camera_tilt` | Reprendre aussi l'inclinaison de la caméra (désactivé : horizon droit) |
| `recenter_on_long_press` | Recentrer en maintenant le bouton du casque 3 s |

## Activer, désactiver, recentrer

Activer et désactiver modifient la scène (à enregistrer). Si l'application a été lancée sur le téléphone depuis l'éditeur avec le débogage à distance, la demande lui est aussi envoyée. **Recentrer** n'agit que dans ce cas ; sinon, maintenez le bouton du casque 3 secondes. Cette liaison en direct n'a pas encore été essayée.

## Exporter vers Android

Le panneau signale ce qui manque. Il ne peut pas installer le modèle Android : menu **Projet > Install Android Build Template**. Il ne crée un préréglage d'export que si le projet n'en a aucun ; il ne modifie jamais un préréglage existant. Voir [INSTALLATION.md](INSTALLATION.md).

## Limites

- L'interface 2D du jeu (CanvasLayer) n'est pas visible en VR.
- Une seule caméra configurée par scène.
- La VR ne se prévisualise pas dans l'éditeur.

## Projet de démonstration

`demo-camera/` dans le dépôt (APK `cardboard-camera-demo.apk`) : une scène ordinaire avec une `Camera3D` configurée par ce nœud. Copiez `addons/cardboard` dans `demo-camera/addons/` pour l'ouvrir.
