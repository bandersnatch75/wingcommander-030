#!/usr/bin/env python3
# Inventaire d'une copie du jeu (dossier "game" de GOG) : nom, taille, md5 de chaque fichier
# utile au jeu (executables, GAMEDAT ; pas les PDF ni la configuration de DOSBox).
# Le manifeste (des noms et des empreintes, aucune donnee du jeu) est versionne : il sert a
# reconnaitre une version connue du jeu fournie par le joueur.
# Usage : manifeste.py DOSSIER_GAME [sortie.txt]
import hashlib, sys
from pathlib import Path

IGNORES = {".pdf", ".conf"}

def fichiers(racine):
    for p in sorted(racine.rglob("*")):
        if p.is_file() and p.suffix.lower() not in IGNORES and not p.name.startswith("."):
            yield p

def main():
    racine = Path(sys.argv[1])
    lignes = []
    for p in fichiers(racine):
        d = p.read_bytes()
        nom = p.relative_to(racine).as_posix().upper()
        lignes.append(f"{nom:24s} {len(d):8d} {hashlib.md5(d).hexdigest()}")
    texte = "\n".join(lignes) + "\n"
    if len(sys.argv) > 2:
        Path(sys.argv[2]).write_text(texte)
    else:
        sys.stdout.write(texte)
    total = sum(int(l.split()[1]) for l in lignes)
    print(f"{len(lignes)} fichiers, {total} octets", file=sys.stderr)

if __name__ == "__main__":
    main()
