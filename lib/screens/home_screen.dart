import 'package:flutter/material.dart';

import '../models/category_template.dart';
import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../repositories/category_repository.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../theme/stayon_theme.dart';
import '../utils/item_status.dart';
import 'family_screen.dart';

const Map<String, List<String>> categoryActions = {
  'grocery': ['Consumed', 'Restocked', 'Discarded'],
  'food': ['Consumed', 'Restocked', 'Discarded'],
  'medicine': ['Taken', 'Replaced', 'Disposed'],
  'insurance': ['Renewed', 'Update Policy'],
  'subscription': ['Renewed', 'Cancelled'],
  'document': ['Renewed', 'Updated'],
  'warranty': ['Claimed', 'Archived'],
  'bill': ['Paid'],
  'passport': ['Renewed', 'Updated'],
  'id': ['Renewed', 'Updated'],
  'license': ['Renewed', 'Updated'],
  'household': ['Replaced', 'Completed', 'Scheduled Maintenance'],
  'custom': ['Mark Complete', 'Update Details'],
};

const _terminalActionStatuses = {
  'Consumed',
  'Taken',
  'Disposed',
  'Discarded',
  'Cancelled',
  'Claimed',
  'Paid',
  'Completed',
  'Mark Complete',
};

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _itemRepository = ItemRepository();
  final _categoryRepository = CategoryRepository();
  final _familyRepository = FamilyRepository();
  final _items = <_PrototypeItem>[];
  final _customCategories = <_PrototypeCategory>[];
  final _familyMembers = <FamilyMember>[];
  final _extractedControllers = <String, TextEditingController>{};

  final _itemNameController = TextEditingController();
  final _notesController = TextEditingController();
  final _customPersonController = TextEditingController();
  final _customCategoryController = TextEditingController();

  int _tabIndex = 0;
  int _wizardStep = 0;
  bool _isEditing = false;
  bool _isLoading = true;
  String? _loadError;
  String _assignedTo = 'Me';
  String _category = 'Food / Grocery';
  IconData _customCategoryIcon = Icons.star_rounded;
  Color _customCategoryColor = StayOnTheme.primaryGreen;
  DateTime _importantDate = DateTime.now().add(const Duration(days: 14));
  final Set<String> _reminders = {'1 week before'};
  final List<String> _attachments = [];
  _PrototypeItem? _activeItem;

  @override
  void initState() {
    super.initState();
    _loadRepositoryData();
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _notesController.dispose();
    _customPersonController.dispose();
    _customCategoryController.dispose();
    for (final controller in _extractedControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  List<_PrototypeCategory> get _categories => [
    ..._baseCategories,
    ..._customCategories,
  ];

  Future<void> _loadRepositoryData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final items = await _itemRepository.getActiveItems();
      final categories = await _categoryRepository.getCategories();
      final familyMembers = await _familyRepository.getFamilyMembers();
      if (!mounted) {
        return;
      }
      setState(() {
        _items
          ..clear()
          ..addAll(
            items.map((item) => _prototypeFromItem(item, familyMembers)),
          );
        _customCategories
          ..clear()
          ..addAll(_prototypeCategoriesFromRepository(categories));
        _familyMembers
          ..clear()
          ..addAll(familyMembers);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _items.clear();
        _loadError = 'Could not load StayOn data. Pull to try again.';
        _isLoading = false;
      });
      debugPrint('StayOn: Could not load home repository data. $error');
    }
  }

  String get _assignedName {
    if (_assignedTo == 'Custom Person') {
      final customName = _customPersonController.text.trim();
      return customName.isEmpty ? 'Custom Person' : customName;
    }
    return _assignedTo;
  }

  void _startAddFlow() {
    _clearDraft();
    setState(() {
      _tabIndex = 2;
      _wizardStep = 0;
      _isEditing = false;
      _activeItem = null;
    });
  }

  void _clearDraft() {
    _itemNameController.clear();
    _notesController.clear();
    _customPersonController.clear();
    _customCategoryController.clear();
    _clearExtractedControllers();
    _assignedTo = 'Me';
    _category = 'Food / Grocery';
    _customCategoryIcon = Icons.star_rounded;
    _customCategoryColor = StayOnTheme.primaryGreen;
    _importantDate = DateTime.now().add(const Duration(days: 14));
    _reminders
      ..clear()
      ..add('1 week before');
    _attachments.clear();
  }

  void _clearExtractedControllers() {
    for (final controller in _extractedControllers.values) {
      controller.dispose();
    }
    _extractedControllers.clear();
  }

  void _goToStep(int step) {
    setState(() {
      _wizardStep = step.clamp(0, _wizardSteps.length - 1);
    });
  }

  void _continueFromAddItem() {
    if (_itemNameController.text.trim().isEmpty) {
      _showMessage('Add an item name so StayOn can track it.');
      return;
    }
    _goToStep(1);
  }

  void _continueFromCategory() {
    if (_category == 'Custom Category') {
      final customName = _customCategoryController.text.trim();
      if (customName.isEmpty) {
        _showMessage('Enter a custom category name.');
        return;
      }
      final alreadySaved = _customCategories.any(
        (category) => category.name.toLowerCase() == customName.toLowerCase(),
      );
      if (!alreadySaved) {
        _customCategories.add(
          _PrototypeCategory(
            name: customName,
            key: 'custom',
            icon: _customCategoryIcon,
            color: _customCategoryColor,
          ),
        );
      }
      _category = customName;
    }
    _goToStep(2);
  }

  void _continueFromUpload() {
    _simulateExtraction();
    _goToStep(3);
  }

  void _simulateExtraction() {
    _clearExtractedControllers();
    final fields = _extractionFieldsForCategory(_category);
    for (final field in fields) {
      _extractedControllers[field] = TextEditingController(
        text: _sampleExtractedValue(field),
      );
    }
  }

  Future<void> _pickImportantDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _importantDate,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 10),
    );
    if (picked == null) {
      return;
    }
    setState(() {
      _importantDate = picked;
    });
  }

  void _toggleReminder(String reminder, bool selected) {
    setState(() {
      if (selected) {
        _reminders.add(reminder);
      } else if (_reminders.length > 1) {
        _reminders.remove(reminder);
      }
    });
  }

  void _addAttachment(String fileName) {
    setState(() {
      if (!_attachments.contains(fileName)) {
        _attachments.add(fileName);
      }
    });
  }

  void _skipAttachments() {
    setState(() {
      _attachments.clear();
    });
    _continueFromUpload();
  }

  Future<void> _saveItem() async {
    final item = _buildDraftItem(status: 'Active');
    final savedItem = _stayOnItemFromPrototype(item);
    if (_isEditing) {
      await _itemRepository.updateItem(savedItem);
    } else {
      await _itemRepository.createItem(savedItem);
    }
    await _loadRepositoryData();
    setState(() {
      _activeItem = item;
      _wizardStep = 7;
      _isEditing = false;
    });
    _showMessage(
      _isEditing ? 'Item updated successfully.' : 'Item saved successfully.',
    );
  }

  _PrototypeItem _buildDraftItem({required String status}) {
    return _PrototypeItem(
      id: _activeItem?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      name: _itemNameController.text.trim(),
      assignedTo: _assignedName,
      category: _category,
      categoryIcon: _categoryForName(_category, _categories).icon,
      categoryColor: _categoryForName(_category, _categories).color,
      dateLabel: _dateLabelForCategory(_category),
      date: _importantDate,
      reminders: _reminders.toList(),
      attachments: List.of(_attachments),
      notes: _notesController.text.trim(),
      status: status,
      extractedDetails: {
        for (final entry in _extractedControllers.entries)
          entry.key: entry.value.text.trim(),
      },
      createdAt: _activeItem?.createdAt ?? DateTime.now(),
    );
  }

  StayOnItem _stayOnItemFromPrototype(_PrototypeItem item) {
    final template = CategoryTemplates.forName(item.category);
    final assignedMember = _familyMemberForName(item.assignedTo);
    return StayOnItem(
      id: item.id,
      name: item.name,
      categoryId: template.id,
      assignedPersonId: assignedMember?.id,
      type: _itemTypeForDateLabel(item.dateLabel),
      date: item.date,
      reminderOffsets: _offsetsForReminderLabels(item.reminders),
      notes: item.notes.trim().isEmpty ? null : item.notes.trim(),
      status: itemStatusActive,
      isRecurring: false,
      createdAt: item.createdAt,
      updatedAt: DateTime.now(),
      category: template.name,
      expiryDate: item.date,
      reminders: item.reminders,
      dateLabel: item.dateLabel,
      assignedTo: assignedMember?.name ?? item.assignedTo,
      assignedToId: assignedMember?.id,
      assignedToName: assignedMember?.name ?? item.assignedTo,
      attachmentName: item.attachments.isEmpty ? null : item.attachments.first,
    );
  }

  FamilyMember? _familyMemberForName(String name) {
    final normalized = name.trim().toLowerCase();
    for (final member in _familyMembers) {
      if (member.name.trim().toLowerCase() == normalized) {
        return member;
      }
    }
    return null;
  }

  void _openItem(_PrototypeItem item) {
    _loadItemIntoDraft(item);
    setState(() {
      _activeItem = item;
      _tabIndex = 2;
      _wizardStep = 7;
      _isEditing = false;
    });
  }

  void _editItem(_PrototypeItem item) {
    _loadItemIntoDraft(item);
    setState(() {
      _activeItem = item;
      _isEditing = true;
      _wizardStep = 0;
    });
  }

  void _loadItemIntoDraft(_PrototypeItem item) {
    _clearExtractedControllers();
    _itemNameController.text = item.name;
    _notesController.text = item.notes;
    _assignedTo = _assigneeOptions.contains(item.assignedTo)
        ? item.assignedTo
        : 'Custom Person';
    _customPersonController.text = _assignedTo == 'Custom Person'
        ? item.assignedTo
        : '';
    _category = item.category;
    _importantDate = item.date;
    _reminders
      ..clear()
      ..addAll(item.reminders.isEmpty ? ['1 week before'] : item.reminders);
    _attachments
      ..clear()
      ..addAll(item.attachments);
    for (final entry in item.extractedDetails.entries) {
      _extractedControllers[entry.key] = TextEditingController(
        text: entry.value,
      );
    }
  }

  Future<void> _handleAction(String action) async {
    final item = _activeItem;
    if (item == null) {
      return;
    }

    if (action == 'Update Policy' || action == 'Update Details') {
      _editItem(item);
      return;
    }

    if (action == 'Renewed' ||
        action == 'Restocked' ||
        action == 'Replaced' ||
        action == 'Scheduled Maintenance') {
      final pickedDate = await _pickActionDate(item.date);
      if (pickedDate == null) {
        return;
      }
      await _updateActiveItem(item.copyWith(status: action, date: pickedDate));
      _showMessage('Great job! You are all caught up.');
      return;
    }

    await _updateActiveItem(item.copyWith(status: action));
    _showMessage('Great job! You are all caught up.');
  }

  Future<DateTime?> _pickActionDate(DateTime initialDate) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(now)
          ? initialDate
          : now.add(const Duration(days: 30)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );
  }

  Future<void> _updateActiveItem(_PrototypeItem updatedItem) async {
    final savedItem = _stayOnItemFromPrototype(updatedItem);
    if (updatedItem.status == 'Archived') {
      await _itemRepository.archiveItem(updatedItem.id);
    } else if (_terminalActionStatuses.contains(updatedItem.status)) {
      await _itemRepository.markDone(updatedItem.id);
    } else {
      await _itemRepository.updateItem(savedItem);
    }
    await _loadRepositoryData();
    setState(() {
      final index = _items.indexWhere((item) => item.id == updatedItem.id);
      if (index == -1) {
        _items.insert(0, updatedItem);
      } else {
        _items[index] = updatedItem;
      }
      _activeItem = updatedItem;
      _tabIndex = 0;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: IndexedStack(
          index: _tabIndex,
          children: [
            _HomeTab(
              items: _items,
              isLoading: _isLoading,
              errorMessage: _loadError,
              onRefresh: _loadRepositoryData,
              onAddItem: _startAddFlow,
              onOpenItem: _openItem,
            ),
            _CalendarTab(items: _items, onOpenItem: _openItem),
            _WizardTab(
              step: _wizardStep,
              isEditing: _isEditing,
              categories: _categories,
              selectedCategory: _category,
              customCategoryController: _customCategoryController,
              customCategoryIcon: _customCategoryIcon,
              customCategoryColor: _customCategoryColor,
              itemNameController: _itemNameController,
              notesController: _notesController,
              customPersonController: _customPersonController,
              assignedTo: _assignedTo,
              importantDate: _importantDate,
              reminders: _reminders,
              attachments: _attachments,
              extractedControllers: _extractedControllers,
              activeItem: _activeItem,
              onBack: () => _goToStep(_wizardStep - 1),
              onContinueAdd: _continueFromAddItem,
              onAssignedToChanged: (value) {
                setState(() {
                  _assignedTo = value;
                });
              },
              onCategoryChanged: (value) {
                setState(() {
                  _category = value;
                });
              },
              onCustomIconChanged: (icon) {
                setState(() {
                  _customCategoryIcon = icon;
                });
              },
              onCustomColorChanged: (color) {
                setState(() {
                  _customCategoryColor = color;
                });
              },
              onContinueCategory: _continueFromCategory,
              onTakePhoto: () => _addAttachment('Medicine_Label.jpg'),
              onUploadFile: () => _addAttachment('Policy_Document.pdf'),
              onUploadImage: () => _addAttachment('Receipt.jpg'),
              onSkipUpload: _skipAttachments,
              onContinueUpload: _continueFromUpload,
              onPickDate: _pickImportantDate,
              onToggleReminder: _toggleReminder,
              onContinue: () => _goToStep(_wizardStep + 1),
              onSave: _saveItem,
              onEditDetails: () => _goToStep(3),
              onAction: _handleAction,
              onEditItem: () {
                final item = _activeItem;
                if (item != null) {
                  _editItem(item);
                }
              },
            ),
            _AlertsTab(items: _items, onOpenItem: _openItem),
            _tabIndex == 4 ? const FamilyScreen() : const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) {
          if (index == 2) {
            _startAddFlow();
            return;
          }
          setState(() {
            _tabIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_rounded),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_rounded),
            label: 'Add',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_rounded),
            label: 'Alerts',
          ),
          NavigationDestination(
            icon: Icon(Icons.family_restroom_rounded),
            label: 'Family',
          ),
        ],
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.items,
    required this.isLoading,
    required this.errorMessage,
    required this.onRefresh,
    required this.onAddItem,
    required this.onOpenItem,
  });

  final List<_PrototypeItem> items;
  final bool isLoading;
  final String? errorMessage;
  final Future<void> Function() onRefresh;
  final VoidCallback onAddItem;
  final ValueChanged<_PrototypeItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    final expired = items
        .where((item) => item.dashboardStatus == 'Expired')
        .length;
    final dueSoon = items
        .where((item) => item.dashboardStatus == 'Due Soon')
        .length;
    final upcoming = items
        .where((item) => item.dashboardStatus == 'Upcoming')
        .length;
    final active = items
        .where((item) => item.dashboardStatus == 'Active')
        .length;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          const _LogoHeader(),
          const SizedBox(height: 18),
          _HeroCard(onAddItem: onAddItem),
          const SizedBox(height: 16),
          GridView.count(
            crossAxisCount: 2,
            childAspectRatio: 1.35,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            children: [
              _MetricCard(
                'Expired',
                expired.toString(),
                Icons.warning_rounded,
                StayOnTheme.errorRed,
              ),
              _MetricCard(
                'Due Soon',
                dueSoon.toString(),
                Icons.schedule_rounded,
                StayOnTheme.accentYellow,
              ),
              _MetricCard(
                'Upcoming',
                upcoming.toString(),
                Icons.event_rounded,
                StayOnTheme.secondaryBlue,
              ),
              _MetricCard(
                'Active',
                active.toString(),
                Icons.verified_rounded,
                StayOnTheme.primaryGreen,
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Recently Added',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          if (isLoading)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          else if (errorMessage != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  errorMessage!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            )
          else if (items.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'You’re all caught up. Add your first item to start staying ahead.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ItemCard(item: item, onTap: () => onOpenItem(item)),
              ),
            ),
        ],
      ),
    );
  }
}

class _WizardTab extends StatelessWidget {
  const _WizardTab({
    required this.step,
    required this.isEditing,
    required this.categories,
    required this.selectedCategory,
    required this.customCategoryController,
    required this.customCategoryIcon,
    required this.customCategoryColor,
    required this.itemNameController,
    required this.notesController,
    required this.customPersonController,
    required this.assignedTo,
    required this.importantDate,
    required this.reminders,
    required this.attachments,
    required this.extractedControllers,
    required this.activeItem,
    required this.onBack,
    required this.onContinueAdd,
    required this.onAssignedToChanged,
    required this.onCategoryChanged,
    required this.onCustomIconChanged,
    required this.onCustomColorChanged,
    required this.onContinueCategory,
    required this.onTakePhoto,
    required this.onUploadFile,
    required this.onUploadImage,
    required this.onSkipUpload,
    required this.onContinueUpload,
    required this.onPickDate,
    required this.onToggleReminder,
    required this.onContinue,
    required this.onSave,
    required this.onEditDetails,
    required this.onAction,
    required this.onEditItem,
  });

  final int step;
  final bool isEditing;
  final List<_PrototypeCategory> categories;
  final String selectedCategory;
  final TextEditingController customCategoryController;
  final IconData customCategoryIcon;
  final Color customCategoryColor;
  final TextEditingController itemNameController;
  final TextEditingController notesController;
  final TextEditingController customPersonController;
  final String assignedTo;
  final DateTime importantDate;
  final Set<String> reminders;
  final List<String> attachments;
  final Map<String, TextEditingController> extractedControllers;
  final _PrototypeItem? activeItem;
  final VoidCallback onBack;
  final VoidCallback onContinueAdd;
  final ValueChanged<String> onAssignedToChanged;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<IconData> onCustomIconChanged;
  final ValueChanged<Color> onCustomColorChanged;
  final VoidCallback onContinueCategory;
  final VoidCallback onTakePhoto;
  final VoidCallback onUploadFile;
  final VoidCallback onUploadImage;
  final VoidCallback onSkipUpload;
  final VoidCallback onContinueUpload;
  final VoidCallback onPickDate;
  final void Function(String reminder, bool selected) onToggleReminder;
  final VoidCallback onContinue;
  final VoidCallback onSave;
  final VoidCallback onEditDetails;
  final ValueChanged<String> onAction;
  final VoidCallback onEditItem;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const _LogoHeader(compact: true),
        const SizedBox(height: 16),
        _StepProgress(step: step),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            return FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.05, 0),
                  end: Offset.zero,
                ).animate(animation),
                child: child,
              ),
            );
          },
          child: KeyedSubtree(key: ValueKey(step), child: _body(context)),
        ),
      ],
    );
  }

  Widget _body(BuildContext context) {
    switch (step) {
      case 0:
        return _AddItemStep(
          itemNameController: itemNameController,
          notesController: notesController,
          customPersonController: customPersonController,
          assignedTo: assignedTo,
          onAssignedToChanged: onAssignedToChanged,
          onContinue: onContinueAdd,
        );
      case 1:
        return _CategoryStep(
          categories: categories,
          selectedCategory: selectedCategory,
          customCategoryController: customCategoryController,
          customCategoryIcon: customCategoryIcon,
          customCategoryColor: customCategoryColor,
          onCategoryChanged: onCategoryChanged,
          onCustomIconChanged: onCustomIconChanged,
          onCustomColorChanged: onCustomColorChanged,
          onContinue: onContinueCategory,
          onBack: onBack,
        );
      case 2:
        return _UploadStep(
          attachments: attachments,
          onTakePhoto: onTakePhoto,
          onUploadFile: onUploadFile,
          onUploadImage: onUploadImage,
          onSkip: onSkipUpload,
          onContinue: onContinueUpload,
          onBack: onBack,
        );
      case 3:
        return _ExtractedDetailsStep(
          controllers: extractedControllers,
          onBack: onBack,
          onContinue: onContinue,
        );
      case 4:
        return _DateStep(
          category: selectedCategory,
          importantDate: importantDate,
          onPickDate: onPickDate,
          onBack: onBack,
          onContinue: onContinue,
        );
      case 5:
        return _ReminderStep(
          reminders: reminders,
          onToggleReminder: onToggleReminder,
          onBack: onBack,
          onContinue: onContinue,
        );
      case 6:
        return _SaveReviewStep(
          isEditing: isEditing,
          itemName: itemNameController.text.trim(),
          assignedTo: assignedTo == 'Custom Person'
              ? customPersonController.text.trim()
              : assignedTo,
          category: selectedCategory,
          date: importantDate,
          dateLabel: _dateLabelForCategory(selectedCategory),
          reminders: reminders.toList(),
          attachments: attachments,
          notes: notesController.text.trim(),
          extractedControllers: extractedControllers,
          onBack: onBack,
          onEditDetails: onEditDetails,
          onSave: onSave,
        );
      default:
        return _DetailsStep(
          item: activeItem,
          onAction: onAction,
          onEditItem: onEditItem,
          onBack: onBack,
        );
    }
  }
}

class _AddItemStep extends StatelessWidget {
  const _AddItemStep({
    required this.itemNameController,
    required this.notesController,
    required this.customPersonController,
    required this.assignedTo,
    required this.onAssignedToChanged,
    required this.onContinue,
  });

  final TextEditingController itemNameController;
  final TextEditingController notesController;
  final TextEditingController customPersonController;
  final String assignedTo;
  final ValueChanged<String> onAssignedToChanged;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return _WizardCard(
      icon: Icons.note_add_rounded,
      title: 'Add Item',
      subtitle: 'Start with a name, owner, and any helpful notes.',
      child: Column(
        children: [
          TextField(
            controller: itemNameController,
            decoration: const InputDecoration(
              labelText: 'Item name',
              hintText: 'e.g. Health Insurance',
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: assignedTo,
            decoration: const InputDecoration(labelText: 'Assigned to'),
            items: _assigneeOptions
                .map(
                  (assignee) =>
                      DropdownMenuItem(value: assignee, child: Text(assignee)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) {
                onAssignedToChanged(value);
              }
            },
          ),
          if (assignedTo == 'Custom Person') ...[
            const SizedBox(height: 14),
            TextField(
              controller: customPersonController,
              decoration: const InputDecoration(
                labelText: 'Custom person',
                hintText: 'e.g. Grandma',
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: notesController,
            minLines: 3,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Notes optional',
              hintText: 'Policy number, storage place, or family context',
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(onPressed: onContinue, child: const Text('Continue')),
        ],
      ),
    );
  }
}

class _CategoryStep extends StatelessWidget {
  const _CategoryStep({
    required this.categories,
    required this.selectedCategory,
    required this.customCategoryController,
    required this.customCategoryIcon,
    required this.customCategoryColor,
    required this.onCategoryChanged,
    required this.onCustomIconChanged,
    required this.onCustomColorChanged,
    required this.onContinue,
    required this.onBack,
  });

  final List<_PrototypeCategory> categories;
  final String selectedCategory;
  final TextEditingController customCategoryController;
  final IconData customCategoryIcon;
  final Color customCategoryColor;
  final ValueChanged<String> onCategoryChanged;
  final ValueChanged<IconData> onCustomIconChanged;
  final ValueChanged<Color> onCustomColorChanged;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return _WizardCard(
      icon: Icons.category_rounded,
      title: 'Choose Category',
      subtitle:
          'StayOn adapts dates, extracted details, and action buttons by category.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GridView.count(
            crossAxisCount: 2,
            childAspectRatio: 1.18,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            children: [
              ...categories.map((category) {
                final selected = selectedCategory == category.name;
                return _CategoryTile(
                  category: category,
                  selected: selected,
                  onTap: () => onCategoryChanged(category.name),
                );
              }),
              _CategoryTile(
                category: const _PrototypeCategory(
                  name: 'Custom Category',
                  key: 'custom',
                  icon: Icons.add_circle_rounded,
                  color: StayOnTheme.primaryGreen,
                ),
                selected: selectedCategory == 'Custom Category',
                onTap: () => onCategoryChanged('Custom Category'),
              ),
            ],
          ),
          if (selectedCategory == 'Custom Category') ...[
            const SizedBox(height: 16),
            TextField(
              controller: customCategoryController,
              decoration: const InputDecoration(
                labelText: 'Enter custom category',
                hintText: 'e.g. Pet care',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: _customIcons.map((icon) {
                return ChoiceChip(
                  label: Icon(icon, size: 20),
                  selected: icon == customCategoryIcon,
                  selectedColor: StayOnTheme.primaryGreen.withValues(
                    alpha: 0.18,
                  ),
                  onSelected: (_) => onCustomIconChanged(icon),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              children: _customColors.map((color) {
                return InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () => onCustomColorChanged(color),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color == customCategoryColor
                            ? StayOnTheme.textMain
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 20),
          _StepButtons(
            primaryLabel: 'Continue',
            onPrimary: onContinue,
            onBack: onBack,
          ),
        ],
      ),
    );
  }
}

class _UploadStep extends StatelessWidget {
  const _UploadStep({
    required this.attachments,
    required this.onTakePhoto,
    required this.onUploadFile,
    required this.onUploadImage,
    required this.onSkip,
    required this.onContinue,
    required this.onBack,
  });

  final List<String> attachments;
  final VoidCallback onTakePhoto;
  final VoidCallback onUploadFile;
  final VoidCallback onUploadImage;
  final VoidCallback onSkip;
  final VoidCallback onContinue;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return _WizardCard(
      icon: Icons.document_scanner_rounded,
      title: 'Upload / Scan File',
      subtitle:
          'Upload a receipt, warranty card, medicine label, document, or screenshot. StayOn will help extract useful details.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _SmallActionButton(
                icon: Icons.camera_alt_rounded,
                label: 'Take Photo',
                onPressed: onTakePhoto,
              ),
              _SmallActionButton(
                icon: Icons.image_rounded,
                label: 'Upload Image',
                onPressed: onUploadImage,
              ),
              _SmallActionButton(
                icon: Icons.upload_file_rounded,
                label: 'Upload File',
                onPressed: onUploadFile,
              ),
            ],
          ),
          if (attachments.isNotEmpty) ...[
            const SizedBox(height: 18),
            ...attachments.map(
              (file) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _FileRow(fileName: file),
              ),
            ),
          ],
          const SizedBox(height: 18),
          ElevatedButton(onPressed: onContinue, child: const Text('Continue')),
          TextButton(onPressed: onSkip, child: const Text('Skip for Now')),
          TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Back'),
          ),
        ],
      ),
    );
  }
}

class _ExtractedDetailsStep extends StatelessWidget {
  const _ExtractedDetailsStep({
    required this.controllers,
    required this.onBack,
    required this.onContinue,
  });

  final Map<String, TextEditingController> controllers;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return _WizardCard(
      icon: Icons.auto_awesome_rounded,
      title: 'Review Extracted Details',
      subtitle: 'Here is what we found. Please review and edit if needed.',
      child: Column(
        children: [
          ...controllers.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: entry.value,
                decoration: InputDecoration(labelText: entry.key),
              ),
            ),
          ),
          const SizedBox(height: 8),
          _StepButtons(
            primaryLabel: 'Continue',
            onPrimary: onContinue,
            onBack: onBack,
          ),
        ],
      ),
    );
  }
}

class _DateStep extends StatelessWidget {
  const _DateStep({
    required this.category,
    required this.importantDate,
    required this.onPickDate,
    required this.onBack,
    required this.onContinue,
  });

  final String category;
  final DateTime importantDate;
  final VoidCallback onPickDate;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final label = _dateLabelForCategory(category);
    return _WizardCard(
      icon: Icons.calendar_today_rounded,
      title: 'Set Expiry / Renewal Date',
      subtitle: 'StayOn uses a smart date label for the selected category.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onPickDate,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: label,
                suffixIcon: const Icon(Icons.calendar_month_rounded),
              ),
              child: Text(_formatDate(importantDate)),
            ),
          ),
          const SizedBox(height: 20),
          _StepButtons(
            primaryLabel: 'Continue',
            onPrimary: onContinue,
            onBack: onBack,
          ),
        ],
      ),
    );
  }
}

class _ReminderStep extends StatelessWidget {
  const _ReminderStep({
    required this.reminders,
    required this.onToggleReminder,
    required this.onBack,
    required this.onContinue,
  });

  final Set<String> reminders;
  final void Function(String reminder, bool selected) onToggleReminder;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return _WizardCard(
      icon: Icons.notifications_active_rounded,
      title: 'Set Reminder',
      subtitle: 'Choose one or more reminders. You stay in control.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _reminderOptions.map((reminder) {
              final selected = reminders.contains(reminder);
              return FilterChip(
                label: Text(reminder),
                selected: selected,
                selectedColor: StayOnTheme.primaryGreen.withValues(alpha: 0.18),
                checkmarkColor: StayOnTheme.primaryGreen,
                onSelected: (value) => onToggleReminder(reminder, value),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          _StepButtons(
            primaryLabel: 'Continue',
            onPrimary: onContinue,
            onBack: onBack,
          ),
        ],
      ),
    );
  }
}

class _SaveReviewStep extends StatelessWidget {
  const _SaveReviewStep({
    required this.isEditing,
    required this.itemName,
    required this.assignedTo,
    required this.category,
    required this.date,
    required this.dateLabel,
    required this.reminders,
    required this.attachments,
    required this.notes,
    required this.extractedControllers,
    required this.onBack,
    required this.onEditDetails,
    required this.onSave,
  });

  final bool isEditing;
  final String itemName;
  final String assignedTo;
  final String category;
  final DateTime date;
  final String dateLabel;
  final List<String> reminders;
  final List<String> attachments;
  final String notes;
  final Map<String, TextEditingController> extractedControllers;
  final VoidCallback onBack;
  final VoidCallback onEditDetails;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return _WizardCard(
      icon: Icons.fact_check_rounded,
      title: isEditing ? 'Save Changes' : 'Save Item',
      subtitle: 'One last check before StayOn starts tracking this.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SummaryRow(label: 'Item name', value: itemName),
          _SummaryRow(label: 'Category', value: category),
          _SummaryRow(
            label: 'Assigned user',
            value: assignedTo.isEmpty ? 'Unassigned' : assignedTo,
          ),
          _SummaryRow(label: dateLabel, value: _formatDate(date)),
          _SummaryRow(label: 'Reminder schedule', value: reminders.join(', ')),
          _SummaryRow(
            label: 'Attachments',
            value: attachments.isEmpty ? 'None' : attachments.join(', '),
          ),
          if (notes.isNotEmpty) _SummaryRow(label: 'Notes', value: notes),
          const SizedBox(height: 8),
          ...extractedControllers.entries.map(
            (entry) => _SummaryRow(label: entry.key, value: entry.value.text),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: onSave,
            child: Text(isEditing ? 'Save Changes' : 'Save Item'),
          ),
          TextButton(
            onPressed: onEditDetails,
            child: const Text('Edit Details'),
          ),
          TextButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_rounded),
            label: const Text('Back'),
          ),
        ],
      ),
    );
  }
}

class _DetailsStep extends StatelessWidget {
  const _DetailsStep({
    required this.item,
    required this.onAction,
    required this.onEditItem,
    required this.onBack,
  });

  final _PrototypeItem? item;
  final ValueChanged<String> onAction;
  final VoidCallback onEditItem;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final safeItem = item;
    if (safeItem == null) {
      return _WizardCard(
        icon: Icons.info_rounded,
        title: 'Item Details',
        subtitle: 'Save an item first to see details.',
        child: ElevatedButton(onPressed: onBack, child: const Text('Back')),
      );
    }

    final actions = _actionsForCategory(safeItem.category);
    return _WizardCard(
      icon: safeItem.categoryIcon,
      title: 'Item Details',
      subtitle: 'Complete details, reminders, files, and next actions.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ItemSummary(item: safeItem),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: onEditItem,
            icon: const Icon(Icons.edit_rounded),
            label: const Text('Edit Item'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.snooze_rounded),
            label: const Text('Snooze Reminder'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: StayOnTheme.primaryGreen,
              side: const BorderSide(color: StayOnTheme.primaryGreen),
            ),
          ),
          const SizedBox(height: 14),
          ...actions.map(
            (action) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ElevatedButton(
                onPressed: () => onAction(action),
                child: Text(action),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarTab extends StatelessWidget {
  const _CalendarTab({required this.items, required this.onOpenItem});

  final List<_PrototypeItem> items;
  final ValueChanged<_PrototypeItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const _ScreenTitle(
          title: 'Calendar',
          subtitle: 'See what is coming up.',
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: _softDecoration(),
          child: GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
            children: List.generate(35, (index) {
              final day = index + 1;
              final hasItem = items.any((item) => item.date.day == day);
              return Container(
                decoration: BoxDecoration(
                  color: hasItem
                      ? StayOnTheme.primaryGreen.withValues(alpha: 0.14)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: StayOnTheme.textMain.withValues(alpha: 0.06),
                  ),
                ),
                child: Center(child: Text(day <= 31 ? '$day' : '')),
              );
            }),
          ),
        ),
        const SizedBox(height: 20),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ItemCard(item: item, onTap: () => onOpenItem(item)),
          ),
        ),
      ],
    );
  }
}

class _AlertsTab extends StatelessWidget {
  const _AlertsTab({required this.items, required this.onOpenItem});

  final List<_PrototypeItem> items;
  final ValueChanged<_PrototypeItem> onOpenItem;

  @override
  Widget build(BuildContext context) {
    final alerts = items.where((item) {
      return item.dashboardStatus == 'Expired' ||
          item.dashboardStatus == 'Due Soon';
    }).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const _ScreenTitle(
          title: 'Alerts',
          subtitle: 'Gentle reminders before anything slips through.',
        ),
        const SizedBox(height: 18),
        if (alerts.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: _softDecoration(),
            child: const Text('All calm right now. Nothing needs attention.'),
          )
        else
          ...alerts.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ItemCard(item: item, onTap: () => onOpenItem(item)),
            ),
          ),
      ],
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.onAddItem});

  final VoidCallback onAddItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _softDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: StayOnTheme.primaryGreen.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.eco_rounded,
                  color: StayOnTheme.primaryGreen,
                  size: 34,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Never miss what matters.',
                  style: TextStyle(
                    color: StayOnTheme.textMain,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'Track expiry dates, renewals, documents, groceries, medicines, subscriptions, and family reminders.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: StayOnTheme.textMain.withValues(alpha: 0.72),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton.icon(
            onPressed: onAddItem,
            icon: const Icon(Icons.add_rounded),
            label: const Text('+ Add Item'),
          ),
        ],
      ),
    );
  }
}

class _LogoHeader extends StatelessWidget {
  const _LogoHeader({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: compact ? 42 : 54,
          height: compact ? 42 : 54,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: _softShadow,
          ),
          child: const Icon(
            Icons.event_available_rounded,
            color: StayOnTheme.primaryGreen,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'StayOn',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: StayOnTheme.primaryGreen,
                  fontSize: compact ? 26 : 32,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                'Your everyday expiry and renewal companion.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: StayOnTheme.textMain.withValues(alpha: 0.68),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StepProgress extends StatelessWidget {
  const _StepProgress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _softDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _wizardSteps[step],
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          Row(
            children: List.generate(_wizardSteps.length, (index) {
              final complete = index <= step;
              return Expanded(
                child: Row(
                  children: [
                    Expanded(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: 8,
                        decoration: BoxDecoration(
                          color: complete
                              ? StayOnTheme.primaryGreen
                              : StayOnTheme.primaryGreen.withValues(
                                  alpha: 0.14,
                                ),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    if (index != _wizardSteps.length - 1)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 3),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          size: 14,
                          color: StayOnTheme.primaryGreen,
                        ),
                      ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _WizardCard extends StatelessWidget {
  const _WizardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: _softDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 70,
            height: 70,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: StayOnTheme.primaryGreen.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: StayOnTheme.primaryGreen, size: 38),
          ),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: StayOnTheme.textMain.withValues(alpha: 0.68),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),
          child,
        ],
      ),
    );
  }
}

class _StepButtons extends StatelessWidget {
  const _StepButtons({
    required this.primaryLabel,
    required this.onPrimary,
    required this.onBack,
  });

  final String primaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ElevatedButton(onPressed: onPrimary, child: Text(primaryLabel)),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back_rounded),
          label: const Text('Back'),
        ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final _PrototypeCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? StayOnTheme.primaryGreen.withValues(alpha: 0.14)
              : StayOnTheme.backgroundLight,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? StayOnTheme.primaryGreen
                : StayOnTheme.textMain.withValues(alpha: 0.08),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(category.icon, color: category.color, size: 30),
            const SizedBox(height: 8),
            Text(
              category.name,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallActionButton extends StatelessWidget {
  const _SmallActionButton({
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

class _MetricCard extends StatelessWidget {
  const _MetricCard(this.label, this.value, this.icon, this.color);

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _softDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const Spacer(),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: StayOnTheme.textMain.withValues(alpha: 0.66),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item, required this.onTap});

  final _PrototypeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: _softDecoration(),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: item.categoryColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(item.categoryIcon, color: item.categoryColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.category} • ${item.dateLabel}: ${_formatDate(item.date)}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: StayOnTheme.textMain.withValues(alpha: 0.64),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _StatusBadge(label: item.dashboardStatus),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: StayOnTheme.primaryGreen,
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemSummary extends StatelessWidget {
  const _ItemSummary({required this.item});

  final _PrototypeItem item;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: StayOnTheme.backgroundLight,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(item.categoryIcon, color: item.categoryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              _StatusBadge(label: item.dashboardStatus),
            ],
          ),
          const SizedBox(height: 12),
          _SummaryRow(label: 'Category', value: item.category),
          _SummaryRow(label: 'Assigned to', value: item.assignedTo),
          _SummaryRow(label: item.dateLabel, value: _formatDate(item.date)),
          _SummaryRow(label: 'Days remaining', value: item.daysRemainingText),
          _SummaryRow(
            label: 'Reminder schedule',
            value: item.reminders.join(', '),
          ),
          _SummaryRow(
            label: 'Attachments',
            value: item.attachments.isEmpty
                ? 'None'
                : item.attachments.join(', '),
          ),
          if (item.notes.isNotEmpty)
            _SummaryRow(label: 'Notes', value: item.notes),
          ...item.extractedDetails.entries.map(
            (entry) => _SummaryRow(label: entry.key, value: entry.value),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: StayOnTheme.textMain.withValues(alpha: 0.58),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final color = switch (label) {
      'Expired' => StayOnTheme.errorRed,
      'Due Soon' => StayOnTheme.accentYellow,
      'Upcoming' => StayOnTheme.secondaryBlue,
      'Active' => StayOnTheme.primaryGreen,
      _ => StayOnTheme.primaryGreen,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: color == StayOnTheme.accentYellow
              ? StayOnTheme.textMain
              : color,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.fileName});

  final String fileName;

  @override
  Widget build(BuildContext context) {
    final isImage =
        fileName.toLowerCase().endsWith('.jpg') ||
        fileName.toLowerCase().endsWith('.png');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StayOnTheme.backgroundLight,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(
            isImage ? Icons.image_rounded : Icons.picture_as_pdf_rounded,
            color: isImage ? StayOnTheme.secondaryBlue : StayOnTheme.errorRed,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(fileName)),
          const Icon(
            Icons.check_circle_rounded,
            color: StayOnTheme.primaryGreen,
          ),
        ],
      ),
    );
  }
}

class _ScreenTitle extends StatelessWidget {
  const _ScreenTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 6),
        Text(
          subtitle,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: StayOnTheme.textMain.withValues(alpha: 0.68),
          ),
        ),
      ],
    );
  }
}

class _PrototypeItem {
  const _PrototypeItem({
    required this.id,
    required this.name,
    required this.assignedTo,
    required this.category,
    required this.categoryIcon,
    required this.categoryColor,
    required this.dateLabel,
    required this.date,
    required this.reminders,
    required this.attachments,
    required this.notes,
    required this.status,
    required this.extractedDetails,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String assignedTo;
  final String category;
  final IconData categoryIcon;
  final Color categoryColor;
  final String dateLabel;
  final DateTime date;
  final List<String> reminders;
  final List<String> attachments;
  final String notes;
  final String status;
  final Map<String, String> extractedDetails;
  final DateTime createdAt;

  int get daysAway {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final itemDate = DateTime(date.year, date.month, date.day);
    return itemDate.difference(today).inDays;
  }

  String get daysRemainingText {
    if (daysAway < 0) return 'Expired ${daysAway.abs()} days ago';
    if (daysAway == 0) return 'Due today';
    return '$daysAway days remaining';
  }

  String get dashboardStatus {
    if (_terminalActionStatuses.contains(status) || status == 'Archived') {
      return status;
    }
    if (daysAway < 0) return 'Expired';
    if (daysAway <= reminderWindowDays) return 'Due Soon';
    if (daysAway <= 90) return 'Upcoming';
    return 'Active';
  }

  int get reminderWindowDays {
    final windows = reminders.map(_daysForReminder).where((days) => days > 0);
    if (windows.isEmpty) return 0;
    return windows.reduce((a, b) => a > b ? a : b);
  }

  _PrototypeItem copyWith({String? status, DateTime? date}) {
    return _PrototypeItem(
      id: id,
      name: name,
      assignedTo: assignedTo,
      category: category,
      categoryIcon: categoryIcon,
      categoryColor: categoryColor,
      dateLabel: dateLabel,
      date: date ?? this.date,
      reminders: reminders,
      attachments: attachments,
      notes: notes,
      status: status ?? this.status,
      extractedDetails: extractedDetails,
      createdAt: createdAt,
    );
  }
}

class _PrototypeCategory {
  const _PrototypeCategory({
    required this.name,
    required this.key,
    required this.icon,
    required this.color,
  });

  final String name;
  final String key;
  final IconData icon;
  final Color color;
}

const _wizardSteps = [
  'Add Item',
  'Category',
  'Upload',
  'Review',
  'Date',
  'Reminder',
  'Save',
  'Action',
];

const _assigneeOptions = ['Me', 'Family Member', 'Custom Person'];

const _reminderOptions = [
  'Same day',
  '1 day before',
  '3 days before',
  '1 week before',
  '2 weeks before',
  '1 month before',
];

const _baseCategories = [
  _PrototypeCategory(
    name: 'Food / Grocery',
    key: 'food',
    icon: Icons.shopping_basket_rounded,
    color: Color(0xFFFF9F45),
  ),
  _PrototypeCategory(
    name: 'Medicine',
    key: 'medicine',
    icon: Icons.medical_services_rounded,
    color: StayOnTheme.errorRed,
  ),
  _PrototypeCategory(
    name: 'Insurance',
    key: 'insurance',
    icon: Icons.shield_rounded,
    color: StayOnTheme.primaryGreen,
  ),
  _PrototypeCategory(
    name: 'Subscription',
    key: 'subscription',
    icon: Icons.credit_card_rounded,
    color: StayOnTheme.secondaryBlue,
  ),
  _PrototypeCategory(
    name: 'Document',
    key: 'document',
    icon: Icons.description_rounded,
    color: Color(0xFF7A8CE0),
  ),
  _PrototypeCategory(
    name: 'Warranty',
    key: 'warranty',
    icon: Icons.verified_user_rounded,
    color: StayOnTheme.accentYellow,
  ),
  _PrototypeCategory(
    name: 'Bill',
    key: 'bill',
    icon: Icons.receipt_long_rounded,
    color: Color(0xFF8EC6A5),
  ),
  _PrototypeCategory(
    name: 'Passport / ID / License',
    key: 'passport',
    icon: Icons.badge_rounded,
    color: Color(0xFF6EA6A8),
  ),
  _PrototypeCategory(
    name: 'Household Item',
    key: 'household',
    icon: Icons.home_rounded,
    color: Color(0xFF9DBA72),
  ),
  _PrototypeCategory(
    name: 'Other',
    key: 'other',
    icon: Icons.folder_rounded,
    color: Color(0xFF8A8F98),
  ),
];

const _customIcons = [
  Icons.star_rounded,
  Icons.pets_rounded,
  Icons.sports_soccer_rounded,
  Icons.work_rounded,
  Icons.favorite_rounded,
];

const _customColors = [
  StayOnTheme.primaryGreen,
  StayOnTheme.secondaryBlue,
  StayOnTheme.accentYellow,
  StayOnTheme.errorRed,
  Color(0xFF8EC6A5),
];

List<String> _actionsForCategory(String category) {
  final key = _categoryKey(category);
  for (final entry in categoryActions.entries) {
    if (key.contains(entry.key)) return entry.value;
  }
  return categoryActions['custom']!;
}

_PrototypeCategory _categoryForName(
  String category,
  List<_PrototypeCategory> categories,
) {
  return categories.firstWhere(
    (item) =>
        item.name == category || _categoryKey(category).contains(item.key),
    orElse: () => _baseCategories.last,
  );
}

List<_PrototypeCategory> _prototypeCategoriesFromRepository(
  List<CategoryTemplate> categories,
) {
  return categories
      .where((category) {
        return !_baseCategories.any(
          (baseCategory) =>
              baseCategory.key == category.id ||
              baseCategory.name.toLowerCase() == category.name.toLowerCase(),
        );
      })
      .map(
        (category) => _PrototypeCategory(
          name: category.name,
          key: category.id,
          icon: category.iconData,
          color: category.colorValue,
        ),
      )
      .toList();
}

_PrototypeItem _prototypeFromItem(
  StayOnItem item,
  List<FamilyMember> familyMembers,
) {
  final template = CategoryTemplates.forName(item.categoryId);
  final categoryStyle = _categoryForName(template.name, _baseCategories);
  FamilyMember? assignedMember;
  for (final member in familyMembers) {
    if (member.id == item.assignedPersonId) {
      assignedMember = member;
      break;
    }
  }
  final status = calculateItemStatus(item);

  return _PrototypeItem(
    id: item.id,
    name: item.name,
    assignedTo:
        assignedMember?.name ??
        item.assignedToName ??
        item.assignedTo ??
        'Unassigned',
    category: template.name,
    categoryIcon: categoryStyle.icon,
    categoryColor: categoryStyle.color,
    dateLabel: item.dateLabel ?? _dateLabelForItemType(item.type),
    date: item.date,
    reminders: item.reminderList,
    attachments: [
      if ((item.attachmentName ?? '').trim().isNotEmpty) item.attachmentName!,
    ],
    notes: item.notes ?? '',
    status: status == itemStatusArchived ? 'Archived' : 'Active',
    extractedDetails: const {},
    createdAt: item.createdAt,
  );
}

String _dateLabelForItemType(String type) {
  switch (type) {
    case 'renewal':
      return 'Renewal Date';
    case 'due':
      return 'Due Date';
    default:
      return 'Expiry Date';
  }
}

String _itemTypeForDateLabel(String label) {
  final normalized = label.toLowerCase();
  if (normalized.contains('renew')) {
    return 'renewal';
  }
  if (normalized.contains('due') || normalized.contains('billing')) {
    return 'due';
  }
  return 'expiry';
}

List<int> _offsetsForReminderLabels(List<String> labels) {
  final offsets =
      labels.map(_daysForReminder).where((days) => days >= 0).toSet()
        ..removeWhere(
          (days) =>
              days == 0 &&
              labels.every((label) {
                return label.trim().toLowerCase() != 'on the day';
              }),
        );
  return offsets.isEmpty ? const [7] : offsets.toList()
    ..sort();
}

List<String> _extractionFieldsForCategory(String category) {
  final key = _categoryKey(category);
  if (key.contains('food') || key.contains('grocery')) {
    return [
      'Item name',
      'Purchase date',
      'Expiry date',
      'Quantity',
      'Store name',
      'Notes',
    ];
  }
  if (key.contains('medicine')) {
    return [
      'Medicine name',
      'Expiry date',
      'Batch number',
      'Dosage',
      'Purchase date',
      'Prescription attachment',
      'Notes',
    ];
  }
  if (key.contains('insurance')) {
    return [
      'Insurance type',
      'Provider',
      'Policy number',
      'Renewal date',
      'Premium amount',
      'Document attachment',
      'Notes',
    ];
  }
  if (key.contains('subscription')) {
    return [
      'Service name',
      'Renewal date',
      'Billing cycle',
      'Amount',
      'Payment method optional',
      'Notes',
    ];
  }
  if (key.contains('warranty')) {
    return [
      'Product name',
      'Brand',
      'Model',
      'Serial number',
      'Purchase date',
      'Warranty expiry date',
      'Receipt attachment',
      'Notes',
    ];
  }
  if (key.contains('document') ||
      key.contains('passport') ||
      key.contains('id') ||
      key.contains('license')) {
    return [
      'Document type',
      'Document number',
      'Issue date',
      'Expiry date',
      'Country or authority optional',
      'Notes',
    ];
  }
  if (key.contains('bill')) {
    return [
      'Biller name',
      'Due date',
      'Amount',
      'Account number optional',
      'Billing cycle',
      'Notes',
    ];
  }
  if (key.contains('household')) {
    return [
      'Item name',
      'Purchase date',
      'Maintenance date',
      'Warranty date',
      'Serial number optional',
      'Notes',
    ];
  }
  return [
    'Item name',
    'Important date',
    'Reminder date',
    'Notes',
    'Attachment',
  ];
}

String _sampleExtractedValue(String field) {
  final now = DateTime.now();
  if (field.toLowerCase().contains('date')) {
    return _formatDate(now.add(const Duration(days: 30)));
  }
  if (field.toLowerCase().contains('amount') ||
      field.toLowerCase().contains('premium')) {
    return '\$120.00';
  }
  if (field.toLowerCase().contains('number')) return 'ST-2045';
  if (field.toLowerCase().contains('attachment')) return 'Receipt.jpg';
  if (field.toLowerCase().contains('notes')) {
    return 'Scanned details need review.';
  }
  return 'Sample ${field.toLowerCase()}';
}

String _dateLabelForCategory(String category) {
  final key = _categoryKey(category);
  if (key.contains('insurance')) return 'Renewal Date';
  if (key.contains('subscription')) return 'Next Billing Date';
  if (key.contains('warranty')) return 'Warranty Expiry Date';
  if (key.contains('bill')) return 'Due Date';
  if (key.contains('household')) return 'Maintenance / Replacement Date';
  if (key.contains('custom')) return 'Important Date';
  return 'Expiry Date';
}

int _daysForReminder(String reminder) {
  return switch (reminder) {
    '1 day before' => 1,
    '3 days before' => 3,
    '1 week before' => 7,
    '2 weeks before' => 14,
    '1 month before' => 30,
    _ => 0,
  };
}

String _categoryKey(String category) {
  return category.trim().toLowerCase();
}

String _formatDate(DateTime date) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${months[date.month - 1]} ${date.day}, ${date.year}';
}

BoxDecoration _softDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(26),
    border: Border.all(color: StayOnTheme.textMain.withValues(alpha: 0.05)),
    boxShadow: _softShadow,
  );
}

const _softShadow = [
  BoxShadow(color: Color(0x140F3D3E), blurRadius: 24, offset: Offset(0, 10)),
];
