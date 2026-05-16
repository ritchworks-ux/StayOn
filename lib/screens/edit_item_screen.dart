import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/category_template.dart';
import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../repositories/category_repository.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../theme/stayon_theme.dart';
import '../utils/item_status.dart';

class EditItemScreen extends StatefulWidget {
  const EditItemScreen({super.key, required this.item});

  final StayOnItem item;

  @override
  State<EditItemScreen> createState() => _EditItemScreenState();
}

class _EditItemScreenState extends State<EditItemScreen> {
  final _itemRepository = ItemRepository();
  final _categoryRepository = CategoryRepository();
  final _familyRepository = FamilyRepository();
  final _formKey = GlobalKey<FormState>();
  final _itemNameController = TextEditingController();
  final _notesController = TextEditingController();
  final _priceController = TextEditingController();

  String? _selectedCategory;
  final Set<String> _selectedReminders = {};
  DateTime? _importantDate;
  DateTime? _purchaseDate;
  DateTime? _warrantyEndDate;
  String? _attachmentName;
  String? _attachmentType;
  String? _attachmentPath;
  List<CategoryTemplate> _categories = CategoryTemplates.all;
  List<FamilyMember> _familyMembers = [];
  String? _selectedFamilyMemberId;
  bool _assignmentChanged = false;

  final ImagePicker _imagePicker = ImagePicker();

  CategoryTemplate get _selectedTemplate {
    return CategoryTemplates.forName(_safeSelectedCategory);
  }

  String get _safeSelectedCategory {
    final selectedCategory = _selectedCategory;
    final exists = _categories.any(
      (template) => template.name == selectedCategory,
    );
    if (selectedCategory != null && exists) {
      return selectedCategory;
    }
    return CategoryTemplates.forName(widget.item.category).name;
  }

  List<String> get _safeSelectedReminders {
    final options = _selectedTemplate.reminderOptions;
    final selectedReminders = _selectedReminders
        .where(options.contains)
        .toList();
    if (selectedReminders.isNotEmpty) {
      return selectedReminders;
    }

    final itemReminders = widget.item.reminderList.where(options.contains);
    if (itemReminders.isNotEmpty) {
      return itemReminders.toList();
    }

    return [options.first];
  }

  void _syncRemindersForCategory(String category) {
    final reminderOptions = CategoryTemplates.forName(category).reminderOptions;
    _selectedReminders.removeWhere(
      (reminder) => !reminderOptions.contains(reminder),
    );
    if (_selectedReminders.isEmpty && reminderOptions.isNotEmpty) {
      _selectedReminders.add(reminderOptions.first);
    }
  }

  void _toggleReminder(String reminder, bool isSelected) {
    setState(() {
      if (isSelected) {
        if (_selectedReminders.isEmpty) {
          _selectedReminders.add(_safeSelectedReminders.first);
        }
        _selectedReminders.add(reminder);
      } else if (_selectedReminders.length > 1) {
        _selectedReminders.remove(reminder);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final template = CategoryTemplates.forName(widget.item.category);
    _selectedCategory = template.name;
    _selectedReminders.addAll(
      widget.item.reminderList.where(template.reminderOptions.contains),
    );
    if (_selectedReminders.isEmpty) {
      _selectedReminders.add(template.reminderOptions.first);
    }
    _importantDate = widget.item.expiryDate;
    _purchaseDate = widget.item.purchaseDate;
    _warrantyEndDate = widget.item.warrantyEndDate;
    _attachmentName = widget.item.attachmentName;
    _attachmentType = widget.item.attachmentType;
    _attachmentPath = widget.item.attachmentPath;
    _itemNameController.text = widget.item.name;
    _selectedFamilyMemberId = widget.item.assignedToId;
    _notesController.text = widget.item.notes ?? '';
    _priceController.text =
        widget.item.price != null ? widget.item.price.toString() : '';
    _loadFamilyMembers();
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _notesController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _loadFamilyMembers() async {
    final members = await _familyRepository.getFamilyMembers();
    final categories = await _categoryRepository.getCategories();
    if (!mounted) {
      return;
    }

    setState(() {
      _familyMembers = members;
      if (categories.isNotEmpty) {
        _categories = categories;
      }
      final selectedId = _selectedFamilyMemberId;
      final selectedExists = members.any((member) => member.id == selectedId);
      if (selectedId != null && !selectedExists) {
        _selectedFamilyMemberId = null;
      }
    });
  }

  FamilyMember? get _selectedFamilyMember {
    final selectedId = _selectedFamilyMemberId;
    if (selectedId == null) {
      return null;
    }

    for (final member in _familyMembers) {
      if (member.id == selectedId) {
        return member;
      }
    }
    return null;
  }

  Future<void> _selectImportantDate() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _importantDate ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );

    if (pickedDate == null) {
      return;
    }

    setState(() {
      _importantDate = pickedDate;
    });
  }

  Future<void> _takePhoto() async {
    final photo = await _imagePicker.pickImage(source: ImageSource.camera);
    if (photo == null) {
      return;
    }

    setState(() {
      _attachmentName = photo.name;
      _attachmentType = 'Photo';
      _attachmentPath = photo.path;
    });
  }

  Future<void> _uploadPhoto() async {
    final photo = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (photo == null) {
      return;
    }

    setState(() {
      _attachmentName = photo.name;
      _attachmentType = 'Image';
      _attachmentPath = photo.path;
    });
  }

  Future<void> _uploadFile() async {
    final result = await FilePicker.pickFiles();
    final file = result?.files.single;
    if (file == null) {
      return;
    }

    setState(() {
      _attachmentName = file.name;
      _attachmentType = file.extension == null
          ? 'File'
          : '${file.extension!.toUpperCase()} file';
      _attachmentPath = file.path;
    });
  }

  void _removeAttachment() {
    setState(() {
      _attachmentName = null;
      _attachmentType = null;
      _attachmentPath = null;
    });
  }

  String? _optionalText(String value) {
    final trimmedValue = value.trim();
    return trimmedValue.isEmpty ? null : trimmedValue;
  }

  Future<void> _saveChanges() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || _importantDate == null) {
      if (_importantDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Please choose a ${_selectedTemplate.dateFieldLabel.toLowerCase()}.',
            ),
          ),
        );
      }
      return;
    }

    final selectedReminders = _safeSelectedReminders;
    final assignedMember = _selectedFamilyMember;
    final assignedName =
        assignedMember?.name ??
        (_assignmentChanged
            ? null
            : widget.item.assignedToName ?? widget.item.assignedTo);
    final updatedItem = StayOnItem(
      id: widget.item.id,
      name: _itemNameController.text.trim(),
      categoryId: _selectedTemplate.id,
      assignedPersonId: assignedMember?.id,
      type: _itemTypeForTemplate(_selectedTemplate),
      date: _importantDate!,
      reminderOffsets: _offsetsForReminderLabels(selectedReminders),
      status: widget.item.status,
      isRecurring: widget.item.isRecurring,
      recurringInterval: widget.item.recurringInterval,
      archivedAt: widget.item.archivedAt,
      category: _safeSelectedCategory,
      expiryDate: _importantDate!,
      reminder: selectedReminders.first,
      reminders: selectedReminders,
      createdAt: widget.item.createdAt,
      updatedAt: DateTime.now(),
      dateLabel: _selectedTemplate.dateFieldLabel,
      assignedTo: assignedName,
      assignedToId: assignedMember?.id,
      assignedToName: assignedName,
      notes: _optionalText(_notesController.text),
      price: double.tryParse(_priceController.text.trim()),
      attachmentName: _attachmentName,
      attachmentType: _attachmentType,
      attachmentPath: _attachmentPath,
      purchaseDate: _purchaseDate,
      warrantyEndDate: _warrantyEndDate,
      isDone: widget.item.isDone,
      completedAt: widget.item.completedAt,
      renewedAt: widget.item.renewedAt,
    );

    await _itemRepository.updateItem(updatedItem);
    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(updatedItem);
  }

  @override
  Widget build(BuildContext context) {
    final selectedTemplate = _selectedTemplate;
    final selectedCategory = _safeSelectedCategory;
    final selectedReminders = _safeSelectedReminders;

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Item')),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    selectedTemplate.helperText,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: StayOnTheme.textMain.withValues(alpha: 0.72),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Item Details',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: _itemNameController,
                            decoration: const InputDecoration(
                              labelText: 'Item Name',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter an item name.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<String>(
                            initialValue: selectedCategory,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                            ),
                            borderRadius: BorderRadius.circular(18),
                            icon: const Icon(Icons.keyboard_arrow_down_rounded),
                            items: _categories
                                .map(
                                  (template) => DropdownMenuItem(
                                    value: template.name,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          template.iconData,
                                          color: template.colorValue,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          template.name,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) {
                                return;
                              }
                              setState(() {
                                _selectedCategory = value;
                                _syncRemindersForCategory(value);
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: _selectImportantDate,
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: selectedTemplate.dateFieldLabel,
                                suffixIcon: const Icon(
                                  Icons.calendar_today_rounded,
                                ),
                              ),
                              child: Text(
                                _importantDate == null
                                    ? 'Choose a date'
                                    : formatStayOnDate(_importantDate!),
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          _ReminderSelector(
                            options: selectedTemplate.reminderOptions,
                            selectedReminders: selectedReminders,
                            onChanged: _toggleReminder,
                          ),
                          const SizedBox(height: 16),
                          _FamilyMemberSelector(
                            familyMembers: _familyMembers,
                            selectedMemberId: _selectedFamilyMemberId,
                            fallbackAssignedName:
                                widget.item.assignedToName ??
                                widget.item.assignedTo,
                            onChanged: (memberId) {
                              setState(() {
                                _selectedFamilyMemberId = memberId;
                                _assignmentChanged = true;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _notesController,
                            minLines: 3,
                            maxLines: 5,
                            decoration:
                                const InputDecoration(
                                  labelText: 'Notes',
                                  alignLabelWithHint: true,
                                ).copyWith(
                                  hintText: selectedTemplate.notesPlaceholder,
                                ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _priceController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Purchase price optional',
                              hintText: 'e.g. 1200',
                              prefixText: '₱ ',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Smart Attachments',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            selectedTemplate.attachmentHelperText,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: StayOnTheme.textMain.withValues(
                                    alpha: 0.68,
                                  ),
                                  height: 1.4,
                                ),
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _AttachmentButton(
                                icon: Icons.camera_alt_rounded,
                                label: 'Take Photo',
                                onPressed: _takePhoto,
                              ),
                              _AttachmentButton(
                                icon: Icons.photo_library_rounded,
                                label: 'Upload Photo',
                                onPressed: _uploadPhoto,
                              ),
                              _AttachmentButton(
                                icon: Icons.upload_file_rounded,
                                label: 'Upload File',
                                onPressed: _uploadFile,
                              ),
                            ],
                          ),
                          if (_attachmentName == null) ...[
                            const SizedBox(height: 18),
                            Text(
                              'No attachment yet.',
                              style: Theme.of(context).textTheme.bodyMedium
                                  ?.copyWith(
                                    color: StayOnTheme.textMain.withValues(
                                      alpha: 0.62,
                                    ),
                                  ),
                            ),
                          ] else ...[
                            const SizedBox(height: 18),
                            _AttachmentPreview(
                              name: _attachmentName!,
                              type: _attachmentType ?? 'File',
                              onRemove: _removeAttachment,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: _saveChanges,
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttachmentButton extends StatelessWidget {
  const _AttachmentButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _ReminderSelector extends StatelessWidget {
  const _ReminderSelector({
    required this.options,
    required this.selectedReminders,
    required this.onChanged,
  });

  final List<String> options;
  final List<String> selectedReminders;
  final void Function(String reminder, bool isSelected) onChanged;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: const InputDecoration(
        labelText: 'Reminder',
        alignLabelWithHint: true,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            selectedReminders.length == 1
                ? '1 reminder selected'
                : '${selectedReminders.length} reminders selected',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: StayOnTheme.textMain.withValues(alpha: 0.62),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((reminder) {
              final isSelected = selectedReminders.contains(reminder);
              return FilterChip(
                label: Text(reminder),
                selected: isSelected,
                selectedColor: StayOnTheme.primaryGreen.withValues(alpha: 0.2),
                checkmarkColor: StayOnTheme.primaryGreen,
                onSelected: (selected) => onChanged(reminder, selected),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _FamilyMemberSelector extends StatelessWidget {
  const _FamilyMemberSelector({
    required this.familyMembers,
    required this.selectedMemberId,
    required this.fallbackAssignedName,
    required this.onChanged,
  });

  final List<FamilyMember> familyMembers;
  final String? selectedMemberId;
  final String? fallbackAssignedName;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final selectedValue =
        familyMembers.any((member) => member.id == selectedMemberId)
        ? selectedMemberId
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String?>(
          initialValue: selectedValue,
          decoration: const InputDecoration(
            labelText: 'Assigned To',
            hintText: 'Who are you tracking this for?',
          ),
          borderRadius: BorderRadius.circular(18),
          icon: const Icon(Icons.keyboard_arrow_down_rounded),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('Unassigned'),
            ),
            ...familyMembers.map(
              (member) => DropdownMenuItem<String?>(
                value: member.id,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(member.avatarEmoji),
                    const SizedBox(width: 10),
                    Text(member.name),
                  ],
                ),
              ),
            ),
          ],
          onChanged: onChanged,
        ),
        if (selectedMemberId == null &&
            (fallbackAssignedName ?? '').trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Currently assigned to ${fallbackAssignedName!.trim()}. Choose Unassigned to clear it.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: StayOnTheme.textMain.withValues(alpha: 0.62),
            ),
          ),
        ],
      ],
    );
  }
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({
    required this.name,
    required this.type,
    required this.onRemove,
  });

  final String name;
  final String type;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: StayOnTheme.accentYellow.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: StayOnTheme.accentYellow.withValues(alpha: 0.46),
        ),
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
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove attachment',
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
    );
  }
}

String _itemTypeForTemplate(CategoryTemplate template) {
  final label = template.dateFieldLabel.toLowerCase();
  if (label.contains('renew')) {
    return 'renewal';
  }
  if (label.contains('due') || label.contains('billing')) {
    return 'due';
  }
  return 'expiry';
}

List<int> _offsetsForReminderLabels(List<String> labels) {
  final offsets = <int>{};
  for (final label in labels) {
    final normalized = label.trim().toLowerCase();
    if (normalized == 'on the day') {
      offsets.add(0);
      continue;
    }
    final dayMatch = RegExp(
      r'^(\d+)\s+day[s]?\s+before$',
    ).firstMatch(normalized);
    if (dayMatch != null) {
      offsets.add(int.parse(dayMatch.group(1)!));
      continue;
    }
    final monthMatch = RegExp(
      r'^(\d+)\s+month[s]?\s+before$',
    ).firstMatch(normalized);
    if (monthMatch != null) {
      offsets.add(int.parse(monthMatch.group(1)!) * 30);
    }
  }
  return offsets.isEmpty ? const [7] : offsets.toList()
    ..sort();
}
