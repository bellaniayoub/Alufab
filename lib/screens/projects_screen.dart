/// Saved Projects & Quotations management screen (search, filter, duplicate,
/// delete, import/export JSON, quick open).
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/models.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'product_selection_screen.dart';
import 'project_detail_screen.dart';

class ProjectsScreen extends StatefulWidget {
  final bool quotationsOnly;
  const ProjectsScreen({super.key, this.quotationsOnly = false});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  String _query = '';
  ProjectStatus? _statusFilter;

  Future<void> _importProject() async {
    final state = context.read<AppState>();
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null || file.path == null) return;
      final text = await File(file.path!).readAsString();
      final newId = await BackupService.importProjectJson(state.database, text);
      await state.reloadAll();
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProjectDetailScreen(projectId: newId)),
        );
      }
    } catch (e) {
      if (mounted) showSnack(context, '$e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);
    final q = _query.trim().toLowerCase();

    final list = state.projects.where((p) {
      if (widget.quotationsOnly &&
          p.status == ProjectStatus.draft &&
          p.quotationNumber.isEmpty) {
        return false;
      }
      if (_statusFilter != null && p.status != _statusFilter) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.reference.toLowerCase().contains(q) ||
          p.customerName.toLowerCase().contains(q) ||
          p.quotationNumber.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.quotationsOnly ? l10n.t('quotations') : l10n.t('saved_projects')),
        actions: [
          IconButton(
            tooltip: l10n.t('import'),
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: _importProject,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProductSelectionScreen()),
        ),
        icon: const Icon(Icons.add),
        label: Text(l10n.t('new_project')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            child: TextField(
              decoration: InputDecoration(
                hintText: l10n.t('search'),
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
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
                    selected: _statusFilter == null,
                    onSelected: (_) => setState(() => _statusFilter = null),
                  ),
                ),
                for (final s in ProjectStatus.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(l10n.statusName(s)),
                      selected: _statusFilter == s,
                      onSelected: (_) => setState(() => _statusFilter = s),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? Center(child: Text(l10n.t('no_data')))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 80),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final proj = list[i];
                      return Card(
                        child: ListTile(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProjectDetailScreen(
                                projectId: proj.id!,
                                initialTab: widget.quotationsOnly ? 4 : 0,
                              ),
                            ),
                          ),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(proj.name,
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              if (proj.isDemo) StatusPill(l10n.t('demo'), AluColors.warnAmber),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 2),
                              Text(
                                '${proj.reference}'
                                '${proj.quotationNumber.isNotEmpty ? ' · ${proj.quotationNumber}' : ''}'
                                '${proj.customerName.isNotEmpty ? ' · ${proj.customerName}' : ''}',
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  StatusPill(l10n.statusName(proj.status),
                                      projectStatusColor(proj.status)),
                                  const SizedBox(width: 8),
                                  Text(
                                    DateFormat('dd/MM/yyyy').format(proj.updatedAt),
                                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (v) async {
                              if (v == 'dup') {
                                await state.duplicateProject(proj.id!);
                              } else if (v == 'del') {
                                await state.deleteProject(proj.id!);
                              }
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
      ),
    );
  }
}
