/// Configurable Formula & Recipe Editor with live syntax/variable validation
/// and workshop owner approval before production use.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../engine/calculation_engine.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class RecipeEditorScreen extends StatefulWidget {
  final Recipe recipe;
  const RecipeEditorScreen({super.key, required this.recipe});

  @override
  State<RecipeEditorScreen> createState() => _RecipeEditorScreenState();
}

class _RecipeEditorScreenState extends State<RecipeEditorScreen> {
  late Recipe _recipe;
  late TextEditingController _nameCtrl;
  late TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    _recipe = widget.recipe.copy();
    _nameCtrl = TextEditingController(text: _recipe.name);
    _notesCtrl = TextEditingController(text: _recipe.notes);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _save({bool pop = true}) async {
    _recipe.name = _nameCtrl.text.trim().isEmpty ? _recipe.name : _nameCtrl.text.trim();
    _recipe.notes = _notesCtrl.text.trim();
    _recipe.isDemo = false;
    final id = await context.read<AppState>().saveRecipe(_recipe);
    _recipe.id = id;
    if (pop && mounted) Navigator.pop(context, true);
  }

  Future<void> _toggleApproval(List<String> problems) async {
    final l10n = AppL10n.of(context);
    if (_recipe.approved) {
      setState(() {
        _recipe.approved = false;
        _recipe.approvedBy = '';
        _recipe.approvedAt = null;
      });
      await _save(pop: false);
      return;
    }
    if (problems.isNotEmpty) {
      showSnack(context, problems.first, error: true);
      return;
    }
    final nameC = TextEditingController(text: _recipe.approvedBy);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.t('approve_recipe')),
        content: TextField(
          controller: nameC,
          decoration: InputDecoration(labelText: l10n.t('approver_name')),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('confirm'))),
        ],
      ),
    );
    if (ok == true) {
      setState(() {
        _recipe.approved = true;
        _recipe.approvedBy = nameC.text.trim().isEmpty ? 'Atelier' : nameC.text.trim();
        _recipe.approvedAt = DateTime.now();
        _recipe.isDemo = false;
      });
      await _save(pop: false);
      if (mounted) showSnack(context, l10n.t('approved'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);
    final cat = state.catalog;
    final model = cat.models[_recipe.productModelId];
    final series = cat.series[_recipe.seriesId];
    final seriesProfiles = cat.profilesOfSeries(_recipe.seriesId);
    final allProfiles = seriesProfiles.isNotEmpty ? seriesProfiles : cat.profiles.values.toList();
    final problems = state.engine.validateRecipe(_recipe);

    return Scaffold(
      appBar: AppBar(
        title: Text(_recipe.name),
        actions: [
          IconButton(
            tooltip: l10n.t('save'),
            icon: const Icon(Icons.save_outlined),
            onPressed: () => _save(pop: true),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          // Header & Approval status
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${model?.name(l10n.lang) ?? ''} · ${series?.name ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      StatusPill(
                        _recipe.approved ? l10n.t('approved') : l10n.t('not_approved'),
                        _recipe.approved ? AluColors.okGreen : AluColors.warnAmber,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(labelText: l10n.t('item_label')),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(labelText: 'Notes'),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Variables de base : ${CalculationEngine.baseVariableNames.join(', ')}'
                    '${series != null && series.params.isNotEmpty ? ' · Série : ${series.params.map((p) => p.key).join(', ')}' : ''}',
                    style: TextStyle(
                        fontSize: 11.5, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () => _toggleApproval(problems),
                    style: FilledButton.styleFrom(
                      backgroundColor: _recipe.approved ? Colors.blueGrey : AluColors.okGreen,
                    ),
                    icon: Icon(_recipe.approved ? Icons.undo : Icons.verified_outlined),
                    label: Text(_recipe.approved
                        ? l10n.t('revoke_approval')
                        : l10n.t('approve_recipe')),
                  ),
                ],
              ),
            ),
          ),

          // Live validation feedback
          if (problems.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AluColors.errorRed.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AluColors.errorRed.withValues(alpha: 0.45)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final p in problems)
                    Text('• $p', style: const TextStyle(color: AluColors.errorRed, fontSize: 12)),
                ],
              ),
            ),

          // 1. Intermediate Variables
          _sectionHeader('Variables intermédiaires', () => _editVarDialog(null)),
          for (var i = 0; i < _recipe.variables.length; i++)
            Card(
              child: ListTile(
                dense: true,
                onTap: () => _editVarDialog(i),
                title: Text('${_recipe.variables[i].name} = ${_recipe.variables[i].formula}',
                    style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700)),
                subtitle: _recipe.variables[i].description.isNotEmpty
                    ? Text(_recipe.variables[i].description)
                    : null,
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                  onPressed: () => setState(() => _recipe.variables.removeAt(i)),
                ),
              ),
            ),

          // 2. Profile Cut Lines
          _sectionHeader(l10n.t('profiles'), () => _editProfileLineDialog(null, allProfiles)),
          for (var i = 0; i < _recipe.profileLines.length; i++) ...[
            Builder(builder: (_) {
              final pl = _recipe.profileLines[i];
              final pr = pl.profileId == null ? null : cat.profiles[pl.profileId];
              return Card(
                child: ListTile(
                  dense: true,
                  onTap: () => _editProfileLineDialog(i, allProfiles),
                  title: Text('${pl.label}  (${pr?.reference ?? '?'})',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    'L = ${pl.lengthFormula}  |  Qté = ${pl.qtyFormula}  |  ${pl.angleA.round()}°/${pl.angleB.round()}°'
                    '${pl.condition.isNotEmpty ? '  |  si ${pl.condition}' : ''}',
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                    onPressed: () => setState(() => _recipe.profileLines.removeAt(i)),
                  ),
                ),
              );
            }),
          ],

          // 3. Glass Lines
          _sectionHeader(l10n.t('glass_type'), () => _editGlassLineDialog(null)),
          for (var i = 0; i < _recipe.glassLines.length; i++)
            Card(
              child: ListTile(
                dense: true,
                onTap: () => _editGlassLineDialog(i),
                title: Text(_recipe.glassLines[i].label,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  'L = ${_recipe.glassLines[i].widthFormula}  ×  H = ${_recipe.glassLines[i].heightFormula}  |  Qté = ${_recipe.glassLines[i].qtyFormula}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                  onPressed: () => setState(() => _recipe.glassLines.removeAt(i)),
                ),
              ),
            ),

          // 4. Gasket Lines
          _sectionHeader(l10n.t('gaskets_seals'), () => _editGasketLineDialog(null, cat.gaskets.values.toList())),
          for (var i = 0; i < _recipe.gasketLines.length; i++) ...[
            Builder(builder: (_) {
              final gl = _recipe.gasketLines[i];
              final gk = gl.gasketId == null ? null : cat.gaskets[gl.gasketId];
              return Card(
                child: ListTile(
                  dense: true,
                  onTap: () => _editGasketLineDialog(i, cat.gaskets.values.toList()),
                  title: Text('${gl.label} (${gk?.reference ?? '?'})',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('L (mm) = ${gl.lengthFormula}',
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                    onPressed: () => setState(() => _recipe.gasketLines.removeAt(i)),
                  ),
                ),
              );
            }),
          ],

          // 5. Accessory Lines
          _sectionHeader(
              l10n.t('accessories'), () => _editAccLineDialog(null, cat.accessories.values.toList())),
          for (var i = 0; i < _recipe.accessoryLines.length; i++) ...[
            Builder(builder: (_) {
              final al = _recipe.accessoryLines[i];
              final ac = al.accessoryId == null ? null : cat.accessories[al.accessoryId];
              return Card(
                child: ListTile(
                  dense: true,
                  onTap: () => _editAccLineDialog(i, cat.accessories.values.toList()),
                  title: Text('${al.label} (${ac?.reference ?? '?'})',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Qté = ${al.qtyFormula}',
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                    onPressed: () => setState(() => _recipe.accessoryLines.removeAt(i)),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, VoidCallback onAdd) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: Theme.of(context).colorScheme.primary)),
            ),
            IconButton(onPressed: onAdd, icon: const Icon(Icons.add_circle_outline)),
          ],
        ),
      );

  Future<void> _editVarDialog(int? idx) async {
    final ex = idx == null ? null : _recipe.variables[idx];
    final nameC = TextEditingController(text: ex?.name ?? '');
    final formC = TextEditingController(text: ex?.formula ?? '');
    final descC = TextEditingController(text: ex?.description ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Variable'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nom (ex: SW)')),
            const SizedBox(height: 8),
            TextField(controller: formC, decoration: const InputDecoration(labelText: 'Formule')),
            const SizedBox(height: 8),
            TextField(controller: descC, decoration: const InputDecoration(labelText: 'Description')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
        ],
      ),
    );
    if (ok == true) {
      final v = RecipeVariable(
          name: nameC.text.trim(), formula: formC.text.trim(), description: descC.text.trim());
      setState(() {
        if (idx == null) {
          _recipe.variables.add(v);
        } else {
          _recipe.variables[idx] = v;
        }
        _recipe.approved = false;
      });
    }
  }

  Future<void> _editProfileLineDialog(int? idx, List<Profile> profiles) async {
    final ex = idx == null ? null : _recipe.profileLines[idx];
    final labelC = TextEditingController(text: ex?.label ?? '');
    final lenC = TextEditingController(text: ex?.lengthFormula ?? 'W');
    final qtyC = TextEditingController(text: ex?.qtyFormula ?? '2');
    final angAC = TextEditingController(text: Units.fmtMm(ex?.angleA ?? 45));
    final angBC = TextEditingController(text: Units.fmtMm(ex?.angleB ?? 45));
    final condC = TextEditingController(text: ex?.condition ?? '');
    int? pid = ex?.profileId ?? profiles.firstOrNull?.id;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Ligne profilé'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: labelC, decoration: const InputDecoration(labelText: 'Libellé')),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  initialValue: profiles.any((p) => p.id == pid) ? pid : null,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Profilé'),
                  items: [
                    for (final p in profiles)
                      DropdownMenuItem(value: p.id, child: Text('${p.reference} — ${p.name}')),
                  ],
                  onChanged: (v) => setD(() => pid = v),
                ),
                const SizedBox(height: 8),
                TextField(controller: lenC, decoration: const InputDecoration(labelText: 'Formule longueur')),
                const SizedBox(height: 8),
                TextField(controller: qtyC, decoration: const InputDecoration(labelText: 'Formule quantité')),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: angAC,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Angle A (°)'))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: angBC,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'Angle B (°)'))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                    controller: condC,
                    decoration: const InputDecoration(labelText: 'Condition (optionnelle, ex: N > 1)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final line = ProfileLine(
        label: labelC.text.trim(),
        profileId: pid,
        lengthFormula: lenC.text.trim(),
        qtyFormula: qtyC.text.trim(),
        angleA: Units.parseNumber(angAC.text) ?? 90,
        angleB: Units.parseNumber(angBC.text) ?? 90,
        condition: condC.text.trim(),
      );
      setState(() {
        if (idx == null) {
          _recipe.profileLines.add(line);
        } else {
          _recipe.profileLines[idx] = line;
        }
        _recipe.approved = false;
      });
    }
  }

  Future<void> _editGlassLineDialog(int? idx) async {
    final ex = idx == null ? null : _recipe.glassLines[idx];
    final labelC = TextEditingController(text: ex?.label ?? 'Vitrage');
    final wC = TextEditingController(text: ex?.widthFormula ?? 'SW - GDW');
    final hC = TextEditingController(text: ex?.heightFormula ?? 'SH - GDH');
    final qtyC = TextEditingController(text: ex?.qtyFormula ?? 'N');
    final condC = TextEditingController(text: ex?.condition ?? '');
    var src = ex?.source ?? GlassSource.item;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Ligne vitrage / remplissage'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: labelC, decoration: const InputDecoration(labelText: 'Libellé')),
                const SizedBox(height: 8),
                DropdownButtonFormField<GlassSource>(
                  initialValue: src,
                  items: const [
                    DropdownMenuItem(value: GlassSource.item, child: Text('Vitrage de l\'ouvrage')),
                    DropdownMenuItem(value: GlassSource.backPanel, child: Text('Panneau de fond (meuble)')),
                    DropdownMenuItem(value: GlassSource.shelf, child: Text('Étagère (meuble)')),
                  ],
                  onChanged: (v) => setD(() => src = v ?? src),
                ),
                const SizedBox(height: 8),
                TextField(controller: wC, decoration: const InputDecoration(labelText: 'Formule largeur')),
                const SizedBox(height: 8),
                TextField(controller: hC, decoration: const InputDecoration(labelText: 'Formule hauteur')),
                const SizedBox(height: 8),
                TextField(controller: qtyC, decoration: const InputDecoration(labelText: 'Formule quantité')),
                const SizedBox(height: 8),
                TextField(controller: condC, decoration: const InputDecoration(labelText: 'Condition')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final line = GlassLine(
        label: labelC.text.trim(),
        source: src,
        widthFormula: wC.text.trim(),
        heightFormula: hC.text.trim(),
        qtyFormula: qtyC.text.trim(),
        condition: condC.text.trim(),
      );
      setState(() {
        if (idx == null) {
          _recipe.glassLines.add(line);
        } else {
          _recipe.glassLines[idx] = line;
        }
        _recipe.approved = false;
      });
    }
  }

  Future<void> _editGasketLineDialog(int? idx, List<Gasket> gaskets) async {
    final ex = idx == null ? null : _recipe.gasketLines[idx];
    final labelC = TextEditingController(text: ex?.label ?? 'Joint');
    final lenC = TextEditingController(text: ex?.lengthFormula ?? '2*(W+H)');
    final condC = TextEditingController(text: ex?.condition ?? '');
    int? gid = ex?.gasketId ?? gaskets.firstOrNull?.id;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Ligne joint'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: labelC, decoration: const InputDecoration(labelText: 'Libellé')),
              const SizedBox(height: 8),
              DropdownButtonFormField<int?>(
                initialValue: gaskets.any((g) => g.id == gid) ? gid : null,
                isExpanded: true,
                items: [
                  for (final g in gaskets)
                    DropdownMenuItem(value: g.id, child: Text('${g.reference} — ${g.name}')),
                ],
                onChanged: (v) => setD(() => gid = v),
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: lenC,
                  decoration: const InputDecoration(labelText: 'Formule longueur nette (mm)')),
              const SizedBox(height: 8),
              TextField(controller: condC, decoration: const InputDecoration(labelText: 'Condition')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final line = GasketLine(
        label: labelC.text.trim(),
        gasketId: gid,
        lengthFormula: lenC.text.trim(),
        condition: condC.text.trim(),
      );
      setState(() {
        if (idx == null) {
          _recipe.gasketLines.add(line);
        } else {
          _recipe.gasketLines[idx] = line;
        }
        _recipe.approved = false;
      });
    }
  }

  Future<void> _editAccLineDialog(int? idx, List<Accessory> accessories) async {
    final ex = idx == null ? null : _recipe.accessoryLines[idx];
    final labelC = TextEditingController(text: ex?.label ?? 'Accessoire');
    final qtyC = TextEditingController(text: ex?.qtyFormula ?? '1');
    final condC = TextEditingController(text: ex?.condition ?? '');
    int? aid = ex?.accessoryId ?? accessories.firstOrNull?.id;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: const Text('Ligne accessoire'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: labelC, decoration: const InputDecoration(labelText: 'Libellé')),
              const SizedBox(height: 8),
              DropdownButtonFormField<int?>(
                initialValue: accessories.any((a) => a.id == aid) ? aid : null,
                isExpanded: true,
                items: [
                  for (final a in accessories)
                    DropdownMenuItem(value: a.id, child: Text('${a.reference} — ${a.name}')),
                ],
                onChanged: (v) => setD(() => aid = v),
              ),
              const SizedBox(height: 8),
              TextField(controller: qtyC, decoration: const InputDecoration(labelText: 'Formule quantité')),
              const SizedBox(height: 8),
              TextField(controller: condC, decoration: const InputDecoration(labelText: 'Condition')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('OK')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final line = AccessoryLine(
        label: labelC.text.trim(),
        accessoryId: aid,
        qtyFormula: qtyC.text.trim(),
        condition: condC.text.trim(),
      );
      setState(() {
        if (idx == null) {
          _recipe.accessoryLines.add(line);
        } else {
          _recipe.accessoryLines[idx] = line;
        }
        _recipe.approved = false;
      });
    }
  }
}
