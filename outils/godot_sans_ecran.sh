#!/bin/sh
# Lance Godot SANS FENÊTRE (--headless), pour les tests lancés par Claude via le MCP Godot :
# le MCP démarre Godot sans accès à l'écran, et sans ce lanceur Godot s'arrête aussitôt
# (« Unable to create DisplayServer »). Les tests n'ont pas besoin de fenêtre : ils écrivent
# « OK » ou « ÉCHEC » dans la console, que Claude lit.
#
# À mettre dans la configuration du MCP (claude_desktop_config.json) :
#   "GODOT_PATH": "/home/cioeri/Projets/nouveau-monde/outils/godot_sans_ecran.sh"
#
# Pour voir le jeu, la maquette 2.5D ou les effets d'image, lancer Godot normalement
# (l'éditeur, F5 / F6) : ce lanceur ne sert qu'aux tests.
exec /usr/bin/godot --headless "$@"
