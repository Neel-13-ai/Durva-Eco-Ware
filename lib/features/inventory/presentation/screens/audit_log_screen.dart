import 'package:durvaeco/app/theme/tokens.dart';
import 'package:durvaeco/features/inventory/application/providers/inventory_providers.dart';
import 'package:durvaeco/features/inventory/data/models/audit_log_dto.dart';
import 'package:durvaeco/shared/widgets/app_top_bar.dart';
import 'package:durvaeco/shared/widgets/shimmer_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final auditLogSearchProvider = StateProvider<String>((ref) => '');
final auditLogTableFilterProvider = StateProvider<String?>((ref) => null);

final allAuditLogsProvider = FutureProvider<List<AuditLogDto>>((ref) async {
  final repo = ref.watch(auditLogRepositoryProvider);
  final tableFilter = ref.watch(auditLogTableFilterProvider);
  final result = await repo.listAuditLogs(tableName: tableFilter);
  return result.when(
    success: (list) => list,
    failure: (f) => throw Exception(f.message),
  );
});

class AuditLogScreen extends ConsumerStatefulWidget {
  const AuditLogScreen({super.key});

  @override
  ConsumerState<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends ConsumerState<AuditLogScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(allAuditLogsProvider);
    final selectedTable = ref.watch(auditLogTableFilterProvider);
    final search = ref.watch(auditLogSearchProvider);

    const tables = [
      'Products',
      'Purchases',
      'Sales',
      'ProductionOrders',
      'Warehouses',
      'StockBalances',
      'Users',
    ];

    return Scaffold(
      appBar: const AppTopBar(title: 'System Audit Logs'),
      backgroundColor: SemanticColors.background,
      body: RefreshIndicator(
        color: BrandColors.primary,
        onRefresh: () async => ref.invalidate(allAuditLogsProvider),
        child: logsAsync.when(
          data: (logs) {
            final filtered = logs.where((log) {
              if (search.isEmpty) return true;
              final matchTable = log.tableName.toLowerCase().contains(search);
              final matchAction = log.action.toLowerCase().contains(search);
              final matchUser =
                  log.changedBy?.toLowerCase().contains(search) ?? false;
              final matchRecord = log.recordId.toString().contains(search);
              return matchTable || matchAction || matchUser || matchRecord;
            }).toList();

            final createCount = logs
                .where(
                  (l) =>
                      l.action.toUpperCase().contains('CREATE') ||
                      l.action.toUpperCase().contains('INSERT'),
                )
                .length;
            final modifyCount = logs.length - createCount;

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: Spacing.xl),
              children: [
                // Unified Summary Strip
                Container(
                  decoration: const BoxDecoration(
                    color: SemanticColors.surface,
                    border: Border(
                      bottom: BorderSide(color: SemanticColors.border),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SummaryCell(
                          label: 'Total Events',
                          value: '${logs.length}',
                          color: SemanticColors.info,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 48,
                        color: SemanticColors.border,
                      ),
                      Expanded(
                        child: _SummaryCell(
                          label: 'Created',
                          value: '$createCount',
                          color: SemanticColors.success,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 48,
                        color: SemanticColors.border,
                      ),
                      Expanded(
                        child: _SummaryCell(
                          label: 'Modified / Deleted',
                          value: '$modifyCount',
                          color: SemanticColors.warning,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Spacing.md),

                // Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                  child: TextField(
                    controller: _searchCtrl,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: SemanticColors.text,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search by user, action, table, or record ID...',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: SemanticColors.textMuted,
                      ),
                      prefixIcon: const Icon(
                        Icons.search,
                        size: 20,
                        color: SemanticColors.textMuted,
                      ),
                      suffixIcon: search.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                ref.read(auditLogSearchProvider.notifier).state =
                                    '';
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: SemanticColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                        borderSide:
                            const BorderSide(color: SemanticColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                        borderSide:
                            const BorderSide(color: SemanticColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(Radii.md),
                        borderSide: const BorderSide(
                          color: BrandColors.primary,
                          width: 1.5,
                        ),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (v) => ref
                        .read(auditLogSearchProvider.notifier)
                        .state = v.trim().toLowerCase(),
                  ),
                ),

                const SizedBox(height: Spacing.sm),

                // Edge-to-edge Entity Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All Entities'),
                        selected: selectedTable == null,
                        showCheckmark: false,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        selectedColor: BrandColors.primary,
                        backgroundColor: SemanticColors.surface,
                        side: BorderSide(
                          color: selectedTable == null
                              ? BrandColors.primary
                              : SemanticColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: selectedTable == null
                              ? Colors.white
                              : SemanticColors.text,
                          fontWeight: selectedTable == null
                              ? FontWeight.w600
                              : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                        onSelected: (_) => ref
                            .read(auditLogTableFilterProvider.notifier)
                            .state = null,
                      ),
                      for (final t in tables) ...[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(t),
                          selected: selectedTable == t,
                          showCheckmark: false,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          selectedColor: BrandColors.primary,
                          backgroundColor: SemanticColors.surface,
                          side: BorderSide(
                            color: selectedTable == t
                                ? BrandColors.primary
                                : SemanticColors.border,
                          ),
                          labelStyle: TextStyle(
                            color: selectedTable == t
                                ? Colors.white
                                : SemanticColors.text,
                            fontWeight: selectedTable == t
                                ? FontWeight.w600
                                : FontWeight.w500,
                            fontSize: 12.5,
                          ),
                          onSelected: (_) => ref
                              .read(auditLogTableFilterProvider.notifier)
                              .state = t,
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: Spacing.md),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Activity Trail',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: SemanticColors.text,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${filtered.length} ${filtered.length == 1 ? 'event' : 'events'}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: SemanticColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Spacing.sm),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Spacing.md),
                  child: filtered.isEmpty
                      ? Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: Spacing.lg,
                            vertical: Spacing.xl,
                          ),
                          decoration: BoxDecoration(
                            color: SemanticColors.surface,
                            borderRadius: BorderRadius.circular(Radii.md),
                            border: Border.all(color: SemanticColors.border),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.history_toggle_off_outlined,
                                size: 42,
                                color: SemanticColors.textMuted,
                              ),
                              const SizedBox(height: Spacing.sm),
                              Text(
                                logs.isEmpty && selectedTable == null
                                    ? 'No audit events recorded yet'
                                    : 'No matching audit events',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: SemanticColors.text,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                logs.isEmpty && selectedTable == null
                                    ? 'System changes across modules will be logged here automatically.'
                                    : 'Try clearing your search or entity filter.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: SemanticColors.textMuted,
                                ),
                              ),
                              if (search.isNotEmpty ||
                                  selectedTable != null) ...[
                                const SizedBox(height: Spacing.md),
                                OutlinedButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    ref
                                        .read(auditLogSearchProvider.notifier)
                                        .state = '';
                                    ref
                                        .read(
                                          auditLogTableFilterProvider.notifier,
                                        )
                                        .state = null;
                                  },
                                  child: const Text('Clear Filters'),
                                ),
                              ],
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: Spacing.sm),
                          itemBuilder: (ctx, index) =>
                              _AuditLogCard(log: filtered[index]),
                        ),
                ),
              ],
            );
          },
          loading: () => const ShimmerList(itemCount: 8, cardHeight: 74),
          error: (err, _) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: MediaQuery.of(context).size.height * 0.55,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Spacing.lg),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.cloud_off_outlined,
                          size: 42,
                          color: SemanticColors.textMuted,
                        ),
                        const SizedBox(height: Spacing.sm),
                        const Text(
                          'Unable to load audit trail',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: SemanticColors.text,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          err.toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: SemanticColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: Spacing.md),
                        OutlinedButton.icon(
                          onPressed: () => ref.invalidate(allAuditLogsProvider),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: SemanticColors.textMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditLogCard extends StatefulWidget {
  const _AuditLogCard({required this.log});
  final AuditLogDto log;

  @override
  State<_AuditLogCard> createState() => _AuditLogCardState();
}

class _AuditLogCardState extends State<_AuditLogCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    var actionColor = SemanticColors.info;

    final actionUpper = log.action.toUpperCase();
    if (actionUpper.contains('CREATE') || actionUpper.contains('INSERT')) {
      actionColor = SemanticColors.success;
    } else if (actionUpper.contains('DELETE') ||
        actionUpper.contains('REMOVE')) {
      actionColor = SemanticColors.danger;
    } else if (actionUpper.contains('UPDATE') || actionUpper.contains('EDIT')) {
      actionColor = SemanticColors.warning;
    }

    final hasDiff = (log.oldValues != null && log.oldValues!.isNotEmpty) ||
        (log.newValues != null && log.newValues!.isNotEmpty);

    final d = log.changeDate;
    final dateStr =
        '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    return Container(
      decoration: BoxDecoration(
        color: SemanticColors.surface,
        borderRadius: BorderRadius.circular(Radii.md),
        border: Border.all(color: SemanticColors.border),
      ),
      child: InkWell(
        onTap: hasDiff ? () => setState(() => _expanded = !_expanded) : null,
        borderRadius: BorderRadius.circular(Radii.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: actionColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(Radii.sm),
                    ),
                    child: Text(
                      actionUpper,
                      style: TextStyle(
                        color: actionColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${log.tableName} #${log.recordId}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                        color: SemanticColors.text,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    dateStr,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: SemanticColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Changed by: ${log.changedBy ?? 'System'}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: SemanticColors.textMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (hasDiff)
                    Text(
                      _expanded ? 'Hide Details' : 'View Details',
                      style: const TextStyle(
                        fontSize: 12,
                        color: BrandColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              if (_expanded && hasDiff) ...[
                const Divider(height: 16, color: SemanticColors.border),
                if (log.oldValues != null && log.oldValues!.isNotEmpty) ...[
                  const Text(
                    'Previous Values',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: SemanticColors.danger,
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 4, bottom: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: SemanticColors.background,
                      borderRadius: BorderRadius.circular(Radii.sm),
                      border: Border.all(color: SemanticColors.border),
                    ),
                    child: Text(
                      log.oldValues!,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: SemanticColors.text,
                      ),
                    ),
                  ),
                ],
                if (log.newValues != null && log.newValues!.isNotEmpty) ...[
                  const Text(
                    'Updated Values',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: SemanticColors.success,
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 4),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: SemanticColors.background,
                      borderRadius: BorderRadius.circular(Radii.sm),
                      border: Border.all(color: SemanticColors.border),
                    ),
                    child: Text(
                      log.newValues!,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        color: SemanticColors.text,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
