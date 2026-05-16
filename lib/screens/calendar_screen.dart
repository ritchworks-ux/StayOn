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

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  final _itemRepository = ItemRepository();
  final _familyRepository = FamilyRepository();

  final List<StayOnItem> _items = [];
  final List<FamilyMember> _familyMembers = [];
  late DateTime _focusedMonth;
  late DateTime _selectedDate;
  String _familyFilter = 'All';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final today = dateOnly(DateTime.now());
    _focusedMonth = DateTime(today.year, today.month);
    _selectedDate = today;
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
      debugPrint('StayOn: Could not load calendar items. $error');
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

  void _goToPreviousMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
      _selectedDate = DateTime(_focusedMonth.year, _focusedMonth.month);
    });
  }

  void _goToNextMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
      _selectedDate = DateTime(_focusedMonth.year, _focusedMonth.month);
    });
  }

  List<StayOnItem> _itemsForDate(DateTime date) {
    final selectedDate = dateOnly(date);
    return _visibleItems
        .where((item) => dateOnly(item.expiryDate) == selectedDate)
        .toList()
      ..sort((a, b) => a.expiryDate.compareTo(b.expiryDate));
  }

  List<StayOnItem> get _visibleItems {
    return _items.where(_matchesFamilyFilter).toList();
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
    final selectedItems = _itemsForDate(_selectedDate);
    final visibleItems = _visibleItems;

    return Scaffold(
      appBar: AppBar(title: const Text('Calendar')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              'See what is coming up.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: colors.textMuted,
                height: 1.4,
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: _goToPreviousMonth,
                          tooltip: 'Previous month',
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: Text(
                            _monthLabel(_focusedMonth),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          onPressed: _goToNextMonth,
                          tooltip: 'Next month',
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _WeekdayHeader(colors: colors),
                    const SizedBox(height: 8),
                    _CalendarGrid(
                      focusedMonth: _focusedMonth,
                      selectedDate: _selectedDate,
                      items: visibleItems,
                      colors: colors,
                      onSelectDate: (date) {
                        setState(() {
                          _selectedDate = date;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              formatStayOnDate(_selectedDate),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (_isLoading)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (selectedItems.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Text(
                    'No items on this date.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              )
            else
              ...selectedItems.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: () => _openItemDetail(item),
                    child: _CalendarItemCard(item: item),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _monthLabel(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${months[date.month - 1]} ${date.year}';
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

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader({required this.colors});

  final AppColorSet colors;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Row(
      children: weekdays
          .map(
            (weekday) => Expanded(
              child: Text(
                weekday,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.textMuted,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.focusedMonth,
    required this.selectedDate,
    required this.items,
    required this.colors,
    required this.onSelectDate,
  });

  final DateTime focusedMonth;
  final DateTime selectedDate;
  final List<StayOnItem> items;
  final AppColorSet colors;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(focusedMonth.year, focusedMonth.month);
    final leadingBlankDays = firstDay.weekday - 1;
    final daysInMonth = DateTime(
      focusedMonth.year,
      focusedMonth.month + 1,
      0,
    ).day;
    final cellCount = leadingBlankDays + daysInMonth;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: cellCount,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemBuilder: (context, index) {
        if (index < leadingBlankDays) {
          return const SizedBox.shrink();
        }

        final day = index - leadingBlankDays + 1;
        final date = DateTime(focusedMonth.year, focusedMonth.month, day);
        final dateItems = items
            .where((item) => dateOnly(item.expiryDate) == dateOnly(date))
            .toList();
        final isSelected = dateOnly(date) == dateOnly(selectedDate);
        final isToday = dateOnly(date) == dateOnly(DateTime.now());

        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => onSelectDate(date),
          child: Container(
            decoration: BoxDecoration(
              color: isSelected
                  ? colors.primary.withValues(alpha: 0.16)
                  : isToday
                  ? colors.warn.withValues(alpha: 0.2)
                  : colors.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: isSelected
                    ? colors.primary
                    : colors.border,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  day.toString(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: isSelected ? colors.primary : colors.text,
                  ),
                ),
                const SizedBox(height: 4),
                _CategoryDots(items: dateItems),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CategoryDots extends StatelessWidget {
  const _CategoryDots({required this.items});

  final List<StayOnItem> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const SizedBox(height: 8);
    }

    final colors = items
        .map((item) => CategoryTemplates.forName(item.category).colorValue)
        .toSet()
        .take(3)
        .toList();

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: colors
          .map(
            (color) => Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
          )
          .toList(),
    );
  }
}

class _CalendarItemCard extends StatelessWidget {
  const _CalendarItemCard({required this.item});

  final StayOnItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final template = CategoryTemplates.forName(item.category);
    final dateLabel = item.dateLabel ?? template.dateFieldLabel;
    final status = statusForItem(item);
    final statusColor = _statusColor(status, colors);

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
                    'Reminder: ${reminderSummaryForItem(item)}',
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
