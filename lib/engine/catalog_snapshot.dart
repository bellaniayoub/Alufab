/// In-memory snapshot of the catalogue used by the pure-Dart engines.
/// Keeping the engines independent of SQLite makes them fast and testable.
library;

import '../models/models.dart';

class CatalogSnapshot {
  final Map<int, ProfileSeries> series;
  final Map<int, Profile> profiles;
  final Map<int, GlassType> glassTypes;
  final Map<int, Gasket> gaskets;
  final Map<int, Accessory> accessories;
  final Map<int, ProductModel> models;
  final List<Recipe> recipes;

  CatalogSnapshot({
    required List<ProfileSeries> series,
    required List<Profile> profiles,
    required List<GlassType> glassTypes,
    required List<Gasket> gaskets,
    required List<Accessory> accessories,
    required List<ProductModel> models,
    required this.recipes,
  })  : series = {for (final s in series) s.id!: s},
        profiles = {for (final p in profiles) p.id!: p},
        glassTypes = {for (final g in glassTypes) g.id!: g},
        gaskets = {for (final g in gaskets) g.id!: g},
        accessories = {for (final a in accessories) a.id!: a},
        models = {for (final m in models) m.id!: m};

  /// Finds the recipe for a model/series pair (approved recipes first).
  Recipe? recipeFor(int modelId, int? seriesId) {
    if (seriesId == null) return null;
    final matches = recipes.where((r) => r.productModelId == modelId && r.seriesId == seriesId).toList();
    if (matches.isEmpty) return null;
    matches.sort((a, b) => (b.approved ? 1 : 0) - (a.approved ? 1 : 0));
    return matches.first;
  }

  /// Series that have at least one recipe for [modelId].
  List<ProfileSeries> seriesForModel(int modelId) {
    final ids = recipes.where((r) => r.productModelId == modelId).map((r) => r.seriesId).toSet();
    return series.values.where((s) => ids.contains(s.id)).toList();
  }

  List<Profile> profilesOfSeries(int seriesId) =>
      profiles.values.where((p) => p.seriesId == seriesId).toList();
}
