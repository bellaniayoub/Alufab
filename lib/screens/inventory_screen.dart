/// Material Inventory Management Screen:
///  Full aluminium bars, reusable offcuts, glass stock, gaskets, accessories.
library;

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

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  StockType? _filter;
  String _query = '';

  Future<void> _editDialog(StockItem? existing) async {
    final state = context.read<AppState>();
    final l10n = AppL10n.of(context);
    var type = existing?.type ?? _filter ?? StockType.bar;
    final refC = TextEditingController(text: existing?.reference ?? '');
    final nameC = TextEditingController(text: existing?.name ?? '');
    final colC = TextEditingController(text: existing?.colour ?? defaultColours.first);
    final finC = TextEditingController(text: existing?.finish ?? defaultFinishes.first);
    final lenC = TextEditingController(
        text: Units.fmtMm(existing?.length ?? (type == StockType.bar ? 6000 : 1200)));
    final wC = TextEditingController(text: Units.fmtMm(existing?.width ?? 0));
    final hC = TextEditingController(text: Units.fmtMm(existing?.height ?? 0));
    final qtyC = TextEditingController(text: Units.fmtMm(existing?.quantity ?? 1));
    final priceC = TextEditingController(text: (existing?.unitPrice ?? 0).toStringAsFixed(2));
    final locC = TextEditingController(text: existing?.location ?? '');
    final notesC = TextEditingController(text: existing?.notes ?? '');
    int? refId = existing?.refId;

    final profiles = state.catalog.profiles.values.toList();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null ? l10n.t('add') : l10n.t('edit')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<StockType>(
                  initialValue: type,
                  items: [
                    for (final t in StockType.values)
                      DropdownMenuItem(value: t, child: Text(l10n.stockTypeName(t))),
                  ],
                  onChanged: (v) => setD(() => type = v ?? type),
                ),
                const SizedBox(height: 8),
                if (type == StockType.bar || type == StockType.offcut) ...[
                  DropdownButtonFormField<int?>(
                    initialValue: profiles.any((p) => p.id == refId) ? refId : null,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: l10n.t('profile')),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('— Manuel —')),
                      for (final p in profiles)
                        DropdownMenuItem(value: p.id, child: Text('${p.reference} — ${p.name}')),
                    ],
                    onChanged: (v) {
                      setD(() {
                        refId = v;
                        if (v != null) {
                          final pr = state.catalog.profiles[v]!;
                          refC.text = pr.reference;
                          nameC.text = pr.name;
                          if (type == StockType.bar) lenC.text = Units.fmtMm(pr.barLength);
                          if (pr.effectivePricePerBar != null && type == StockType.bar) {
                            priceC.text = pr.effectivePricePerBar!.toStringAsFixed(2);
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                TextField(controller: refC, decoration: InputDecoration(labelText: l10n.t('reference'))),
                const SizedBox(height: 8),
                TextField(controller: nameC, decoration: InputDecoration(labelText: l10n.t('item_label'))),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                        child: TextField(
                            controller: colC,
                            decoration: InputDecoration(labelText: l10n.t('aluminium_colour')))),
                    const SizedBox(width: 8),
                    Expanded(
                        child: TextField(
                            controller: finC,
                            decoration: InputDecoration(labelText: l10n.t('profile_finish')))),
                  ],
                ),
                const SizedBox(height: 8),
                if (type == StockType.glass)
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: wC,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: l10n.t('overall_width')),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: hC,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: l10n.t('overall_height')),
                        ),
                      ),
                    ],
                  )
                else if (type != StockType.accessory)
                  TextField(
                    controller: lenC,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: type == StockType.gasket ? 'Longueur (m)' : l10n.t('length_mm'),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyC,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: l10n.t('quantity')),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: priceC,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: 'Prix (${state.settings.currency})'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: locC, decoration: const InputDecoration(labelText: 'Emplacement')),
                const SizedBox(height: 8),
                TextField(controller: notesC, decoration: const InputDecoration(labelText: 'Notes')),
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
    if (ok == true) {
      final item = StockItem(
        id: existing?.id,
        type: type,
        reference: refC.text.trim().isEmpty ? 'REF' : refC.text.trim(),
        refId: refId,
        name: nameC.text.trim(),
        colour: colC.text.trim(),
        finish: finC.text.trim(),
        length: Units.parseNumber(lenC.text) ?? 0,
        width: Units.parseNumber(wC.text) ?? 0,
        height: Units.parseNumber(hC.text) ?? 0,
        quantity: Units.parseNumber(qtyC.text) ?? 0,
        unitPrice: Units.parseNumber(priceC.text) ?? 0,
        location: locC.text.trim(),
        notes: notesC.text.trim(),
      );
      await state.saveStockItem(item);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final l10n = AppL10n.of(context);
    final cur = state.settings.currency;
    final q = _query.trim().toLowerCase();

    final list = state.inventory.where((s) {
      if (_filter != null && s.type != _filter) return false;
      if (q.isEmpty) return true;
      return s.reference.toLowerCase().contains(q) ||
          s.name.toLowerCase().contains(q) ||
          s.colour.toLowerCase().contains(q) ||
          s.location.toLowerCase().contains(q);
    }).toList();

    final totalValue = list.fold(0.0, (sum, s) => sum + s.quantity * s.unitPrice);

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.t('inventory')),
        actions: [
          IconButton(
            tooltip: l10n.t('export_csv'),
            icon: const Icon(Icons.table_view_outlined),
            onPressed: list.isEmpty
                ? null
                : () async {
                    final csv = BackupService.inventoryToCsv(list);
                    final f = await BackupService.writeTempTextFile('stock_atelier.csv', csv);
                    await PdfService.shareBytes(await f.readAsBytes(), 'stock_atelier.csv',
                        mimeType: 'text/csv');
                  },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editDialog(null),
        icon: const Icon(Icons.add),
        label: Text(l10n.t('add')),
      ),
      body: Column(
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
                    onChanged: (v) => setState(() => _query = v),
                  ),
                ),
                const SizedBox(width: 8),
                KpiTile('Valeur', l10n.formatMoney(totalValue, cur)),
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
                    selected: _filter == null,
                    onSelected: (_) => setState(() => _filter = null),
                  ),
                ),
                for (final t in StockType.values)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(l10n.stockTypeName(t)),
                      selected: _filter == t,
                      onSelected: (_) => setState(() => _filter = t),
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
                      final s = list[i];
                      final dim = s.type == StockType.glass
                          ? '${Units.fmtMm(s.width)}×${Units.fmtMm(s.height)} mm'
                          : s.type == StockType.gasket
                              ? '${Units.fmtMm(s.length)} m'
                              : s.length > 0
                                  ? '${Units.fmtMm(s.length)} mm'
                                  : '';
                      return Card(
                        child: ListTile(
                          onTap: () => _editDialog(s),
                          title: Row(
                            children: [
                              Expanded(
                                child: Text('${s.reference} — ${s.name}',
                                    style: const TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              StatusPill(l10n.stockTypeName(s.type),
                                  s.type == StockType.offcut ? AluColors.okGreen : AluColors.steelNavy),
                            ],
                          ),
                          subtitle: Text(
                            [
                              if (dim.isNotEmpty) dim,
                              if (s.colour.isNotEmpty) '${s.colour} ${s.finish}',
                              'Qté: ${Units.fmtMm(s.quantity)}',
                              if (s.location.isNotEmpty) s.location,
                            ].join(' · '),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: AluColors.errorRed),
                            onPressed: () {
                              if (s.id != null) state.deleteStockItem(s.id!);
                            },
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
