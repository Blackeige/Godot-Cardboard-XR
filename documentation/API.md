# API GDScript : autoload `Cardboard`

| Membre | Rôle |
| --- | --- |
| `initialize() -> bool` | Charge la bibliothèque et le SDK |
| `enter_vr() -> bool` | Passe en stéréo (coroutine : `await` possible) |
| `exit_vr()` | Revient à l'affichage normal |
| `is_vr_active() -> bool` | |
| `recenter(full_reset = false)` | Recentre le cap ; `true` réinitialise le filtre des capteurs |
| `get_head_orientation() -> Quaternion` | |
| `get_camera() -> XRCamera3D` | Pour les lancers de rayon |
| `scan_viewer_qr()` | Scan du QR code du casque |
| `set_viewer_url(url)` | Enregistre le profil depuis son adresse (réseau ; bloque brièvement l'image) |
| `get_viewer_info()`, `get_stats()` | Diagnostic |
| `origin_target: Node3D` | Position du joueur |
| `render_scale` | Résolution par œil, 0,3 à 1,5 (défaut 0,8) |
| `distortion_enabled` | Correction des lentilles |
| `show_ui`, `close_exits_vr` | Boutons fermer et réglages, ligne centrale |

Signaux : `initialized(success)`, `vr_entered`, `vr_exited`, `orientation_changed(q)`, `tracking_lost`, `tracking_recovered`, `trigger_pressed`, `trigger_held` (au relâchement après 3 s), `viewer_changed`, `close_pressed`, `error(message)`.

Limites : pas de correction chromatique (absente du SDK) ; un seul profil de casque mémorisé par le SDK ; le multiview OpenGL est obligatoire.
