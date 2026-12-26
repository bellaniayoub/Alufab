# Ajouter une nouvelle série aluminium et ses profilés

Dans **AluFab Pro**, les noms de séries (*Série 20, Série 30, Série 40, Série 45, Série 50, Série 60, Série coulissante, Série personnalisée*) sont des **catégories organisationnelles** et non des standards universels. Chaque fabricant (Profils Systèmes, Alumaf, Sepalumic, Cortizo, Schüco, etc.) possède ses propres cotes et déductions.

## Étape 1 — Créer ou éditer la série

1. Ouvrez **Bibliothèque profilés** depuis l'écran d'accueil.
2. Dans l'onglet **Séries**, touchez **Nouvelle série** (ou ouvrez une série existante comme *Série 45*).
3. Renseignez :
   - **Désignation** (ex. `Série 45 — Fabricant X`)
   - **Fabricant**
   - **Type** (`Battant / Frappe`, `Coulissant`, `Meuble aluminium`, `Mixte`, `Personnalisée`)
4. Ajoutez les **règles et déductions de la série** (`SeriesParam`) issues du catalogue technique du fabricant :
   - Exemple battant : `FRW` (largeur vue dormant), `SOV` (recouvrement ouvrant), `MGAP` (jeu central), `GDW`/`GDH` (déductions vitrage), `BDD` (déduction parclose).
   - Exemple coulissant : `FDW` (déduction largeur vantaux), `FDH` (déduction hauteur vantaux), `OVL` (recouvrement chicane), `SGW`/`SGH` (déductions vitrage).
5. Cochez **Vérifié** pour chaque règle contrôlée sur fiche technique fabricant (une valeur vide provoquera automatiquement une erreur bloquante si une formule l'utilise).

## Étape 2 — Ajouter les profilés de la série

1. Basculez sur l'onglet **Profilés** et touchez **Ajouter**.
2. Sélectionnez la série créée et renseignez :
   - **Référence** (ex. `D4501`), **Nom**, **Catégorie** (Dormant, Ouvrant, Rail, Meneau, Traverse, Parclose, Chicane, Poignée, Renfort, Profilé meuble, Équerre).
   - **Longueur standard de barre** (`3000`, `4000`, `5000`, `6000`, `6500` mm ou personnalisée).
   - **Poids (kg/m)**, **Prix / m** ou **Prix / barre** (l'application calcule automatiquement l'un à partir de l'autre si un seul est renseigné).
   - **Angle de coupe** (`45°` ou `90°`), **Jeu d'assemblage** (`PA`), **Déduction vitrage** (`PGD`).
   - **Couleurs disponibles**, **Accessoires / joints compatibles**, **Image coupe transversale**.
3. Cochez **Vérifié** et enregistrez.

## Étape 3 — Import massif CSV ou JSON

Depuis le menu **Importer / Exporter** (en haut à droite de **Bibliothèque profilés**) :

- **Import CSV** : séparateur `;` ou `,` avec les colonnes suivantes :
  ```csv
  series;reference;name;manufacturer;category;bar_length_mm;weight_kg_m;price_per_m;price_per_bar;cut_angle;assembly_allowance;glass_deduction;colours;verified;notes
  Série 45;D4501;Dormant 45;Fabricant X;frame;6000;1.15;78;;45;;;Blanc RAL 9016|Gris anthracite RAL 7016;1;Catalogue 2026
  Série 45;O4502;Ouvrant 45;Fabricant X;sash;6000;1.32;89;;45;;;Blanc RAL 9016|Gris anthracite RAL 7016;1;Catalogue 2026
  ```
  Valeurs acceptées pour `category` : `frame`, `sash`, `slidingRail`, `mullion`, `transom`, `glassBead`, `interlock`, `handle`, `reinforcement`, `cabinet`, `cornerConnector`, `other`.
- **Import / Export JSON** : permet de partager ou sauvegarder une bibliothèque complète de séries et profilés entre téléphones.

## Étape 4 — Associer des formules (Recettes)

Créez ou dupliquez une formule dans l'onglet **Formules** pour associer vos nouveaux profilés aux modèles de portes/fenêtres/meubles (voir [CONFIGURING_FORMULAS.md](CONFIGURING_FORMULAS.md)).
