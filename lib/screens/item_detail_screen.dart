import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/attachment.dart';
import '../models/stayon_item.dart';
import '../repositories/attachment_repository.dart';
import '../repositories/item_repository.dart';
import '../services/attachment_service.dart';
import '../services/notification_service.dart';
import '../theme/tokens.dart';
import '../utils/item_status.dart';
import '../widgets/app_icon.dart';
import '../widgets/attachment_row.dart';
import 'edit_item_screen.dart';

// Result returned to the caller when the user leaves this screen.
class ItemDetailResult {
  const ItemDetailResult._({this.item, this.deletedItemId});

  final StayOnItem? item;
  final String? deletedItemId;

  bool get isDeleted => deletedItemId != null;

  static ItemDetailResult updated(StayOnItem item) =>
      ItemDetailResult._(item: item);

  static ItemDetailResult deleted(String itemId) =>
      ItemDetailResult._(deletedItemId: itemId);
}

enum _MenuAction { edit, renew, markDone, delete }

// ── Public widget ─────────────────────────────────────────────────────────────

class ItemDetailScreen extends StatefulWidget {
  const ItemDetailScreen({super.key, required this.item});

  final StayOnItem item;

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  final _itemRepo = ItemRepository();
  final _attachmentRepo = AttachmentRepository();
  static const _uuid = Uuid();

  late StayOnItem _item;
  List<Attachment> _attachments = [];

  @override
  void initState() {
    super.initState();
    _item = widget.item;
    _refresh();
  }

  Future<void> _refresh() async {
    final fresh = await _itemRepo.getItemById(_item.id);
    final attachments = await _attachmentRepo.getAttachmentsForItem(_item.id);
    if (!mounted) return;
    setState(() {
      if (fresh != null) _item = fresh;
      _attachments = attachments;
    });
  }

  // ── Status display helpers ────────────────────────────────────────────────

  bool _isRenewalCategory(String category) {
    final l = category.toLowerCase();
    return l.contains('subscription') ||
        l.contains('insurance') ||
        l.contains('bill') ||
        l.contains('membership');
  }

  // Returns (prefix label, date color)
  ({String prefix, Color dateColor}) _statusDisplay() {
    final item = _item;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final itemDay =
        DateTime(item.date.year, item.date.month, item.date.day);
    final days = itemDay.difference(today).inDays;
    final renewal = _isRenewalCategory(item.category);

    if (item.isDone) {
      return (prefix: 'Marked done on', dateColor: AppColors.textMuted);
    }
    if (days < 0) {
      return (prefix: 'Expired on', dateColor: AppColors.accent);
    }
    if (days <= 7) {
      final verb = renewal ? 'Renews' : 'Expires';
      final daysLabel = days == 1 ? '1 day' : '$days days';
      return (
        prefix: '$verb in $daysLabel',
        dateColor: AppColors.accent,
      );
    }
    final verb = renewal ? 'Renews on' : 'Expires on';
    return (
      prefix: verb,
      dateColor: AppCategoryColors.iconColor(item.category),
    );
  }

  // The date shown for "done" items is the completion date; otherwise expiry.
  DateTime _displayDate() =>
      (_item.isDone && _item.completedAt != null)
          ? _item.completedAt!
          : _item.date;

  String _formatReminders() {
    final offsets = _item.reminderOffsets;
    if (offsets.isEmpty) return 'None';
    return offsets.map((o) {
      if (o == 0) return 'On the day';
      if (o == 1) return '1 day before';
      return '$o days before';
    }).join(' · ');
  }

  String _assignedDisplay() {
    final name =
        (_item.assignedToName ?? _item.assignedTo ?? '').trim();
    if (name.isEmpty || name.toLowerCase() == 'me') return 'You';
    return name;
  }

  String _notesDisplay() =>
      (_item.notes ?? '').trim().isEmpty ? '—' : _item.notes!.trim();

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _handleMenuAction(_MenuAction action) async {
    switch (action) {
      case _MenuAction.edit:
        await _openEdit();
      case _MenuAction.renew:
        await _renew();
      case _MenuAction.markDone:
        await _confirmMarkDone();
      case _MenuAction.delete:
        await _confirmDelete();
    }
  }

  Future<void> _openEdit() async {
    final updated = await Navigator.of(context).push<StayOnItem>(
      MaterialPageRoute(builder: (_) => EditItemScreen(item: _item)),
    );
    if (updated == null || !mounted) return;
    setState(() => _item = updated);
    await NotificationService.rescheduleItemReminder(updated);
    if (!mounted) return;
    Navigator.of(context).pop(ItemDetailResult.updated(updated));
  }

  Future<void> _renew() async {
    final now = DateTime.now();
    final prefill = DateTime(
      _item.date.year + 1,
      _item.date.month,
      _item.date.day,
    );

    final picked = await showDatePicker(
      context: context,
      initialDate: prefill.isAfter(now) ? prefill : now.add(const Duration(days: 365)),
      firstDate: now,
      lastDate: DateTime(now.year + 20),
    );
    if (picked == null || !mounted) return;

    // Cancel old notifications.
    await NotificationService.cancelItemReminder(_item.id);

    // Clone into new item — fresh UUID, new date, no completedAt/renewedAt.
    final newItem = StayOnItem(
      id: _uuid.v4(),
      name: _item.name,
      categoryId: _item.categoryId,
      assignedPersonId: _item.assignedPersonId,
      type: _item.type,
      date: picked,
      reminderOffsets: _item.reminderOffsets,
      notes: _item.notes,
      status: 'active',
      isRecurring: _item.isRecurring,
      recurringInterval: _item.recurringInterval,
      createdAt: now,
      updatedAt: now,
      category: _item.category,
      assignedTo: _item.assignedTo,
      assignedToId: _item.assignedToId,
      assignedToName: _item.assignedToName,
    );
    await _itemRepo.createItem(newItem);
    await NotificationService.scheduleItemReminder(newItem);

    // Mark old item done.
    await _itemRepo.markDone(_item.id);

    if (!mounted) return;
    _showToast('${_item.name} renewed for ${formatStayOnDate(picked)}.');
    Navigator.of(context).pop(ItemDetailResult.updated(newItem));
  }

  Future<void> _confirmMarkDone() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorder,
        ),
        title: const Text('Mark as done?'),
        content: Text(
          'This will mark "${_item.name}" as complete and cancel any pending reminders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Mark done'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    await _itemRepo.markDone(_item.id);
    await NotificationService.cancelItemReminder(_item.id);
    final updated = await _itemRepo.getItemById(_item.id);
    if (!mounted) return;
    _showToast('Marked done.');
    Navigator.of(context)
        .pop(ItemDetailResult.updated(updated ?? _item));
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.lgBorder,
        ),
        title: const Text('Delete item?'),
        content: Text(
          'This permanently removes "${_item.name}" and all its attachments from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.accent),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    // Delete files from disk.
    for (final a in _attachments) {
      try {
        final f = File(a.fileUri);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }

    await _attachmentRepo.deleteAttachmentsForItem(_item.id);
    await _itemRepo.deleteItem(_item.id);
    await NotificationService.cancelItemReminder(_item.id);

    if (!mounted) return;
    _showToast('Deleted.');
    Navigator.of(context).pop(ItemDetailResult.deleted(_item.id));
  }

  // ── Attachment actions ────────────────────────────────────────────────────

  Future<void> _showAddAttachmentSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: AppRadius.lg),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: AppRadius.pillBorder,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _SheetTile(
              icon: AppIconName.camera,
              label: 'Take a photo',
              onTap: () async {
                Navigator.pop(ctx);
                await _addAttachment(() => AttachmentService.takePhoto());
              },
            ),
            _SheetTile(
              icon: AppIconName.cloud,
              label: 'Choose from library',
              onTap: () async {
                Navigator.pop(ctx);
                await _addAttachment(() => AttachmentService.pickImage());
              },
            ),
            _SheetTile(
              icon: AppIconName.clip,
              label: 'Upload a file',
              onTap: () async {
                Navigator.pop(ctx);
                await _addAttachment(() => AttachmentService.pickFile());
              },
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }

  Future<void> _addAttachment(
    Future<AttachmentPickResult?> Function() picker,
  ) async {
    final result = await picker();
    if (result == null || !mounted) return;

    int? fileSize;
    try {
      fileSize = await File(result.path).length();
    } catch (_) {}

    final ext = result.name.contains('.')
        ? result.name.split('.').last
        : '';

    final attachment = Attachment(
      id: _uuid.v4(),
      itemId: _item.id,
      fileName: result.name,
      fileUri: result.path,
      fileType: ext,
      fileSize: fileSize,
      createdAt: DateTime.now(),
    );

    await _attachmentRepo.createAttachment(attachment);
    if (!mounted) return;
    setState(() => _attachments.add(attachment));
  }

  Future<void> _showAttachmentKebab(Attachment attachment) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: AppRadius.lg),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.sm),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: AppRadius.pillBorder,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            _SheetTile(
              icon: AppIconName.doc,
              label: 'Preview',
              onTap: () {
                Navigator.pop(ctx);
                _showToast('Preview coming soon.');
              },
            ),
            _SheetTile(
              icon: AppIconName.refresh,
              label: 'Replace',
              onTap: () async {
                Navigator.pop(ctx);
                await _replaceAttachment(attachment);
              },
            ),
            _SheetTile(
              icon: AppIconName.check,
              label: 'Delete',
              color: AppColors.accent,
              onTap: () async {
                Navigator.pop(ctx);
                await _deleteAttachment(attachment);
              },
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
        ),
      ),
    );
  }

  Future<void> _replaceAttachment(Attachment old) async {
    final result = await AttachmentService.pickImage() ??
        await AttachmentService.pickFile();
    if (result == null || !mounted) return;

    // Delete old file.
    try {
      final f = File(old.fileUri);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    await _attachmentRepo.deleteAttachment(old.id);

    int? fileSize;
    try {
      fileSize = await File(result.path).length();
    } catch (_) {}

    final ext = result.name.contains('.') ? result.name.split('.').last : '';
    final attachment = Attachment(
      id: _uuid.v4(),
      itemId: _item.id,
      fileName: result.name,
      fileUri: result.path,
      fileType: ext,
      fileSize: fileSize,
      createdAt: DateTime.now(),
    );
    await _attachmentRepo.createAttachment(attachment);
    if (!mounted) return;
    setState(() {
      _attachments.remove(old);
      _attachments.add(attachment);
    });
  }

  Future<void> _deleteAttachment(Attachment attachment) async {
    try {
      final f = File(attachment.fileUri);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    await _attachmentRepo.deleteAttachment(attachment.id);
    if (!mounted) return;
    setState(() => _attachments.remove(attachment));
  }

  // ── Utilities ─────────────────────────────────────────────────────────────

  void _showToast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.mdBorder,
        ),
        backgroundColor: AppColors.text,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final display = _statusDisplay();
    final iconName = _categoryIconName(_item.category);
    final iconColor = AppCategoryColors.iconColor(_item.category);
    final iconBg = AppCategoryColors.iconBg(_item.category);
    final dateStr = formatStayOnDate(_displayDate());

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: _buildAppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          0,
          AppSpacing.xl,
          AppSpacing.xxl,
        ),
        children: [
          // ── Hero card ──────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg + 2, // 18
              vertical: AppSpacing.lg,       // 16
            ),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: AppRadius.lgBorder,
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Icon tile — 50pt, radius 14, Hero-tagged
                Hero(
                  tag: 'item-icon-${_item.id}',
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: iconBg,
                      borderRadius: const BorderRadius.all(Radius.circular(14)),
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(iconName, color: iconColor, size: 24),
                  ),
                ),
                const SizedBox(width: 14),
                // Body
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _item.name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        display.prefix,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateStr,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: display.dateColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── Metadata rows ──────────────────────────────────────────────
          _MetaRow(label: 'Category', value: _item.category),
          _MetaRow(label: 'Assigned to', value: _assignedDisplay()),
          _MetaRow(label: 'Reminder', value: _formatReminders()),
          _MetaRow(
            label: 'Notes',
            value: _notesDisplay(),
            valueMuted: (_item.notes ?? '').trim().isEmpty,
            isLast: true,
          ),

          // ── Attachments ────────────────────────────────────────────────
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              Text(
                'Attachments (${_attachments.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _showAddAttachmentSheet,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: AppRadius.pillBorder,
                  ),
                  child: const Text(
                    '+ Add',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          if (_attachments.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'No attachments yet.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
            )
          else
            ...() {
              final rows = <Widget>[];
              for (var i = 0; i < _attachments.length; i++) {
                final a = _attachments[i];
                if (i > 0) rows.add(const SizedBox(height: 6));
                rows.add(
                  AttachmentRow(
                    filename: a.fileName,
                    sizeBytes: a.fileSize,
                    extension: a.fileType,
                    onKebabTap: () => _showAttachmentKebab(a),
                  ),
                );
              }
              return rows;
            }(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppColors.bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      leadingWidth: 38 + AppSpacing.xl, // button + left padding
      leading: Padding(
        padding: const EdgeInsets.only(left: AppSpacing.xl),
        child: _CircleButton(
          onTap: () => Navigator.of(context).pop(),
          child: Transform.rotate(
            angle: math.pi,
            child: const AppIcon(
              AppIconName.chevron,
              color: AppColors.text,
              size: 20,
            ),
          ),
        ),
      ),
      centerTitle: true,
      title: const Text(
        'Item details',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.text,
        ),
      ),
      actions: [
        PopupMenuButton<_MenuAction>(
          onSelected: _handleMenuAction,
          shape: const RoundedRectangleBorder(
            borderRadius: AppRadius.mdBorder,
          ),
          color: AppColors.surface,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: _MenuAction.edit,
              child: Text('Edit'),
            ),
            PopupMenuItem(
              value: _MenuAction.renew,
              child: Text('Renew'),
            ),
            PopupMenuItem(
              value: _MenuAction.markDone,
              child: Text('Mark as done'),
            ),
            PopupMenuItem(
              value: _MenuAction.delete,
              child: Text(
                'Delete',
                style: TextStyle(color: AppColors.accent),
              ),
            ),
          ],
          child: Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xl),
            child: _CircleButton(
              child: const Text(
                '···',
                style: TextStyle(
                  fontSize: 18,
                  letterSpacing: 1,
                  color: AppColors.text,
                  height: 1,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Category → AppIconName mapping ───────────────────────────────────────────

AppIconName _categoryIconName(String category) {
  final l = category.toLowerCase();
  if (l.contains('insurance') ||
      l.contains('document') ||
      l.contains('passport') ||
      l.contains('license') ||
      l.contains('warranty') ||
      l.contains('id')) {
    return AppIconName.doc;
  }
  if (l.contains('medicine') ||
      l.contains('medical') ||
      l.contains('health') ||
      l.contains('pill') ||
      l.contains('prescription')) {
    return AppIconName.pill;
  }
  if (l.contains('grocery') ||
      l.contains('food') ||
      l.contains('pantry') ||
      l.contains('almond')) {
    return AppIconName.cart;
  }
  if (l.contains('subscription') ||
      l.contains('digital') ||
      l.contains('membership')) {
    return AppIconName.pie;
  }
  if (l.contains('bill') || l.contains('payment') || l.contains('charge')) {
    return AppIconName.doc;
  }
  if (l.contains('household') || l.contains('home')) {
    return AppIconName.shield;
  }
  return AppIconName.shield;
}

// ── Private sub-widgets ───────────────────────────────────────────────────────

class _CircleButton extends StatelessWidget {
  const _CircleButton({this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        alignment: Alignment.center,
        child: child,
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
    this.valueMuted = false,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool valueMuted;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: AppSpacing.lg),
              Flexible(
                child: Text(
                  value,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: valueMuted ? AppColors.textMuted : AppColors.text,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (!isLast)
          const Divider(height: 1, thickness: 1, color: AppColors.border),
      ],
    );
  }
}

class _SheetTile extends StatelessWidget {
  const _SheetTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final AppIconName icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.text;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            AppIcon(icon, color: c, size: 20),
            const SizedBox(width: AppSpacing.md),
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
