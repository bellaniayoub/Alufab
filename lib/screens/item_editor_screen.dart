/// Interactive dimension & specification input screen with live 2D technical
/// drawing preview and real-time formula validation.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/demo_catalog.dart';
import '../drawing/technical_drawing.dart';
import '../engine/calc_models.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'technical_drawing_screen.dart';

class ItemEditorScreen extends StatefulWidget {
  final ProductModel model;

  /// Null when starting a brand-new project from this screen.
  final int? targetProjectId;

  /// Non-null when editing an existing item.
  final ProjectItem? existingItem;

  const ItemEditorScreen({
    super.key,
    required this.model,
    this.targetProjectId,
    this.existingItem,
  });

  @override
  State<ItemEditorScreen> createState() => _ItemEditorScreenState();
}

class _ItemEditorScreenState extends State<ItemEditorScreen> {
  final _projectNameCtrl = TextEditingController();
  final _customerNameCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();
  final _widthCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _depthCtrl = TextEditingController();
  final _qtyCtrl = TextEditingController();
  final _panelsCtrl = TextEditingController();
  final _tracksCtrl = TextEditingController();
  final _glassThickCtrl = TextEditingController();
  final _glassAdjWCtrl = TextEditingController();
  final _glassAdjHCtrl = TextEditingController();
  final _shelvesCtrl = TextEditingController();
  final _compartmentsCtrl = TextEditingController();
  final _doorsCtrl = TextEditingController();
  final _optionsCtrl = TextEditingController();
  final Map<String, TextEditingController> _extraCtrls = {};

  int? _seriesId;
  int? _glassTypeId;
  int? _backPanelTypeId;
  int? _shelfMaterialId;
  String _openingDir = 'left';
  String _frameType = 'standard';
  String _colour = defaultColours.first;
  String _finish = defaultFinishes.first;
  bool _saving = false;

  bool get _isNewProject => widget.targetProjectId == null && widget.existingItem == null;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppState>();
    final cat = state.catalog;
    final m = widget.model;
    final ex = widget.existingItem;

    final availSeries = cat.seriesForModel(m.id!);
    final defaultSeries = availSeries.isNotEmpty
        ? availSeries.first.id
        : (cat.series.values.isNotEmpty ? cat.series.values.first.id : null);
    final defaultGlass = m.flag('panelFill')
        ? (cat.glassTypes.values.where((g) => g.kind == FillingKind.composite).firstOrNull?.id ??
            cat.glassTypes.keys.firstOrNull)
        : cat.glassTypes.keys.firstOrNull;
    final defaultBack = cat.glassTypes.values
            .where((g) => g.name.toLowerCase().contains('fond') || g.thickness <= 4)
            .firstOrNull
            ?.id ??
        defaultGlass;
    final defaultShelf = cat.glassTypes.values
            .where((g) => g.thickness >= 6)
            .firstOrNull
            ?.id ??
        defaultGlass;

    _projectNameCtrl.text = m.nameFr;
    _labelCtrl.text = ex?.label ?? m.nameFr;
    _widthCtrl.text = Units.fmtMm(ex?.width ?? m.def('W', 1200));
    _heightCtrl.text = Units.fmtMm(ex?.height ?? m.def('H', 1200));
    _depthCtrl.text = Units.fmtMm(ex?.depth ?? m.def('D', m.isCabinet ? 350 : 0));
    _qtyCtrl.text = '${ex?.quantity ?? 1}';
    _panelsCtrl.text = '${ex?.panels ?? m.def('N', 1).round()}';
    _tracksCtrl.text =
        '${ex?.tracks ?? m.def('K', m.drawingType == DrawingType.sliding ? 2 : 0).round()}';
    _shelvesCtrl.text = '${ex?.shelves ?? m.def('S', 1).round()}';
    _compartmentsCtrl.text = '${ex?.compartments ?? m.def('C', 1).round()}';
    _doorsCtrl.text = '${ex?.doors ?? m.def('ND', 1).round()}';
    _glassAdjWCtrl.text = Units.fmtMm(ex?.glassAdjustW ?? 0);
    _glassAdjHCtrl.text = Units.fmtMm(ex?.glassAdjustH ?? 0);
    _optionsCtrl.text = ex?.options ?? '';

    _seriesId = ex?.seriesId ?? defaultSeries;
    _glassTypeId = ex?.glassTypeId ?? defaultGlass;
    _backPanelTypeId = ex?.backPanelTypeId ?? defaultBack;
    _shelfMaterialId = ex?.shelfMaterialId ?? defaultShelf;
    _openingDir = (ex?.openingDirection.isNotEmpty == true) ? ex!.openingDirection : 'left';
    _frameType = (ex?.frameType.isNotEmpty == true) ? ex!.frameType : 'standard';
    _colour = (ex?.colour.isNotEmpty == true) ? ex!.colour : defaultColours.first;
    _finish = (ex?.finish.isNotEmpty == true) ? ex!.finish : defaultFinishes.first;

    final gObj = _glassTypeId == null ? null : cat.glassTypes[_glassTypeId];
    _glassThickCtrl.text = Units.fmtMm(ex?.glassThickness ?? gObj?.thickness ?? 4);

    for (final p in m.extraParams) {
      _extraCtrls[p.key] =
          TextEditingController(text: Units.fmtMm(ex?.extra[p.key] ?? p.defaultValue));
    }
  }

  @override
  void dispose() {
    for (final c in [
      _projectNameCtrl,
      _customerNameCtrl,
      _labelCtrl,
      _widthCtrl,
      _heightCtrl,
      _depthCtrl,
      _qtyCtrl,
      _panelsCtrl,
      _tracksCtrl,
      _glassThickCtrl,
      _glassAdjWCtrl,
      _glassAdjHCtrl,
      _shelvesCtrl,
      _compartmentsCtrl,
      _doorsCtrl,
      _optionsCtrl,
      ..._extraCtrls.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  ProjectItem _buildDraftItem() {
    double d(TextEditingController c, double def) => Units.parseNumber(c.text) ?? def;
    int i(TextEditingController c, int def) => (Units.parseNumber(c.text) ?? def).round();

    return ProjectItem(
      id: widget.existingItem?.id,
      projectId: widget.existingItem?.projectId ?? widget.targetProjectId ?? 0,
      productModelId: widget.model.id!,
      seriesId: _seriesId,
      label: _labelCtrl.text.trim(),
      width: d(_widthCtrl, 0),
      height: d(_heightCtrl, 0),
      depth: widget.model.isCabinet ? d(_depthCtrl, 0) : 0,
      quantity: i(_qtyCtrl, 1),
      panels: i(_panelsCtrl, 1),
      tracks: widget.model.drawingType == DrawingType.sliding ? i(_tracksCtrl, 2) : 0,
      openingDirection: _openingDir,
      frameType: _frameType,
      glassTypeId: _glassTypeId,
      glassThickness: Units.parseNumber(_glassThickCtrl.text),
      colour: _colour,
      finish: _finish,
      shelves: widget.model.isCabinet ? i(_shelvesCtrl, 0) : 0,
      compartments: widget.model.isCabinet ? i(_compartmentsCtrl, 1) : 1,
      doors: widget.model.isCabinet ? i(_doorsCtrl, 0) : 0,
      backPanelTypeId: widget.model.isCabinet ? _backPanelTypeId : null,
      shelfMaterialId: widget.model.isCabinet ? _shelfMaterialId : null,
      glassAdjustW: d(_glassAdjWCtrl, 0),
      glassAdjustH: d(_glassAdjHCtrl, 0),
      extra: {
        for (final e in _extraCtrls.entries) e.key: d(e.value, 0),
      },
      options: _optionsCtrl.text.trim(),
      sortOrder: widget.existingItem?.sortOrder ?? 0,
    );
  }

  Future<void> _save() async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    final draft = _buildDraftItem();
    final res = state.engine.calculateItem(draft, 0);
    if (res.hasErrors) {
      showSnack(context, l10n.message(res.messages.firstWhere((m) => m.isError)), error: true);
      return;
    }

    setState(() => _saving = true);
    try {
      int projectId;
      if (_isNewProject) {
        final name = _projectNameCtrl.text.trim().isEmpty
            ? widget.model.name(l10n.lang)
            : _projectNameCtrl.text.trim();
        final project = Project(
          name: name,
          customerName: _customerNameCtrl.text.trim(),
          costs: CostSettings(taxPercent: state.settings.defaultTaxPercent),
        );
        projectId = await state.saveProject(project);
      } else {
        projectId = widget.existingItem?.projectId ?? widget.targetProjectId!;
      }
      draft.projectId = projectId;
      await state.saveProjectItem(draft);
      if (mounted) Navigator.pop(context, projectId);
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);
    final cat = state.catalog;
    final m = widget.model;
    final draft = _buildDraftItem();
    final ItemResult liveResult = state.engine.calculateItem(draft, 0);

    final allSeries = cat.series.values.toList();
    final allGlass = cat.glassTypes.values.toList();
    final colours = {
      ...defaultColours,
      if (_colour.isNotEmpty) _colour,
    }.toList();
    final finishes = {
      ...defaultFinishes,
      if (_finish.isNotEmpty) _finish,
    }.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(m.name(l10n.lang)),
        actions: [
          IconButton(
            tooltip: l10n.t('fullscreen_drawing'),
            icon: const Icon(Icons.fullscreen),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TechnicalDrawingScreen(model: m, item: draft, result: liveResult),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_circle_outline),
            label: Text(l10n.t('save')),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Live Technical Drawing Preview
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          TechnicalDrawingScreen(model: m, item: draft, result: liveResult),
                    ),
                  ),
                  child: TechnicalDrawingWidget(
                    model: m,
                    item: draft,
                    result: liveResult,
                    height: 220,
                    showDetails: true,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                  child: Row(
                    children: [
                      const Icon(Icons.straighten, size: 16),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${liveResult.pieces.length} ${l10n.t('tab_cuts').toLowerCase()} · '
                          '${liveResult.glass.fold(0, (s, g) => s + g.qty)} vitr. · '
                          '${liveResult.accessories.length} acc.',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                TechnicalDrawingScreen(model: m, item: draft, result: liveResult),
                          ),
                        ),
                        child: Text(l10n.t('fullscreen_drawing')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Live validation banner
          CalcMessagesBanner(messages: liveResult.messages),

          // Project & Customer fields when starting a new project
          if (_isNewProject) ...[
            _section(l10n.t('new_project')),
            TextField(
              controller: _projectNameCtrl,
              decoration: InputDecoration(labelText: l10n.t('project_name')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _customerNameCtrl,
              decoration: InputDecoration(labelText: l10n.t('customer_name')),
            ),
            const SizedBox(height: 14),
          ],

          _section('Dimensions (mm)'),
          TextField(
            controller: _labelCtrl,
            onChanged: (_) => _refresh(),
            decoration: InputDecoration(labelText: l10n.t('item_label')),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _numField(_widthCtrl, l10n.t('overall_width'))),
              const SizedBox(width: 10),
              Expanded(child: _numField(_heightCtrl, l10n.t('overall_height'))),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (m.isCabinet) ...[
                Expanded(child: _numField(_depthCtrl, l10n.t('depth'))),
                const SizedBox(width: 10),
              ],
              Expanded(child: _numField(_qtyCtrl, l10n.t('quantity'), integer: true)),
              if (!m.isCabinet) ...[
                const SizedBox(width: 10),
                Expanded(child: _numField(_panelsCtrl, l10n.t('panels'), integer: true)),
              ],
            ],
          ),
          if (m.drawingType == DrawingType.sliding) ...[
            const SizedBox(height: 10),
            _numField(_tracksCtrl, l10n.t('tracks'), integer: true),
          ],

          // Extra model-specific parameters (TH, SPW, R, DW)
          if (m.extraParams.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final ep in m.extraParams)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _numField(_extraCtrls[ep.key]!, ep.label(l10n.lang)),
              ),
          ],

          // Cabinet-specific fields
          if (m.isCabinet) ...[
            const SizedBox(height: 6),
            _section(l10n.t('kitchen_cabinets')),
            Row(
              children: [
                Expanded(child: _numField(_doorsCtrl, l10n.t('doors_count'), integer: true)),
                const SizedBox(width: 10),
                Expanded(child: _numField(_shelvesCtrl, l10n.t('shelves'), integer: true)),
                const SizedBox(width: 10),
                Expanded(child: _numField(_compartmentsCtrl, l10n.t('compartments'), integer: true)),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _backPanelTypeId,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.t('back_panel_type')),
              items: [
                for (final g in allGlass)
                  DropdownMenuItem(value: g.id, child: Text('${g.name} (${Units.fmtMm(g.thickness)} mm)')),
              ],
              onChanged: (v) => setState(() => _backPanelTypeId = v),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _shelfMaterialId,
              isExpanded: true,
              decoration: InputDecoration(labelText: l10n.t('shelf_material')),
              items: [
                for (final g in allGlass)
                  DropdownMenuItem(value: g.id, child: Text('${g.name} (${Units.fmtMm(g.thickness)} mm)')),
              ],
              onChanged: (v) => setState(() => _shelfMaterialId = v),
            ),
          ],

          const SizedBox(height: 14),
          _section(l10n.t('aluminium_series')),
          DropdownButtonFormField<int>(
            initialValue: _seriesId,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.t('aluminium_series')),
            items: [
              for (final s in allSeries)
                DropdownMenuItem(
                  value: s.id,
                  child: Row(
                    children: [
                      Expanded(child: Text(s.name, overflow: TextOverflow.ellipsis)),
                      if (s.isDemo)
                        StatusPill(l10n.t('demo'), AluColors.warnAmber)
                      else if (s.fullyVerified)
                        StatusPill(l10n.t('verified'), AluColors.okGreen)
                      else
                        StatusPill(l10n.t('unverified'), Colors.blueGrey),
                    ],
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _seriesId = v),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _openingDir,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.t('opening_direction')),
                  items: [
                    DropdownMenuItem(value: 'left', child: Text(l10n.t('opening_left'))),
                    DropdownMenuItem(value: 'right', child: Text(l10n.t('opening_right'))),
                    DropdownMenuItem(value: 'inward', child: Text(l10n.t('opening_inward'))),
                    DropdownMenuItem(value: 'outward', child: Text(l10n.t('opening_outward'))),
                    DropdownMenuItem(value: 'both', child: Text(l10n.t('opening_both'))),
                  ],
                  onChanged: (v) => setState(() => _openingDir = v ?? 'left'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _frameType,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.t('frame_type')),
                  items: [
                    DropdownMenuItem(value: 'standard', child: Text(l10n.t('frame_standard'))),
                    DropdownMenuItem(value: 'renovation', child: Text(l10n.t('frame_renovation'))),
                    DropdownMenuItem(value: 'monobloc', child: Text(l10n.t('frame_monobloc'))),
                    DropdownMenuItem(value: 'flush', child: Text(l10n.t('frame_flush'))),
                  ],
                  onChanged: (v) => setState(() => _frameType = v ?? 'standard'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _colour,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.t('aluminium_colour')),
                  items: [for (final c in colours) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => _colour = v ?? ''),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _finish,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: l10n.t('profile_finish')),
                  items: [for (final f in finishes) DropdownMenuItem(value: f, child: Text(f))],
                  onChanged: (v) => setState(() => _finish = v ?? ''),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          _section(l10n.t('glass_type')),
          DropdownButtonFormField<int>(
            initialValue: _glassTypeId,
            isExpanded: true,
            decoration: InputDecoration(labelText: l10n.t('glass_type')),
            items: [
              for (final g in allGlass)
                DropdownMenuItem(
                  value: g.id,
                  child: Text('${g.name} (${Units.fmtMm(g.thickness)} mm)',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) {
              setState(() {
                _glassTypeId = v;
                final g = v == null ? null : cat.glassTypes[v];
                if (g != null) _glassThickCtrl.text = Units.fmtMm(g.thickness);
              });
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _numField(_glassThickCtrl, l10n.t('glass_thickness'))),
              const SizedBox(width: 8),
              Expanded(child: _numField(_glassAdjWCtrl, l10n.t('glass_adjust_w'), allowSigned: true)),
              const SizedBox(width: 8),
              Expanded(child: _numField(_glassAdjHCtrl, l10n.t('glass_adjust_h'), allowSigned: true)),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _optionsCtrl,
            decoration: InputDecoration(labelText: l10n.t('additional_options')),
            maxLines: 2,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13.5,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );

  Widget _numField(
    TextEditingController c,
    String label, {
    bool integer = false,
    bool allowSigned = false,
  }) =>
      TextField(
        controller: c,
        keyboardType: TextInputType.numberWithOptions(decimal: !integer, signed: allowSigned),
        onChanged: (_) => _refresh(),
        decoration: InputDecoration(labelText: label),
      );
}
