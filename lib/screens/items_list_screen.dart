import 'package:flutter/material.dart';

import '../models/category_template.dart';
import '../models/stayon_item.dart';
import '../repositories/item_repository.dart';
import '../repositories/family_repository.dart';
import '../theme/app_colors_ext.dart';
import '../theme/tokens.dart';
import '../utils/item_status.dart';
import 'item_detail_screen.dart';

enum _ItemFilter {
  all('All'),
  expired('Expired'),
  dueSoon('Due Soon'),
  upcoming('Upcoming');

  const _ItemFilter(this.label);
  final String label;
}

class ItemsListScreen extends StatefulWidget {
  const ItemsListScreen({
    super.key,
    this.initialFilter,
    this.personFilter,
    this.personName,
  });

  /// One of 'expired', 'due-soon', 'upcoming', 'all'. Defaults to 'all'.
  final String? initialFilter;

  /// Family member id — when set, only items assigned to this member are shown.
  final String? personFilter;

  /// Display name for the person (used in the AppBar title).
  final String? personName;

  @override
  State<ItemsListScreen> createState() => _ItemsListScreenState();
}

class _ItemsListScreenState extends State<ItemsListScreen> {
  final _itemRepo = ItemRepository();
  final _familyRepo = FamilyRepository();

  List<StayOnItem> _allItems = [];
  bool _isLoading = true;
  late _ItemFilter _filter;

  @override
  void initState() {
    super.initState();
    _filter = _filterFromString(widget.initialFilter);
    _load();
  }

  _ItemFilter _filterFromString(String? s) {
    switch (s) {
      case 'expired':
        return _ItemFilter.expired;
      case 'due-soon':
        return _ItemFilter.dueSoon;
      case 'upcoming':
        return _ItemFilter.upcoming;
      default:
        return _ItemFilter.all;
    }
  }

  Future<void> _load() async {
    try {
      List<StayOnItem> items;
      if (widget.personFilter != null) {
        items = await _familyRepo
            .getFamilyMembers()
            .then((_) => _itemRepo.getItemsByPerson(widget.personFilter!));
      } else {
        items = await _itemRepo.getActiveItems();
      }
      items.sort((a, b) => a.date.compareTo(b.date));
      if (!mounted) return;
      setState(() {
        _allItems = items;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  List<StayOnItem> get _filtered {
    return _allItems.where((item) {
      final status = statusForItem(item);
      switch (_filter) {
        case _ItemFilter.all:
          return true;
        case _ItemFilter.expired:
          return status == StayOnItemStatus.overdue;
        case _ItemFilter.dueSoon:
          return status == StayOnItemStatus.dueSoon ||
              status == StayOnItemStatus.today;
        case _ItemFilter.upcoming:
          return status == StayOnItemStatus.upcoming;
      }
    }).toList();
  }

  Future<void> _openDetail(StayOnItem item) async {
    final result = await Navigator.push<ItemDetailResult>(
      context,
      MaterialPageRoute(builder: (_) => ItemDetailScreen(item: item)),
    );
    if (result == null) return;
    setState(() {
      if (result.isDeleted) {
        _allItems.removeWhere((i) => i.id == result.deletedItemId);
      } else if (result.item?.archivedAt != null) {
        _allItems.removeWhere((i) => i.id == result.item!.id);
      } else if (result.item != null) {
        final idx = _allItems.indexWhere((i) => i.id == result.item!.id);
        if (idx == -1) {
          _allItems.add(result.item!);
        } else {
          _allItems[idx] = result.item!;
        }
      }
      _allItems.sort((a, b) => a.date.compareTo(b.date));
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final filtered = _filtered;
    final title = widget.personName != null
        ? '${widget.personName}\'s Items'
        : 'All Items';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Filter chips
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _ItemFilter.values.map((f) {
                    final isSelected = f == _filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(f.label),
                        selected: isSelected,
                        selectedColor: colors.primary.withValues(alpha: 0.18),
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // List
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                  ? _EmptyState(filter: _filter, colors: colors)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _ItemRow(
                        item: filtered[i],
                        onTap: () => _openDetail(filtered[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filter, required this.colors});

  final _ItemFilter filter;
  final AppColorSet colors;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 56,
              color: colors.textMuted,
            ),
            const SizedBox(height: 16),
            Text(
              'No items match this filter.',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              filter == _ItemFilter.all
                  ? 'Add your first item to get started.'
                  : 'No "${filter.label.toLowerCase()}" items right now.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: colors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item, required this.onTap});

  final StayOnItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final template = CategoryTemplates.forName(item.category);
    final status = statusForItem(item);
    final statusColor = _statusColor(status, colors);
    final daysLeft = dateOnly(item.date)
        .difference(dateOnly(DateTime.now()))
        .inDays;

    String daysLabel;
    if (daysLeft < 0) {
      daysLabel = 'Expired ${daysLeft.abs()}d ago';
    } else if (daysLeft == 0) {
      daysLabel = 'Due today';
    } else {
      daysLabel = '$daysLeft days left';
    }

    return Material(
      color: colors.surface,
      borderRadius: AppRadius.mdBorder,
      child: InkWell(
        borderRadius: AppRadius.mdBorder,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdBorder,
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: template.colorValue.withValues(alpha: 0.14),
                  borderRadius: AppRadius.iconTileBorder,
                ),
                child: Icon(template.iconData, color: template.colorValue, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${template.name} • ${formatStayOnDate(item.date)}',
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: AppRadius.pillBorder,
                    ),
                    child: Text(
                      status.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: statusColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    daysLabel,
                    style: TextStyle(fontSize: 11, color: colors.textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _statusColor(StayOnItemStatus status, AppColorSet colors) {
    switch (status) {
      case StayOnItemStatus.overdue:
        return const Color(0xFFD14545);
      case StayOnItemStatus.today:
      case StayOnItemStatus.dueSoon:
        return colors.warn;
      case StayOnItemStatus.upcoming:
        return colors.blue;
      case StayOnItemStatus.done:
      case StayOnItemStatus.archived:
        return colors.textMuted;
      case StayOnItemStatus.active:
        return colors.primary;
    }
  }
}
