"""Fabrique les sons et les musiques du jeu : assets/sons/*.wav et assets/musique/*.ogg

Tout est SYNTHÉTISÉ ici, à partir de formes d'onde simples, comme sur les ordinateurs
des années 90 (carrés, triangles, bruit) : aucun fichier extérieur, aucun droit d'auteur.
Les musiques sont des compositions originales.

Lancer :  python3 outils/generer_sons.py   (nécessite numpy ; ffmpeg pour les .ogg)
"""
import math, os
import subprocess
import wave

import numpy as np

ICI = os.path.dirname(os.path.abspath(__file__))
SONS = os.path.join(ICI, "..", "assets", "sons")
MUSIQUE = os.path.join(ICI, "..", "assets", "musique")
TAUX = 22050                       # échantillons par seconde
rng = np.random.default_rng(1492)


# ------------------------------------------------------------------ briques de base

def temps(duree):
    return np.arange(int(duree * TAUX)) / TAUX


def freq(note):
    """« A4 », « C#5 », « Bb3 » → fréquence en hertz (la 440 Hz)."""
    noms = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    n = noms[note[0]]
    reste = note[1:]
    if reste.startswith("#"):
        n += 1
        reste = reste[1:]
    elif reste.startswith("b"):
        n -= 1
        reste = reste[1:]
    octave = int(reste)
    return 440.0 * 2 ** ((n + 12 * (octave - 4)) / 12)


def carre(f, duree, rapport=0.5):
    t = temps(duree)
    return np.where((t * f) % 1.0 < rapport, 1.0, -1.0)


def triangle(f, duree):
    t = temps(duree)
    return 2 * np.abs(2 * ((t * f) % 1.0) - 1) - 1


def sinus(f, duree):
    return np.sin(2 * np.pi * f * temps(duree))


def bruit(duree):
    return rng.uniform(-1, 1, int(duree * TAUX))


def enveloppe(son, attaque=0.005, declin=0.1, maintien=0.6, relache=0.1):
    """Enveloppe ADSR : montée, chute, palier, extinction (en secondes / niveau)."""
    n = len(son)
    env = np.ones(n) * maintien
    a, d, r = int(attaque * TAUX), int(declin * TAUX), int(relache * TAUX)
    a = min(a, n)
    env[:a] = np.linspace(0, 1, a, endpoint=False)
    d = min(d, n - a)
    env[a:a + d] = np.linspace(1, maintien, d, endpoint=False)
    r = min(r, n)
    if r > 0:
        env[n - r:] *= np.linspace(1, 0, r)
    return son * env


def decroissance(son, vitesse):
    """Extinction exponentielle (percussions, cloches)."""
    return son * np.exp(-vitesse * np.arange(len(son)) / TAUX)


def passe_bas(son, force=0.2):
    """Filtre très simple qui adoucit les aigus (moyenne glissante)."""
    sortie = np.zeros_like(son)
    y = 0.0
    for i, x in enumerate(son):
        y += force * (x - y)
        sortie[i] = y
    return sortie


def mixer(*pistes):
    n = max(len(p) for p in pistes)
    total = np.zeros(n)
    for p in pistes:
        total[:len(p)] += p
    return total


def suite(*morceaux):
    return np.concatenate(morceaux)


def silence(duree):
    return np.zeros(int(duree * TAUX))


def normaliser(son, niveau=0.8):
    m = np.max(np.abs(son))
    return son if m == 0 else son / m * niveau


def ecrire_wav(chemin, son):
    donnees = (np.clip(son, -1, 1) * 32767).astype(np.int16)
    with wave.open(chemin, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(TAUX)
        f.writeframes(donnees.tobytes())


# ------------------------------------------------------------------ bruitages

def son_clic():
    return enveloppe(carre(1200, 0.03, 0.25), 0.001, 0.02, 0.0, 0.005) * 0.5


def son_pas():
    # Deux pas étouffés dans l'herbe.
    p = passe_bas(decroissance(bruit(0.07), 50), 0.15)
    return suite(p, silence(0.07), p * 0.8)


def son_vague():
    # Le clapotis d'une coque qui fend l'eau : un souffle qui monte et retombe.
    b = passe_bas(bruit(0.45), 0.06)
    env = np.sin(np.linspace(0, np.pi, len(b))) ** 2
    return b * env * 2.5


def son_mousquets():
    # Une salve : plusieurs détonations sèches, un peu décalées.
    salve = silence(0.6)
    for i, retard in enumerate([0.0, 0.05, 0.09, 0.16]):
        coup = decroissance(bruit(0.4), 18) + decroissance(sinus(90, 0.4), 25) * 0.6
        debut = int(retard * TAUX)
        salve[debut:debut + len(coup)] += coup * (1.0 - 0.15 * i)
    return passe_bas(salve, 0.35)


def son_canon():
    grave = decroissance(sinus(55, 1.0) + sinus(42, 1.0) * 0.7, 4)
    souffle = passe_bas(decroissance(bruit(1.0), 6), 0.08) * 2.0
    return mixer(grave, souffle)


def son_cloche():
    # Une cloche d'église : des harmoniques « inharmoniques », longue résonance.
    f = 392.0
    total = silence(2.2)
    for rapport, volume in [(1.0, 1.0), (2.0, 0.6), (2.4, 0.4), (3.0, 0.25), (4.2, 0.2), (0.5, 0.5)]:
        total += decroissance(sinus(f * rapport, 2.2), 2.2 + rapport) * volume
    return total


def son_or():
    # Des pièces qui tintent : petites notes aiguës rapides.
    notes = ["E6", "B6", "G#6", "E7"]
    return suite(*[enveloppe(carre(freq(n), 0.06, 0.25), 0.001, 0.04, 0.2, 0.02) for n in notes],
                 decroissance(sinus(freq("E7"), 0.3), 12))


def son_marteau():
    coup = decroissance(bruit(0.12), 40) * 0.6 + decroissance(sinus(700, 0.12), 45)
    return suite(coup, silence(0.12), coup * 0.9, silence(0.12), coup)


def son_tambour():
    # Roulement de tambour militaire puis un coup.
    roulement = silence(0.9)
    for i in range(18):
        coup = decroissance(bruit(0.08), 60) * (0.4 + i / 30)
        d = int(i * 0.045 * TAUX)
        roulement[d:d + len(coup)] += coup
    final = decroissance(sinus(80, 0.5), 8) + decroissance(bruit(0.5), 15) * 0.6
    return suite(roulement, final)


def son_tour():
    # Fin du tour : deux notes douces, comme un carillon d'horloge.
    return suite(enveloppe(triangle(freq("G4"), 0.25), 0.005, 0.2, 0.3, 0.05),
                 enveloppe(triangle(freq("C5"), 0.5), 0.005, 0.3, 0.2, 0.2)) * 0.8


def son_decouverte():
    # Arpège montant, joyeux.
    notes = ["C5", "E5", "G5", "C6"]
    return suite(*[enveloppe(carre(freq(n), 0.1, 0.25), 0.002, 0.05, 0.5, 0.03) for n in notes],
                 enveloppe(carre(freq("E6"), 0.4, 0.25), 0.002, 0.1, 0.4, 0.3))


def son_alerte():
    # Deux notes graves et inquiètes.
    return suite(enveloppe(carre(freq("D3"), 0.25, 0.5), 0.005, 0.1, 0.6, 0.05),
                 enveloppe(carre(freq("C#3"), 0.5, 0.5), 0.005, 0.1, 0.6, 0.3)) * 0.5


def son_fanfare():
    notes = [("C5", 0.15), ("C5", 0.15), ("C5", 0.15), ("G5", 0.45), ("E5", 0.15), ("G5", 0.15), ("C6", 0.8)]
    trompette = suite(*[enveloppe(carre(freq(n), d, 0.3) * 0.7 + carre(freq(n) * 1.003, d, 0.5) * 0.3,
                                  0.01, 0.05, 0.7, 0.04) for n, d in notes])
    basse = suite(*[enveloppe(triangle(freq(n), d), 0.01, 0.05, 0.8, 0.05)
                    for n, d in [("C3", 0.45), ("G2", 0.6), ("C3", 0.95)]])
    return mixer(trompette, basse * 0.8)


def son_defaite():
    notes = [("G4", 0.4), ("F4", 0.4), ("Eb4", 0.4), ("D4", 1.0)]
    return suite(*[enveloppe(triangle(freq(n), d), 0.02, 0.1, 0.7, 0.15) for n, d in notes])


def son_port():
    # La cloche du navire : deux coups clairs.
    coup = sum(decroissance(sinus(1046 * r, 0.6), 5 + r * 3) * v for r, v in [(1, 1), (2.7, 0.4), (5.4, 0.15)])
    return suite(coup[:int(0.3 * TAUX)], coup)


BRUITAGES = {
    "clic": son_clic, "pas": son_pas, "vague": son_vague, "mousquets": son_mousquets,
    "canon": son_canon, "cloche": son_cloche, "or": son_or, "marteau": son_marteau,
    "tambour": son_tambour, "tour": son_tour, "decouverte": son_decouverte, "alerte": son_alerte,
    "fanfare": son_fanfare, "defaite": son_defaite, "port": son_port,
}


# ------------------------------------------------------------------ musiques

def jouer_melodie(notes, noire, voix):
    """« notes » : liste de (note ou None pour un silence, durée en noires)."""
    morceaux = []
    for n, d in notes:
        duree = d * noire
        if n is None:
            morceaux.append(silence(duree))
        else:
            morceaux.append(voix(freq(n), duree))
    return suite(*morceaux)


def voix_chant(f, duree):
    # Mélodie : carré à 25 % (son « flûte de 8 bits »), léger vibrato.
    t = temps(duree)
    vibrato = 1 + 0.004 * np.sin(2 * np.pi * 5.5 * t)
    phase = np.cumsum(f * vibrato / TAUX)
    onde = np.where(phase % 1.0 < 0.25, 1.0, -1.0)
    return enveloppe(onde, 0.01, 0.08, 0.6, min(0.08, duree / 3)) * 0.35


def voix_basse(f, duree):
    return enveloppe(triangle(f, duree), 0.005, 0.05, 0.8, min(0.05, duree / 3)) * 0.6


def voix_accord(f, duree):
    return enveloppe(carre(f, duree, 0.5), 0.02, 0.1, 0.35, min(0.1, duree / 3)) * 0.12


def percussions(mesures, noire, motif):
    """Petites percussions (bruit filtré) : « motif » = temps de frappe dans une mesure."""
    mesure = silence(4 * noire)
    for temps_frappe, force in motif:
        coup = decroissance(bruit(0.06), 70) * force
        d = int(temps_frappe * noire * TAUX)
        mesure[d:d + len(coup)] += coup
    return np.tile(mesure, mesures) * 0.25


def theme_carte():
    """Le thème de la carte : un air calme et un peu nostalgique, en ré majeur, 4/4."""
    noire = 0.5
    chant = [
        ("D5", 1), ("F#5", 0.5), ("E5", 0.5), ("D5", 1), ("A4", 1),
        ("B4", 1), ("D5", 0.5), ("B4", 0.5), ("A4", 2),
        ("G4", 1), ("B4", 0.5), ("A4", 0.5), ("G4", 1), ("F#4", 1),
        ("E4", 1), ("F#4", 0.5), ("G4", 0.5), ("A4", 2),
        ("D5", 1), ("F#5", 0.5), ("E5", 0.5), ("D5", 1), ("A5", 1),
        ("G5", 1), ("F#5", 0.5), ("E5", 0.5), ("F#5", 2),
        ("E5", 1), ("D5", 0.5), ("C#5", 0.5), ("B4", 1), ("A4", 0.5), ("B4", 0.5),
        ("C#5", 1), ("E5", 1), ("D5", 2),
        # deuxième partie
        ("F#5", 1.5), ("G5", 0.5), ("A5", 1), ("F#5", 1),
        ("G5", 1.5), ("F#5", 0.5), ("E5", 2),
        ("E5", 1.5), ("F#5", 0.5), ("G5", 1), ("E5", 1),
        ("F#5", 1.5), ("E5", 0.5), ("D5", 2),
        ("B4", 1), ("D5", 1), ("C#5", 1), ("A4", 1),
        ("B4", 1), ("C#5", 0.5), ("D5", 0.5), ("E5", 2),
        ("D5", 1), ("C#5", 0.5), ("B4", 0.5), ("A4", 1), ("E5", 1),
        ("D5", 3), (None, 1),
    ]
    # Basse : une note par demi-mesure, suivant l'harmonie (D, G, A, Bm…).
    basses = ["D3", "A2", "G2", "D3", "G2", "D3", "A2", "A2",
              "D3", "A2", "E3", "D3", "A2", "E3", "A2", "D3",
              "D3", "F#3", "G3", "C#3", "A2", "C#3", "D3", "D3",
              "B2", "F#2", "G2", "A2", "D3", "A2", "D3", "D3"]
    basse = jouer_melodie([(b, 2) for b in basses], noire, voix_basse)
    accords = jouer_melodie([(b.replace("2", "4").replace("3", "4"), 2) for b in basses], noire, voix_accord)
    mel = jouer_melodie(chant, noire, voix_chant)
    perc = percussions(16, noire, [(0, 0.6), (1, 0.3), (2, 0.5), (3, 0.3), (3.5, 0.2)])
    return normaliser(mixer(mel, basse, accords, perc), 0.7)


def theme_titre():
    """Le thème de l'écran de titre : une ouverture maritime, solennelle puis enlevée,
    en si bémol majeur à 3 temps (un balancement de houle). Composition originale."""
    noire = 0.42
    chant = [
        # appel de cor, large
        ("F4", 1), ("A#4", 1), ("D5", 1), ("F5", 2), ("D5", 1),
        ("D#5", 1), ("C5", 1), ("A4", 1), ("A#4", 3),
        ("G4", 1), ("A#4", 1), ("D#5", 1), ("G5", 2), ("F5", 1),
        ("D#5", 1), ("D5", 1), ("C5", 1), ("F5", 3),
        # la houle
        ("D5", 1), ("D#5", 0.5), ("D5", 0.5), ("C5", 1), ("A#4", 1), ("C5", 1), ("D5", 1),
        ("D#5", 2), ("C5", 1), ("A4", 3),
        ("A#4", 1), ("C5", 0.5), ("D5", 0.5), ("D#5", 1), ("F5", 1), ("G5", 1), ("A5", 1),
        ("A#5", 2), ("F5", 1), ("A#4", 2), (None, 1),
    ]
    # Basse : une note par mesure de 3 temps (B♭, E♭, F…).
    basses = ["A#2", "A#2", "D#3", "A#2", "D#3", "D#3", "F2", "F2",
              "A#2", "F2", "D#3", "F2", "G2", "D#3", "F2", "A#2"]
    basse = jouer_melodie([(b, 3) for b in basses], noire, voix_basse)
    accords = jouer_melodie([(b.replace("2", "4").replace("3", "4"), 3) for b in basses], noire, voix_accord)
    mel = jouer_melodie(chant, noire, voix_chant)
    mesure = silence(3 * noire)
    for temps_frappe, force in [(0, 0.7), (1, 0.3), (2, 0.3)]:
        coup = decroissance(bruit(0.06), 70) * force
        d = int(temps_frappe * noire * TAUX)
        mesure[d:d + len(coup)] += coup
    perc = np.tile(mesure, len(basses)) * 0.25
    return normaliser(mixer(mel, basse, accords, perc), 0.7)


def theme_guerre():
    """Pendant la guerre d'indépendance : marche en ré mineur, tambours."""
    noire = 0.42
    chant = [
        ("D4", 0.75), ("D4", 0.25), ("D4", 1), ("F4", 1), ("A4", 1),
        ("G4", 0.75), ("F4", 0.25), ("E4", 1), ("A3", 2),
        ("D4", 0.75), ("D4", 0.25), ("F4", 1), ("A4", 1), ("D5", 1),
        ("C5", 0.75), ("Bb4", 0.25), ("A4", 2), (None, 1),
        ("Bb4", 1), ("A4", 0.5), ("G4", 0.5), ("A4", 1), ("F4", 1),
        ("G4", 1), ("F4", 0.5), ("E4", 0.5), ("F4", 1), ("D4", 1),
        ("E4", 1), ("F4", 1), ("G4", 1), ("E4", 1),
        ("D4", 3), (None, 1),
    ]
    basses = ["D3", "A2", "C3", "A2", "D3", "F3", "C3", "F3",
              "G2", "D3", "C3", "D3", "A2", "C#3", "D3", "D3"]
    basse = jouer_melodie([(b, 2) for b in basses], noire, voix_basse)
    mel = jouer_melodie(chant, noire, voix_chant)
    perc = percussions(8, noire, [(0, 0.9), (0.5, 0.3), (0.75, 0.3), (1, 0.6), (2, 0.9), (2.5, 0.3),
                                  (2.75, 0.3), (3, 0.6), (3.5, 0.4)])
    return normaliser(mixer(mel, basse, perc * 1.6), 0.7)


# ------------------------------------------------------------------ hymnes des nations
# Les premières phrases des hymnes (des airs anciens, tombés dans le domaine public),
# joués comme le reste de la musique : en « 8 bits ». La basse est calculée toute seule :
# à chaque temps, l'accord (I, IV ou V de la tonalité) qui contient la note chantée.

NOTES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def _demi_ton(note):
    nom = note[:-1].replace("Bb", "A#").replace("Eb", "D#").replace("Ab", "G#")
    return NOTES.index(nom)


def basse_auto(chant, tonique, noire):
    """Une basse (et des accords) qui suivent la mélodie, temps par temps."""
    t0 = NOTES.index(tonique)
    accords = {"I": [0, 4, 7], "IV": [5, 9, 0], "V": [7, 11, 2]}
    racine = {"I": 0, "IV": 5, "V": 7}
    # La note chantée au début de chaque temps.
    temps_notes = []
    position = 0.0
    for n, d in chant:
        debut = position
        position += d
        k = math.ceil(debut - 1e-6)
        while k < position - 1e-6:
            temps_notes.append((k, n))
            k += 1
    basse, nappe = [], []
    for k, n in temps_notes:
        choix = "I"
        if n is not None:
            degre = (_demi_ton(n) - t0) % 12
            for nom in ("I", "V", "IV"):
                if degre in accords[nom]:
                    choix = nom
                    break
        r = (t0 + racine[choix]) % 12
        basse.append((NOTES[r].replace("#", "#") + "2", 1))
        nappe.append((NOTES[(r + accords[choix][1] - racine[choix]) % 12] + "4", 1))
    return jouer_melodie(basse, noire, voix_basse), jouer_melodie(nappe, noire, voix_accord)


def hymne(chant, tonique, noire, tambour=True):
    mel = jouer_melodie(chant, noire, voix_chant)
    basse, nappe = basse_auto(chant, tonique, noire)
    pistes = [mel, basse, nappe]
    if tambour:
        mesures = int(math.ceil(sum(d for _, d in chant) / 4))
        pistes.append(percussions(mesures, noire, [(0, 0.7), (1, 0.35), (2, 0.55), (3, 0.35), (3.5, 0.25)]))
    return normaliser(mixer(*pistes), 0.7)


def hymne_france():
    """La Marseillaise (Rouget de Lisle, 1792) : « Allons enfants de la Patrie… »
    L'anacrouse « Al-lons » : DEUX notes (croche pointée + double croche) ; « en-fants de
    la » tombe ensuite sur les quatre temps de la première mesure."""
    chant = [
        ("G4", 0.75), ("G4", 0.25),
        ("C5", 1), ("C5", 1), ("D5", 1), ("D5", 1),
        ("G5", 1.5), ("E5", 0.5), ("C5", 0.75), ("C5", 0.25), ("E5", 0.75), ("C5", 0.25),
        ("A4", 1), ("F5", 2), ("D5", 0.75), ("B4", 0.25),
        ("C5", 2), (None, 1), ("C5", 0.75), ("D5", 0.25),
        ("E5", 1), ("E5", 1), ("E5", 1), ("F5", 0.75), ("E5", 0.25),
        ("E5", 1), ("D5", 2), (None, 0.75), ("D5", 0.25),
        ("F5", 1), ("F5", 1), ("F5", 1), ("G5", 0.75), ("F5", 0.25),
        ("E5", 3), (None, 1),
    ]
    return hymne(chant, "C", 0.52)          # environ 115 noires à la minute : une marche


def hymne_angleterre():
    """God Save the King (XVIIIᵉ siècle), à trois temps."""
    chant = [
        ("G4", 1), ("G4", 1), ("A4", 1), ("F#4", 1.5), ("G4", 0.5), ("A4", 1),
        ("B4", 1), ("B4", 1), ("C5", 1), ("B4", 1.5), ("A4", 0.5), ("G4", 1),
        ("A4", 1), ("G4", 1), ("F#4", 1), ("G4", 3),
        ("D5", 1), ("D5", 1), ("D5", 1), ("D5", 1.5), ("C5", 0.5), ("B4", 1),
        ("C5", 1), ("C5", 1), ("C5", 1), ("C5", 1.5), ("B4", 0.5), ("A4", 1),
        ("B4", 1), ("C5", 0.5), ("B4", 0.5), ("A4", 0.5), ("G4", 0.5),
        ("B4", 1.5), ("C5", 0.5), ("D5", 1),
        ("E5", 0.5), ("C5", 0.5), ("B4", 1), ("A4", 1), ("G4", 3),
    ]
    return hymne(chant, "G", 0.55, tambour=False)


def hymne_hollande():
    """Het Wilhelmus (XVIᵉ siècle) : « Wilhelmus van Nassouwe, ben ik van Duitsen bloed… »
    Début vérifié sur l'incipit de hymnary.org (degrés 5 1 1 2 3 4 2 3 2 3 4 3 2), transposé
    en sol majeur ; les deux premiers vers sont repris, comme dans l'hymne."""
    vers = [
        ("D4", 1),
        ("G4", 1), ("G4", 1), ("A4", 1), ("B4", 1), ("C5", 1), ("A4", 1), ("B4", 2),
        ("A4", 1), ("B4", 1), ("C5", 1), ("B4", 1), ("A4", 1), ("G4", 1), ("A4", 1), ("G4", 2),
    ]
    chant = vers + [(None, 1)] + vers[:-1] + [("G4", 3), (None, 1)]
    return hymne(chant, "G", 0.5, tambour=False)


def hymne_espagne():
    """La Marcha Real (Manuel de Espinosa, 1761 : la « Marcha Granadera »), sans paroles.
    Les 16 mesures de l'hymne (AABB), en si bémol majeur, à 76 noires à la minute.
    Les notes ont été relevées sur la partition de flûte de flutetunes.com (son fichier
    MIDI, outils/marcha-real.mid). La mélodie de 1761 est dans le domaine public (seules
    les harmonisations modernes sont protégées) ; l'accompagnement est le nôtre."""
    a1 = [("Bb4", 1), ("F4", 1), ("D5", 1), ("Bb4", 0.5), ("F5", 0.5),
          ("Eb5", 0.5), ("D5", 0.5), ("C5", 0.5), ("Bb4", 0.5), ("Bb4", 0.5), ("A4", 0.5), ("G4", 0.5), ("F4", 0.5),
          ("Bb4", 1), ("C5", 1), ("D5", 1), (None, 0.5), ("F5", 0.5),
          ("Eb5", 0.5), ("D5", 0.5), ("C5", 0.5), ("Bb4", 0.5)]
    # Fin de la première phrase : un fa tenu, puis un petit trait de trois notes (fa sol la).
    a = a1 + [("F5", 1), (None, 0.75), ("F4", 1 / 12), ("G4", 1 / 12), ("A4", 1 / 12)] \
        + a1 + [("F5", 2)]
    b1 = [("F5", 1), ("D5", 0.75), ("F5", 0.25), ("Eb5", 1), ("C5", 0.75), ("Eb5", 0.25),
          ("D5", 1), ("Bb4", 0.75), ("D5", 0.25), ("C5", 0.5), ("F4", 0.5), ("G4", 0.5), ("A4", 0.5),
          ("Bb4", 1), ("C5", 1), ("D5", 0.75), ("Eb5", 0.25), ("F5", 0.5), ("Eb5", 0.5),
          ("D5", 1), ("C5", 1), ("Bb4", 1), (None, 1)]
    chant = a + b1 + b1
    return hymne(chant, "A#", 60 / 76)       # 76 noires à la minute, comme la version officielle


HYMNES = {"france": hymne_france, "angleterre": hymne_angleterre,
          "hollande": hymne_hollande, "espagne": hymne_espagne}


def ecrire_ogg(chemin, son):
    temporaire = chemin.replace(".ogg", ".wav")
    ecrire_wav(temporaire, son)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", temporaire, "-c:a", "libvorbis", "-q:a", "4",
                    chemin], check=True)
    os.remove(temporaire)


if __name__ == "__main__":
    os.makedirs(SONS, exist_ok=True)
    os.makedirs(MUSIQUE, exist_ok=True)
    for nom, fabrique in BRUITAGES.items():
        ecrire_wav(os.path.join(SONS, nom + ".wav"), normaliser(fabrique(), 0.8))
    ecrire_ogg(os.path.join(MUSIQUE, "titre.ogg"), theme_titre())
    ecrire_ogg(os.path.join(MUSIQUE, "carte.ogg"), theme_carte())
    ecrire_ogg(os.path.join(MUSIQUE, "guerre.ogg"), theme_guerre())
    for nation, fabrique in HYMNES.items():
        ecrire_ogg(os.path.join(MUSIQUE, "hymne_%s.ogg" % nation), fabrique())
    print("Sons écrits dans", os.path.abspath(SONS), "et", os.path.abspath(MUSIQUE))
