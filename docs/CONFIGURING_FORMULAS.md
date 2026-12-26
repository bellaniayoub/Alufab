# Configurer et approuver les formules de fabrication

Le moteur de calcul d'**AluFab Pro** est entièrement piloté par des **recettes (formules)** configurables par couple `(Modèle de produit, Série aluminium)`. Vous pouvez ajouter de nouvelles séries ou ajuster vos règles d'atelier sans modifier le code de l'application.

## 1. Variables disponibles dans les formules

### Variables de l'ouvrage (toujours disponibles)

| Variable | Description | Unité |
|---|---|---|
| `W` | Largeur totale | mm |
| `H` | Hauteur totale | mm |
| `D` | Profondeur (meubles de cuisine) | mm |
| `Q` | Quantité d'ouvrages | — |
| `N` | Nombre de vantaux / panneaux | — |
| `K` | Nombre de rails coulissants | — |
| `T` | Épaisseur du vitrage / remplissage | mm |
| `S` | Nombre d'étagères (meuble) | — |
| `C` | Nombre de compartiments (meuble) | — |
| `ND` | Nombre de portes (meuble) | — |
| `DIR` | Sens d'ouverture (`1` si droite, `0` sinon) | — |
| `GAW`, `GAH` | Ajustements manuels de jeu vitrage L / H | mm |
| `TH`, `SPW`, `R`, `DW` | Paramètres spécifiques au modèle (hauteur imposte, largeur fixe latéral, rangées, largeur porte cloison) | mm / — |

### Variables de série et de profilé

- **Paramètres de série** : tous les codes définis dans la série (ex. `FRW`, `SOV`, `MGAP`, `GDW`, `GDH`, `FDW`, `FDH`, `OVL`).
- **Variables de vitrage** (disponibles pour les profilés, joints et accessoires) :
  - `GA` : surface totale vitrée par ouvrage (m²)
  - `GW` : poids total vitrage par ouvrage (kg)
  - `GWMAX` : poids du plus lourd vitrage unitaire (kg) — utile pour passer automatiquement de 2 à 3 paumelles !
- **Variables propres à chaque ligne profilé** :
  - `PA` : jeu d'assemblage du profilé (`assemblyAllowance`)
  - `PGD` : déduction vitrage du profilé (`glassDeduction`)
  - `BAR` : longueur de barre standard du profilé (mm)

## 2. Syntaxe et fonctions supportées

- Opérateurs arithmétiques : `+`, `-`, `*`, `/`, `%`, parenthèses `(...)`
- Comparaisons et logique : `<`, `<=`, `>`, `>=`, `==`, `!=`, `&&`, `||`, `!`
- Opérateur ternaire : `condition ? valeurSiVrai : valeurSiFaux`
- Fonctions intégrées :
  - `min(a, b, ...)`, `max(a, b, ...)`
  - `abs(x)`, `round(x)`, `round(x, decimales)`, `ceil(x)`, `floor(x)`
  - `sqrt(x)`, `clamp(x, min, max)`
  - `if(condition, valeurSiVrai, valeurSiFaux)`

> **Décimales** : utilisez toujours le point `.` dans les formules (ex. `1.5`), jamais la virgule.

## 3. Exemple de recette (Fenêtre battante 2 vantaux)

1. **Variables intermédiaires** :
   - `OW = W - 2*FRW` (largeur passage dormant)
   - `OH = H - 2*FRW` (hauteur passage dormant)
   - `SW = (OW + 2*SOV - (N-1)*MGAP) / N` (largeur ouvrant)
   - `SH = OH + 2*SOV` (hauteur ouvrant)
2. **Lignes profilés** :
   - Dormant horizontal : `L = W`, `Qté = 2`, angles `45° / 45°`
   - Dormant vertical : `L = H`, `Qté = 2`, angles `45° / 45°`
   - Ouvrant horizontal : `L = SW`, `Qté = 2*N`, angles `45° / 45°`
   - Ouvrant vertical : `L = SH`, `Qté = 2*N`, angles `45° / 45°`
   - Battement : `L = SH`, `Qté = N - 1`, condition `N > 1`, angles `90° / 90°`
3. **Ligne vitrage** :
   - Vitrage ouvrant : `L = SW - GDW`, `H = SH - GDH`, `Qté = N`
4. **Ligne accessoire conditionnelle** :
   - Paumelles : `Qté = N * if(SH > 1600 || GWMAX > 40, 3, 2)`

## 4. Validation et approbation avant production

Dans **Bibliothèque profilés ▸ Formules** :

1. Ouvrez une formule dans l'éditeur.
2. L'éditeur vérifie en direct :
   - la syntaxe de toutes les expressions,
   - l'existence de toutes les variables référencées,
   - la présence de valeurs pour toutes les déductions de série utilisées,
   - la sélection de tous les profilés, joints et accessoires.
3. Une fois validée sur un prototype ou le catalogue fabricant, appuyez sur **Approuver pour fabrication** et saisissez le nom du responsable d'atelier.
4. Toute modification ultérieure d'une formule approuvée retire automatiquement son approbation afin de garantir la traçabilité.
