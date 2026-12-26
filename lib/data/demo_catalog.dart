/// DEMONSTRATION DATA.
///
/// Everything in this file is EXAMPLE data used to demonstrate the
/// application. The parameter values, profile weights, prices and formulas are
/// NOT manufacturer specifications. They are flagged `isDemo = true`,
/// `verified = false` and recipes are NOT approved, so the application shows
/// warnings on every document produced with them.
///
/// Replace them with verified manufacturer data or your own workshop rules
/// (Bibliothèque ▸ Séries) before producing anything.
library;

import '../models/models.dart';
import 'product_catalog.dart';

const demoNote = 'EXEMPLE — données de démonstration non vérifiées. '
    'Remplacer par les données du fabricant ou les règles de l\'atelier.';

const defaultColours = [
  'Blanc RAL 9016',
  'Gris anthracite RAL 7016',
  'Noir RAL 9005',
  'Anodisé naturel',
  'Champagne',
  'Imitation bois',
];

const defaultFinishes = ['Laqué mat', 'Laqué brillant', 'Anodisé', 'Texturé sablé', 'Plaxé'];

class DemoCatalog {
  final List<ProfileSeries> series;
  final List<Profile> profiles;
  final List<GlassType> glassTypes;
  final List<Gasket> gaskets;
  final List<Accessory> accessories;
  final List<ProductModel> models;
  final List<Recipe> recipes;

  DemoCatalog._(this.series, this.profiles, this.glassTypes, this.gaskets, this.accessories, this.models,
      this.recipes);

  static const hingedSeriesId = 1;
  static const slidingSeriesId = 2;
  static const cabinetSeriesId = 3;

  factory DemoCatalog.build() {
    final models = builtInProductModels();

    SeriesParam p(String key, double v, String label) =>
        SeriesParam(key: key, value: v, label: 'EXEMPLE — $label', verified: false, source: 'Démo');

    final series = <ProfileSeries>[
      ProfileSeries(
        id: hingedSeriesId,
        name: 'DEMO Battant (exemple)',
        manufacturer: 'Exemple',
        kind: 'hinged',
        isDemo: true,
        notes: demoNote,
        params: [
          p('FRW', 50, 'Largeur vue du dormant'),
          p('SOV', 8, 'Recouvrement ouvrant / dormant (par côté)'),
          p('MGAP', 4, 'Jeu entre vantaux'),
          p('MUL', 70, 'Largeur vue meneau / traverse'),
          p('GDW', 90, 'Déduction vitrage sur largeur ouvrant (total)'),
          p('GDH', 90, 'Déduction vitrage sur hauteur ouvrant (total)'),
          p('BDD', 80, 'Déduction parclose sur cote ouvrant (total)'),
          p('FGD', 10, 'Jeu vitrage fixe dans feuillure (total)'),
        ],
      ),
      ProfileSeries(
        id: slidingSeriesId,
        name: 'DEMO Coulissant (exemple)',
        manufacturer: 'Exemple',
        kind: 'sliding',
        isDemo: true,
        notes: demoNote,
        params: [
          p('FDW', 50, 'Déduction largeur vantaux (total)'),
          p('FDH', 60, 'Déduction hauteur vantaux'),
          p('OVL', 30, 'Recouvrement chicane'),
          p('SGW', 70, 'Déduction vitrage largeur vantail'),
          p('SGH', 90, 'Déduction vitrage hauteur vantail'),
        ],
      ),
      ProfileSeries(
        id: cabinetSeriesId,
        name: 'DEMO Meuble (exemple)',
        manufacturer: 'Exemple',
        kind: 'cabinet',
        isDemo: true,
        notes: demoNote,
        params: [
          p('CPW', 20, 'Section tube structure'),
          p('EGAP', 2, 'Jeu périphérique porte'),
          p('DGAP', 3, 'Jeu entre portes'),
          p('OVC', 20, 'Recouvrement portes coulissantes'),
          p('DPD', 40, 'Déduction remplissage porte (total)'),
          p('BPD', 10, 'Déduction panneau de fond (total)'),
          p('SHD', 5, 'Jeu étagère'),
        ],
      ),
      // Organisational series (empty: to be filled with manufacturer data).
      for (final (i, n) in ['Série 20', 'Série 30', 'Série 40', 'Série 45', 'Série 50', 'Série 60',
        'Série coulissante', 'Série personnalisée'].indexed)
        ProfileSeries(
          id: 10 + i,
          name: n,
          kind: n.contains('coulissante') ? 'sliding' : (n.contains('personnalisée') ? 'custom' : 'mixed'),
          notes: 'Catégorie organisationnelle — ajouter les profilés et règles du fabricant.',
        ),
    ];

    var pid = 0;
    Profile pr(int sid, String ref, String name, ProfileCategory cat, double kgm, double ppm, double angle) =>
        Profile(
          id: ++pid,
          seriesId: sid,
          reference: ref,
          name: name,
          manufacturer: 'Exemple',
          category: cat,
          barLength: 6000,
          weightPerM: kgm,
          pricePerM: ppm,
          cutAngle: angle,
          colours: [...defaultColours],
          verified: false,
          isDemo: true,
          notes: demoNote,
        );

    final profiles = <Profile>[
      pr(1, 'DEMO-B-D01', 'Dormant', ProfileCategory.frame, 1.10, 75, 45), // 1
      pr(1, 'DEMO-B-O01', 'Ouvrant', ProfileCategory.sash, 1.25, 85, 45), // 2
      pr(1, 'DEMO-B-P01', 'Parclose', ProfileCategory.glassBead, 0.25, 18, 45), // 3
      pr(1, 'DEMO-B-M01', 'Meneau', ProfileCategory.mullion, 1.30, 90, 90), // 4
      pr(1, 'DEMO-B-T01', 'Traverse', ProfileCategory.transom, 1.30, 90, 90), // 5
      pr(1, 'DEMO-B-B01', 'Battement', ProfileCategory.interlock, 0.45, 35, 90), // 6
      pr(2, 'DEMO-C-R01', 'Rail haut / bas', ProfileCategory.slidingRail, 1.05, 70, 45), // 7
      pr(2, 'DEMO-C-D01', 'Montant dormant', ProfileCategory.frame, 0.85, 60, 45), // 8
      pr(2, 'DEMO-C-O01', 'Traverse vantail', ProfileCategory.sash, 0.90, 65, 90), // 9
      pr(2, 'DEMO-C-O02', 'Montant latéral vantail', ProfileCategory.sash, 0.95, 68, 90), // 10
      pr(2, 'DEMO-C-C01', 'Montant chicane', ProfileCategory.interlock, 1.00, 72, 90), // 11
      pr(3, 'DEMO-M-S01', 'Tube structure meuble', ProfileCategory.cabinet, 0.45, 30, 90), // 12
      pr(3, 'DEMO-M-P01', 'Cadre de porte meuble', ProfileCategory.cabinet, 0.40, 32, 45), // 13
      pr(3, 'DEMO-M-R01', 'Rail coulissant meuble', ProfileCategory.slidingRail, 0.30, 25, 90), // 14
    ];

    GlassType g(int id, String name, FillingKind k, double t, String comp, double price, double kgm2) => GlassType(
        id: id, name: name, kind: k, thickness: t, composition: comp, pricePerM2: price, weightPerM2: kgm2, isDemo: true, notes: demoNote);
    final glassTypes = <GlassType>[
      g(1, 'Verre clair 4 mm', FillingKind.single, 4, '4', 120, 10),
      g(2, 'Verre clair 6 mm', FillingKind.single, 6, '6', 170, 15),
      g(3, 'Double vitrage 4/16/4', FillingKind.doubleGlazing, 24, '4/16/4', 380, 20),
      g(4, 'Verre trempé 8 mm', FillingKind.tempered, 8, '8', 420, 20),
      g(5, 'Verre feuilleté 44.2', FillingKind.laminated, 8.8, '44.2', 450, 21),
      g(6, 'Verre imprimé décoratif 4 mm', FillingKind.decorative, 4, '4', 160, 10),
      g(7, 'Miroir 4 mm', FillingKind.mirror, 4, '4', 200, 10),
      g(8, 'Panneau composite ACP 4 mm', FillingKind.composite, 4, '0.3/3.4/0.3', 260, 5.5),
      g(9, 'Panneau mélaminé 18 mm', FillingKind.custom, 18, '18', 180, 12),
      g(10, 'Panneau de fond HDF 3 mm', FillingKind.custom, 3, '3', 60, 2.6),
    ];

    Gasket gk(int id, String ref, String name, GasketType t, double price, String compat) => Gasket(
        id: id, reference: ref, name: name, type: t, pricePerM: price, wastePercent: 5, compatibleProfiles: compat, isDemo: true, notes: demoNote);
    final gaskets = <Gasket>[
      gk(1, 'DEMO-JV01', 'Joint de vitrage EPDM', GasketType.glazing, 4, 'DEMO-B-O01, DEMO-B-P01'),
      gk(2, 'DEMO-JF01', 'Joint de frappe dormant', GasketType.frameSeal, 5, 'DEMO-B-D01'),
      gk(3, 'DEMO-JO01', 'Joint d\'ouvrant', GasketType.sashSeal, 5, 'DEMO-B-O01'),
      gk(4, 'DEMO-BR01', 'Joint brosse coulissant', GasketType.brush, 3, 'DEMO-C-O01, DEMO-C-O02, DEMO-C-C01'),
      gk(5, 'DEMO-JE01', 'Bourrelet d\'étanchéité', GasketType.weatherStrip, 4, ''),
      gk(6, 'DEMO-EP01', 'Joint EPDM vitrage coulissant', GasketType.epdm, 4, 'DEMO-C-O01, DEMO-C-O02'),
    ];

    Accessory a(int id, String ref, String name, AccessoryCategory c, double price) => Accessory(
        id: id, reference: ref, name: name, category: c, unitPrice: price, isDemo: true, notes: demoNote);
    final accessories = <Accessory>[
      a(1, 'DEMO-PAU', 'Paumelle', AccessoryCategory.hinge, 35),
      a(2, 'DEMO-POI', 'Poignée de fenêtre', AccessoryCategory.handle, 45),
      a(3, 'DEMO-PPO', 'Poignée de porte (béquille)', AccessoryCategory.handle, 120),
      a(4, 'DEMO-SER', 'Serrure de porte', AccessoryCategory.lock, 180),
      a(5, 'DEMO-CYL', 'Cylindre européen', AccessoryCategory.cylinder, 90),
      a(6, 'DEMO-CRE', 'Crémone', AccessoryCategory.lock, 110),
      a(7, 'DEMO-ROU', 'Roulette coulissant', AccessoryCategory.roller, 25),
      a(8, 'DEMO-FER', 'Fermeture coulissant', AccessoryCategory.lock, 60),
      a(9, 'DEMO-PCU', 'Poignée cuvette', AccessoryCategory.handle, 20),
      a(10, 'DEMO-EQU', 'Équerre d\'assemblage', AccessoryCategory.cornerConnector, 6),
      a(11, 'DEMO-VIS', 'Vis inox', AccessoryCategory.screw, 0.5),
      a(12, 'DEMO-PAT', 'Patte de fixation', AccessoryCategory.bracket, 3),
      a(13, 'DEMO-EMB', 'Embout', AccessoryCategory.endCap, 2),
      a(14, 'DEMO-CAL', 'Cale de vitrage', AccessoryCategory.glassSupport, 1),
      a(15, 'DEMO-GUI', 'Guide coulissant', AccessoryCategory.slidingGuide, 8),
      a(16, 'DEMO-CHM', 'Charnière de meuble', AccessoryCategory.cabinetHinge, 15),
      a(17, 'DEMO-TAQ', 'Taquet d\'étagère', AccessoryCategory.shelfSupport, 1),
      a(18, 'DEMO-AIM', 'Loqueteau magnétique', AccessoryCategory.magneticCatch, 8),
      a(19, 'DEMO-KOB', 'Kit ferrure oscillo-battant', AccessoryCategory.hinge, 650),
      a(20, 'DEMO-CPS', 'Compas de projection', AccessoryCategory.hinge, 90),
      a(21, 'DEMO-RLM', 'Kit rail + roulettes meuble', AccessoryCategory.slidingGuide, 120),
      a(22, 'DEMO-PMB', 'Poignée de meuble', AccessoryCategory.handle, 25),
      a(23, 'DEMO-BRS', 'Brosse d\'étanchéité (pièce)', AccessoryCategory.brushSeal, 2),
      a(24, 'DEMO-JCA', 'Joint caoutchouc d\'angle', AccessoryCategory.rubberSeal, 1),
    ];

    var rid = 0;
    final recipes = <Recipe>[];
    for (final model in models) {
      final r = _demoRecipe(model, ++rid);
      if (r != null) {
        recipes.add(r);
      } else {
        rid--;
      }
    }
    return DemoCatalog._(series, profiles, glassTypes, gaskets, accessories, models, recipes);
  }

  // Profile ids (see list above).
  static const _bFrame = 1, _bSash = 2, _bBead = 3, _bMullion = 4, _bTransom = 5, _bInterlock = 6;
  static const _cRail = 7, _cFrame = 8, _cSashRail = 9, _cSashStile = 10, _cInterlock = 11;
  static const _mTube = 12, _mDoor = 13, _mRail = 14;

  static Recipe? _demoRecipe(ProductModel model, int id) {
    switch (model.drawingType) {
      case DrawingType.hinged:
      case DrawingType.tiltTurn:
      case DrawingType.topHung:
        return _hinged(model, id);
      case DrawingType.sliding:
        return _sliding(model, id);
      case DrawingType.fixed:
        return _fixed(model, id);
      case DrawingType.partition:
        return model.flag('door') ? _partitionDoor(model, id) : _fixed(model, id);
      case DrawingType.cabinet:
        return _cabinet(model, id);
    }
  }

  static Recipe _base(ProductModel model, int id, int seriesId) => Recipe(
        id: id,
        productModelId: model.id!,
        seriesId: seriesId,
        name: 'DEMO — ${model.nameFr}',
        isDemo: true,
        approved: false,
        notes: '$demoNote Formules d\'exemple : à valider par le responsable d\'atelier.',
      );

  static Recipe _hinged(ProductModel model, int id) {
    final r = _base(model, id, hingedSeriesId);
    final transom = model.flag('transom');
    final side = model.flag('sidePanel');
    final door = model.flag('door');
    r.variables.addAll([
      RecipeVariable(name: 'OW', formula: side ? 'W - 2*FRW - SPW - MUL/2' : 'W - 2*FRW', description: 'Largeur tableau ouvrants'),
      RecipeVariable(name: 'OH', formula: transom ? 'H - FRW - TH - MUL/2' : 'H - 2*FRW', description: 'Hauteur tableau ouvrants'),
      RecipeVariable(name: 'SW', formula: '(OW + 2*SOV - (N-1)*MGAP) / N', description: 'Largeur ouvrant'),
      RecipeVariable(name: 'SH', formula: 'OH + 2*SOV', description: 'Hauteur ouvrant'),
    ]);
    r.profileLines.addAll([
      ProfileLine(label: 'Dormant horizontal', profileId: _bFrame, lengthFormula: 'W', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Dormant vertical', profileId: _bFrame, lengthFormula: 'H', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Ouvrant horizontal', profileId: _bSash, lengthFormula: 'SW', qtyFormula: '2*N', angleA: 45, angleB: 45),
      ProfileLine(label: 'Ouvrant vertical', profileId: _bSash, lengthFormula: 'SH', qtyFormula: '2*N', angleA: 45, angleB: 45),
      ProfileLine(label: 'Parclose horizontale', profileId: _bBead, lengthFormula: 'SW - BDD', qtyFormula: '2*N', angleA: 45, angleB: 45),
      ProfileLine(label: 'Parclose verticale', profileId: _bBead, lengthFormula: 'SH - BDD', qtyFormula: '2*N', angleA: 45, angleB: 45),
      ProfileLine(label: 'Battement', profileId: _bInterlock, lengthFormula: 'SH', qtyFormula: 'N-1', condition: 'N > 1'),
    ]);
    if (transom) {
      r.profileLines.addAll([
        ProfileLine(label: 'Traverse imposte', profileId: _bTransom, lengthFormula: 'W - 2*FRW', qtyFormula: '1'),
        ProfileLine(label: 'Parclose imposte H', profileId: _bBead, lengthFormula: 'W - 2*FRW', qtyFormula: '2', angleA: 45, angleB: 45),
        ProfileLine(label: 'Parclose imposte V', profileId: _bBead, lengthFormula: 'TH - FRW - MUL/2', qtyFormula: '2', angleA: 45, angleB: 45),
      ]);
    }
    if (side) {
      r.profileLines.addAll([
        ProfileLine(label: 'Meneau fixe latéral', profileId: _bMullion, lengthFormula: 'H - 2*FRW', qtyFormula: '1'),
        ProfileLine(label: 'Parclose fixe H', profileId: _bBead, lengthFormula: 'SPW - FRW - MUL/2', qtyFormula: '2', angleA: 45, angleB: 45),
        ProfileLine(label: 'Parclose fixe V', profileId: _bBead, lengthFormula: 'H - 2*FRW', qtyFormula: '2', angleA: 45, angleB: 45),
      ]);
    }
    r.glassLines.add(GlassLine(
        label: model.flag('panelFill') ? 'Panneau ouvrant' : 'Vitrage ouvrant',
        widthFormula: 'SW - GDW',
        heightFormula: 'SH - GDH',
        qtyFormula: 'N'));
    if (transom) {
      r.glassLines.add(GlassLine(
          label: 'Vitrage imposte', widthFormula: 'W - 2*FRW - FGD', heightFormula: 'TH - FRW - MUL/2 - FGD', qtyFormula: '1'));
    }
    if (side) {
      r.glassLines.add(GlassLine(
          label: 'Vitrage fixe latéral', widthFormula: 'SPW - FRW - MUL/2 - FGD', heightFormula: 'H - 2*FRW - FGD', qtyFormula: '1'));
    }
    r.gasketLines.addAll([
      GasketLine(
          label: 'Joint de vitrage (2 faces)',
          gasketId: 1,
          lengthFormula: '4*((SW - GDW) + (SH - GDH))*N'
              '${transom ? ' + 4*((W - 2*FRW - FGD) + (TH - FRW - MUL/2 - FGD))' : ''}'
              '${side ? ' + 4*((SPW - FRW - MUL/2 - FGD) + (H - 2*FRW - FGD))' : ''}'),
      GasketLine(label: 'Joint de frappe dormant', gasketId: 2, lengthFormula: '2*(OW + OH)'),
      GasketLine(label: 'Joint d\'ouvrant', gasketId: 3, lengthFormula: '2*(SW + SH)*N'),
    ]);
    final panes = 'N${transom ? ' + 1' : ''}${side ? ' + 1' : ''}';
    if (model.drawingType == DrawingType.tiltTurn) {
      r.accessoryLines.add(AccessoryLine(label: 'Kit oscillo-battant', accessoryId: 19, qtyFormula: 'N'));
      r.accessoryLines.add(AccessoryLine(label: 'Poignée', accessoryId: 2, qtyFormula: 'N'));
    } else if (model.drawingType == DrawingType.topHung) {
      r.accessoryLines.add(AccessoryLine(label: 'Compas de projection', accessoryId: 20, qtyFormula: '2*N'));
      r.accessoryLines.add(AccessoryLine(label: 'Poignée', accessoryId: 2, qtyFormula: 'N'));
    } else {
      r.accessoryLines.add(AccessoryLine(
          label: 'Paumelles (3 si ouvrant > 1600 mm ou vitrage > 40 kg)',
          accessoryId: 1,
          qtyFormula: 'N * if(SH > 1600 || GWMAX > 40, 3, 2)'));
      if (door) {
        r.accessoryLines.addAll([
          AccessoryLine(label: 'Poignée de porte', accessoryId: 3, qtyFormula: '1'),
          AccessoryLine(label: 'Serrure', accessoryId: 4, qtyFormula: '1'),
          AccessoryLine(label: 'Cylindre', accessoryId: 5, qtyFormula: '1'),
        ]);
      } else {
        r.accessoryLines.addAll([
          AccessoryLine(label: 'Poignée', accessoryId: 2, qtyFormula: '1'),
          AccessoryLine(label: 'Crémone', accessoryId: 6, qtyFormula: '1', condition: 'N > 1'),
        ]);
      }
    }
    r.accessoryLines.addAll([
      AccessoryLine(label: 'Équerres d\'assemblage', accessoryId: 10, qtyFormula: '4 + 4*N'),
      AccessoryLine(label: 'Cales de vitrage', accessoryId: 14, qtyFormula: '4*($panes)'),
      AccessoryLine(label: 'Pattes de fixation', accessoryId: 12, qtyFormula: '2*ceil(W/700) + 2*ceil(H/700)'),
      AccessoryLine(label: 'Vis', accessoryId: 11, qtyFormula: '8*N + 2*(2*ceil(W/700) + 2*ceil(H/700))'),
      if (transom || side) AccessoryLine(label: 'Embouts traverse/meneau', accessoryId: 13, qtyFormula: '2'),
    ]);
    return r;
  }

  static Recipe _sliding(ProductModel model, int id) {
    final r = _base(model, id, slidingSeriesId);
    r.variables.addAll([
      RecipeVariable(name: 'SW', formula: '(W - FDW + (N-1)*OVL) / N', description: 'Largeur vantail'),
      RecipeVariable(name: 'SH', formula: 'H - FDH', description: 'Hauteur vantail'),
      RecipeVariable(name: 'GW_', formula: 'SW - SGW', description: 'Largeur vitrage'),
      RecipeVariable(name: 'GH_', formula: 'SH - SGH', description: 'Hauteur vitrage'),
    ]);
    r.profileLines.addAll([
      ProfileLine(label: 'Rail haut', profileId: _cRail, lengthFormula: 'W', qtyFormula: '1', angleA: 45, angleB: 45),
      ProfileLine(label: 'Rail bas', profileId: _cRail, lengthFormula: 'W', qtyFormula: '1', angleA: 45, angleB: 45),
      ProfileLine(label: 'Montant dormant', profileId: _cFrame, lengthFormula: 'H', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Traverse vantail', profileId: _cSashRail, lengthFormula: 'SW', qtyFormula: '2*N'),
      ProfileLine(label: 'Montant latéral vantail', profileId: _cSashStile, lengthFormula: 'SH', qtyFormula: '2*N - 2*(N-1)'),
      ProfileLine(label: 'Montant chicane', profileId: _cInterlock, lengthFormula: 'SH', qtyFormula: '2*(N-1)', condition: 'N > 1'),
    ]);
    r.glassLines.add(GlassLine(label: 'Vitrage vantail', widthFormula: 'GW_', heightFormula: 'GH_', qtyFormula: 'N'));
    r.gasketLines.addAll([
      GasketLine(label: 'Joint brosse', gasketId: 4, lengthFormula: '2*(SW + SH)*N'),
      GasketLine(label: 'Joint EPDM vitrage', gasketId: 6, lengthFormula: '2*(GW_ + GH_)*N'),
    ]);
    r.accessoryLines.addAll([
      AccessoryLine(label: 'Roulettes (2 par vantail)', accessoryId: 7, qtyFormula: '2*N'),
      AccessoryLine(label: 'Fermeture', accessoryId: 8, qtyFormula: 'ceil(N/2)'),
      AccessoryLine(label: 'Poignées cuvette', accessoryId: 9, qtyFormula: 'N'),
      AccessoryLine(label: 'Guides', accessoryId: 15, qtyFormula: '2*N'),
      AccessoryLine(label: 'Équerres dormant', accessoryId: 10, qtyFormula: '4'),
      AccessoryLine(label: 'Embouts', accessoryId: 13, qtyFormula: '2*K'),
      AccessoryLine(label: 'Cales de vitrage', accessoryId: 14, qtyFormula: '4*N'),
      AccessoryLine(label: 'Vis', accessoryId: 11, qtyFormula: '8*N + 8'),
    ]);
    return r;
  }

  static Recipe _fixed(ProductModel model, int id) {
    final r = _base(model, id, hingedSeriesId);
    final hasRows = model.extraParams.any((e) => e.key == 'R');
    r.variables.addAll([
      if (!hasRows) RecipeVariable(name: 'RW', formula: '1', description: 'Nombre de rangées'),
      if (hasRows) RecipeVariable(name: 'RW', formula: 'R', description: 'Nombre de rangées'),
      RecipeVariable(name: 'CW', formula: '(W - 2*FRW - (N-1)*MUL) / N', description: 'Largeur case'),
      RecipeVariable(name: 'CH', formula: '(H - 2*FRW - (RW-1)*MUL) / RW', description: 'Hauteur case'),
    ]);
    r.profileLines.addAll([
      ProfileLine(label: 'Dormant horizontal', profileId: _bFrame, lengthFormula: 'W', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Dormant vertical', profileId: _bFrame, lengthFormula: 'H', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Meneau', profileId: _bMullion, lengthFormula: 'H - 2*FRW', qtyFormula: 'N-1', condition: 'N > 1'),
      ProfileLine(label: 'Traverse', profileId: _bTransom, lengthFormula: 'CW', qtyFormula: '(RW-1)*N', condition: 'RW > 1'),
      ProfileLine(label: 'Parclose horizontale', profileId: _bBead, lengthFormula: 'CW', qtyFormula: '2*N*RW', angleA: 45, angleB: 45),
      ProfileLine(label: 'Parclose verticale', profileId: _bBead, lengthFormula: 'CH', qtyFormula: '2*N*RW', angleA: 45, angleB: 45),
    ]);
    r.glassLines.add(GlassLine(label: 'Vitrage fixe', widthFormula: 'CW - FGD', heightFormula: 'CH - FGD', qtyFormula: 'N*RW'));
    r.gasketLines.addAll([
      GasketLine(label: 'Joint de vitrage (2 faces)', gasketId: 1, lengthFormula: '4*((CW - FGD) + (CH - FGD))*N*RW'),
    ]);
    r.accessoryLines.addAll([
      AccessoryLine(label: 'Équerres d\'assemblage', accessoryId: 10, qtyFormula: '4'),
      AccessoryLine(label: 'Cales de vitrage', accessoryId: 14, qtyFormula: '4*N*RW'),
      AccessoryLine(label: 'Embouts meneau / traverse', accessoryId: 13, qtyFormula: '2*(N-1) + 2*(RW-1)*N'),
      AccessoryLine(label: 'Pattes de fixation', accessoryId: 12, qtyFormula: '2*ceil(W/700) + 2*ceil(H/700)'),
      AccessoryLine(label: 'Vis', accessoryId: 11, qtyFormula: '4*(2*ceil(W/700) + 2*ceil(H/700))'),
    ]);
    return r;
  }

  static Recipe _partitionDoor(ProductModel model, int id) {
    final r = _base(model, id, hingedSeriesId);
    r.variables.addAll([
      RecipeVariable(name: 'NF', formula: 'N - 1', description: 'Nombre de vitrages fixes'),
      RecipeVariable(name: 'SW', formula: 'DW - FRW - MUL/2 + 2*SOV', description: 'Largeur ouvrant porte'),
      RecipeVariable(name: 'SH', formula: 'H - 2*FRW + 2*SOV', description: 'Hauteur ouvrant porte'),
      RecipeVariable(name: 'FZ', formula: 'W - DW - FRW - MUL/2', description: 'Largeur zone fixe'),
      RecipeVariable(name: 'CW', formula: '(FZ - (NF-1)*MUL) / NF', description: 'Largeur case fixe'),
      RecipeVariable(name: 'CH', formula: 'H - 2*FRW', description: 'Hauteur case fixe'),
    ]);
    r.profileLines.addAll([
      ProfileLine(label: 'Dormant horizontal', profileId: _bFrame, lengthFormula: 'W', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Dormant vertical', profileId: _bFrame, lengthFormula: 'H', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Meneau', profileId: _bMullion, lengthFormula: 'H - 2*FRW', qtyFormula: 'N-1'),
      ProfileLine(label: 'Ouvrant porte horizontal', profileId: _bSash, lengthFormula: 'SW', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Ouvrant porte vertical', profileId: _bSash, lengthFormula: 'SH', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Parclose porte H', profileId: _bBead, lengthFormula: 'SW - BDD', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Parclose porte V', profileId: _bBead, lengthFormula: 'SH - BDD', qtyFormula: '2', angleA: 45, angleB: 45),
      ProfileLine(label: 'Parclose fixe H', profileId: _bBead, lengthFormula: 'CW', qtyFormula: '2*NF', angleA: 45, angleB: 45),
      ProfileLine(label: 'Parclose fixe V', profileId: _bBead, lengthFormula: 'CH', qtyFormula: '2*NF', angleA: 45, angleB: 45),
    ]);
    r.glassLines.addAll([
      GlassLine(label: 'Vitrage porte', widthFormula: 'SW - GDW', heightFormula: 'SH - GDH', qtyFormula: '1'),
      GlassLine(label: 'Vitrage fixe', widthFormula: 'CW - FGD', heightFormula: 'CH - FGD', qtyFormula: 'NF'),
    ]);
    r.gasketLines.addAll([
      GasketLine(
          label: 'Joint de vitrage (2 faces)',
          gasketId: 1,
          lengthFormula: '4*((SW - GDW) + (SH - GDH)) + 4*((CW - FGD) + (CH - FGD))*NF'),
      GasketLine(label: 'Joint d\'ouvrant', gasketId: 3, lengthFormula: '2*(SW + SH)'),
    ]);
    r.accessoryLines.addAll([
      AccessoryLine(label: 'Paumelles', accessoryId: 1, qtyFormula: 'if(SH > 1600 || GWMAX > 40, 3, 2)'),
      AccessoryLine(label: 'Poignée de porte', accessoryId: 3, qtyFormula: '1'),
      AccessoryLine(label: 'Serrure', accessoryId: 4, qtyFormula: '1'),
      AccessoryLine(label: 'Cylindre', accessoryId: 5, qtyFormula: '1'),
      AccessoryLine(label: 'Équerres d\'assemblage', accessoryId: 10, qtyFormula: '8'),
      AccessoryLine(label: 'Cales de vitrage', accessoryId: 14, qtyFormula: '4*N'),
      AccessoryLine(label: 'Embouts meneau', accessoryId: 13, qtyFormula: '2*(N-1)'),
      AccessoryLine(label: 'Vis', accessoryId: 11, qtyFormula: '24 + 4*N'),
    ]);
    return r;
  }

  static Recipe _cabinet(ProductModel model, int id) {
    final r = _base(model, id, cabinetSeriesId);
    final sliding = model.flag('slidingDoors');
    r.variables.addAll([
      RecipeVariable(
          name: 'DWD',
          formula: sliding ? '(W - 2*CPW + (ND-1)*OVC) / max(ND,1)' : '(W - 2*EGAP - (ND-1)*DGAP) / max(ND,1)',
          description: 'Largeur porte'),
      RecipeVariable(name: 'DHD', formula: sliding ? 'H - 2*CPW' : 'H - 2*EGAP', description: 'Hauteur porte'),
      RecipeVariable(name: 'IW', formula: 'W - 2*CPW', description: 'Largeur intérieure'),
      RecipeVariable(name: 'IDP', formula: 'D - 2*CPW', description: 'Profondeur intérieure'),
      RecipeVariable(name: 'CMW', formula: '(IW - (C-1)*CPW) / C', description: 'Largeur compartiment'),
    ]);
    r.profileLines.addAll([
      ProfileLine(label: 'Montant structure', profileId: _mTube, lengthFormula: 'H', qtyFormula: '4'),
      ProfileLine(label: 'Traverse largeur', profileId: _mTube, lengthFormula: 'IW', qtyFormula: '4'),
      ProfileLine(label: 'Traverse profondeur', profileId: _mTube, lengthFormula: 'IDP', qtyFormula: '4'),
      ProfileLine(label: 'Séparation compartiment', profileId: _mTube, lengthFormula: 'H - 2*CPW', qtyFormula: '2*(C-1)', condition: 'C > 1'),
      ProfileLine(label: 'Cadre porte horizontal', profileId: _mDoor, lengthFormula: 'DWD', qtyFormula: '2*ND', angleA: 45, angleB: 45, condition: 'ND > 0'),
      ProfileLine(label: 'Cadre porte vertical', profileId: _mDoor, lengthFormula: 'DHD', qtyFormula: '2*ND', angleA: 45, angleB: 45, condition: 'ND > 0'),
      if (sliding) ProfileLine(label: 'Rail coulissant haut / bas', profileId: _mRail, lengthFormula: 'IW', qtyFormula: '2'),
    ]);
    r.glassLines.addAll([
      GlassLine(label: 'Remplissage porte', widthFormula: 'DWD - DPD', heightFormula: 'DHD - DPD', qtyFormula: 'ND', condition: 'ND > 0'),
      GlassLine(label: 'Panneau de fond', source: GlassSource.backPanel, widthFormula: 'W - BPD', heightFormula: 'H - BPD', qtyFormula: '1'),
      GlassLine(label: 'Étagère', source: GlassSource.shelf, widthFormula: 'CMW - SHD', heightFormula: 'IDP - SHD', qtyFormula: 'S*C', condition: 'S > 0'),
    ]);
    r.gasketLines.add(GasketLine(
        label: 'Joint de vitrage portes', gasketId: 1, lengthFormula: '2*((DWD - DPD) + (DHD - DPD))*ND', condition: 'ND > 0'));
    r.accessoryLines.addAll([
      if (!sliding) ...[
        AccessoryLine(label: 'Charnières (3 si porte > 900 mm)', accessoryId: 16, qtyFormula: 'ND * if(DHD > 900, 3, 2)'),
        AccessoryLine(label: 'Loqueteaux magnétiques', accessoryId: 18, qtyFormula: 'ND'),
      ],
      if (sliding) AccessoryLine(label: 'Kit rail + roulettes', accessoryId: 21, qtyFormula: 'ND'),
      AccessoryLine(label: 'Poignées', accessoryId: 22, qtyFormula: 'ND'),
      AccessoryLine(label: 'Taquets d\'étagère', accessoryId: 17, qtyFormula: '4*S*C'),
      AccessoryLine(label: 'Équerres / connecteurs', accessoryId: 10, qtyFormula: '8 + 4*ND + 4*(C-1)'),
      AccessoryLine(label: 'Embouts', accessoryId: 13, qtyFormula: '4'),
      AccessoryLine(label: 'Vis', accessoryId: 11, qtyFormula: '16 + 8*ND'),
    ]);
    return r;
  }
}

/// Demonstration projects (clearly labelled).
List<(Project, List<ProjectItem>)> demoProjects(DemoCatalog c) {
  int modelId(String code) => c.models.firstWhere((m) => m.code == code).id!;
  return [
    (
      Project(
        reference: 'DEMO-001',
        name: 'DEMO — Villa (exemple)',
        customerName: 'Client exemple',
        customerPhone: '06 00 00 00 00',
        customerAddress: 'Adresse exemple, Casablanca',
        status: ProjectStatus.quotation,
        isDemo: true,
        notes: 'Projet de démonstration. Les résultats utilisent des formules d\'exemple non vérifiées.',
        costs: CostSettings(labour: 1500, transport: 300, wastePercent: 3, marginPercent: 30),
      ),
      [
        ProjectItem(productModelId: modelId('win_double'), seriesId: DemoCatalog.hingedSeriesId, label: 'Fenêtre chambre', width: 1200, height: 1250, quantity: 2, panels: 2, glassTypeId: 3, colour: defaultColours[0], finish: defaultFinishes[0], openingDirection: 'inward'),
        ProjectItem(productModelId: modelId('win_sliding2'), seriesId: DemoCatalog.slidingSeriesId, label: 'Coulissant salon', width: 1800, height: 1400, quantity: 1, panels: 2, tracks: 2, glassTypeId: 1, colour: defaultColours[0], finish: defaultFinishes[0], openingDirection: 'left'),
        ProjectItem(productModelId: modelId('door_single'), seriesId: DemoCatalog.hingedSeriesId, label: 'Porte entrée service', width: 900, height: 2150, quantity: 1, panels: 1, glassTypeId: 5, colour: defaultColours[1], finish: defaultFinishes[0], openingDirection: 'right'),
      ]
    ),
    (
      Project(
        reference: 'DEMO-002',
        name: 'DEMO — Cuisine (exemple)',
        customerName: 'Client exemple',
        status: ProjectStatus.draft,
        isDemo: true,
        notes: 'Projet de démonstration. Les résultats utilisent des formules d\'exemple non vérifiées.',
        costs: CostSettings(labour: 800, transport: 150, marginPercent: 25, mode: PricingMode.margin),
      ),
      [
        ProjectItem(productModelId: modelId('cab_wall'), seriesId: DemoCatalog.cabinetSeriesId, label: 'Meuble haut', width: 800, height: 700, depth: 320, quantity: 3, doors: 2, shelves: 1, compartments: 1, glassTypeId: 8, backPanelTypeId: 10, shelfMaterialId: 9, colour: defaultColours[0], finish: defaultFinishes[1]),
        ProjectItem(productModelId: modelId('cab_glass'), seriesId: DemoCatalog.cabinetSeriesId, label: 'Vitrine', width: 800, height: 700, depth: 320, quantity: 1, doors: 2, shelves: 2, compartments: 1, glassTypeId: 6, backPanelTypeId: 10, shelfMaterialId: 2, colour: defaultColours[0], finish: defaultFinishes[1]),
      ]
    ),
  ];
}
