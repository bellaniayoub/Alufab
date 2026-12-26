/// Application Settings, Localization (FR/AR/EN), Theme, Biometric Lock,
/// Workshop Branding, Optimizer Defaults, and Full Backup/Restore.
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../engine/units.dart';
import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../services/pdf_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late WorkshopSettings _s;
  late TextEditingController _nameC;
  late TextEditingController _addrC;
  late TextEditingController _phoneC;
  late TextEditingController _emailC;
  late TextEditingController _taxIdC;
  late TextEditingController _termsC;
  late TextEditingController _curC;
  late TextEditingController _taxC;
  late TextEditingController _kerfC;
  late TextEditingController _trimSC;
  late TextEditingController _trimEC;
  late TextEditingController _tolC;
  late TextEditingController _minOffC;

  @override
  void initState() {
    super.initState();
    _s = context.read<AppState>().settings.copy();
    _nameC = TextEditingController(text: _s.workshopName);
    _addrC = TextEditingController(text: _s.workshopAddress);
    _phoneC = TextEditingController(text: _s.workshopPhone);
    _emailC = TextEditingController(text: _s.workshopEmail);
    _taxIdC = TextEditingController(text: _s.workshopTaxId);
    _termsC = TextEditingController(text: _s.quotationTerms);
    _curC = TextEditingController(text: _s.currency);
    _taxC = TextEditingController(text: Units.fmtMm(_s.defaultTaxPercent));
    _kerfC = TextEditingController(text: Units.fmtMm(_s.kerf));
    _trimSC = TextEditingController(text: Units.fmtMm(_s.trimStart));
    _trimEC = TextEditingController(text: Units.fmtMm(_s.trimEnd));
    _tolC = TextEditingController(text: Units.fmtMm(_s.tolerance));
    _minOffC = TextEditingController(text: Units.fmtMm(_s.minReusableOffcut));
  }

  @override
  void dispose() {
    for (final c in [
      _nameC,
      _addrC,
      _phoneC,
      _emailC,
      _taxIdC,
      _termsC,
      _curC,
      _taxC,
      _kerfC,
      _trimSC,
      _trimEC,
      _tolC,
      _minOffC,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    _s
      ..workshopName = _nameC.text.trim()
      ..workshopAddress = _addrC.text.trim()
      ..workshopPhone = _phoneC.text.trim()
      ..workshopEmail = _emailC.text.trim()
      ..workshopTaxId = _taxIdC.text.trim()
      ..quotationTerms = _termsC.text.trim()
      ..currency = _curC.text.trim().isEmpty ? 'MAD' : _curC.text.trim()
      ..defaultTaxPercent = Units.parseNumber(_taxC.text) ?? 20
      ..kerf = Units.parseNumber(_kerfC.text) ?? 4
      ..trimStart = Units.parseNumber(_trimSC.text) ?? 10
      ..trimEnd = Units.parseNumber(_trimEC.text) ?? 10
      ..tolerance = Units.parseNumber(_tolC.text) ?? 0
      ..minReusableOffcut = Units.parseNumber(_minOffC.text) ?? 500;
    await context.read<AppState>().updateSettings(_s);
    if (mounted) showSnack(context, AppL10n.of(context).t('save'));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('settings')),
        actions: [
          IconButton(icon: const Icon(Icons.save_outlined), onPressed: _save),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Language & Theme
          _section(l10n.t('language')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (code, label) in [
                        ('fr', 'Français'),
                        ('ar', 'العربية (RTL)'),
                        ('en', 'English'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _s.language == code,
                          onSelected: (_) async {
                            setState(() => _s.language = code);
                            await state.updateSettings(_s);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (mode, key) in [
                        ('system', 'theme_system'),
                        ('light', 'theme_light'),
                        ('dark', 'theme_dark'),
                      ])
                        ChoiceChip(
                          label: Text(l10n.t(key)),
                          selected: _s.themeMode == mode,
                          onSelected: (_) async {
                            setState(() => _s.themeMode = mode);
                            await state.updateSettings(_s);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _s.biometricLock,
                    onChanged: (v) async {
                      setState(() => _s.biometricLock = v);
                      await state.updateSettings(_s);
                    },
                    title: Text(l10n.t('biometric_lock')),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),
          _section(l10n.t('workshop_info')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  TextField(
                      controller: _nameC,
                      decoration: InputDecoration(labelText: l10n.t('workshop_name'))),
                  const SizedBox(height: 8),
                  TextField(
                      controller: _addrC,
                      decoration: InputDecoration(labelText: l10n.t('customer_address'))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _phoneC,
                              decoration: InputDecoration(labelText: l10n.t('customer_phone')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: _emailC,
                              decoration: InputDecoration(labelText: l10n.t('customer_email')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                      controller: _taxIdC,
                      decoration: InputDecoration(labelText: l10n.t('workshop_tax_id'))),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _termsC,
                    maxLines: 3,
                    decoration: InputDecoration(labelText: l10n.t('quotation_terms')),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final f = await FilePicker.pickFile(type: FileType.image);
                          if (f?.path != null) {
                            setState(() => _s.logoPath = f!.path);
                            await _save();
                          }
                        },
                        icon: const Icon(Icons.image_outlined),
                        label: Text(l10n.t('workshop_logo')),
                      ),
                      const SizedBox(width: 8),
                      if (_s.logoPath != null && File(_s.logoPath!).existsSync())
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.file(File(_s.logoPath!), width: 42, height: 42, fit: BoxFit.contain),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),
          _section('${l10n.t('currency')} & ${l10n.t('cutting_optimization')}'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _curC,
                              decoration: InputDecoration(labelText: l10n.t('currency')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: _taxC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('tax_pct')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _kerfC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('kerf_mm')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: _trimSC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('trim_start_mm')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: _trimEC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('trim_end_mm')))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                          child: TextField(
                              controller: _tolC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('tolerance_mm')))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: TextField(
                              controller: _minOffC,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(labelText: l10n.t('min_reusable_mm')))),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _save,
                    icon: const Icon(Icons.save),
                    label: Text(l10n.t('save')),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),
          _section(l10n.t('backup_restore')),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.storage_outlined),
                  title: Text(l10n.t('backup_sqlite')),
                  onTap: () async {
                    final f = await BackupService.createSqliteBackup(state.database);
                    await PdfService.shareBytes(await f.readAsBytes(), f.uri.pathSegments.last,
                        mimeType: 'application/octet-stream');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.restore_outlined),
                  title: Text(l10n.t('restore_sqlite')),
                  onTap: () async {
                    final f = await FilePicker.pickFile();
                    if (f?.path == null) return;
                    try {
                      await state.database.restoreSqliteFile(f!.path!);
                      await state.reloadAll();
                      if (context.mounted) showSnack(context, l10n.t('confirm'));
                    } catch (e) {
                      if (context.mounted) showSnack(context, '$e', error: true);
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: Text(l10n.t('export_full_json')),
                  onTap: () async {
                    final f = await BackupService.exportFullJsonFile(state.database);
                    await PdfService.shareBytes(await f.readAsBytes(), f.uri.pathSegments.last,
                        mimeType: 'application/json');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.upload_file_outlined),
                  title: Text(l10n.t('import_full_json')),
                  onTap: () async {
                    final f = await FilePicker.pickFile(
                        type: FileType.custom, allowedExtensions: ['json']);
                    if (f?.path == null) return;
                    try {
                      final data =
                          jsonDecode(await File(f!.path!).readAsString()) as Map<String, dynamic>;
                      await state.database.importFullJson(data);
                      await state.reloadAll();
                      if (context.mounted) showSnack(context, l10n.t('confirm'));
                    } catch (e) {
                      if (context.mounted) showSnack(context, '$e', error: true);
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined, color: AluColors.errorRed),
                  title: Text(l10n.t('clear_demo'),
                      style: const TextStyle(color: AluColors.errorRed)),
                  onTap: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(l10n.t('clear_demo')),
                        content: Text(l10n.t('clear_demo_confirm')),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: Text(l10n.t('cancel'))),
                          FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: Text(l10n.t('confirm'))),
                        ],
                      ),
                    );
                    if (ok == true) {
                      await state.clearDemoData();
                      if (context.mounted) showSnack(context, l10n.t('confirm'));
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
}
