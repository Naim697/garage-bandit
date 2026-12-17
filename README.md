# GARAGE BANDIT — Guide de démarrage

Un jeu de tycoon multijoueur pour Roblox, construit sur la mécanique virale du jeu n°1
de 2026 (*vol + éclosion + revenu passif*) avec un thème original : **les voitures**.

**La boucle** : achète des caisses mystère → elles donnent des voitures (rare ou non) →
chaque voiture garée dans ton garage rapporte de l'argent par minute → **vole les
voitures des autres joueurs** en les ramenant dans ton garage → améliore la vitesse
et protège ton garage avec un bouclier.

Compréhensible en 10 secondes : *« vole des voitures, gare-les, elles te rapportent »*.

---

## 1. Installer et ouvrir le jeu

1. Installe **Roblox Studio** depuis https://create.roblox.com/ (compte Roblox gratuit).
2. Ouvre **GARAGE-BANDIT.rbxlx** : double-clic, ou dans Studio : **Fichier → Ouvrir un fichier depuis le disque**.
3. Clique sur **Play (F5)**.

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

- **Caisses mystère** : achète une caisse sur un socle → une voiture apparaît dans ton
  garage, avec une rareté aléatoire : Commun → Rare → Épique → **Légendaire** →
  **Mythique**. Les tireurs de Légendaire/Mythique sont annoncés à tout le serveur !
- **Revenu passif** : chaque voiture que tu possèdes rapporte de l'argent par minute
  (les rares rapportent beaucoup plus). L'argent tombe toutes les 30 secondes.
- **Voler** : assieds-toi dans la voiture d'un autre joueur → une alerte part au
  propriétaire, qui peut te poursuivre. Ramène la voiture dans TON garage et sors-en
  dessus : elle devient à toi (et cesse de rapporter pour sa victime).
- **Défendre** : active le **Bouclier** (60 s, recharge 2 min) : personne ne peut
  voler tes voitures. Et poursuis les voleurs avec ta voiture la plus rapide !
- **Vitesse** : le socle ⚙️ améliore la vitesse de TOUTES tes voitures (+8 % par
  niveau, 10 niveaux).
- **Garage plein ?** 4 emplacements par garage. Pas d'achat possible si plein.
- **Sauvegarde** : pièces, vitesse et voitures sont conservées entre les sessions
  (DataStore — voir ci-dessous).

## 3 bis. Nouveautés v2 : dégâts, pièges, mécano et coffres

- **💥 Dégâts et épaves** : chaque voiture a des points de vie (affichés au-dessus
  d'elle). Rouler à fond dans un obstacle l'abîme : de la fumée apparaît, et à 0 PV
  elle devient une **épave** — immobile et **elle ne rapporte plus rien**. Voler une
  voiture abîmée, c'est la voler « à moitié » : le voleur hérite des dégâts.
- **🔧 Le mécano** (atelier jaune au centre de la carte, nord de la route) : amène ton
  épave jusqu'à lui (pousse-la, ou appelle la dépanneuse) et paie la réparation
  (50 à 2500 pièces selon la rareté). Elle repart comme neuve.
- **🚛 La dépanneuse** : socle rouge au mécano. Pour **2 pièces mécaniques 🔧**, elle
  ramène ton épave au mécano, même à l'autre bout de la carte.
- **🎁 Coffres cachés** : 5 coffres dorés apparaissent en permanence sur la carte.
  Ouvre-les (E) : pièces + **pièces mécaniques 🔧**. Ils réapparaissent ailleurs.
- **⚠️ Pièges** : socle rouge dans ton garage (300 pièces, 2 maximum) : pose une
  **bande de clous** devant ton garage. Un voleur qui roule dessus perd la moitié de
  sa vitesse pendant 15 s et prend des dégâts. Les pièges se réarment seuls.

## 4. Activer la sauvegarde (DataStore)

1. **Fichier → Publier sur Roblox** (Alt+P) — la sauvegarde ne fonctionne qu'une fois publié.
2. **Game Settings → Security → Enable Studio Access to API Services** pour tester la sauvegarde dans Studio.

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
- `SLOTS_PER_PLOT`, `PLOT_POSITIONS` : garages.

Les raretés « Légendaire » et « Mythique » déclenchent une annonce à tout le serveur
(`broadcast = true`) : c'est le levier social du jeu.

## 7. Structure du projet

```
GARAGE-BANDIT.rbxlx        Fichier de place : à ouvrir directement dans Studio
default.project.json       Projet Rojo (optionnel, pour coder avec VS Code)
src/GameServer.server.lua  Carte, voitures, caisses, vol, bouclier, sauvegarde
src/ClientMain.client.lua  HUD, notifications
tools/build_rbxlx.py       Régénère le .rbxlx (python3 tools/build_rbxlx.py)
```

## 8. Problèmes fréquents

- **Je ne peux pas conduire** : assieds-toi bien sur le siège (clic sur le siège ou
  touche E dessus). La voiture se débloque dès que quelqu'un s'assoit.
- **Rien ne s'affiche** : joue en mode **Play (F5)** — la carte est générée au lancement.
- **« DataStore indisponible »** : normal tant que le jeu n'est pas publié (section 4).
- **Une erreur rouge dans l'Output** : copie-la exactement pour la faire corriger.

## 9. Idées pour la suite

- Portes de garage animées et verrous achetables
- Carburant / essence à voler
- Courses illégales entre joueurs (récompense au vainqueur)
- Caisse limitée d'événement (Noël : « Traîneau du Père Noël — Mythique »)
- Game Pass : garage à 8 emplacements, caisse premium à -50 %

Pour encaisser : programme **DevEx** de Roblox (30 000 Robux minimum, 13 ans et +).
