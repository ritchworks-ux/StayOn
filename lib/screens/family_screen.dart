import 'package:flutter/material.dart';

import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../theme/app_colors_ext.dart';
import '../theme/tokens.dart';
import '../utils/item_status.dart';
import 'items_list_screen.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key});

  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  final _familyRepository = FamilyRepository();
  final _itemRepository = ItemRepository();

  final List<FamilyMember> _members = [];
  final List<StayOnItem> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFamilyData();
  }

  Future<void> _loadFamilyData() async {
    final members = await _familyRepository.getFamilyMembers();
    final items = await _itemRepository.getAllItems();
    if (!mounted) {
      return;
    }

    setState(() {
      _members
        ..clear()
        ..addAll(members);
      _items
        ..clear()
        ..addAll(items);
      _isLoading = false;
    });
  }

  Future<void> _saveItems() async {
    for (final item in _items) {
      await _itemRepository.updateItem(item);
    }
  }

  Future<void> _openInviteSheet() async {
    final newMember = await showModalBottomSheet<FamilyMember>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const _InviteSheet(),
    );
    if (newMember == null) return;
    setState(() => _members.add(newMember));
    await _familyRepository.createFamilyMember(newMember);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          newMember.inviteStatus == 'pending'
              ? 'Invite sent to ${newMember.email ?? newMember.name}. They\'ll need a StayOn account to accept.'
              : '${newMember.name} added.',
        ),
      ),
    );
  }

  Future<void> _openEditSheet(FamilyMember member) async {
    final updated = await showModalBottomSheet<FamilyMember>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _EditSheet(member: member),
    );
    if (updated == null) return;
    setState(() {
      final idx = _members.indexWhere((m) => m.id == updated.id);
      if (idx != -1) _members[idx] = updated;
    });
    await _familyRepository.updateFamilyMember(updated);
  }

  Future<void> _confirmDelete(FamilyMember member) async {
    final assignedCount = _assignedItems(member).length;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Delete ${member.name}?'),
          content: Text(
            assignedCount == 0
                ? 'This removes ${member.name} from family profiles on this device.'
                : '${member.name} has $assignedCount assigned item${assignedCount == 1 ? '' : 's'}. Delete the profile and set those items to Unassigned?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(assignedCount == 0 ? 'Delete' : 'Set Unassigned'),
            ),
          ],
        );
      },
    );

    if (shouldDelete != true) return;

    setState(() {
      _members.removeWhere((m) => m.id == member.id);
      for (var i = 0; i < _items.length; i++) {
        final item = _items[i];
        if (item.assignedToId == member.id) {
          _items[i] = item.copyWith(
            assignedTo: '',
            assignedToId: '',
            assignedToName: '',
            updatedAt: DateTime.now(),
          );
        }
      }
    });
    await _familyRepository.deleteFamilyMember(member.id);
    await _saveItems();
  }

  List<StayOnItem> _assignedItems(FamilyMember member) {
    return _items.where((item) {
      if (item.assignedToId == member.id) {
        return true;
      }
      if (item.assignedToId == null &&
          (item.assignedToName ?? item.assignedTo) == member.name) {
        return true;
      }
      return false;
    }).toList();
  }

  void _openMemberItems(FamilyMember member) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ItemsListScreen(
          personFilter: member.id,
          personName: member.name,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      appBar: AppBar(title: const Text('Family')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              'Assign items and keep everyone organized.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: colors.textMuted,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            // Account notice banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: colors.primarySoft,
                borderRadius: AppRadius.mdBorder,
                border: Border.all(color: colors.primary.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: colors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Family sharing requires each member to have a StayOn account.',
                      style: TextStyle(fontSize: 12, color: colors.primary, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_isLoading)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_members.isEmpty)
              _EmptyState(onInvite: _openInviteSheet)
            else
              ..._members.map((member) {
                final assignedItems = _assignedItems(member);
                final attentionCount = assignedItems.where((item) {
                  final status = statusForItem(item);
                  return status == StayOnItemStatus.overdue ||
                      status == StayOnItemStatus.today ||
                      status == StayOnItemStatus.dueSoon;
                }).length;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _FamilyMemberCard(
                    member: member,
                    assignedCount: assignedItems.length,
                    attentionCount: attentionCount,
                    onTap: () => _openMemberItems(member),
                    onEdit: () => _openEditSheet(member),
                    onDelete: () => _confirmDelete(member),
                  ),
                );
              }),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _openInviteSheet,
              icon: const Icon(Icons.person_add_rounded),
              label: const Text('Invite Family Member'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty State ────────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onInvite});
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Icon(Icons.group_outlined, size: 56, color: colors.textMuted),
          const SizedBox(height: 16),
          Text(
            'No family members yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Invite someone to share and assign items together.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: colors.textMuted),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: onInvite,
            icon: const Icon(Icons.person_add_rounded),
            label: const Text('Invite family member'),
          ),
        ],
      ),
    );
  }
}

// ── Member Card ────────────────────────────────────────────────────────────────

class _FamilyMemberCard extends StatelessWidget {
  const _FamilyMemberCard({
    required this.member,
    required this.assignedCount,
    required this.attentionCount,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final FamilyMember member;
  final int assignedCount;
  final int attentionCount;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final color = _colorFromHex(member.colorHex);

    return Material(
      color: colors.surface,
      borderRadius: AppRadius.mdBorder,
      child: InkWell(
        borderRadius: AppRadius.mdBorder,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 72),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: AppRadius.mdBorder,
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              // Avatar circle with initials
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  _initials(member.name),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          member.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _InviteStatusBadge(status: member.inviteStatus, colors: colors),
                      ],
                    ),
                    if (member.email != null && member.email!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        member.email!,
                        style: TextStyle(fontSize: 12, color: colors.textMuted),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      '$assignedCount assigned · $attentionCount need attention',
                      style: TextStyle(fontSize: 12, color: colors.textMuted),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz_rounded, color: colors.textMuted),
                onSelected: (value) {
                  if (value == 'edit') onEdit();
                  if (value == 'delete') onDelete();
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }
}

class _InviteStatusBadge extends StatelessWidget {
  const _InviteStatusBadge({required this.status, required this.colors});

  final String status;
  final AppColorSet colors;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final String label;

    switch (status) {
      case 'pending':
        bg = colors.warn.withValues(alpha: 0.18);
        fg = colors.warn;
        label = 'Pending invite';
        break;
      case 'expired':
        bg = colors.textMuted.withValues(alpha: 0.15);
        fg = colors.textMuted;
        label = 'Invite expired';
        break;
      default:
        bg = colors.primary.withValues(alpha: 0.15);
        fg = colors.primary;
        label = 'Active';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.pillBorder,
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

// ── Invite Sheet ───────────────────────────────────────────────────────────────

class _InviteSheet extends StatefulWidget {
  const _InviteSheet();

  @override
  State<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends State<_InviteSheet> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) {
    return RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(email.trim());
  }

  void _invite() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a name.')),
      );
      return;
    }
    if (email.isNotEmpty && !_isValidEmail(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid email address.')),
      );
      return;
    }

    final now = DateTime.now();
    final member = FamilyMember(
      id: now.microsecondsSinceEpoch.toString(),
      name: name,
      role: 'viewer',
      avatarColor: '#6DBF7B',
      colorHex: '#6DBF7B',
      createdAt: now,
      email: email.isEmpty ? null : email,
      inviteStatus: email.isNotEmpty ? 'pending' : 'active',
    );
    Navigator.of(context).pop(member);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: AppRadius.pillBorder,
                  ),
                ),
              ),
              Text(
                'Invite Family Member',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Text(
                'They\'ll need a StayOn account to accept the invite.',
                style: TextStyle(fontSize: 13, color: colors.textMuted),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. Meera',
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  hintText: 'meera@example.com',
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _invite,
                child: const Text('Send Invite'),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Edit Sheet ─────────────────────────────────────────────────────────────────

class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.member});
  final FamilyMember member;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  final _nameController = TextEditingController();
  String _colorHex = '#6DBF7B';

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.member.name;
    _colorHex = widget.member.colorHex;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a name.')),
      );
      return;
    }
    Navigator.of(context).pop(
      widget.member.copyWith(
        name: name,
        colorHex: _colorHex,
        avatarColor: _colorHex,
        updatedAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 18),
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: AppRadius.pillBorder,
                  ),
                ),
              ),
              Text(
                'Edit Member',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 16),
              Text(
                'Color',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textMuted,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                children: _colorOptions.map((hex) {
                  final color = _colorFromHex(hex);
                  final selected = hex == _colorHex;
                  return InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => setState(() => _colorHex = hex),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? colors.text : Colors.transparent,
                          width: 2.5,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              ElevatedButton(onPressed: _save, child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Helpers ────────────────────────────────────────────────────────────────────

Color _colorFromHex(String hex) {
  final normalized = hex.replaceAll('#', '');
  final parsed = int.tryParse('FF$normalized', radix: 16);
  return Color(parsed ?? 0xFF6DBF7B);
}

const _colorOptions = [
  '#6DBF7B',
  '#FFD166',
  '#FF8A7A',
  '#7CC5F2',
  '#8EC6A5',
  '#8A8F98',
];
