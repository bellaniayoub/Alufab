/// Built-in product model catalogue (data, not code: models reuse the
/// generic drawing generators and can be extended in the database).
library;

import '../models/models.dart';

List<ProductModel> builtInProductModels() {
  var id = 0;
  ProductModel m(String code, ProductCategory cat, DrawingType dt, String fr, String en, String ar,
          {Map<String, dynamic>? defaults, Map<String, dynamic>? flags, List<ExtraParam>? extra}) =>
      ProductModel(
        id: ++id,
        code: code,
        category: cat,
        drawingType: dt,
        nameFr: fr,
        nameEn: en,
        nameAr: ar,
        defaults: defaults,
        flags: flags,
        extraParams: extra,
      );

  final th = ExtraParam(
      key: 'TH', labelFr: 'Hauteur imposte (mm)', labelEn: 'Transom height (mm)', labelAr: 'ارتفاع الجزء العلوي الثابت (مم)', defaultValue: 400);
  ExtraParam spw() => ExtraParam(
      key: 'SPW', labelFr: 'Largeur fixe latéral (mm)', labelEn: 'Side panel width (mm)', labelAr: 'عرض الجزء الجانبي الثابت (مم)', defaultValue: 400);
  final rows = ExtraParam(key: 'R', labelFr: 'Nombre de rangées', labelEn: 'Number of rows', labelAr: 'عدد الصفوف', defaultValue: 2);
  final dw = ExtraParam(key: 'DW', labelFr: 'Largeur zone porte (mm)', labelEn: 'Door zone width (mm)', labelAr: 'عرض منطقة الباب (مم)', defaultValue: 1000);

  const door = ProductCategory.door;
  const win = ProductCategory.window;
  const swin = ProductCategory.slidingWindow;
  const sdoor = ProductCategory.slidingDoor;
  const cab = ProductCategory.cabinet;

  return [
    // Doors
    m('door_single', door, DrawingType.hinged, 'Porte battante 1 vantail', 'Single-leaf hinged door', 'باب مفصلي بدرفة واحدة',
        defaults: {'W': 900, 'H': 2100, 'N': 1}, flags: {'door': true}),
    m('door_double', door, DrawingType.hinged, 'Porte battante 2 vantaux', 'Double-leaf hinged door', 'باب مفصلي بدرفتين',
        defaults: {'W': 1400, 'H': 2100, 'N': 2}, flags: {'door': true}),
    m('door_sliding', door, DrawingType.sliding, 'Porte coulissante', 'Sliding door', 'باب منزلق',
        defaults: {'W': 1800, 'H': 2100, 'N': 2, 'K': 2}, flags: {'door': true}),
    m('door_glass', door, DrawingType.hinged, 'Porte vitrée', 'Glass door', 'باب زجاجي',
        defaults: {'W': 900, 'H': 2100, 'N': 1}, flags: {'door': true, 'fullGlass': true}),
    m('door_panel', door, DrawingType.hinged, 'Porte à panneau aluminium', 'Aluminium panel door', 'باب بلوح ألمنيوم',
        defaults: {'W': 900, 'H': 2100, 'N': 1}, flags: {'door': true, 'panelFill': true}),
    m('door_transom', door, DrawingType.hinged, 'Porte avec imposte fixe', 'Door with upper fixed transom', 'باب مع جزء علوي ثابت',
        defaults: {'W': 900, 'H': 2500, 'N': 1}, flags: {'door': true, 'transom': true}, extra: [th]),
    m('door_side', door, DrawingType.hinged, 'Porte avec fixe latéral', 'Door with fixed side panel', 'باب مع جزء جانبي ثابت',
        defaults: {'W': 1300, 'H': 2100, 'N': 1}, flags: {'door': true, 'sidePanel': true}, extra: [spw()]),
    // Windows
    m('win_single', win, DrawingType.hinged, 'Fenêtre 1 vantail', 'Single-leaf window', 'نافذة بدرفة واحدة',
        defaults: {'W': 600, 'H': 1000, 'N': 1}),
    m('win_double', win, DrawingType.hinged, 'Fenêtre 2 vantaux', 'Double-leaf window', 'نافذة بدرفتين',
        defaults: {'W': 1200, 'H': 1200, 'N': 2}),
    m('win_sliding2', swin, DrawingType.sliding, 'Fenêtre coulissante 2 vantaux', 'Two-panel sliding window', 'نافذة منزلقة بدرفتين',
        defaults: {'W': 1200, 'H': 1000, 'N': 2, 'K': 2}),
    m('win_sliding3', swin, DrawingType.sliding, 'Fenêtre coulissante 3 vantaux', 'Three-panel sliding window', 'نافذة منزلقة بثلاث درفات',
        defaults: {'W': 1800, 'H': 1200, 'N': 3, 'K': 3}),
    m('win_sliding4', swin, DrawingType.sliding, 'Fenêtre coulissante 4 vantaux', 'Four-panel sliding window', 'نافذة منزلقة بأربع درفات',
        defaults: {'W': 2400, 'H': 1200, 'N': 4, 'K': 2}),
    m('win_fixed', win, DrawingType.fixed, 'Fenêtre fixe', 'Fixed window', 'نافذة ثابتة',
        defaults: {'W': 1000, 'H': 1000, 'N': 1}),
    m('win_tilt_turn', win, DrawingType.tiltTurn, 'Fenêtre oscillo-battante', 'Tilt-and-turn window', 'نافذة قلابة ومفصلية',
        defaults: {'W': 700, 'H': 1200, 'N': 1}),
    m('win_top_hung', win, DrawingType.topHung, 'Fenêtre à projection', 'Top-hung window', 'نافذة بفتح علوي',
        defaults: {'W': 800, 'H': 600, 'N': 1}),
    m('win_transom', win, DrawingType.hinged, 'Fenêtre avec imposte fixe', 'Window with fixed transom', 'نافذة مع جزء علوي ثابت',
        defaults: {'W': 1200, 'H': 1600, 'N': 2}, flags: {'transom': true}, extra: [th]),
    // Sliding doors
    m('sdoor_2', sdoor, DrawingType.sliding, 'Baie coulissante 2 vantaux', 'Two-panel sliding door', 'باب منزلق بدرفتين',
        defaults: {'W': 2000, 'H': 2200, 'N': 2, 'K': 2}, flags: {'door': true}),
    m('sdoor_3', sdoor, DrawingType.sliding, 'Baie coulissante 3 vantaux', 'Three-panel sliding door', 'باب منزلق بثلاث درفات',
        defaults: {'W': 2700, 'H': 2200, 'N': 3, 'K': 3}, flags: {'door': true}),
    m('sdoor_4', sdoor, DrawingType.sliding, 'Baie coulissante 4 vantaux', 'Four-panel sliding door', 'باب منزلق بأربع درفات',
        defaults: {'W': 3600, 'H': 2200, 'N': 4, 'K': 2}, flags: {'door': true}),
    // Kitchen cabinets
    m('cab_single', cab, DrawingType.cabinet, 'Meuble 1 porte', 'Single-door cabinet', 'خزانة بباب واحد',
        defaults: {'W': 450, 'H': 700, 'D': 320, 'ND': 1, 'S': 1, 'C': 1}),
    m('cab_double', cab, DrawingType.cabinet, 'Meuble 2 portes', 'Double-door cabinet', 'خزانة ببابين',
        defaults: {'W': 800, 'H': 700, 'D': 320, 'ND': 2, 'S': 1, 'C': 1}),
    m('cab_sliding', cab, DrawingType.cabinet, 'Meuble portes coulissantes', 'Sliding-door cabinet', 'خزانة بأبواب منزلقة',
        defaults: {'W': 1200, 'H': 800, 'D': 400, 'ND': 2, 'S': 1, 'C': 1}, flags: {'slidingDoors': true}),
    m('cab_wall', cab, DrawingType.cabinet, 'Meuble haut (mural)', 'Wall cabinet', 'خزانة علوية',
        defaults: {'W': 800, 'H': 700, 'D': 320, 'ND': 2, 'S': 1, 'C': 1}, flags: {'wall': true}),
    m('cab_base', cab, DrawingType.cabinet, 'Meuble bas', 'Base cabinet', 'خزانة سفلية',
        defaults: {'W': 800, 'H': 850, 'D': 580, 'ND': 2, 'S': 1, 'C': 1}, flags: {'base': true}),
    m('cab_glass', cab, DrawingType.cabinet, 'Meuble façade vitrée', 'Glass-front cabinet', 'خزانة بواجهة زجاجية',
        defaults: {'W': 800, 'H': 700, 'D': 320, 'ND': 2, 'S': 2, 'C': 1}, flags: {'glassFront': true}),
    m('cab_custom', cab, DrawingType.cabinet, 'Meuble aluminium personnalisé', 'Custom aluminium cabinet', 'خزانة ألمنيوم حسب الطلب',
        defaults: {'W': 1000, 'H': 900, 'D': 400, 'ND': 2, 'S': 2, 'C': 2}),
    // Partitions
    m('part_fixed', ProductCategory.partition, DrawingType.partition, 'Cloison vitrée fixe', 'Fixed glass partition', 'حاجز زجاجي ثابت',
        defaults: {'W': 3000, 'H': 2600, 'N': 3}),
    m('part_door', ProductCategory.partition, DrawingType.partition, 'Cloison avec porte', 'Partition with door', 'حاجز مع باب',
        defaults: {'W': 3000, 'H': 2600, 'N': 3}, flags: {'door': true}, extra: [dw]),
    // Fixed glass panels
    m('fix_panel', ProductCategory.fixedPanel, DrawingType.fixed, 'Châssis fixe vitré', 'Fixed glass panel', 'لوح زجاجي ثابت',
        defaults: {'W': 1500, 'H': 1500, 'N': 1}),
    m('fix_grid', ProductCategory.fixedPanel, DrawingType.fixed, 'Châssis fixe à petits bois', 'Fixed panel with grid', 'لوح ثابت بشبكة',
        defaults: {'W': 2000, 'H': 1500, 'N': 2}, extra: [rows]),
  ];
}
