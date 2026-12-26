/// Enumerations shared by the whole application.
library;

T enumFromName<T extends Enum>(List<T> values, String? name, T fallback) {
  if (name == null) return fallback;
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

enum ProductCategory { door, window, slidingWindow, slidingDoor, cabinet, partition, fixedPanel }

/// How a product model is drawn. New product models reuse one of these
/// drawing generators, so they can be added as data without new code.
enum DrawingType { hinged, sliding, fixed, tiltTurn, topHung, cabinet, partition }

enum ProfileCategory {
  frame,
  sash,
  slidingRail,
  mullion,
  transom,
  glassBead,
  interlock,
  handle,
  reinforcement,
  cabinet,
  cornerConnector,
  other,
}

enum FillingKind { single, doubleGlazing, tempered, laminated, decorative, mirror, composite, custom }

enum GasketType { glazing, frameSeal, sashSeal, brush, weatherStrip, epdm }

enum AccessoryCategory {
  hinge,
  handle,
  lock,
  cylinder,
  roller,
  wheel,
  cornerConnector,
  screw,
  bracket,
  endCap,
  glassSupport,
  rubberSeal,
  brushSeal,
  slidingGuide,
  cabinetHinge,
  shelfSupport,
  magneticCatch,
  other,
}

enum ProjectStatus { draft, quotation, confirmed, inProduction, completed }

enum StockType { bar, offcut, glass, gasket, accessory }

/// markup: price = cost × (1 + p)   —   margin: price = cost / (1 − p)
enum PricingMode { markup, margin }

/// How profile material is costed.
enum ProfileCostBasis { purchasedBars, usedLength }

enum Severity { error, warning, info }

/// Glass/filling source for a glass line in a recipe.
enum GlassSource { item, backPanel, shelf, fixedType }
