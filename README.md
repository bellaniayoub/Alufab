# AluFab Pro — Calculateur Professionnel de Menuiserie Aluminium

Application mobile hors-ligne (**Android & iOS**, Flutter / Dart + SQLite) conçue pour les ateliers de menuiserie aluminium, fabricants de portes, fenêtres, baies coulissantes, cloisons et meubles de cuisine en aluminium.

> **Important (Sécurité atelier)** : Les données pré-chargées marquées **`DEMO`** sont des **exemples de démonstration** non vérifiés. Le moteur de calcul n'invente jamais de déductions fabricant : vérifiez et approuvez vos règles de séries et formules avant toute mise en production.

---

## Fonctionnalités principales

- **100 % hors-ligne** : base de données locale SQLite (`alufab.db`), polices embarquées (Français, Arabe RTL, Anglais), devise par défaut **MAD** (Dirham marocain), unité **mm**.
- **Tableau de bord complet** : Nouveau projet, Portes, Fenêtres, Fenêtres coulissantes, Portes coulissantes, Meubles de cuisine, Cloisons aluminium, Châssis fixes vitrés, Bibliothèque de profilés, Optimisation de coupe, Devis, Projets enregistrés, Stock matériaux, Paramètres.
- **28+ modèles de menuiserie** avec dessins techniques dynamiques 2D mis à jour en temps réel (sens d'ouverture, dormant, ouvrant, vitrage, imposte, fixe latéral, étagères et vue de côté pour meubles), export **PNG** et **PDF**.
- **Bibliothèque de profilés entièrement éditable** : Séries 20, 30, 40, 45, 50, 60, Coulissante, Personnalisée + règles/déductions fabricant + profilés avec coupe transversale, poids, prix/m et prix/barre, couleurs, import/export **CSV & JSON**.
- **Moteur de formules configurable** : validation syntaxique et sémantique, détection des déductions manquantes, longueurs négatives ou pièces trop longues, approbation par le responsable d'atelier.
- **Optimisation de coupe 1D réelle** : minimisation du nombre de barres, pertes et chutes non réutilisables ; épaisseur de lame (kerf), affranchissement début/fin, tolérance, chutes réutilisables, réutilisation du stock atelier, optimisation **multi-projets** et mode manuel, regroupement strict par `(référence, couleur, finition)`.
- **Vitrage, joints et accessoires** : fiche vitrage fournisseur séparée (PDF & CSV), joints avec marge de perte configurable, quincaillerie dynamique selon dimensions et poids du vitrage.
- **Stock matériaux** : suivi des barres, chutes, vitrages, joints et accessoires ; aucune déduction automatique avant confirmation explicite de fabrication.
- **Coûts, devis & PDF professionnels** : marge vs coefficient (markup/margin), remise, TVA, génération de **Fiche de fabrication PDF** (avec dessins 2D et diagrammes de barres) et **Devis client PDF**, partage WhatsApp / e-mail.
- **Sauvegarde & sécurité** : sauvegarde/restauration SQLite (`.db`), JSON complet, bibliothèque profilés, CSV, verrouillage biométrique optionnel.

---

## Architecture modulaire

```text
lib/
├── main.dart                     # Point d'entrée, Provider, i18n FR/AR(RTL)/EN, thème
├── models/                       # Modèles métier (séries, profilés, projets, stock, paramètres)
├── engine/
│   ├── formula_engine.dart       # Parseur & évaluateur arithmétique sécurisé
│   ├── calculation_engine.dart   # Moteur de débit, vitrage, joints, accessoires + validation
│   ├── cutting_optimizer.dart    # Algorithme 1D Cutting Stock (Max-Fill DP + BFD)
│   ├── project_services.dart     # Groupement optimisation & moteur de calcul des coûts/devis
│   └── units.dart                # Conversions d'unités & parsing numérique FR/AR/EN
├── data/
│   ├── app_database.dart         # Schéma SQLite, CRUD, confirmation stock, backup/restore
│   ├── product_catalog.dart      # Modèles de produits (portes, fenêtres, meubles, cloisons)
│   └── demo_catalog.dart         # Données de démonstration clairement identifiées DEMO
├── drawing/
│   └── technical_drawing.dart    # Générateur de dessins techniques 2D + rasterisation PNG
├── services/
│   ├── pdf_service.dart          # Fiche fabrication, Devis, Vitrage, Plan de coupe, Dessin PDF
│   └── backup_service.dart       # Exports/imports JSON, CSV, fichiers SQLite
├── l10n/app_localizations.dart   # Traductions Français / Arabe (RTL) / Anglais
├── theme/app_theme.dart          # Palette industrielle claire & sombre
├── state/app_state.dart          # État réactif connecté à SQLite
├── widgets/                      # Diagrammes de barres, bannières d'erreurs, KPIs
└── screens/                      # Écrans de l'application
```

### Schéma SQLite (`alufab.db`)

| Table | Rôle |
|---|---|
| `series` | Séries aluminium + paramètres/déductions JSON (`params`) avec statut `verified` |
| `profiles` | Profilés liés à `series(id)` (référence, catégorie, barre, poids/m, prix, coupe, couleurs) |
| `glass_types` | Vitrages et remplissages (simple, double, trempé, feuilleté, miroir, ACP, panneaux) |
| `gaskets` | Joints vitrage, dormant, ouvrant, brosse, EPDM avec marge de perte |
| `accessories` | Quincaillerie et accessoires (paumelles, serrures, roulettes, équerres, charnières…) |
| `product_models` | Modèles de produits paramétrables (`defaults`, `flags`, `extra_params`) |
| `recipes` | Formules de calcul par `(product_model_id, series_id)` + statut d'approbation atelier |
| `projects` | Projets clients, statuts, coûts, numéros de devis, confirmation de fabrication |
| `project_items` | Ouvrages de chaque projet (dimensions mm, série, vitrage, options meubles) |
| `inventory` | Stock atelier (barres complètes, chutes réutilisables, vitrage, joints, accessoires) |
| `app_settings` | Paramètres atelier, langue, thème, devise, paramètres de scie, verrouillage biométrique |

---

## Installation & Lancement

### Prérequis
- Flutter SDK `>= 3.24` (testé avec Flutter 3.44.4 / Dart 3.12.2)
- Android Studio / Android SDK (pour Android)
- Xcode & CocoaPods sur macOS (pour iOS)

### Installation des dépendances
```bash
flutter pub get
```

### Lancer les tests automatisés
```bash
flutter test
```

### Lancer en mode développement
```bash
flutter run
```

---

## Compilation Android (APK / App Bundle)

1. Vérifier votre configuration Android :
   ```bash
   flutter doctor
   ```
2. Générer un APK Release installable directement sur téléphone :
   ```bash
   flutter build apk --release
   ```
   Fichier généré : `build/app/outputs/flutter-apk/app-release.apk`
3. Pour Google Play (App Bundle) :
   ```bash
   flutter build appbundle --release
   ```
   Fichier généré : `build/app/outputs/bundle/release/app-release.aab`

> **Note Biométrie** : `MainActivity.kt` hérite déjà de `FlutterFragmentActivity` et `AndroidManifest.xml` inclut `USE_BIOMETRIC`.

---

## Compilation iOS (IPA)

Sur macOS avec Xcode installé :

1. Installer les pods iOS :
   ```bash
   cd ios && pod install && cd ..
   ```
2. Configurer votre équipe de signature (*Signing & Capabilities*) dans `ios/Runner.xcworkspace`.
3. Compiler l'archive iOS :
   ```bash
   flutter build ipa --release
   ```
   Fichier généré : `build/ios/ipa/alufab.ipa`

> `ios/Runner/Info.plist` inclut déjà `NSFaceIDUsageDescription` et les localisations `fr`, `ar`, `en`.

---

## Documentation atelier

- [Ajouter une nouvelle série et ses profilés](docs/ADDING_PROFILE_SERIES.md)
- [Configurer et approuver les formules de fabrication](docs/CONFIGURING_FORMULAS.md)
