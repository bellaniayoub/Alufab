/// Editable Aluminium Profile Library:
///  1. Series & Manufacturer Rules / Deductions
///  2. Aluminium Profiles (full specs, cross-section image, duplicate, CSV/JSON import/export)
///  3. Calculation Formulas (Recipes + workshop approval)
///  4. Glass Types, Rubber Gaskets & Accessories
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/demo_catalog.dart';
import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/pdf_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'recipe_editor_screen.dart';

class ProfileLibraryScreen extends StatefulWidget {
  const ProfileLibraryScreen({super.key});

  @override
  State<ProfileLibraryScreen> createState() => _ProfileLibraryScreenState();
}

class _ProfileLibraryScreenState extends State<ProfileLibraryScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  int? _profileSeriesFilter;
  ProfileCategory? _profileCatFilter;
  String _profileSearch = '';
  int? _recipeSeriesFilter;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Import / Export Profiles (CSV & JSON)
  // ---------------------------------------------------------------------------

  Future<void> _exportProfilesCsv() async {
    final state = context.read<AppState>();
    final csv = BackupService.profilesToCsv(
      state.catalog.profiles.values.toList(),
      state.catalog.series,
    );
    final file = await BackupService.writeTempTextFile('profiles_alufab.csv', csv);
    await PdfService.shareBytes(await file.readAsBytes(), 'profiles_alufab.csv',
        mimeType: 'text/csv');
  }

  Future<void> _importProfilesCsv() async {
    final state = context.read<AppState>();
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['csv', 'txt']);
      if (f == null || f.path == null) return;
      final res =
          await BackupService.importProfilesCsv(state.database, await File(f.path!).readAsString());
      await state.reloadAll();
      if (mounted) {
        showSnack(context, 'CSV: +${res.imported} profilés (${res.skipped} ignorés)');
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  Future<void> _exportProfilesJson() async {
    final state = context.read<AppState>();
    final text = await BackupService.exportProfileLibraryJson(state.database);
    final file = await BackupService.writeTempTextFile('library_alufab.json', text);
    await PdfService.shareBytes(await file.readAsBytes(), 'library_alufab.json',
        mimeType: 'application/json');
  }

  Future<void> _importProfilesJson() async {
    final state = context.read<AppState>();
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['json']);
      if (f == null || f.path == null) return;
      final res = await BackupService.importProfileLibraryJson(
          state.database, await File(f.path!).readAsString());
      await state.reloadAll();
      if (mounted) {
        showSnack(context, 'JSON: +${res.seriesAdded} séries, +${res.profilesAdded} profilés');
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('profile_library')),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.import_export),
            onSelected: (v) {
              if (v == 'exp_csv') _exportProfilesCsv();
              if (v == 'imp_csv') _importProfilesCsv();
              if (v == 'exp_json') _exportProfilesJson();
              if (v == 'imp_json') _importProfilesJson();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'exp_csv', child: Text(l10n.t('export_profiles_csv'))),
              PopupMenuItem(value: 'imp_csv', child: Text(l10n.t('import_profiles_csv'))),
              PopupMenuItem(value: 'exp_json', child: Text(l10n.t('export_profiles_json'))),
              PopupMenuItem(value: 'imp_json', child: Text(l10n.t('import_profiles_json'))),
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
            Tab(text: '${l10n.t('series')} (${state.catalog.series.length})'),
            Tab(text: '${l10n.t('profiles')} (${state.catalog.profiles.length})'),
            Tab(text: '${l10n.t('recipes')} (${state.catalog.recipes.length})'),
            Tab(text: l10n.t('materials')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _buildSeriesTab(state, l10n),
          _buildProfilesTab(state, l10n),
          _buildRecipesTab(state, l10n),
          _buildMaterialsTab(state, l10n),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Tab 1: Series & Rules
  // ---------------------------------------------------------------------------

  Widget _buildSeriesTab(AppState state, AppL10n l10n) {
    final series = state.catalog.series.values.toList();
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        FilledButton.icon(
          onPressed: () => _editSeriesDialog(null),
          icon: const Icon(Icons.add),
          label: Text(l10n.t('add_series')),
        ),
        const SizedBox(height: 10),
        for (final s in series)
          Card(
            child: ListTile(
              onTap: () => _editSeriesDialog(s),
              title: Row(
                children: [
                  Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700))),
                  if (s.isDemo)
                    StatusPill(l10n.t('demo'), AluColors.warnAmber)
                  else if (s.fullyVerified && s.params.isNotEmpty)
                    StatusPill(l10n.t('verified'), AluColors.okGreen)
                  else
                    StatusPill(l10n.t('unverified'), Colors.blueGrey),
                ],
              ),
              subtitle: Text(
                '${s.manufacturer.isNotEmpty ? '${s.manufacturer} · ' : ''}'
                '${state.catalog.profilesOfSeries(s.id!).length} ${l10n.t('profiles').toLowerCase()} · '
                '${s.params.length} règles',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: AluColors.errorRed),
                onPressed: () => state.deleteSeries(s.id!),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _editSeriesDialog(ProfileSeries? existing) async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    final nameC = TextEditingController(text: existing?.name ?? '');
    final mfgC = TextEditingController(text: existing?.manufacturer ?? '');
    final notesC = TextEditingController(text: existing?.notes ?? '');
    var kind = existing?.kind ?? 'mixed';
    final params = (existing?.params ?? []).map((e) => e.copy()).toList();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? l10n.t('add_series') : existing.name),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(controller: nameC, decoration: InputDecoration(labelText: l10n.t('item_label'))),
                  const SizedBox(height: 8),
                  TextField(
                      controller: mfgC, decoration: InputDecoration(labelText: l10n.t('manufacturer'))),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: const ['hinged', 'sliding', 'cabinet', 'mixed', 'custom'].contains(kind)
                        ? kind
                        : 'mixed',
                    items: const [
                      DropdownMenuItem(value: 'hinged', child: Text('Battant / Frappe')),
                      DropdownMenuItem(value: 'sliding', child: Text('Coulissant')),
                      DropdownMenuItem(value: 'cabinet', child: Text('Meuble aluminium')),
                      DropdownMenuItem(value: 'mixed', child: Text('Mixte')),
                      DropdownMenuItem(value: 'custom', child: Text('Personnalisée')),
                    ],
                    onChanged: (v) => setD(() => kind = v ?? 'mixed'),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: notesC, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes')),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(l10n.t('series_params'),
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setD(() => params.add(SeriesParam(key: 'P${params.length + 1}', label: '')));
                        },
                        icon: const Icon(Icons.add, size: 16),
                        label: Text(l10n.t('add_param')),
                      ),
                    ],
                  ),
                  for (var i = 0; i < params.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(color: Theme.of(ctx).colorScheme.outlineVariant),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  initialValue: params[i].key,
                                  decoration: const InputDecoration(labelText: 'Code'),
                                  onChanged: (v) => params[i].key = v.trim(),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextFormField(
                                  initialValue: params[i].value == null ? '' : Units.fmtMm(params[i].value!),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(labelText: 'Valeur (mm)'),
                                  onChanged: (v) => params[i].value = Units.parseNumber(v),
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close, size: 18, color: AluColors.errorRed),
                                onPressed: () => setD(() => params.removeAt(i)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  initialValue: params[i].label,
                                  decoration: const InputDecoration(labelText: 'Description / Source'),
                                  onChanged: (v) => params[i].label = v,
                                ),
                              ),
                              Checkbox(
                                value: params[i].verified,
                                onChanged: (v) => setD(() => params[i].verified = v ?? false),
                              ),
                              Text(l10n.t('verified'), style: const TextStyle(fontSize: 11)),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('save'))),
          ],
        ),
      ),
    );

    if (saved == true && nameC.text.trim().isNotEmpty) {
      final s = ProfileSeries(
        id: existing?.id,
        name: nameC.text.trim(),
        manufacturer: mfgC.text.trim(),
        kind: kind,
        notes: notesC.text.trim(),
        isDemo: false,
        params: params.where((p) => p.key.isNotEmpty).toList(),
      );
      await state.saveSeries(s);
    }
  }

  // ---------------------------------------------------------------------------
  // Tab 2: Profiles
  // ---------------------------------------------------------------------------

  Widget _buildProfilesTab(AppState state, AppL10n l10n) {
    final series = state.catalog.series.values.toList();
    final q = _profileSearch.trim().toLowerCase();
    final list = state.catalog.profiles.values.where((p) {
      if (_profileSeriesFilter != null && p.seriesId != _profileSeriesFilter) return false;
      if (_profileCatFilter != null && p.category != _profileCatFilter) return false;
      if (q.isEmpty) return true;
      return p.reference.toLowerCase().contains(q) ||
          p.name.toLowerCase().contains(q) ||
          p.manufacturer.toLowerCase().contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: l10n.t('search'),
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => _profileSearch = v),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: series.isEmpty ? null : () => _editProfileDialog(null),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.t('add')),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(l10n.t('all_categories')),
                  selected: _profileSeriesFilter == null,
                  onSelected: (_) => setState(() => _profileSeriesFilter = null),
                ),
              ),
              for (final s in series)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: ChoiceChip(
                    label: Text(s.name),
                    selected: _profileSeriesFilter == s.id,
                    onSelected: (_) => setState(() => _profileSeriesFilter = s.id),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: FilterChip(
                  label: Text(l10n.t('all_categories')),
                  selected: _profileCatFilter == null,
                  onSelected: (_) => setState(() => _profileCatFilter = null),
                ),
              ),
              for (final c in ProfileCategory.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 6),
                  child: FilterChip(
                    label: Text(l10n.profileCategoryName(c)),
                    selected: _profileCatFilter == c,
                    onSelected: (_) =>
                        setState(() => _profileCatFilter = _profileCatFilter == c ? null : c),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(child: Text(l10n.t('no_data')))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final pr = list[i];
                    final sName = state.catalog.series[pr.seriesId]?.name ?? '';
                    return Card(
                      child: ListTile(
                        onTap: () => _editProfileDialog(pr),
                        leading: pr.imagePath != null && File(pr.imagePath!).existsSync()
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Image.file(File(pr.imagePath!),
                                    width: 44, height: 44, fit: BoxFit.cover),
                              )
                            : Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(Icons.crop_square_outlined, size: 22),
                              ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text('${pr.reference} — ${pr.name}',
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                            ),
                            if (!pr.isComplete)
                              StatusPill(l10n.t('incomplete'), AluColors.errorRed)
                            else if (pr.isDemo)
                              StatusPill(l10n.t('demo'), AluColors.warnAmber)
                            else if (pr.verified)
                              StatusPill(l10n.t('verified'), AluColors.okGreen)
                            else
                              StatusPill(l10n.t('unverified'), Colors.blueGrey),
                          ],
                        ),
                        subtitle: Text(
                          '$sName · ${l10n.profileCategoryName(pr.category)} · '
                          '${Units.fmtMm(pr.barLength)} mm · '
                          '${pr.weightPerM != null ? '${pr.weightPerM} kg/m' : '? kg/m'} · '
                          '${pr.effectivePricePerM != null ? '${pr.effectivePricePerM!.toStringAsFixed(1)} ${state.settings.currency}/m' : '? prix'}',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'dup') await state.duplicateProfile(pr);
                            if (v == 'del') await state.deleteProfile(pr.id!);
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'dup', child: Text(l10n.t('duplicate'))),
                            PopupMenuItem(
                              value: 'del',
                              child: Text(l10n.t('delete'),
                                  style: const TextStyle(color: AluColors.errorRed)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _editProfileDialog(Profile? existing) async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    final series = state.catalog.series.values.toList();
    var seriesId = existing?.seriesId ?? _profileSeriesFilter ?? series.first.id!;
    var category = existing?.category ?? ProfileCategory.frame;
    var verified = existing?.verified ?? false;
    String? imagePath = existing?.imagePath;

    final refC = TextEditingController(text: existing?.reference ?? '');
    final nameC = TextEditingController(text: existing?.name ?? '');
    final mfgC = TextEditingController(text: existing?.manufacturer ?? '');
    final barC = TextEditingController(text: Units.fmtMm(existing?.barLength ?? 6000));
    final wtC = TextEditingController(text: existing?.weightPerM?.toString() ?? '');
    final pmC = TextEditingController(text: existing?.pricePerM?.toString() ?? '');
    final pbC = TextEditingController(text: existing?.pricePerBar?.toString() ?? '');
    final angC = TextEditingController(text: Units.fmtMm(existing?.cutAngle ?? 45));
    final aaC = TextEditingController(text: existing?.assemblyAllowance?.toString() ?? '');
    final gdC = TextEditingController(text: existing?.glassDeduction?.toString() ?? '');
    final accC = TextEditingController(text: existing?.compatibleAccessories ?? '');
    final gskC = TextEditingController(text: existing?.compatibleGaskets ?? '');
    final colC = TextEditingController(
        text: (existing?.colours ?? defaultColours).join(', '));
    final notesC = TextEditingController(text: existing?.notes ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? l10n.t('add_profile') : existing.reference),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: seriesId,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.t('aluminium_series')),
                    items: [for (final s in series) DropdownMenuItem(value: s.id!, child: Text(s.name))],
                    onChanged: (v) => setD(() => seriesId = v ?? seriesId),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: refC,
                              decoration: InputDecoration(labelText: l10n.t('reference')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: nameC,
                              decoration: InputDecoration(labelText: l10n.t('profile')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<ProfileCategory>(
                          initialValue: category,
                          isExpanded: true,
                          items: [
                            for (final c in ProfileCategory.values)
                              DropdownMenuItem(value: c, child: Text(l10n.profileCategoryName(c))),
                          ],
                          onChanged: (v) => setD(() => category = v ?? category),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: mfgC,
                              decoration: InputDecoration(labelText: l10n.t('manufacturer')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: barC,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(labelText: l10n.t('bar_length_mm')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: wtC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('weight_per_m')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: pmC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('price_per_m')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: pbC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('price_per_bar')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: angC,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(labelText: l10n.t('cut_angle')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: aaC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('assembly_allowance')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: gdC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('glass_deduction')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                      controller: accC,
                      decoration: InputDecoration(labelText: l10n.t('compatible_accessories'))),
                  const SizedBox(height: 8),
                  TextField(
                      controller: gskC,
                      decoration: InputDecoration(labelText: l10n.t('compatible_gaskets'))),
                  const SizedBox(height: 8),
                  TextField(
                      controller: colC,
                      decoration: InputDecoration(labelText: l10n.t('available_colours'))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final f = await FilePicker.pickFile(type: FileType.image);
                          if (f?.path != null) setD(() => imagePath = f!.path);
                        },
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: Text(l10n.t('pick_image')),
                      ),
                      const SizedBox(width: 8),
                      if (imagePath != null)
                        Expanded(
                          child: Text(imagePath!.split(Platform.pathSeparator).last,
                              overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: verified,
                    onChanged: (v) => setD(() => verified = v ?? false),
                    title: Text(l10n.t('verified')),
                  ),
                  TextField(controller: notesC, decoration: const InputDecoration(labelText: 'Notes')),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('save'))),
          ],
        ),
      ),
    );

    if (ok == true && refC.text.trim().isNotEmpty) {
      final pr = Profile(
        id: existing?.id,
        seriesId: seriesId,
        reference: refC.text.trim(),
        name: nameC.text.trim().isEmpty ? refC.text.trim() : nameC.text.trim(),
        manufacturer: mfgC.text.trim(),
        category: category,
        imagePath: imagePath,
        barLength: Units.parseNumber(barC.text) ?? 6000,
        weightPerM: Units.parseNumber(wtC.text),
        pricePerM: Units.parseNumber(pmC.text),
        pricePerBar: Units.parseNumber(pbC.text),
        cutAngle: Units.parseNumber(angC.text) ?? 90,
        assemblyAllowance: Units.parseNumber(aaC.text),
        glassDeduction: Units.parseNumber(gdC.text),
        compatibleAccessories: accC.text.trim(),
        compatibleGaskets: gskC.text.trim(),
        colours: colC.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        verified: verified,
        notes: notesC.text.trim(),
        isDemo: false,
      );
      await state.saveProfile(pr);
    }
  }

  // ---------------------------------------------------------------------------
  // Tab 3: Formulas / Recipes
  // ---------------------------------------------------------------------------

  Widget _buildRecipesTab(AppState state, AppL10n l10n) {
    final series = state.catalog.series.values.toList();
    final recipes = state.catalog.recipes
        .where((r) => _recipeSeriesFilter == null || r.seriesId == _recipeSeriesFilter)
        .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text(l10n.t('all_categories')),
                          selected: _recipeSeriesFilter == null,
                          onSelected: (_) => setState(() => _recipeSeriesFilter = null),
                        ),
                      ),
                      for (final s in series)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: ChoiceChip(
                            label: Text(s.name),
                            selected: _recipeSeriesFilter == s.id,
                            onSelected: (_) => setState(() => _recipeSeriesFilter = s.id),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              FilledButton.icon(
                onPressed: () => _createRecipeDialog(state, l10n),
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.t('add')),
              ),
            ],
          ),
        ),
        Expanded(
          child: recipes.isEmpty
              ? Center(child: Text(l10n.t('no_data')))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: recipes.length,
                  itemBuilder: (context, i) {
                    final r = recipes[i];
                    final model = state.catalog.models[r.productModelId];
                    final ser = state.catalog.series[r.seriesId];
                    return Card(
                      child: ListTile(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => RecipeEditorScreen(recipe: r)),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            ),
                            StatusPill(
                              r.approved ? l10n.t('approved') : l10n.t('not_approved'),
                              r.approved ? AluColors.okGreen : AluColors.warnAmber,
                            ),
                          ],
                        ),
                        subtitle: Text(
                          '${model?.name(l10n.lang) ?? ''} · ${ser?.name ?? ''} · '
                          '${r.profileLines.length} prof., ${r.glassLines.length} vitr., ${r.accessoryLines.length} acc.',
                        ),
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) async {
                            if (v == 'dup') await state.duplicateRecipe(r);
                            if (v == 'del') await state.deleteRecipe(r.id!);
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'dup', child: Text(l10n.t('duplicate'))),
                            PopupMenuItem(
                              value: 'del',
                              child: Text(l10n.t('delete'),
                                  style: const TextStyle(color: AluColors.errorRed)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _createRecipeDialog(AppState state, AppL10n l10n) async {
    final models = state.catalog.models.values.toList();
    final series = state.catalog.series.values.toList();
    if (models.isEmpty || series.isEmpty) return;
    var modelId = models.first.id!;
    var seriesId = _recipeSeriesFilter ?? series.first.id!;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(l10n.t('add_recipe')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: modelId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.t('select_product')),
                items: [for (final m in models) DropdownMenuItem(value: m.id!, child: Text(m.name(l10n.lang)))],
                onChanged: (v) => setD(() => modelId = v ?? modelId),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                initialValue: seriesId,
                isExpanded: true,
                decoration: InputDecoration(labelText: l10n.t('aluminium_series')),
                items: [for (final s in series) DropdownMenuItem(value: s.id!, child: Text(s.name))],
                onChanged: (v) => setD(() => seriesId = v ?? seriesId),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('add'))),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      final m = state.catalog.models[modelId]!;
      final s = state.catalog.series[seriesId]!;
      final r = Recipe(productModelId: modelId, seriesId: seriesId, name: '${m.nameFr} — ${s.name}');
      Navigator.push(context, MaterialPageRoute(builder: (_) => RecipeEditorScreen(recipe: r)));
    }
  }

  // ---------------------------------------------------------------------------
  // Tab 4: Glass, Gaskets & Accessories CRUD
  // ---------------------------------------------------------------------------

  Widget _buildMaterialsTab(AppState state, AppL10n l10n) {
    final cur = state.settings.currency;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _matHeader(l10n.t('glass_type'), () => _editGlassDialog(null)),
        for (final g in state.catalog.glassTypes.values)
          Card(
            child: ListTile(
              dense: true,
              onTap: () => _editGlassDialog(g),
              title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${l10n.fillingKindName(g.kind)} · ${Units.fmtMm(g.thickness)} mm · '
                '${g.weightPerM2} kg/m² · ${l10n.formatMoney(g.pricePerM2, cur)}/m²',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                onPressed: () => state.deleteGlassType(g.id!),
              ),
            ),
          ),
        const SizedBox(height: 12),
        _matHeader(l10n.t('gaskets_seals'), () => _editGasketDialog(null)),
        for (final gk in state.catalog.gaskets.values)
          Card(
            child: ListTile(
              dense: true,
              onTap: () => _editGasketDialog(gk),
              title: Text('${gk.reference} — ${gk.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${l10n.gasketTypeName(gk.type)} · +${gk.wastePercent.toStringAsFixed(0)}% · '
                '${l10n.formatMoney(gk.pricePerM, cur)}/m',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                onPressed: () => state.deleteGasket(gk.id!),
              ),
            ),
          ),
        const SizedBox(height: 12),
        _matHeader(l10n.t('accessories'), () => _editAccessoryDialog(null)),
        for (final a in state.catalog.accessories.values)
          Card(
            child: ListTile(
              dense: true,
              onTap: () => _editAccessoryDialog(a),
              title: Text('${a.reference} — ${a.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${l10n.accessoryCategoryName(a.category)} · ${l10n.formatMoney(a.unitPrice, cur)} / ${a.unit}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline, color: AluColors.errorRed, size: 19),
                onPressed: () => state.deleteAccessory(a.id!),
              ),
            ),
          ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _matHeader(String title, VoidCallback onAdd) => Row(
        children: [
          Expanded(
              child: Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: Theme.of(context).colorScheme.primary))),
          IconButton(onPressed: onAdd, icon: const Icon(Icons.add_circle_outline)),
        ],
      );

  Future<void> _editGlassDialog(GlassType? ex) async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    var kind = ex?.kind ?? FillingKind.single;
    final nameC = TextEditingController(text: ex?.name ?? '');
    final thC = TextEditingController(text: Units.fmtMm(ex?.thickness ?? 4));
    final prC = TextEditingController(text: (ex?.pricePerM2 ?? 0).toString());
    final wtC = TextEditingController(text: (ex?.weightPerM2 ?? 10).toString());

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(l10n.t('glass_type')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameC, decoration: InputDecoration(labelText: l10n.t('item_label'))),
              const SizedBox(height: 8),
              DropdownButtonFormField<FillingKind>(
                initialValue: kind,
                isExpanded: true,
                items: [
                  for (final k in FillingKind.values)
                    DropdownMenuItem(value: k, child: Text(l10n.fillingKindName(k))),
                ],
                onChanged: (v) => setD(() => kind = v ?? kind),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: thC,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Ep. (mm)'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: wtC,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'kg/m²'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: prC,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: '${state.settings.currency}/m²'))),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('save'))),
          ],
        ),
      ),
    );
    if (ok == true && nameC.text.trim().isNotEmpty) {
      await state.saveGlassType(GlassType(
        id: ex?.id,
        name: nameC.text.trim(),
        kind: kind,
        thickness: Units.parseNumber(thC.text) ?? 4,
        pricePerM2: Units.parseNumber(prC.text) ?? 0,
        weightPerM2: Units.parseNumber(wtC.text) ?? 0,
      ));
    }
  }

  Future<void> _editGasketDialog(Gasket? ex) async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    var type = ex?.type ?? GasketType.glazing;
    final refC = TextEditingController(text: ex?.reference ?? '');
    final nameC = TextEditingController(text: ex?.name ?? '');
    final prC = TextEditingController(text: (ex?.pricePerM ?? 0).toString());
    final wC = TextEditingController(text: (ex?.wastePercent ?? 5).toString());
    final compC = TextEditingController(text: ex?.compatibleProfiles ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(l10n.t('gaskets_seals')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: refC, decoration: InputDecoration(labelText: l10n.t('reference'))),
              const SizedBox(height: 8),
              TextField(controller: nameC, decoration: InputDecoration(labelText: l10n.t('item_label'))),
              const SizedBox(height: 8),
              DropdownButtonFormField<GasketType>(
                initialValue: type,
                isExpanded: true,
                items: [
                  for (final t in GasketType.values)
                    DropdownMenuItem(value: t, child: Text(l10n.gasketTypeName(t))),
                ],
                onChanged: (v) => setD(() => type = v ?? type),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: prC,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: '${state.settings.currency}/m'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: wC,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'Marge perte (%)'))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: compC,
                  decoration: const InputDecoration(labelText: 'Profilés compatibles')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('save'))),
          ],
        ),
      ),
    );
    if (ok == true && refC.text.trim().isNotEmpty) {
      await state.saveGasket(Gasket(
        id: ex?.id,
        reference: refC.text.trim(),
        name: nameC.text.trim(),
        type: type,
        pricePerM: Units.parseNumber(prC.text) ?? 0,
        wastePercent: Units.parseNumber(wC.text) ?? 5,
        compatibleProfiles: compC.text.trim(),
      ));
    }
  }

  Future<void> _editAccessoryDialog(Accessory? ex) async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    var cat = ex?.category ?? AccessoryCategory.other;
    final refC = TextEditingController(text: ex?.reference ?? '');
    final nameC = TextEditingController(text: ex?.name ?? '');
    final prC = TextEditingController(text: (ex?.unitPrice ?? 0).toString());
    final unitC = TextEditingController(text: ex?.unit ?? 'pcs');
    final compC = TextEditingController(text: ex?.compatibility ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(l10n.t('accessories')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: refC, decoration: InputDecoration(labelText: l10n.t('reference'))),
              const SizedBox(height: 8),
              TextField(controller: nameC, decoration: InputDecoration(labelText: l10n.t('item_label'))),
              const SizedBox(height: 8),
              DropdownButtonFormField<AccessoryCategory>(
                initialValue: cat,
                isExpanded: true,
                items: [
                  for (final c in AccessoryCategory.values)
                    DropdownMenuItem(value: c, child: Text(l10n.accessoryCategoryName(c))),
                ],
                onChanged: (v) => setD(() => cat = v ?? cat),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: prC,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: 'Prix (${state.settings.currency})'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: unitC, decoration: const InputDecoration(labelText: 'Unité'))),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                  controller: compC,
                  decoration: const InputDecoration(labelText: 'Règles de compatibilité')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.t('save'))),
          ],
        ),
      ),
    );
    if (ok == true && refC.text.trim().isNotEmpty) {
      await state.saveAccessory(Accessory(
        id: ex?.id,
        reference: refC.text.trim(),
        name: nameC.text.trim(),
        category: cat,
        unitPrice: Units.parseNumber(prC.text) ?? 0,
        unit: unitC.text.trim().isEmpty ? 'pcs' : unitC.text.trim(),
        compatibility: compC.text.trim(),
      ));
    }
  }
}
