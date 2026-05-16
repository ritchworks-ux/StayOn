import 'package:flutter/material.dart';

import '../models/category_template.dart';
import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../services/notification_service.dart';
import '../theme/app_colors_ext.dart';
import '../utils/item_status.dart';
import '../utils/reminder_utils.dart';
import 'item_detail_screen.dart';

enum _AlertFilter {
  upcoming('Upcoming'),
  today('Today'),
  overdue('Overdue'),
  all('All');

  const _AlertFilter(this.label);

  final String label;
}

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key});

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  final _itemRepository = ItemRepository();
  final _familyRepository = FamilyRepository();

  final List<StayOnItem> _items = [];
  final List<FamilyMember> _familyMembers = [];
  _AlertFilter _filter = _AlertFilter.upcoming;
  String _familyFilter = 'All';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  Future<void> _loadItems() async {
    try {
      final items = await _itemRepository.getActiveItems();
      items.sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
      final familyMembers = await _familyRepository.getFamilyMembers();

      if (!mounted) {
        return;
      }

      setState(() {
        _items
          ..clear()
          ..addAll(items);
        _familyMembers
          ..clear()
          ..addAll(familyMembers);
        _isLoading = false;
      });
    } catch (error) {
      debugPrint('StayOn: Could not load alerts. Starting empty. $error');
      if (!mounted) {
        return;
      }
      setState(() {
        _items.clear();
        _isLoading = false;
      });
    }
  }

  Future<void> _saveItems() async {
    for (final item in _items) {
      await _itemRepository.updateItem(item);
    }
  }

  Future<void> _openItemDetail(StayOnItem item) async {
    final result = await Navigator.of(context).push<ItemDetailResult>(
      MaterialPageRoute(builder: (context) => ItemDetailScreen(item: item)),
    );

    if (result == null) {
      return;
    }

    setState(() {
      if (result.isDeleted) {
        _items.removeWhere((item) => item.id == result.deletedItemId);
      } else if (result.item?.archivedAt != null) {
        _items.removeWhere((item) => item.id == result.item!.id);
      } else if (result.item != null) {
        final index = _items.indexWhere((item) => item.id == result.item!.id);
        if (index == -1) {
          _items.add(result.item!);
        } else {
          _items[index] = result.item!;
        }
      }
      _items.sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
    });

    await _saveItems();
    if (result.isDeleted) {
      await NotificationService.cancelItemReminder(result.deletedItemId!);
    } else if (result.item != null) {
      await NotificationService.rescheduleItemReminder(result.item!);
    }
  }

  List<StayOnItem> get _filteredItems {
    return _items.where((item) {
      if (!_matchesFamilyFilter(item)) {
        return false;
      }

      final itemDate = dateOnly(item.expiryDate);
      final today = dateOnly(DateTime.now());
      switch (_filter) {
        case _AlertFilter.upcoming:
          return !item.isDone && itemDate.isAfter(today);
        case _AlertFilter.today:
          return !item.isDone && itemDate == today;
        case _AlertFilter.overdue:
          return !item.isDone && itemDate.isBefore(today);
        case _AlertFilter.all:
          return true;
      }
    }).toList();
  }

  bool _matchesFamilyFilter(StayOnItem item) {
    if (_familyFilter == 'All') {
      return true;
    }
    if (_familyFilter == 'Unassigned') {
      return (item.assignedToId ?? '').isEmpty &&
          (item.assignedToName ?? item.assignedTo ?? '').trim().isEmpty;
    }
    return item.assignedToId == _familyFilter ||
        (item.assignedToId == null &&
            (item.assignedToName ?? item.assignedTo) ==
                _memberNameForFilter(_familyFilter));
  }

  String? _memberNameForFilter(String memberId) {
    for (final member in _familyMembers) {
      if (member.id == memberId) {
        return member.name;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final filteredItems = _filteredItems;

    return Scaffold(
      appBar: AppBar(title: const Text('Alerts')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              'Stay ahead of important dates.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: colors.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _AlertFilter.values.map((filter) {
                  final isSelected = filter == _filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: isSelected,
                      selectedColor: colors.primary.withValues(alpha: 0.22),
                      onSelected: (_) {
                        setState(() {
                          _filter = filter;
                        });
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 18),
            _FamilyFilterChips(
              familyMembers: _familyMembers,
              selectedFilter: _familyFilter,
              onSelected: (filter) {
                setState(() {
                  _familyFilter = filter;
                });
              },
            ),
            const SizedBox(height: 18),
            if (_isLoading)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (filteredItems.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No ${_filter.label.toLowerCase()} alerts right now.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              )
            else
              ...filteredItems.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _openItemDetail(item),
                    child: _AlertCard(item: item),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _FamilyFilterChips extends StatelessWidget {
  const _FamilyFilterChips({
    required this.familyMembers,
    required this.selectedFilter,
    required this.onSelected,
  });

  final List<FamilyMember> familyMembers;
  final String selectedFilter;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final filters = ['All', 'Unassigned', ...familyMembers.map((m) => m.id)];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: filters.map((filter) {
          final selected = filter == selectedFilter;
          final label = filter == 'All' || filter == 'Unassigned'
              ? filter
              : familyMembers.firstWhere((member) => member.id == filter).name;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: selected,
              selectedColor: colors.primary.withValues(alpha: 0.2),
              onSelected: (_) => onSelected(filter),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.item});

  final StayOnItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final template = CategoryTemplates.forName(item.category);
    final status = statusForItem(item);
    final statusColor = _statusColor(status, colors);
    final dateLabel = item.dateLabel ?? template.dateFieldLabel;
    final reminderDate = reminderDateForItem(item);
    final reminderSummary = reminderSummaryForItem(item);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: template.colorValue.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(template.iconData, color: template.colorValue),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusPill(status: status, color: statusColor),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${template.name} • $dateLabel ${formatStayOnDate(item.expiryDate)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Reminder: $reminderSummary'
                    '${reminderDate == null ? '' : ' • ${formatStayOnDate(reminderDate)}'}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                  if (item.attachmentName != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.attach_file_rounded,
                          size: 16,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.attachmentName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: colors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(StayOnItemStatus status, AppColorSet colors) {
    switch (status) {
      case StayOnItemStatus.done:
      case StayOnItemStatus.archived:
        return colors.textMuted;
      case StayOnItemStatus.overdue:
        return const Color(0xFFD14545);
      case StayOnItemStatus.today:
      case StayOnItemStatus.dueSoon:
        return colors.warn;
      case StayOnItemStatus.upcoming:
        return colors.blue;
      case StayOnItemStatus.active:
        return colors.primary;
    }
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.color});

  final StayOnItemStatus status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // For warn (amber) pills use dark text for contrast
    final isWarn = status == StayOnItemStatus.dueSoon ||
        status == StayOnItemStatus.today;
    final textColor = isWarn ? colors.text : color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: textColor,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
