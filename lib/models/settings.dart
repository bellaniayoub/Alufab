/// Workshop settings persisted locally (SQLite settings table + SharedPreferences).
library;

import '../engine/cutting_optimizer.dart';
import '../models/enums.dart';

class WorkshopSettings {
  String workshopName;
  String workshopAddress;
  String workshopPhone;
  String workshopEmail;
  String workshopTaxId;
  String? logoPath;
  String quotationTerms;
  String language; // fr | ar | en
  String themeMode; // system | light | dark
  String currency; // MAD
  double defaultTaxPercent;
  ProfileCostBasis costBasis;
  double kerf;
  double trimStart;
  double trimEnd;
  double tolerance;
  double minReusableOffcut;
  bool useWorkshopStock;
  bool biometricLock;
  int nextQuotationSeq;

  WorkshopSettings({
    this.workshopName = 'Atelier Menuiserie Aluminium',
    this.workshopAddress = '',
    this.workshopPhone = '',
    this.workshopEmail = '',
    this.workshopTaxId = '',
    this.logoPath,
    this.quotationTerms =
        'Devis valable 30 jours. Acompte de 50 % à la commande, solde à la livraison.',
    this.language = 'fr',
    this.themeMode = 'system',
    this.currency = 'MAD',
    this.defaultTaxPercent = 20,
    this.costBasis = ProfileCostBasis.purchasedBars,
    this.kerf = 4,
    this.trimStart = 10,
    this.trimEnd = 10,
    this.tolerance = 0,
    this.minReusableOffcut = 500,
    this.useWorkshopStock = true,
    this.biometricLock = false,
    this.nextQuotationSeq = 1,
  });

  OptimizerSettings get optimizerSettings => OptimizerSettings(
        kerf: kerf,
        trimStart: trimStart,
        trimEnd: trimEnd,
        tolerance: tolerance,
        minReusable: minReusableOffcut,
        useStock: useWorkshopStock,
      );

  Map<String, dynamic> toJson() => {
        'workshopName': workshopName,
        'workshopAddress': workshopAddress,
        'workshopPhone': workshopPhone,
        'workshopEmail': workshopEmail,
        'workshopTaxId': workshopTaxId,
        'logoPath': logoPath,
        'quotationTerms': quotationTerms,
        'language': language,
        'themeMode': themeMode,
        'currency': currency,
        'defaultTaxPercent': defaultTaxPercent,
        'costBasis': costBasis.name,
        'kerf': kerf,
        'trimStart': trimStart,
        'trimEnd': trimEnd,
        'tolerance': tolerance,
        'minReusableOffcut': minReusableOffcut,
        'useWorkshopStock': useWorkshopStock,
        'biometricLock': biometricLock,
        'nextQuotationSeq': nextQuotationSeq,
      };

  factory WorkshopSettings.fromJson(Map<String, dynamic> j) {
    double d(Object? v, double def) =>
        v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? def);
    int i(Object? v, int def) =>
        v is int ? v : (v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? def));
    bool b(Object? v, bool def) => v == null ? def : (v == true || v == 1 || v == 'true');
    return WorkshopSettings(
      workshopName: (j['workshopName'] as String?) ?? 'Atelier Menuiserie Aluminium',
      workshopAddress: (j['workshopAddress'] as String?) ?? '',
      workshopPhone: (j['workshopPhone'] as String?) ?? '',
      workshopEmail: (j['workshopEmail'] as String?) ?? '',
      workshopTaxId: (j['workshopTaxId'] as String?) ?? '',
      logoPath: j['logoPath'] as String?,
      quotationTerms: (j['quotationTerms'] as String?) ??
          'Devis valable 30 jours. Acompte de 50 % à la commande, solde à la livraison.',
      language: (j['language'] as String?) ?? 'fr',
      themeMode: (j['themeMode'] as String?) ?? 'system',
      currency: (j['currency'] as String?) ?? 'MAD',
      defaultTaxPercent: d(j['defaultTaxPercent'], 20),
      costBasis: enumFromName(
          ProfileCostBasis.values, j['costBasis'] as String?, ProfileCostBasis.purchasedBars),
      kerf: d(j['kerf'], 4),
      trimStart: d(j['trimStart'], 10),
      trimEnd: d(j['trimEnd'], 10),
      tolerance: d(j['tolerance'], 0),
      minReusableOffcut: d(j['minReusableOffcut'], 500),
      useWorkshopStock: b(j['useWorkshopStock'], true),
      biometricLock: b(j['biometricLock'], false),
      nextQuotationSeq: i(j['nextQuotationSeq'], 1),
    );
  }

  WorkshopSettings copy() => WorkshopSettings.fromJson(toJson());
}
