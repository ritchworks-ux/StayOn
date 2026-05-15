import 'package:flutter/material.dart';

import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../theme/stayon_theme.dart';
import '../utils/item_status.dart';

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

  Future<void> _openMemberSheet({FamilyMember? member}) async {
    final updatedMember = await showModalBottomSheet<FamilyMember>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FamilyMemberSheet(member: member),
    );

    if (updatedMember == null) {
      return;
    }

    setState(() {
      final index = _members.indexWhere(
        (member) => member.id == updatedMember.id,
      );
      if (index == -1) {
        _members.add(updatedMember);
      } else {
        _members[index] = updatedMember;
      }
    });
    if (member == null) {
      await _familyRepository.createFamilyMember(updatedMember);
    } else {
      await _familyRepository.updateFamilyMember(updatedMember);
    }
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

    if (shouldDelete != true) {
      return;
    }

    setState(() {
      _members.removeWhere((savedMember) => savedMember.id == member.id);
      for (var index = 0; index < _items.length; index += 1) {
        final item = _items[index];
        if (item.assignedToId == member.id) {
          _items[index] = item.copyWith(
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Family')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              'Assign items and keep everyone organized.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: StayOnTheme.textMain.withValues(alpha: 0.72),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: StayOnTheme.accentYellow.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.family_restroom_rounded,
                        color: StayOnTheme.textMain,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Keep household reminders organized by person.',
                        style: Theme.of(
                          context,
                        ).textTheme.bodyLarge?.copyWith(height: 1.35),
                      ),
                    ),
                  ],
                ),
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
                    onEdit: () => _openMemberSheet(member: member),
                    onDelete: () => _confirmDelete(member),
                  ),
                );
              }),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () => _openMemberSheet(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Family Member'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FamilyMemberCard extends StatelessWidget {
  const _FamilyMemberCard({
    required this.member,
    required this.assignedCount,
    required this.attentionCount,
    required this.onEdit,
    required this.onDelete,
  });

  final FamilyMember member;
  final int assignedCount;
  final int attentionCount;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = _colorFromHex(member.colorHex);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                member.avatarEmoji,
                style: const TextStyle(fontSize: 24),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    member.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${member.relationship} • $assignedCount assigned • $attentionCount need attention',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: StayOnTheme.textMain.withValues(alpha: 0.62),
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (value) {
                if (value == 'edit') {
                  onEdit();
                } else if (value == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FamilyMemberSheet extends StatefulWidget {
  const _FamilyMemberSheet({this.member});

  final FamilyMember? member;

  @override
  State<_FamilyMemberSheet> createState() => _FamilyMemberSheetState();
}

class _FamilyMemberSheetState extends State<_FamilyMemberSheet> {
  final _nameController = TextEditingController();
  String _relationship = 'Me';
  String _avatarEmoji = '🙂';
  String _colorHex = '#6DBF7B';

  @override
  void initState() {
    super.initState();
    final member = widget.member;
    if (member != null) {
      _nameController.text = member.name;
      _relationship = _relationships.contains(member.relationship)
          ? member.relationship
          : 'Other';
      _avatarEmoji = member.avatarEmoji;
      _colorHex = member.colorHex;
    }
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
        const SnackBar(content: Text('Please enter a family member name.')),
      );
      return;
    }

    final now = DateTime.now();
    Navigator.of(context).pop(
      FamilyMember(
        id: widget.member?.id ?? now.microsecondsSinceEpoch.toString(),
        name: name,
        relationship: _relationship,
        avatarEmoji: _avatarEmoji,
        colorHex: _colorHex,
        createdAt: widget.member?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        decoration: const BoxDecoration(
          color: StayOnTheme.backgroundLight,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.member == null
                    ? 'Add Family Member'
                    : 'Edit Family Member',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _relationship,
                decoration: const InputDecoration(labelText: 'Relationship'),
                items: _relationships
                    .map(
                      (relationship) => DropdownMenuItem(
                        value: relationship,
                        child: Text(relationship),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) {
                    return;
                  }
                  setState(() {
                    _relationship = value;
                  });
                },
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _avatarOptions.map((emoji) {
                  return ChoiceChip(
                    label: Text(emoji),
                    selected: emoji == _avatarEmoji,
                    selectedColor: StayOnTheme.primaryGreen.withValues(
                      alpha: 0.2,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _avatarEmoji = emoji;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                children: _colorOptions.map((hex) {
                  final color = _colorFromHex(hex);
                  final selected = hex == _colorHex;
                  return InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      setState(() {
                        _colorHex = hex;
                      });
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected
                              ? StayOnTheme.textMain
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
              ElevatedButton(onPressed: _save, child: const Text('Save')),
            ],
          ),
        ),
      ),
    );
  }
}

Color _colorFromHex(String hex) {
  final normalized = hex.replaceAll('#', '');
  final parsed = int.tryParse('FF$normalized', radix: 16);
  return Color(parsed ?? 0xFF6DBF7B);
}

const _relationships = [
  'Me',
  'Parent',
  'Child',
  'Spouse',
  'Sibling',
  'Grandparent',
  'Roommate',
  'Other',
];

const _avatarOptions = ['🙂', '👩', '👨', '🧒', '👵', '👴', '🐶', '🏠'];

const _colorOptions = [
  '#6DBF7B',
  '#FFD166',
  '#FF8A7A',
  '#7CC5F2',
  '#8EC6A5',
  '#8A8F98',
];
