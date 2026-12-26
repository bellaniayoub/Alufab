/// Full 5-tab Project Workspace:
///  1. Items & Technical Drawings
///  2. Automatic Cutting List
///  3. 1D Cutting Optimization (visual bar diagrams + stock confirmation)
///  4. Glass Cutting List (supplier-ready), Gaskets & Seals, Accessories
///  5. Cost Calculation & Customer Quotation (Devis) + PDF / WhatsApp Share
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../drawing/technical_drawing.dart';
import '../engine/calc_models.dart';
import '../engine/cutting_optimizer.dart';
import '../engine/project_services.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/pdf_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/bar_diagram.dart';
import '../widgets/common_widgets.dart';
import 'item_editor_screen.dart';
import 'product_selection_screen.dart';
import 'technical_drawing_screen.dart';

class ProjectDetailScreen extends StatefulWidget {
  final int projectId;
  final int initialTab;

  const ProjectDetailScreen({super.key, required this.projectId, this.initialTab = 0});

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  Project? _project;
  List<ProjectItem> _items = [];
  bool _loading = true;
  bool _busyPdf = false;

  // Per-session optimizer overrides
  double? _barLengthOverride;
  late double _kerf;
  late double _trimStart;
  late double _trimEnd;
  late double _tolerance;
  late double _minReusable;
  late bool _useStock;
  late ProfileCostBasis _costBasis;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 5, vsync: this, initialIndex: widget.initialTab);
    final s = context.read<AppState>().settings;
    _kerf = s.kerf;
    _trimStart = s.trimStart;
    _trimEnd = s.trimEnd;
    _tolerance = s.tolerance;
    _minReusable = s.minReusableOffcut;
    _useStock = s.useWorkshopStock;
    _costBasis = s.costBasis;
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = context.read<AppState>().database;
    final proj = await db.getProject(widget.projectId);
    final items = await db.getProjectItems(widget.projectId);
    if (mounted) {
      setState(() {
        _project = proj;
        _items = items;
        _loading = false;
      });
    }
  }

  OptimizerSettings get _optSettings => OptimizerSettings(
        kerf: _kerf,
        trimStart: _trimStart,
        trimEnd: _trimEnd,
        tolerance: _tolerance,
        minReusable: _minReusable,
        useStock: _useStock,
      );

  Future<void> _saveProjectMeta(Project updated) async {
    await context.read<AppState>().saveProject(updated);
    await _load();
  }

  Future<void> _editProjectInfoDialog() async {
    final proj = _project;
    if (proj == null) return;
    final l10n = AppL10n.of(context);
    final nameC = TextEditingController(text: proj.name);
    final custC = TextEditingController(text: proj.customerName);
    final phoneC = TextEditingController(text: proj.customerPhone);
    final addrC = TextEditingController(text: proj.customerAddress);
    final emailC = TextEditingController(text: proj.customerEmail);
    final notesC = TextEditingController(text: proj.notes);
    var status = proj.status;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(l10n.t('edit')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameC, decoration: InputDecoration(labelText: l10n.t('project_name'))),
                const SizedBox(height: 8),
                TextField(controller: custC, decoration: InputDecoration(labelText: l10n.t('customer_name'))),
                const SizedBox(height: 8),
                TextField(controller: phoneC, decoration: InputDecoration(labelText: l10n.t('customer_phone'))),
                const SizedBox(height: 8),
                TextField(controller: addrC, decoration: InputDecoration(labelText: l10n.t('customer_address'))),
                const SizedBox(height: 8),
                TextField(controller: emailC, decoration: InputDecoration(labelText: l10n.t('customer_email'))),
                const SizedBox(height: 8),
                DropdownButtonFormField<ProjectStatus>(
                  initialValue: status,
                  items: [
                    for (final s in ProjectStatus.values)
                      DropdownMenuItem(value: s, child: Text(l10n.statusName(s))),
                  ],
                  onChanged: (v) => setD(() => status = v ?? status),
                ),
                const SizedBox(height: 8),
                TextField(controller: notesC, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('save'))),
          ],
        ),
      ),
    );
    if (saved == true) {
      proj
        ..name = nameC.text.trim().isEmpty ? proj.name : nameC.text.trim()
        ..customerName = custC.text.trim()
        ..customerPhone = phoneC.text.trim()
        ..customerAddress = addrC.text.trim()
        ..customerEmail = emailC.text.trim()
        ..status = status
        ..notes = notesC.text.trim();
      await _saveProjectMeta(proj);
    }
  }

  Future<void> _confirmProductionDialog(OptimizationResult opt) async {
    final proj = _project;
    if (proj == null) return;
    final l10n = AppL10n.of(context);
    var saveOffcuts = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(l10n.t('confirm_production')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.t('confirm_production_desc')),
              const SizedBox(height: 10),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: saveOffcuts,
                onChanged: (v) => setD(() => saveOffcuts = v ?? true),
                title: Text(l10n.t('save_offcuts'), style: const TextStyle(fontSize: 13)),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('confirm'))),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      final res = await context.read<AppState>().confirmProduction(
            project: proj,
            optimization: opt,
            saveReusableOffcuts: saveOffcuts,
          );
      await _load();
      if (mounted) {
        showSnack(context,
            '${l10n.t('production_confirmed')} (-${res.deductedCount} stock, +${res.savedOffcuts} chutes)');
      }
    }
  }

  Future<void> _exportPdf(
    String kind, {
    required ProjectCalculation calc,
    required OptimizationResult opt,
    required CostBreakdown cost,
    bool share = false,
  }) async {
    final proj = _project;
    if (proj == null) return;
    final l10n = AppL10n.of(context);
    if ((kind == 'manufacturing' || kind == 'glass' || kind == 'cutting') && calc.hasErrors) {
      showSnack(context, l10n.t('errors_blocking'), error: true);
      return;
    }
    setState(() => _busyPdf = true);
    try {
      final settings = context.read<AppState>().settings;
      late final Uint8List bytes;
      late final String name;
      switch (kind) {
        case 'manufacturing':
          bytes = await PdfService.buildManufacturingSheet(
              project: proj, calc: calc, opt: opt, settings: settings, l10n: l10n);
          name = 'fiche_fabrication_${proj.reference}.pdf';
          break;
        case 'quotation':
          bytes = await PdfService.buildQuotationPdf(
              project: proj, calc: calc, cost: cost, settings: settings, l10n: l10n);
          name = 'devis_${proj.quotationNumber.isNotEmpty ? proj.quotationNumber : proj.reference}.pdf';
          break;
        case 'glass':
          bytes = await PdfService.buildGlassOrderPdf(
              project: proj, glassList: calc.glassList, settings: settings, l10n: l10n);
          name = 'vitrage_${proj.reference}.pdf';
          break;
        default:
          bytes = await PdfService.buildCuttingPlanPdf(
              title: '${proj.reference} — ${proj.name}', opt: opt, settings: settings, l10n: l10n);
          name = 'plan_coupe_${proj.reference}.pdf';
          break;
      }
      if (share) {
        await PdfService.shareBytes(bytes, name, subject: proj.name);
      } else {
        await PdfService.previewAndPrint(bytes, name);
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _busyPdf = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final proj = _project;
    if (proj == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(l10n.t('no_data'))));
    }

    final calc = state.calculateItems(_items);
    final opt = state.optimizePieces(
      calc.allPieces,
      overrideSettings: _optSettings,
      barLengthOverride: _barLengthOverride,
    );
    final cost = state.computeCost(calc, proj.costs, optimization: opt, basisOverride: _costBasis);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(proj.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
            Text(
              '${proj.reference}${proj.customerName.isNotEmpty ? ' · ${proj.customerName}' : ''}',
              style: const TextStyle(fontSize: 11.5, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.t('edit'),
            icon: const Icon(Icons.edit_outlined),
            onPressed: _editProjectInfoDialog,
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'dup') {
                final newId = await state.duplicateProject(proj.id!);
                if (context.mounted) {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: newId)),
                  );
                }
              } else if (v == 'json') {
                final jsonStr = await BackupService.exportProjectJson(state.database, proj.id!);
                final f = await BackupService.writeTempTextFile('projet_${proj.reference}.json', jsonStr);
                await PdfService.shareBytes(await f.readAsBytes(), 'projet_${proj.reference}.json',
                    mimeType: 'application/json');
              } else if (v == 'del') {
                await state.deleteProject(proj.id!);
                if (context.mounted) Navigator.pop(context);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'dup', child: Text(l10n.t('duplicate'))),
              PopupMenuItem(value: 'json', child: Text(l10n.t('export_json'))),
              PopupMenuItem(
                value: 'del',
                child: Text(l10n.t('delete'), style: const TextStyle(color: AluColors.errorRed)),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: AluColors.safetyAmber,
          tabs: [
            Tab(text: '${l10n.t('tab_items')} (${_items.length})'),
            Tab(text: l10n.t('tab_cuts')),
            Tab(text: l10n.t('tab_opt')),
            Tab(text: l10n.t('tab_materials')),
            Tab(text: l10n.t('tab_cost')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildItemsTab(proj, calc, l10n, state),
          _buildCutListTab(proj, calc, l10n, state),
          _buildOptimizationTab(proj, calc, opt, l10n, state),
          _buildMaterialsTab(proj, calc, opt, cost, l10n, state),
          _buildCostTab(proj, calc, opt, cost, l10n, state),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: Items & Drawings
  // ---------------------------------------------------------------------------

  Widget _buildItemsTab(Project proj, ProjectCalculation calc, AppL10n l10n, AppState state) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Status & summary strip
        Row(
          children: [
            StatusPill(l10n.statusName(proj.status), projectStatusColor(proj.status)),
            const SizedBox(width: 8),
            if (proj.productionConfirmed)
              StatusPill(l10n.t('production_confirmed'), AluColors.okGreen, icon: Icons.verified),
            const Spacer(),
            TextButton.icon(
              onPressed: _editProjectInfoDialog,
              icon: const Icon(Icons.tune, size: 16),
              label: Text(l10n.t('edit')),
            ),
          ],
        ),
        const SizedBox(height: 6),
        CalcMessagesBanner(messages: calc.messages),
        for (final r in calc.items) _itemCard(r, l10n, state),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProductSelectionScreen(targetProjectId: proj.id),
              ),
            );
            await _load();
          },
          icon: const Icon(Icons.add),
          label: Text(l10n.t('add_item')),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _itemCard(ItemResult r, AppL10n l10n, AppState state) {
    final model = r.model;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (model != null)
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TechnicalDrawingScreen(model: model, item: r.item, result: r),
                  ),
                ),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: TechnicalDrawingWidget(
                    model: model,
                    item: r.item,
                    result: r,
                    compact: true,
                    showDetails: false,
                  ),
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.item.label.isNotEmpty ? r.item.label : (model?.name(l10n.lang) ?? '#'),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  if (model != null)
                    Text(
                      model.name(l10n.lang),
                      style: TextStyle(
                          fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    '${Units.fmtMm(r.item.width)} × ${Units.fmtMm(r.item.height)}'
                    '${r.item.depth > 0 ? ' × ${Units.fmtMm(r.item.depth)}' : ''} mm  ·  ×${r.item.quantity}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                  if (r.series != null)
                    Text(
                      '${r.series!.name}${r.item.colour.isNotEmpty ? ' · ${r.item.colour}' : ''}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    children: [
                      if (model != null)
                        ActionChip(
                          avatar: const Icon(Icons.edit, size: 15),
                          label: Text(l10n.t('edit'), style: const TextStyle(fontSize: 12)),
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ItemEditorScreen(
                                  model: model,
                                  targetProjectId: r.item.projectId,
                                  existingItem: r.item,
                                ),
                              ),
                            );
                            await _load();
                          },
                        ),
                      if (model != null)
                        ActionChip(
                          avatar: const Icon(Icons.architecture, size: 15),
                          label: const Text('2D', style: TextStyle(fontSize: 12)),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  TechnicalDrawingScreen(model: model, item: r.item, result: r),
                            ),
                          ),
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.copy, size: 15),
                        label: Text(l10n.t('duplicate'), style: const TextStyle(fontSize: 12)),
                        onPressed: () async {
                          final copy = r.item.copy()
                            ..id = null
                            ..label = '${r.item.label} (copie)';
                          await state.saveProjectItem(copy);
                          await _load();
                        },
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.delete_outline, size: 15, color: AluColors.errorRed),
                        label: Text(l10n.t('delete'),
                            style: const TextStyle(fontSize: 12, color: AluColors.errorRed)),
                        onPressed: () async {
                          if (r.item.id != null) {
                            await state.deleteProjectItem(r.item.id!, r.item.projectId);
                            await _load();
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 2: Cutting List
  // ---------------------------------------------------------------------------

  Widget _buildCutListTab(Project proj, ProjectCalculation calc, AppL10n l10n, AppState state) {
    final cur = state.settings.currency;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        CalcMessagesBanner(messages: calc.messages),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            KpiTile(l10n.t('total_m'), '${(calc.totalProfileLength / 1000).toStringAsFixed(2)} m'),
            KpiTile(l10n.t('weight_kg'), '${calc.totalProfileWeight.toStringAsFixed(2)} kg'),
            KpiTile(
              l10n.t('cost'),
              l10n.formatMoney(calc.cutList.fold(0.0, (s, r) => s + (r.cost ?? 0)), cur),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: calc.cutList.isEmpty
                  ? null
                  : () async {
                      final csv = BackupService.cutListToCsv(calc.cutList);
                      final f = await BackupService.writeTempTextFile('debit_${proj.reference}.csv', csv);
                      await PdfService.shareBytes(await f.readAsBytes(), 'debit_${proj.reference}.csv',
                          mimeType: 'text/csv');
                    },
              icon: const Icon(Icons.table_view_outlined, size: 18),
              label: Text(l10n.t('export_csv')),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (calc.cutList.isEmpty)
          Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(l10n.t('no_data'))))
        else
          Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                headingRowHeight: 40,
                dataRowMinHeight: 38,
                columns: [
                  DataColumn(label: Text(l10n.t('profile'))),
                  DataColumn(label: Text(l10n.t('reference'))),
                  DataColumn(label: Text(l10n.t('length_mm')), numeric: true),
                  DataColumn(label: Text(l10n.t('qty')), numeric: true),
                  DataColumn(label: Text(l10n.t('angle'))),
                  DataColumn(label: Text(l10n.t('total_m')), numeric: true),
                  DataColumn(label: Text(l10n.t('weight_kg')), numeric: true),
                  DataColumn(label: Text(l10n.t('cost')), numeric: true),
                ],
                rows: [
                  for (final r in calc.cutList)
                    DataRow(cells: [
                      DataCell(Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(r.profileName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                          Text('${r.lineLabel}${r.colour.isNotEmpty ? ' · ${r.colour}' : ''}',
                              style: const TextStyle(fontSize: 10.5, color: Colors.grey)),
                        ],
                      )),
                      DataCell(Text(r.reference, style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text(Units.fmtMm(r.length), style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text('${r.qty}')),
                      DataCell(Text('${r.angleA.round()}° / ${r.angleB.round()}°')),
                      DataCell(Text((r.totalLength / 1000).toStringAsFixed(2))),
                      DataCell(Text(r.weight?.toStringAsFixed(2) ?? '-')),
                      DataCell(Text(r.cost == null ? '-' : r.cost!.toStringAsFixed(2))),
                    ]),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 3: Cutting Optimization
  // ---------------------------------------------------------------------------

  Widget _buildOptimizationTab(
    Project proj,
    ProjectCalculation calc,
    OptimizationResult opt,
    AppL10n l10n,
    AppState state,
  ) {
    final presets = <double?>[null, 3000, 4000, 5000, 6000, 6500];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Optimizer controls card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('${l10n.t('bar_length_mm')} :',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    for (final b in presets)
                      ChoiceChip(
                        label: Text(b == null ? l10n.t('standard_bar_auto') : '${b.round()}'),
                        selected: _barLengthOverride == b,
                        onSelected: (_) => setState(() => _barLengthOverride = b),
                      ),
                    ActionChip(
                      label: Text(
                        (_barLengthOverride != null && !presets.contains(_barLengthOverride))
                            ? '${Units.fmtMm(_barLengthOverride!)} mm'
                            : l10n.t('custom_length'),
                      ),
                      onPressed: () async {
                        final c = TextEditingController(text: Units.fmtMm(_barLengthOverride ?? 6000));
                        final v = await showDialog<double>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(l10n.t('bar_length_mm')),
                            content: TextField(
                              controller: c,
                              keyboardType: TextInputType.number,
                              autofocus: true,
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.t('cancel'))),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, Units.parseNumber(c.text)),
                                child: Text(l10n.t('confirm')),
                              ),
                            ],
                          ),
                        );
                        if (v != null && v > 100) setState(() => _barLengthOverride = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _miniNum(l10n.t('kerf_mm'), _kerf, (v) => setState(() => _kerf = v)),
                    _miniNum(l10n.t('trim_start_mm'), _trimStart, (v) => setState(() => _trimStart = v)),
                    _miniNum(l10n.t('trim_end_mm'), _trimEnd, (v) => setState(() => _trimEnd = v)),
                    _miniNum(l10n.t('tolerance_mm'), _tolerance, (v) => setState(() => _tolerance = v)),
                    _miniNum(l10n.t('min_reusable_mm'), _minReusable,
                        (v) => setState(() => _minReusable = v)),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _useStock,
                  onChanged: (v) => setState(() => _useStock = v),
                  title: Text(l10n.t('use_workshop_stock'), style: const TextStyle(fontSize: 13.5)),
                  subtitle: Text(l10n.t('stock_not_auto_deducted'), style: const TextStyle(fontSize: 11.5)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Summary KPIs
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            KpiTile(l10n.t('bars_required'), '${opt.totalNewBars}', accent: AluColors.steelNavy),
            KpiTile(l10n.t('purchased_length'), '${(opt.totalPurchased / 1000).toStringAsFixed(2)} m'),
            KpiTile(l10n.t('used_length'), '${(opt.totalRequired / 1000).toStringAsFixed(2)} m'),
            KpiTile(l10n.t('waste_pct'), '${opt.wastePercent.toStringAsFixed(1)} %',
                accent: opt.wastePercent > 15 ? AluColors.errorRed : AluColors.okGreen),
            KpiTile(l10n.t('reusable_offcut'), '${(opt.reusable / 1000).toStringAsFixed(2)} m',
                accent: AluColors.okGreen),
          ],
        ),
        const SizedBox(height: 10),

        // Actions: Print Cutting Plan & Confirm Production
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _busyPdf || opt.groups.isEmpty
                  ? null
                  : () => _exportPdf('cutting',
                      calc: calc,
                      opt: opt,
                      cost: state.computeCost(calc, proj.costs, optimization: opt)),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
              label: Text(l10n.t('cutting_plan_pdf')),
            ),
            FilledButton.icon(
              onPressed: opt.groups.isEmpty ? null : () => _confirmProductionDialog(opt),
              style: FilledButton.styleFrom(
                backgroundColor: proj.productionConfirmed ? AluColors.okGreen : AluColors.safetyAmber,
              ),
              icon: Icon(proj.productionConfirmed ? Icons.verified : Icons.factory_outlined, size: 18),
              label: Text(
                  proj.productionConfirmed ? l10n.t('production_confirmed') : l10n.t('confirm_production')),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Per-group bar cutting diagrams (never mixing refs/colours/finishes)
        for (final g in opt.groups)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${g.reference} — ${g.name}',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                      ),
                      StatusPill('${g.newBars} ${l10n.t('bars_required').toLowerCase()}', AluColors.steelNavy),
                    ],
                  ),
                  if (g.colour.isNotEmpty || g.finish.isNotEmpty)
                    Text('${g.colour} ${g.finish}',
                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Text(
                    '${l10n.t('stock_bars_used')}: ${g.stockBars} · '
                    '${l10n.t('offcuts_used')}: ${g.offcutsUsed} · '
                    '${l10n.t('waste_pct')}: ${g.wastePercent.toStringAsFixed(1)}%'
                    '${g.purchaseCost != null ? ' · ${l10n.formatMoney(g.purchaseCost!, state.settings.currency)}' : ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  if (g.unplaced.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: StatusPill(
                        'Non placées: ${g.unplaced.map((u) => '${Units.fmtMm(u.length)}×${u.qty}').join(', ')}',
                        AluColors.errorRed,
                      ),
                    ),
                  const SizedBox(height: 10),
                  for (var bi = 0; bi < g.bars.length; bi++)
                    BarDiagramCard(index: bi, bar: g.bars[bi], reference: g.reference),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _miniNum(String label, double value, ValueChanged<double> onChanged) {
    return SizedBox(
      width: 130,
      child: TextFormField(
        initialValue: Units.fmtMm(value),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onChanged: (t) {
          final v = Units.parseNumber(t);
          if (v != null && v >= 0) onChanged(v);
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 4: Glass, Gaskets & Accessories
  // ---------------------------------------------------------------------------

  Widget _buildMaterialsTab(
    Project proj,
    ProjectCalculation calc,
    OptimizationResult opt,
    CostBreakdown cost,
    AppL10n l10n,
    AppState state,
  ) {
    final cur = state.settings.currency;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Glass section
        Row(
          children: [
            Expanded(
              child: Text(l10n.t('glass_cutting_list'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            TextButton.icon(
              onPressed: calc.glassList.isEmpty
                  ? null
                  : () => _exportPdf('glass', calc: calc, opt: opt, cost: cost),
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
              label: Text(l10n.t('glass_pdf')),
            ),
            TextButton.icon(
              onPressed: calc.glassList.isEmpty
                  ? null
                  : () async {
                      final csv = BackupService.glassListToCsv(calc.glassList);
                      final f = await BackupService.writeTempTextFile('vitrage_${proj.reference}.csv', csv);
                      await PdfService.shareBytes(await f.readAsBytes(), 'vitrage_${proj.reference}.csv',
                          mimeType: 'text/csv');
                    },
              icon: const Icon(Icons.table_view_outlined, size: 17),
              label: const Text('CSV'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            KpiTile(l10n.t('total_area'), '${calc.totalGlassArea.toStringAsFixed(2)} m²'),
            KpiTile(l10n.t('total_weight'), '${calc.totalGlassWeight.toStringAsFixed(1)} kg'),
            KpiTile(l10n.t('glass_cost'), l10n.formatMoney(calc.glassCost, cur)),
          ],
        ),
        const SizedBox(height: 8),
        if (calc.glassList.isEmpty)
          Text(l10n.t('no_data'))
        else
          Card(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                columns: [
                  DataColumn(label: Text(l10n.t('glass_type'))),
                  const DataColumn(label: Text('L × H (mm)')),
                  DataColumn(label: Text(l10n.t('qty')), numeric: true),
                  const DataColumn(label: Text('m²'), numeric: true),
                  DataColumn(label: Text(l10n.t('weight_kg')), numeric: true),
                  DataColumn(label: Text(l10n.t('cost')), numeric: true),
                ],
                rows: [
                  for (final g in calc.glassList)
                    DataRow(cells: [
                      DataCell(Text('${g.glassName} (${Units.fmtMm(g.thickness)} mm)')),
                      DataCell(Text('${Units.fmtMm(g.width)} × ${Units.fmtMm(g.height)}',
                          style: const TextStyle(fontWeight: FontWeight.w700))),
                      DataCell(Text('${g.qty}')),
                      DataCell(Text(g.area.toStringAsFixed(2))),
                      DataCell(Text(g.weight.toStringAsFixed(1))),
                      DataCell(Text(g.cost.toStringAsFixed(2))),
                    ]),
                ],
              ),
            ),
          ),

        const SizedBox(height: 18),
        Text(l10n.t('gaskets_seals'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 6),
        if (calc.gaskets.isEmpty)
          Text(l10n.t('no_data'))
        else
          Card(
            child: Column(
              children: [
                for (final g in calc.gaskets)
                  ListTile(
                    dense: true,
                    title: Text('${g.reference} — ${g.name}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      'Net: ${g.netMetres.toStringAsFixed(2)} m (+${g.wastePercent.toStringAsFixed(0)}%) '
                      '→ ${g.totalMetres.toStringAsFixed(2)} m'
                      '${g.compatibleProfiles.isNotEmpty ? ' · ${g.compatibleProfiles}' : ''}',
                    ),
                    trailing: Text(l10n.formatMoney(g.cost, cur),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),

        const SizedBox(height: 18),
        Text(l10n.t('accessories'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
        const SizedBox(height: 6),
        if (calc.accessories.isEmpty)
          Text(l10n.t('no_data'))
        else
          Card(
            child: Column(
              children: [
                for (final a in calc.accessories)
                  ListTile(
                    dense: true,
                    title: Text('${a.reference} — ${a.name}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        '${Units.fmtMm(a.qty)} ${a.unit} × ${l10n.formatMoney(a.unitPrice, cur)}'),
                    trailing: Text(l10n.formatMoney(a.total, cur),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 5: Cost Calculation & Quotations (Devis)
  // ---------------------------------------------------------------------------

  Widget _buildCostTab(
    Project proj,
    ProjectCalculation calc,
    OptimizationResult opt,
    CostBreakdown cost,
    AppL10n l10n,
    AppState state,
  ) {
    final cur = state.settings.currency;
    final cs = proj.costs;

    Future<void> persistCosts() async {
      await state.saveProject(proj);
      if (mounted) setState(() {});
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // Quotation number card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.t('quotation_number'),
                          style: const TextStyle(fontSize: 11.5, color: Colors.grey)),
                      Text(
                        proj.quotationNumber.isNotEmpty ? proj.quotationNumber : proj.reference,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () async {
                    proj.quotationNumber = await state.generateQuotationNumber();
                    proj.quotationDate = DateTime.now();
                    if (proj.status == ProjectStatus.draft) proj.status = ProjectStatus.quotation;
                    await persistCosts();
                  },
                  child: Text(l10n.t('generate_quote_no')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Cost inputs card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('${l10n.t('cost_basis')} :',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(l10n.t('basis_bars')),
                      selected: _costBasis == ProfileCostBasis.purchasedBars,
                      onSelected: (_) => setState(() => _costBasis = ProfileCostBasis.purchasedBars),
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(l10n.t('basis_used')),
                      selected: _costBasis == ProfileCostBasis.usedLength,
                      onSelected: (_) => setState(() => _costBasis = ProfileCostBasis.usedLength),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _costField('${l10n.t('labour')} ($cur)', cs.labour, (v) {
                      cs.labour = v;
                      persistCosts();
                    }),
                    _costField('${l10n.t('transport')} ($cur)', cs.transport, (v) {
                      cs.transport = v;
                      persistCosts();
                    }),
                    _costField('${l10n.t('extras')} ($cur)', cs.extras, (v) {
                      cs.extras = v;
                      persistCosts();
                    }),
                    _costField(l10n.t('waste_allowance_pct'), cs.wastePercent, (v) {
                      cs.wastePercent = v;
                      persistCosts();
                    }),
                    _costField(l10n.t('margin_pct'), cs.marginPercent, (v) {
                      if (cs.mode == PricingMode.margin && v >= 99) return;
                      cs.marginPercent = v;
                      persistCosts();
                    }),
                    _costField(l10n.t('discount_pct'), cs.discountPercent, (v) {
                      cs.discountPercent = v.clamp(0, 100);
                      persistCosts();
                    }),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('${l10n.t('pricing_mode')} :',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(l10n.t('markup')),
                      selected: cs.mode == PricingMode.markup,
                      onSelected: (_) {
                        cs.mode = PricingMode.markup;
                        persistCosts();
                      },
                    ),
                    const SizedBox(width: 6),
                    ChoiceChip(
                      label: Text(l10n.t('margin')),
                      selected: cs.mode == PricingMode.margin,
                      onSelected: (_) {
                        cs.mode = PricingMode.margin;
                        if (cs.marginPercent >= 99) cs.marginPercent = 25;
                        persistCosts();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        value: cs.applyTax,
                        onChanged: (v) {
                          cs.applyTax = v;
                          persistCosts();
                        },
                        title: Text(l10n.t('apply_tax'), style: const TextStyle(fontSize: 13)),
                      ),
                    ),
                    if (cs.applyTax)
                      _costField(l10n.t('tax_pct'), cs.taxPercent, (v) {
                        cs.taxPercent = v;
                        persistCosts();
                      }),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Breakdown summary
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _summaryRow(l10n.t('profiles_cost'), l10n.formatMoney(cost.profiles, cur)),
                _summaryRow(l10n.t('glass_cost'), l10n.formatMoney(cost.glass, cur)),
                _summaryRow(l10n.t('gaskets_cost'), l10n.formatMoney(cost.gaskets, cur)),
                _summaryRow(l10n.t('accessories_cost'), l10n.formatMoney(cost.accessories, cur)),
                const Divider(),
                _summaryRow(l10n.t('material_cost'), l10n.formatMoney(cost.materialTotal, cur), bold: true),
                if (cost.wasteAllowance > 0)
                  _summaryRow(l10n.t('waste_allowance_pct'), l10n.formatMoney(cost.wasteAllowance, cur)),
                _summaryRow(l10n.t('manufacturing_cost'), l10n.formatMoney(cost.manufacturingCost, cur),
                    bold: true),
                const Divider(),
                _summaryRow(l10n.t('selling_ht'), l10n.formatMoney(cost.netHT, cur), bold: true),
                if (cost.taxPercent > 0)
                  _summaryRow('${l10n.t('tax_amount')} (${cost.taxPercent.toStringAsFixed(0)}%)',
                      l10n.formatMoney(cost.tax, cur)),
                _summaryRow(
                  l10n.t('selling_ttc'),
                  l10n.formatMoney(cost.sellingTTC, cur),
                  bold: true,
                  color: AluColors.steelNavy,
                  large: true,
                ),
                const Divider(),
                _summaryRow(
                  '${l10n.t('estimated_profit')} (${cost.marginPercent.toStringAsFixed(1)}%)',
                  l10n.formatMoney(cost.profit, cur),
                  bold: true,
                  color: cost.profit >= 0 ? AluColors.okGreen : AluColors.errorRed,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Export & Share PDFs
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _busyPdf
                    ? null
                    : () => _exportPdf('quotation', calc: calc, opt: opt, cost: cost, share: false),
                icon: const Icon(Icons.request_quote_outlined),
                label: Text(l10n.t('quotation_pdf')),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: l10n.t('share'),
              onPressed: _busyPdf
                  ? null
                  : () => _exportPdf('quotation', calc: calc, opt: opt, cost: cost, share: true),
              icon: const Icon(Icons.share),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _busyPdf
                    ? null
                    : () =>
                        _exportPdf('manufacturing', calc: calc, opt: opt, cost: cost, share: false),
                icon: const Icon(Icons.engineering_outlined),
                label: Text(l10n.t('manufacturing_pdf')),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: l10n.t('share'),
              onPressed: _busyPdf
                  ? null
                  : () => _exportPdf('manufacturing', calc: calc, opt: opt, cost: cost, share: true),
              icon: const Icon(Icons.share),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _costField(String label, double initial, ValueChanged<double> onChanged) {
    return SizedBox(
      width: 145,
      child: TextFormField(
        key: ValueKey('$label-${_project?.id}'),
        initialValue: initial == 0 ? '0' : initial.toStringAsFixed(initial == initial.roundToDouble() ? 0 : 2),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onChanged: (t) {
          final v = Units.parseNumber(t);
          if (v != null && v >= 0) onChanged(v);
        },
      ),
    );
  }

  Widget _summaryRow(String label, String val, {bool bold = false, Color? color, bool large = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                    fontSize: large ? 15 : 13.5)),
          ),
          Text(
            val,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              fontSize: large ? 17 : 13.5,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
