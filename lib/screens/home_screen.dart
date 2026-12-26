/// Home Dashboard Screen with all 13 requested workshop sections + Inventory
/// and realistic live 2D technical illustrations for every product category.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../drawing/technical_drawing.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'cutting_optimization_screen.dart';
import 'inventory_screen.dart';
import 'product_selection_screen.dart';
import 'profile_library_screen.dart';
import 'projects_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);
    final cs = Theme.of(context).colorScheme;

    ProductModel? sampleModel(ProductCategory cat) =>
        state.catalog.models.values.where((m) => m.category == cat).firstOrNull;

    void openCategory(ProductCategory? cat) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ProductSelectionScreen(initialCategory: cat)),
      );
    }

    final productTiles = <(String, ProductCategory, IconData)>[
      (l10n.t('doors'), ProductCategory.door, Icons.door_front_door_outlined),
      (l10n.t('windows'), ProductCategory.window, Icons.window_outlined),
      (l10n.t('sliding_windows'), ProductCategory.slidingWindow, Icons.view_column_outlined),
      (l10n.t('sliding_doors'), ProductCategory.slidingDoor, Icons.sensor_door_outlined),
      (l10n.t('kitchen_cabinets'), ProductCategory.cabinet, Icons.kitchen_outlined),
      (l10n.t('aluminium_partitions'), ProductCategory.partition, Icons.grid_view_outlined),
      (l10n.t('fixed_glass_panels'), ProductCategory.fixedPanel, Icons.crop_square_outlined),
    ];

    final toolTiles = <(String, IconData, Color, VoidCallback)>[
      (
        l10n.t('profile_library'),
        Icons.architecture_outlined,
        AluColors.steelNavy,
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileLibraryScreen())),
      ),
      (
        l10n.t('cutting_optimization'),
        Icons.content_cut_outlined,
        AluColors.blueprintBlue,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const CuttingOptimizationScreen())),
      ),
      (
        l10n.t('quotations'),
        Icons.request_quote_outlined,
        AluColors.safetyAmber,
        () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const ProjectsScreen(quotationsOnly: true))),
      ),
      (
        l10n.t('saved_projects'),
        Icons.folder_copy_outlined,
        const Color(0xFF0F766E),
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProjectsScreen())),
      ),
      (
        l10n.t('inventory'),
        Icons.inventory_2_outlined,
        const Color(0xFF4338CA),
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const InventoryScreen())),
      ),
      (
        l10n.t('settings'),
        Icons.settings_outlined,
        AluColors.workshopSlate,
        () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.t('app_title'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19)),
            Text(
              state.settings.workshopName,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          // Quick language toggle chip.
          PopupMenuButton<String>(
            tooltip: l10n.t('language'),
            icon: const Icon(Icons.translate),
            onSelected: (lang) {
              final next = state.settings.copy()..language = lang;
              state.updateSettings(next);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'fr', child: Text('Français (FR)')),
              PopupMenuItem(value: 'ar', child: Text('العربية (AR)')),
              PopupMenuItem(value: 'en', child: Text('English (EN)')),
            ],
          ),
          IconButton(
            tooltip: l10n.t('settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () =>
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Hero CTA: New Project
          Card(
            color: AluColors.steelNavy,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => openCategory(null),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AluColors.safetyAmber,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.add_box_outlined, color: Colors.white, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.t('new_project'),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${state.projects.length} ${l10n.t('saved_projects').toLowerCase()} · '
                            '${state.catalog.profiles.length} ${l10n.t('profiles').toLowerCase()} · '
                            '${state.settings.currency}',
                            style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios, color: Colors.white70, size: 18),
                  ],
                ),
              ),
            ),
          ),

          if (state.hasDemoSeries) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AluColors.warnAmber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AluColors.warnAmber.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: AluColors.warnAmber, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.t('demo_banner'),
                      style: const TextStyle(fontSize: 12, color: AluColors.warnAmber),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),
          Text(
            l10n.t('dashboard_products'),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: cs.onSurface),
          ),
          const SizedBox(height: 8),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 195,
              childAspectRatio: 0.96,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: productTiles.length,
            itemBuilder: (context, i) {
              final (title, cat, icon) = productTiles[i];
              final sample = sampleModel(cat);
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => openCategory(cat),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                          child: sample != null
                              ? TechnicalDrawingWidget(
                                  model: sample,
                                  item: previewItemForModel(sample),
                                  compact: true,
                                  showDetails: false,
                                )
                              : Icon(icon, size: 44, color: cs.primary),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          border: Border(top: BorderSide(color: cs.outlineVariant)),
                        ),
                        child: Row(
                          children: [
                            Icon(icon, size: 17, color: cs.primary),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 18),
          Text(
            l10n.t('dashboard_tools'),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: cs.onSurface),
          ),
          const SizedBox(height: 8),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 210,
              childAspectRatio: 2.05,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: toolTiles.length,
            itemBuilder: (context, i) {
              final (title, icon, accent, onTap) = toolTiles[i];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, color: accent, size: 22),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
