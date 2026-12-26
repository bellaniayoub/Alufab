/// Standalone Cutting Optimization Screen:
///  - Multi-project batch optimization (select several saved projects)
///  - Manual quick-cut optimization (add lengths, quantities, labels)
///  - Standard bar lengths (3000/4000/5000/6000/6500/custom), kerf, trims,
///    tolerance, min reusable offcut, workshop stock toggle
///  - Visual cutting bar diagrams & PDF export / print
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../engine/calc_models.dart';
import '../engine/cutting_optimizer.dart';
import '../engine/project_services.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../services/pdf_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/bar_diagram.dart';
import '../widgets/common_widgets.dart';

class CuttingOptimizationScreen extends StatefulWidget {
  const CuttingOptimizationScreen({super.key});

  @override
  State<CuttingOptimizationScreen> createState() => _CuttingOptimizationScreenState();
}

class _CuttingOptimizationScreenState extends State<CuttingOptimizationScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  final Set<int> _selectedProjectIds = {};
  final List<CutRequest> _manualCuts = [
    const CutRequest(1500, 2, 'Montant'),
    const CutRequest(1200, 2, 'Traverse'),
    const CutRequest(1100, 2, 'Ouvrant'),
  ];
  final _manualRefCtrl = TextEditingController(text: 'PROF-01');
  final _manualLenCtrl = TextEditingController();
  final _manualQtyCtrl = TextEditingController(text: '2');
  final _manualLabelCtrl = TextEditingController();

  double _manualBarLength = 6000;
  double? _multiBarOverride;
  late double _kerf;
  late double _trimStart;
  late double _trimEnd;
  late double _tolerance;
  late double _minReusable;
  late bool _useStock;

  OptimizationResult? _multiResult;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    final s = context.read<AppState>().settings;
    _kerf = s.kerf;
    _trimStart = s.trimStart;
    _trimEnd = s.trimEnd;
    _tolerance = s.tolerance;
    _minReusable = s.minReusableOffcut;
    _useStock = s.useWorkshopStock;
  }

  @override
  void dispose() {
    _tabs.dispose();
    _manualRefCtrl.dispose();
    _manualLenCtrl.dispose();
    _manualQtyCtrl.dispose();
    _manualLabelCtrl.dispose();
    super.dispose();
  }

  OptimizerSettings get _optSettings => OptimizerSettings(
        kerf: _kerf,
        trimStart: _trimStart,
        trimEnd: _trimEnd,
        tolerance: _tolerance,
        minReusable: _minReusable,
        useStock: _useStock,
      );

  Future<void> _runMultiProject() async {
    if (_selectedProjectIds.isEmpty) return;
    setState(() => _busy = true);
    try {
      final state = context.read<AppState>();
      final allPieces = <CutPiece>[];
      for (final pid in _selectedProjectIds) {
        final proj = await state.database.getProject(pid);
        final items = await state.database.getProjectItems(pid);
        final calc = state.calculateItems(items);
        for (final piece in calc.allPieces) {
          allPieces.add(CutPiece(
            itemIndex: piece.itemIndex,
            itemLabel: '${proj?.reference ?? '#$pid'} · ${piece.itemLabel}',
            lineLabel: piece.lineLabel,
            profileId: piece.profileId,
            reference: piece.reference,
            profileName: piece.profileName,
            category: piece.category,
            colour: piece.colour,
            finish: piece.finish,
            length: piece.length,
            qty: piece.qty,
            angleA: piece.angleA,
            angleB: piece.angleB,
            weightPerM: piece.weightPerM,
            pricePerM: piece.pricePerM,
            barLength: piece.barLength,
          ));
        }
      }
      final res = state.optimizePieces(
        allPieces,
        overrideSettings: _optSettings,
        barLengthOverride: _multiBarOverride,
      );
      if (mounted) setState(() => _multiResult = res);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportPlanPdf(String title, OptimizationResult opt) async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    final bytes = await PdfService.buildCuttingPlanPdf(
      title: title,
      opt: opt,
      settings: state.settings,
      l10n: l10n,
    );
    await PdfService.previewAndPrint(bytes, 'plan_coupe.pdf');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('cutting_optimization')),
        bottom: TabBar(
          controller: _tabs,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          indicatorColor: AluColors.safetyAmber,
          tabs: [
            Tab(text: l10n.t('multi_project_opt')),
            Tab(text: l10n.t('manual_opt')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildMultiTab(state, l10n),
          _buildManualTab(state, l10n),
        ],
      ),
    );
  }

  Widget _buildMultiTab(AppState state, AppL10n l10n) {
    final presets = <double?>[null, 3000, 4000, 5000, 6000, 6500];
    final res = _multiResult;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.t('select_projects_opt'),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                const SizedBox(height: 6),
                if (state.projects.isEmpty)
                  Text(l10n.t('no_data'))
                else
                  for (final p in state.projects)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _selectedProjectIds.contains(p.id),
                      onChanged: (v) {
                        setState(() {
                          if (v == true && p.id != null) {
                            _selectedProjectIds.add(p.id!);
                          } else {
                            _selectedProjectIds.remove(p.id);
                          }
                        });
                      },
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${p.reference} · ${p.customerName}'),
                    ),
                const Divider(),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final b in presets)
                      ChoiceChip(
                        label: Text(b == null ? l10n.t('standard_bar_auto') : '${b.round()}'),
                        selected: _multiBarOverride == b,
                        onSelected: (_) => setState(() => _multiBarOverride = b),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _settingsRow(l10n),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _busy || _selectedProjectIds.isEmpty ? null : _runMultiProject,
                        icon: const Icon(Icons.content_cut),
                        label: Text(l10n.t('run_optimization')),
                      ),
                    ),
                    if (res != null && res.groups.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        onPressed: () => _exportPlanPdf(l10n.t('multi_project_opt'), res),
                        icon: const Icon(Icons.picture_as_pdf_outlined),
                        label: const Text('PDF'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        if (res != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              KpiTile(l10n.t('bars_required'), '${res.totalNewBars}', accent: AluColors.steelNavy),
              KpiTile(l10n.t('waste_pct'), '${res.wastePercent.toStringAsFixed(1)} %',
                  accent: res.wastePercent > 15 ? AluColors.errorRed : AluColors.okGreen),
              KpiTile(l10n.t('reusable_offcut'), '${(res.reusable / 1000).toStringAsFixed(2)} m',
                  accent: AluColors.okGreen),
            ],
          ),
          const SizedBox(height: 10),
          for (final g in res.groups) _groupCard(g, l10n),
        ],
      ],
    );
  }

  Widget _buildManualTab(AppState state, AppL10n l10n) {
    final presets = <double>[3000, 4000, 5000, 6000, 6500];
    final manualPlan = CuttingOptimizer.optimizeGroup(
      key: _manualRefCtrl.text,
      reference: _manualRefCtrl.text.isEmpty ? 'PROF' : _manualRefCtrl.text,
      name: l10n.t('manual_opt'),
      barLength: _manualBarLength,
      pieces: _manualCuts,
      settings: _optSettings.copyWithUseStock(false),
    );
    final opt = OptimizationResult([manualPlan], _optSettings);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _manualRefCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: l10n.t('reference')),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final b in presets)
                      ChoiceChip(
                        label: Text('${b.round()} mm'),
                        selected: _manualBarLength == b,
                        onSelected: (_) => setState(() => _manualBarLength = b),
                      ),
                    ActionChip(
                      label: Text(!presets.contains(_manualBarLength)
                          ? '${Units.fmtMm(_manualBarLength)} mm'
                          : l10n.t('custom_length')),
                      onPressed: () async {
                        final c = TextEditingController(text: Units.fmtMm(_manualBarLength));
                        final v = await showDialog<double>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(l10n.t('bar_length_mm')),
                            content: TextField(controller: c, keyboardType: TextInputType.number),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.t('cancel'))),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, Units.parseNumber(c.text)),
                                child: Text(l10n.t('confirm')),
                              ),
                            ],
                          ),
                        );
                        if (v != null && v > 100) setState(() => _manualBarLength = v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _settingsRow(l10n),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _manualLenCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: l10n.t('length_mm')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _manualQtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: l10n.t('qty')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: TextField(
                        controller: _manualLabelCtrl,
                        decoration: InputDecoration(labelText: l10n.t('item_label')),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      onPressed: () {
                        final len = Units.parseNumber(_manualLenCtrl.text);
                        final q = (Units.parseNumber(_manualQtyCtrl.text) ?? 1).round();
                        if (len == null || len <= 0 || q <= 0) return;
                        setState(() {
                          _manualCuts.add(CutRequest(len, q, _manualLabelCtrl.text.trim()));
                          _manualLenCtrl.clear();
                          _manualLabelCtrl.clear();
                        });
                      },
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < _manualCuts.length; i++)
                      InputChip(
                        label: Text(
                          '${Units.fmtMm(_manualCuts[i].length)} mm × ${_manualCuts[i].qty}'
                          '${_manualCuts[i].label.isNotEmpty ? ' (${_manualCuts[i].label})' : ''}',
                        ),
                        onDeleted: () => setState(() => _manualCuts.removeAt(i)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _manualCuts.isEmpty
                      ? null
                      : () => _exportPlanPdf(_manualRefCtrl.text, opt),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: Text(l10n.t('cutting_plan_pdf')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _groupCard(manualPlan, l10n),
      ],
    );
  }

  Widget _settingsRow(AppL10n l10n) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _numBox(l10n.t('kerf_mm'), _kerf, (v) => setState(() => _kerf = v)),
          _numBox(l10n.t('trim_start_mm'), _trimStart, (v) => setState(() => _trimStart = v)),
          _numBox(l10n.t('trim_end_mm'), _trimEnd, (v) => setState(() => _trimEnd = v)),
          _numBox(l10n.t('tolerance_mm'), _tolerance, (v) => setState(() => _tolerance = v)),
          _numBox(l10n.t('min_reusable_mm'), _minReusable, (v) => setState(() => _minReusable = v)),
        ],
      );

  Widget _numBox(String label, double val, ValueChanged<double> onChanged) => SizedBox(
        width: 120,
        child: TextFormField(
          initialValue: Units.fmtMm(val),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: label),
          onChanged: (t) {
            final v = Units.parseNumber(t);
            if (v != null && v >= 0) onChanged(v);
          },
        ),
      );

  Widget _groupCard(GroupPlan g, AppL10n l10n) => Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('${g.reference} — ${g.name}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                  ),
                  StatusPill('${g.newBars} barres', AluColors.steelNavy),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${l10n.t('used_length')}: ${(g.usedLength / 1000).toStringAsFixed(2)} m · '
                '${l10n.t('waste_pct')}: ${g.wastePercent.toStringAsFixed(1)}%',
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < g.bars.length; i++)
                BarDiagramCard(index: i, bar: g.bars[i], reference: g.reference),
            ],
          ),
        ),
      );
}

extension on OptimizerSettings {
  OptimizerSettings copyWithUseStock(bool value) => OptimizerSettings(
        kerf: kerf,
        trimStart: trimStart,
        trimEnd: trimEnd,
        tolerance: tolerance,
        minReusable: minReusable,
        useStock: value,
      );
}
