import 'package:flutter/material.dart';

import '../models/attachment.dart';
import '../models/category_template.dart';
import '../models/stayon_item.dart';
import '../repositories/attachment_repository.dart';
import '../repositories/item_repository.dart';
import '../theme/stayon_theme.dart';
import '../utils/item_status.dart';
import '../utils/reminder_utils.dart';
import 'edit_item_screen.dart';

class ItemDetailResult {
  const ItemDetailResult._({this.item, this.deletedItemId});

  final StayOnItem? item;
  final String? deletedItemId;

  bool get isDeleted => deletedItemId != null;

  static ItemDetailResult updated(StayOnItem item) {
    return ItemDetailResult._(item: item);
  }

  static ItemDetailResult deleted(String itemId) {
    return ItemDetailResult._(deletedItemId: itemId);
  }
}

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({super.key, required this.item});

  final StayOnItem item;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _itemRepository = ItemRepository();
  final _attachmentRepository = AttachmentRepository();
  late StayOnItem _item;
  List<Attachment> _attachments = [];

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _loadItem();
  }

  Future<void> _loadItem() async {
    final item = await _itemRepository.getItemById(widget.item.id);
    final attachments = await _attachmentRepository.getAttachmentsForItem(
      widget.item.id,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _item = item ?? widget.item;
      _attachments = attachments;
    });
  }

  Future<void> _openEditScreen() async {
    final updatedItem = await Navigator.of(context).push<StayOnItem>(
      MaterialPageRoute(builder: (context) => EditItemScreen(item: _item)),
    );

    if (updatedItem == null) {
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _item = updatedItem;
    });
    Navigator.of(context).pop(ItemDetailResult.updated(updatedItem));
  }

  void _viewAttachment() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Attachment preview is not available here yet, but your file details are saved.',
        ),
      ),
    );
  }

  Future<void> _removeAttachment() async {
    final updatedItem = StayOnItem(
      id: _item.id,
      name: _item.name,
      category: _item.category,
      expiryDate: _item.expiryDate,
      reminder: _item.reminder,
      reminders: _item.reminderList,
      createdAt: _item.createdAt,
      updatedAt: DateTime.now(),
      dateLabel: _item.dateLabel,
      assignedTo: _item.assignedTo,
      assignedToId: _item.assignedToId,
      assignedToName: _item.assignedToName,
      notes: _item.notes,
      purchaseDate: _item.purchaseDate,
      warrantyEndDate: _item.warrantyEndDate,
      isDone: _item.isDone,
      completedAt: _item.completedAt,
      renewedAt: _item.renewedAt,
    );

    await _itemRepository.updateItem(updatedItem);
    for (final attachment in _attachments) {
      await _attachmentRepository.deleteAttachment(attachment.id);
    }
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(ItemDetailResult.updated(updatedItem));
  }

  Future<void> _markAsDone() async {
    await _itemRepository.markDone(_item.id);
    final updatedItem = await _itemRepository.getItemById(_item.id) ?? _item;
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(ItemDetailResult.updated(updatedItem));
  }

  Future<void> _markAsRenewed() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _item.expiryDate.isAfter(now)
          ? _item.expiryDate
          : now.add(const Duration(days: 365)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );

    if (pickedDate == null || !mounted) {
      return;
    }

    await _itemRepository.markRenewed(_item.id, pickedDate);
    final updatedItem = await _itemRepository.getItemById(_item.id) ?? _item;
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(ItemDetailResult.updated(updatedItem));
  }

  Future<void> _archiveItem() async {
    await _itemRepository.archiveItem(_item.id);
    final updatedItem = await _itemRepository.getItemById(_item.id) ?? _item;
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(ItemDetailResult.updated(updatedItem));
  }

  Future<void> _confirmDelete() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Delete item?'),
          content: const Text(
            'This removes the item from this device. You can add it again later if needed.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true || !mounted) {
      return;
    }

    await _itemRepository.deleteItem(_item.id);
    await _attachmentRepository.deleteAttachmentsForItem(_item.id);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(ItemDetailResult.deleted(_item.id));
  }

  @override
  Widget build(BuildContext context) {
    final template = CategoryTemplates.forName(_item.category);
    final dateLabel = _item.dateLabel ?? template.dateFieldLabel;
    final status = statusForItem(_item);
    final statusColor = _statusColor(status);

    return Scaffold(
      appBar: AppBar(title: const Text('Item Details')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: template.colorValue.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(
                            template.iconData,
                            color: template.colorValue,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _item.name,
                                style: Theme.of(context).textTheme.headlineSmall
                                    ?.copyWith(fontSize: 24),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                template.name,
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: StayOnTheme.textMain.withValues(
                                        alpha: 0.68,
                                      ),
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _StatusPill(label: status.label, color: statusColor),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    _DetailRow(
                      label: dateLabel,
                      value: formatStayOnDate(_item.expiryDate),
                    ),
                    _DetailRow(
                      label: 'Reminders',
                      value: reminderSummaryForItem(_item),
                    ),
                    _DetailRow(
                      label: 'Assigned To',
                      value:
                          (_item.assignedToName ?? _item.assignedTo)
                                  ?.trim()
                                  .isNotEmpty ==
                              true
                          ? (_item.assignedToName ?? _item.assignedTo)!.trim()
                          : 'Unassigned',
                    ),
                    if (_item.purchaseDate != null)
                      _DetailRow(
                        label: 'Purchase Date',
                        value: formatStayOnDate(_item.purchaseDate!),
                      ),
                    if (_item.warrantyEndDate != null)
                      _DetailRow(
                        label: 'Warranty End Date',
                        value: formatStayOnDate(_item.warrantyEndDate!),
                      ),
                    if ((_item.notes ?? '').trim().isNotEmpty)
                      _DetailRow(label: 'Notes', value: _item.notes!),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Attachment',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    if (_item.attachmentName == null && _attachments.isEmpty)
                      Text(
                        'No receipt, warranty card, document, or image attached yet.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: StayOnTheme.textMain.withValues(alpha: 0.68),
                          height: 1.35,
                        ),
                      )
                    else
                      _AttachmentDetails(
                        name: _attachments.isNotEmpty
                            ? _attachments.first.fileName
                            : _item.attachmentName!,
                        type: _attachments.isNotEmpty
                            ? _attachments.first.fileType
                            : _item.attachmentType ?? 'File',
                      ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _openEditScreen,
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add Attachment'),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              _item.attachmentName == null &&
                                  _attachments.isEmpty
                              ? null
                              : _viewAttachment,
                          icon: const Icon(Icons.visibility_rounded),
                          label: const Text('View Attachment'),
                        ),
                        OutlinedButton.icon(
                          onPressed:
                              _item.attachmentName == null &&
                                  _attachments.isEmpty
                              ? null
                              : _removeAttachment,
                          icon: const Icon(Icons.close_rounded),
                          label: const Text('Remove Attachment'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _openEditScreen,
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Edit Item'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _markAsRenewed,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Mark as Renewed'),
              style: OutlinedButton.styleFrom(
                foregroundColor: StayOnTheme.primaryGreen,
                side: const BorderSide(color: StayOnTheme.primaryGreen),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _item.isDone ? null : _markAsDone,
              icon: const Icon(Icons.done_rounded),
              label: const Text('Mark as Done'),
              style: OutlinedButton.styleFrom(
                foregroundColor: StayOnTheme.primaryGreen,
                side: const BorderSide(color: StayOnTheme.primaryGreen),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _archiveItem,
              icon: const Icon(Icons.archive_rounded),
              label: const Text('Archive Item'),
              style: OutlinedButton.styleFrom(
                foregroundColor: StayOnTheme.textMain,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _confirmDelete,
              icon: const Icon(Icons.delete_rounded),
              label: const Text('Delete Item'),
              style: TextButton.styleFrom(
                foregroundColor: StayOnTheme.errorRed,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(StayOnItemStatus status) {
    switch (status) {
      case StayOnItemStatus.done:
        return Colors.grey.shade600;
      case StayOnItemStatus.overdue:
        return StayOnTheme.errorRed;
      case StayOnItemStatus.today:
        return StayOnTheme.accentYellow;
      case StayOnItemStatus.dueSoon:
        return StayOnTheme.accentYellow;
      case StayOnItemStatus.upcoming:
        return StayOnTheme.secondaryBlue;
      case StayOnItemStatus.archived:
        return Colors.grey.shade500;
      case StayOnItemStatus.active:
        return StayOnTheme.primaryGreen;
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 122,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: StayOnTheme.textMain.withValues(alpha: 0.62),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}

class _AttachmentDetails extends StatelessWidget {
  const _AttachmentDetails({required this.name, required this.type});

  final String name;
  final String type;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: StayOnTheme.accentYellow.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.description_rounded,
            color: StayOnTheme.primaryGreen,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(type, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: color == StayOnTheme.accentYellow
              ? StayOnTheme.textMain
              : color,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
