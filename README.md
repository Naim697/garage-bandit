# GARAGE BANDIT — Guide de démarrage

Un jeu de tycoon multijoueur pour Roblox, construit sur la mécanique virale du jeu n°1
de 2026 (*vol + éclosion + revenu passif*) avec un thème original : **les voitures**.

**La boucle** : achète des caisses mystère → elles donnent des voitures (rare ou non) →
chaque voiture garée dans ton garage rapporte de l'argent par minute → **vole les
voitures des autres joueurs** en les ramenant dans ton garage → améliore la vitesse
et protège ton garage avec un bouclier.

Compréhensible en 10 secondes : *« vole des voitures, gare-les, elles te rapportent »*.

> **Version corrigée du 17/12** — 12 bugs corrigés (épaves poussables, bouclier,
> pièges, vols, anti-doublons…). Voir la section **8. Cette version corrige**.

---

## 1. Télécharger et ouvrir le jeu

**Tout est déjà installé dans le fichier** : la carte, les scripts serveur et client,
le spawn. Tu n'as rien à copier-coller.

1. Sur cette page GitHub, clique sur **GARAGE-BANDIT.rbxlx** puis sur le bouton
   **Download raw file** (icône de téléchargement en haut à droite du fichier).
   - Ou pour tout prendre : bouton vert **Code** → **Download ZIP**, puis décompresse
     le ZIP (Roblox Studio ne peut pas ouvrir un fichier resté dans le ZIP).
2. Ouvre **Roblox Studio** (https://create.roblox.com/ — compte Roblox gratuit).
3. Ouvre le fichier : **double-clic** sur `GARAGE-BANDIT.rbxlx`, ou dans Studio :
   **Fichier → Ouvrir depuis un fichier…** et sélectionne le fichier téléchargé.
4. Clique sur **Play (F5)**.

> ⚠️ Si l'ancien `GARAGE-BANDIT (1).rbxlx` est encore ouvert dans Studio, ferme-le
> d'abord (Fichier → Fermer) pour éviter toute confusion entre les deux versions.

La carte se génère au lancement : route centrale, 8 garages (le tien a une pancarte
à ton nom), décor. Les voitures apparaissent dans les garages.

## 2. Commandes

| Action | Contrôle |
|---|---|
| Marcher | ZQSD (ou WASD) |
| Interagir avec un socle | **E** (maintenir) |
| Conduire | Assieds-toi dans le siège : **Z/S** accélère/recule, **Q/D** tourne |
| Sortir d'une voiture | Se lever (Espace… ou la touche saut) |

Les socles en face de chaque garage : **Caisse Simple (100)**, **Caisse Sport (500)**,
**Caisse Premium (2500)**, **🛡️ Bouclier (gratuit)**, **⚙️ Vitesse +8%**.

## 3. Comment jouer

**Premiers pas** : tu démarres avec **150 🪙** (les coffres dorés 🎁 cachés sur la
carte en donnent plus : +50 à 200 chacun). Va devant TON garage (pancarte rouge à
ton nom) : les petits socles métalliques servent à acheter avec la touche **E**.

- **Caisses mystère** : achète une caisse sur un socle → une voiture apparaît dans ton
  garage, avec une rareté aléatoire : Commun → Rare → Épique → **Légendaire** →
  **Mythique**. Les tireurs de Légendaire/Mythique sont annoncés à tout le serveur !
- **Revenu passif** : chaque voiture que tu possèdes rapporte de l'argent par minute
  (les rares rapportent beaucoup plus). L'argent tombe toutes les 30 secondes.
- **Voler** : assieds-toi dans la voiture d'un autre joueur → une alerte part au
  propriétaire, qui peut te poursuivre. Ramène la voiture dans TON garage et sors-en
  dessus : elle devient à toi (et cesse de rapporter pour sa victime).
- **Défendre** : active le **Bouclier** (60 s, recharge 2 min) : personne ne peut
  voler tes voitures. Pose aussi des **pièges** (bandes de clous) : ils ralentissent
  et abîment les voitures des voleurs. Et poursuis les voleurs avec ta voiture la
  plus rapide !
- **Épaves** : une voiture trop abîmée (collisions, pièges) ne rapporte plus rien.
  Pousse-la jusqu'au **mécano** (au centre de la carte) pour la réparer, ou appelle
  la **dépanneuse** (2 pièces mécaniques 🔧 gagnées dans les coffres cachés).
- **Vitesse** : le socle ⚙️ améliore la vitesse de TOUTES tes voitures (+8 % par
  niveau, 10 niveaux).
- **Garage plein ?** 4 emplacements par garage. Pas d'achat possible si plein.
- **Sauvegarde** : pièces, vitesse et voitures sont conservées entre les sessions
  (DataStore — voir ci-dessous).

## 4. Activer la sauvegarde (DataStore)

1. **Fichier → Publier sur Roblox** (Alt+P) — la sauvegarde ne fonctionne qu'une fois publié.
2. Pour tester la sauvegarde dans Studio : **Accueil → Game Settings** (ou
   **Fichier → Expérience Settings**) → onglet **Sécurité / Security** →
   activer **Enable Studio Access to API Services** → **Save**.

Sans publication, le jeu marche mais la progression repart à zéro à chaque lancement
(un avertissement s'affiche dans l'Output).

## 5. Publier et inviter des amis

1. **Fichier → Publier sur Roblox comme…** → nom + description.
2. **Game Settings → Permissions → Public**.
3. Le vol de voitures demande **plusieurs joueurs** : pour tester en solo, utilise
   l'onglet **Test → Clients and Servers → 2 Players → Start** dans Studio (deux
   fenêtres de jeu s'ouvrent, tu peux te voler entre les deux).

## 6. Réglages

Tout se règle en haut de `src/GameServer.server.lua` :

- `CARS` : les voitures (nom, rareté, revenu/min, vitesse).
- `CRATES` : les caisses (prix, chances de chaque rareté).
- `RARITIES` : les raretés (couleurs, annonce serveur).
- `MAX_SPEED_LEVEL`, `SPEED_BONUS_PER_LEVEL`, `UPGRADE_BASE_COST` : améliorations.
- `SHIELD_DURATION`, `SHIELD_COOLDOWN` : bouclier.
- `TRAP_COST`, `TRAPS_PER_PLOT`, `TRAP_SLOW_SECONDS`, `TRAP_DAMAGE` : pièges.
- `REPAIR_COST`, `TOW_PARTS_COST` : mécano et dépanneuse.
- `SLOTS_PER_PLOT`, `PLOT_POSITIONS` : garages.

Les raretés « Légendaire » et « Mythique » déclenchent une annonce à tout le serveur
(`broadcast = true`) : c'est le levier social du jeu.

## 7. Structure du projet

```
GARAGE-BANDIT.rbxlx        Fichier de place : à ouvrir directement dans Studio
                           (scripts serveur et client déjà embarqués)
default.project.json       Projet Rojo (optionnel, pour coder avec VS Code)
src/GameServer.server.lua  Carte, voitures, caisses, vol, bouclier, pièges, sauvegarde
src/ClientMain.client.lua  HUD, notifications
tools/build_rbxlx.py       Régénère le .rbxlx (python3 tools/build_rbxlx.py)
```

Le fichier `.rbxlx` est construit à partir des scripts de `src/` : si tu modifies un
script, régénère le fichier avec `python3 tools/build_rbxlx.py`, ou colle directement
le code dans Studio (clic droit sur le script → Open, tout remplacer).

## 8. Cette version corrige

| # | Avant | Maintenant |
|---|---|---|
| 13 | **Le jeu ne démarrait pas du tout** : erreur de syntaxe Luau (clés de table accentuées « Épique », « Légendaire » non entre guillemets) — le script serveur plantait avant de construire la carte | Clés mises entre crochets  ; compilé et vérifié avec le compilateur officiel Luau (0 erreur) |
| 1 | Épave impossible à pousser vers le mécano (voiture « collée » au sol) | Les épaves sont poussables ; la dépanneuse fonctionne toujours |
| 14 | Nouveau joueur à 0 pièce : bloqué tant qu'il n'a pas trouvé un coffre | **150 🪙 offerts** à la première connexion ; les joueurs existants gardent leur progression |
| 2 | Le bouclier ne bloquait pas le vol : la voiture quittait son emplacement | Le bouclier est vérifié avant tout, la voiture reste garée |
| 3 | Les pièges ne ralentissaient pas un voleur conduisant TA voiture | Le piège réagit au conducteur : un voleur est bien ralenti et abîmé |
| 4 | Les 2 pièges d'un garage s'empilaient au même endroit | Pièges posés à gauche et à droite de l'entrée |
| 5 | On pouvait voler une épave pendant une poursuite | Une épave reste à son propriétaire |
| 6 | Voiture perdue à jamais si elle tombait de la carte | Récupération automatique : retour au garage du propriétaire |
| 7 | Les pièges d'un joueur parti ralentissaient le nouveau propriétaire | Pièges supprimés à la déconnexion |
| 8 | Compteur de voitures / revenu faux pendant 30 s après un vol ou une épave | HUD resynchronisé immédiatement |
| 9 | Message « voiture très abîmée ! » répété en boucle | Une seule alerte par panne |
| 10 | Risque de doublons (sol, spawn, décor…) quand le lieu est sauvegardé | Construction anti-doublons : rien n'est recréé si déjà présent |
| 11 | Compte à rebours du bouclier figé à l'écran | Il défile seconde par seconde |
| 12 | Plus de 6 notifications empilées hors de l'écran | Maximum 6, les plus anciennes disparaissent |

## 9. Problèmes fréquents

- **Je ne peux pas conduire** : assieds-toi bien sur le siège (clic sur le siège ou
  touche E dessus). La voiture se débloque dès que quelqu'un s'assoit.
- **Rien ne s'affiche** : joue en mode **Play (F5)** — la carte est générée au lancement.
- **« DataStore indisponible »** : normal tant que le jeu n'est pas publié (section 4).
- **Une épave ne bouge pas** : pousse-la en marchant contre elle, ou appelle la
  dépanneuse sur le socle rouge du mécano (il faut 2 pièces mécaniques 🔧).
- **Une erreur rouge dans l'Output** : copie-la exactement pour la faire corriger.

## 10. Idées pour la suite

- Portes de garage animées et verrous achetables
- Carburant / essence à voler
- Courses illégales entre joueurs (récompense au vainqueur)
- Caisse limitée d'événement (Noël : « Traîneau du Père Noël — Mythique »)
- Game Pass : garage à 8 emplacements, caisse premium à -50 %

Pour encaisser : programme **DevEx** de Roblox (30 000 Robux minimum, 13 ans et +).
