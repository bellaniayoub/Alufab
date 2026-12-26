/// Product model selection screen with category filters and live 2D technical drawings.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../drawing/technical_drawing.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'item_editor_screen.dart';
import 'project_detail_screen.dart';

class ProductSelectionScreen extends StatefulWidget {
  final ProductCategory? initialCategory;

  /// When provided, the newly configured item is added to this existing project.
  final int? targetProjectId;

  const ProductSelectionScreen({
    super.key,
    this.initialCategory,
    this.targetProjectId,
  });

  @override
  State<ProductSelectionScreen> createState() => _ProductSelectionScreenState();
}

class _ProductSelectionScreenState extends State<ProductSelectionScreen> {
  ProductCategory? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialCategory;
  }

  Future<void> _pickModel(ProductModel model) async {
    final result = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => ItemEditorScreen(
          model: model,
          targetProjectId: widget.targetProjectId,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (widget.targetProjectId != null) {
      Navigator.pop(context, result);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: result)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);
    final allModels = state.catalog.models.values.toList();
    final filtered = _selected == null
        ? allModels
        : allModels.where((m) => m.category == _selected).toList();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.t('select_product'))),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(l10n.t('all_categories')),
                    selected: _selected == null,
                    onSelected: (_) => setState(() => _selected = null),
                  ),
                ),
                for (final c in ProductCategory.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(l10n.categoryName(c)),
                      selected: _selected == c,
                      onSelected: (_) => setState(() => _selected = c),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                childAspectRatio: 0.86,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, i) {
                final model = filtered[i];
                final preview = previewItemForModel(model);
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => _pickModel(model),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: TechnicalDrawingWidget(
                              model: model,
                              item: preview,
                              compact: true,
                              showDetails: false,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                model.name(l10n.lang),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.categoryName(model.category),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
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
          ),
        ],
      ),
    );
  }
}
