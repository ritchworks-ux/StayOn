import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/category_template.dart';
import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../repositories/category_repository.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../services/attachment_service.dart';
import '../services/notification_service.dart';
import '../services/ocr_service.dart';
import '../services/plan_service.dart';
import '../services/theme_service.dart';
import '../theme/app_colors_ext.dart';
import '../theme/stayon_theme.dart';
import '../theme/tokens.dart';
import '../utils/item_status.dart';
import '../widgets/app_icon.dart';
import '../widgets/logo.dart';
import 'family_screen.dart';
import 'item_detail_screen.dart';
import 'items_list_screen.dart';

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

const int _homeDueSoonDays = 30;
const int _homePreviewItemLimit = 5;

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
  final _priceController = TextEditingController();
  final _customPersonController = TextEditingController();
  final _customCategoryController = TextEditingController();

  int _tabIndex = 0;
  int _wizardStep = 0;
  bool _isEditing = false;
  bool _isLoading = true;
  String? _loadError;
  String _userName = '';
  String _assignedTo = 'Me';
  String _category = 'Food / Grocery';
  IconData _customCategoryIcon = Icons.star_rounded;
  Color _customCategoryColor = StayOnTheme.primaryGreen;
  DateTime _importantDate = DateTime.now().add(const Duration(days: 14));
  final Set<String> _reminders = {'1 week before'};
  final List<String> _attachments = [];
  final _attachmentPaths = <String, String>{}; // display name → absolute path
  bool _isExtractingOcr = false;
  _PrototypeItem? _activeItem;
  final Set<int> _visitedTabs = {0};

  @override
  void initState() {
    super.initState();
    _loadRepositoryData();
    _loadUserName();
  }

  Future<void> _loadUserName() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('user_first_name') ?? '';
    if (mounted) setState(() => _userName = name);
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _notesController.dispose();
    _priceController.dispose();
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
      _visitedTabs.add(2);
      _tabIndex = 2;
      _wizardStep = 0;
      _isEditing = false;
      _activeItem = null;
    });
  }

  void _selectTab(int index) {
    setState(() {
      _visitedTabs.add(index);
      _tabIndex = index;
    });
  }

  void _clearDraft() {
    _itemNameController.clear();
    _notesController.clear();
    _priceController.clear();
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
    _attachmentPaths.clear();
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
    _goToStep(3);
    _performOcrExtraction();
  }

  Future<void> _performOcrExtraction() async {
    // Set up empty controllers first so the step renders immediately.
    _clearExtractedControllers();
    final fields = _extractionFieldsForCategory(_category);
    for (final field in fields) {
      _extractedControllers[field] = TextEditingController();
    }
    setState(() {});

    // Collect image attachments that have a real on-device path.
    final imagePaths = _attachments
        .where((name) {
          final path = _attachmentPaths[name];
          return path != null && OcrService.isImagePath(path);
        })
        .map((name) => _attachmentPaths[name]!)
        .toList();

    if (imagePaths.isEmpty) return;

    setState(() => _isExtractingOcr = true);
    try {
      final text = await OcrService.extractText(imagePaths.first);
      if (!mounted) return;
      if (text.isNotEmpty) _populateFieldsFromOcrText(text);
    } finally {
      if (mounted) setState(() => _isExtractingOcr = false);
    }
  }

  void _populateFieldsFromOcrText(String text) {
    // Match common date formats: dd/mm/yyyy, yyyy-mm-dd, mm-dd-yyyy, etc.
    final datePattern = RegExp(
      r'\b\d{1,2}[/\-.]\d{1,2}[/\-.]\d{2,4}\b|'
      r'\b\d{4}[/\-.]\d{1,2}[/\-.]\d{1,2}\b',
    );
    final dateMatches = datePattern.allMatches(text).toList();
    final detectedPrice = _extractPriceFromText(text);

    for (final entry in _extractedControllers.entries) {
      final fieldLower = entry.key.toLowerCase();
      if (fieldLower.contains('date') && dateMatches.isNotEmpty) {
        entry.value.text = dateMatches.first.group(0) ?? '';
      } else if (_isAmountField(fieldLower) && detectedPrice != null) {
        entry.value.text = detectedPrice.toStringAsFixed(2);
      } else if (fieldLower.contains('notes') ||
          fieldLower.contains('summary') ||
          fieldLower.contains('attachment')) {
        entry.value.text = text.length > 300
            ? '${text.substring(0, 300)}…'
            : text;
      }
    }
    if (_priceController.text.trim().isEmpty && detectedPrice != null) {
      _priceController.text = detectedPrice.toStringAsFixed(2);
    }
    setState(() {});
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

  void _addAttachment(String fileName, {String? path}) {
    setState(() {
      if (!_attachments.contains(fileName)) {
        _attachments.add(fileName);
      }
      if (path != null) {
        _attachmentPaths[fileName] = path;
      }
    });
  }

  Future<void> _takePhoto() async {
    final result = await AttachmentService.takePhoto();
    if (result == null) return;
    _addAttachment(result.name, path: result.path);
  }

  Future<void> _pickImage() async {
    final result = await AttachmentService.pickImage();
    if (result == null) return;
    _addAttachment(result.name, path: result.path);
  }

  Future<void> _pickFile() async {
    final result = await AttachmentService.pickFile();
    if (result == null) return;
    _addAttachment(result.name, path: result.path);
  }

  void _skipAttachments() {
    setState(() {
      _attachments.clear();
      _attachmentPaths.clear();
    });
    _continueFromUpload();
  }

  Future<void> _saveItem() async {
    final isEditing = _isEditing;
    if (!isEditing) {
      final activeItems = await _itemRepository.getActiveItems();
      if (!PlanService.instance.canAddItem(activeItems.length)) {
        if (!mounted) return;
        await showModalBottomSheet<void>(
          context: context,
          backgroundColor: Colors.transparent,
          isScrollControlled: true,
          builder: (_) => _UpgradePromptSheet(),
        );
        return;
      }
    }
    final item = _buildDraftItem(status: 'Active');
    final savedItem = _stayOnItemFromPrototype(item);
    if (isEditing) {
      await _itemRepository.updateItem(savedItem);
      await NotificationService.rescheduleItemReminder(savedItem);
    } else {
      await NotificationService.requestReminderPermissions();
      await _itemRepository.createItem(savedItem);
      await NotificationService.scheduleItemReminder(savedItem);
    }
    await _loadRepositoryData();
    setState(() {
      _activeItem = item;
      _wizardStep = 7;
      _isEditing = false;
    });
    _showMessage(
      isEditing ? 'Item updated successfully.' : 'Item saved successfully.',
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
      price: double.tryParse(_priceController.text.trim()),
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
      price: item.price,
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

  Future<void> _openItem(_PrototypeItem item) async {
    // Fetch the real DB record; fall back to a minimal StayOnItem when the
    // item only exists in prototype state (e.g. freshly seeded before DB write).
    StayOnItem? stayOnItem = await _itemRepository.getItemById(item.id);
    if (!mounted) return;
    stayOnItem ??= StayOnItem(
      id: item.id,
      name: item.name,
      categoryId: item.category.toLowerCase(),
      date: item.date,
      category: item.category,
      assignedTo: item.assignedTo,
      notes: item.notes,
    );

    final result = await Navigator.of(context).push<ItemDetailResult>(
      MaterialPageRoute(builder: (_) => ItemDetailScreen(item: stayOnItem!)),
    );
    if (!mounted || result == null) return;

    if (result.isDeleted) {
      setState(() => _items.removeWhere((i) => i.id == result.deletedItemId));
    } else {
      await _loadRepositoryData();
    }
  }

  void _editItem(_PrototypeItem item) {
    _loadItemIntoDraft(item);
    setState(() {
      _activeItem = item;
      _isEditing = true;
      _wizardStep = 0;
    });
  }

  bool _isKnownAssignee(String name) {
    if (name == 'Me' || name == 'Custom Person') return true;
    return _familyMembers.any(
      (m) => m.name.trim().toLowerCase() == name.trim().toLowerCase(),
    );
  }

  void _loadItemIntoDraft(_PrototypeItem item) {
    _clearExtractedControllers();
    _attachmentPaths.clear();
    _itemNameController.text = item.name;
    _notesController.text = item.notes;
    _priceController.text = item.price != null ? item.price.toString() : '';
    _assignedTo = _isKnownAssignee(item.assignedTo)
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
    if (item == null) return;

    if (action == 'Update Policy' || action == 'Update Details') {
      _editItem(item);
      return;
    }

    if (action == 'Renewed' ||
        action == 'Restocked' ||
        action == 'Replaced' ||
        action == 'Scheduled Maintenance') {
      final pickedDate = await _pickActionDate(item.date);
      if (pickedDate == null) return;
      final updated = item.copyWith(status: action, date: pickedDate);
      await _updateActiveItem(updated);
      // Reschedule reminder with the new date.
      await NotificationService.rescheduleItemReminder(
        _stayOnItemFromPrototype(updated),
      );
      _showMessage('Great job! You are all caught up.');
      return;
    }

    // Terminal actions: cancel all pending reminders for this item.
    if (_terminalActionStatuses.contains(action)) {
      await NotificationService.cancelItemReminder(item.id);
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

  void _openItemsList(String filter) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ItemsListScreen(initialFilter: filter),
      ),
    );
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
              userName: _userName,
              onRefresh: _loadRepositoryData,
              onAddItem: _startAddFlow,
              onOpenItem: _openItem,
              onOpenList: _openItemsList,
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
              priceController: _priceController,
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
              onTakePhoto: () => _takePhoto(),
              onUploadFile: () => _pickFile(),
              onUploadImage: () => _pickImage(),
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
              familyMembers: _familyMembers,
              isExtracting: _isExtractingOcr,
            ),
            _AlertsTab(items: _items, onOpenItem: _openItem),
            _visitedTabs.contains(4)
                ? const FamilyScreen()
                : const SizedBox.shrink(),
          ],
        ),
      ),
      bottomNavigationBar: _CenterFabBar(
        tabIndex: _tabIndex,
        onHome: () => _selectTab(0),
        onCalendar: () => _selectTab(1),
        onAdd: _startAddFlow,
        onAlerts: () => _selectTab(3),
        onFamily: () => _selectTab(4),
      ),
    );
  }
}

class _HomeTab extends StatelessWidget {
  const _HomeTab({
    required this.items,
    required this.isLoading,
    required this.errorMessage,
    required this.userName,
    required this.onRefresh,
    required this.onAddItem,
    required this.onOpenItem,
    required this.onOpenList,
  });

  final List<_PrototypeItem> items;
  final bool isLoading;
  final String? errorMessage;
  final String userName;
  final Future<void> Function() onRefresh;
  final VoidCallback onAddItem;
  final ValueChanged<_PrototypeItem> onOpenItem;
  final ValueChanged<String> onOpenList;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final trackableItems = items.where(_isTrackableDashboardItem).toList();
    final expired = trackableItems.where((i) => i.daysAway < 0).length;
    final dueSoon = trackableItems
        .where((i) => i.daysAway >= 0 && i.daysAway <= _homeDueSoonDays)
        .length;
    final upcoming = trackableItems
        .where((i) => i.daysAway > _homeDueSoonDays)
        .length;
    final urgent = expired + dueSoon;
    final totalSpent = items.fold<double>(0, (sum, i) => sum + (i.price ?? 0));

    final sortedFutureItems =
        trackableItems.where((i) => i.daysAway >= 0).toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final displayItems = sortedFutureItems.take(_homePreviewItemLimit).toList();

    final greeting = now.hour < 12
        ? 'Good morning,'
        : now.hour < 17
        ? 'Good afternoon,'
        : 'Good evening,';

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          100,
        ),
        children: [
          // ── Header ──────────────────────────────────────────────
          SizedBox(
            height: 46,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Logo(variant: LogoVariant.wordmark, size: 36),
                  ),
                ),
                const _ThemeToggleButton(),
                const SizedBox(width: 8),
                _BellButton(hasAlert: urgent > 0),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // ── Greeting ─────────────────────────────────────────────
          Text(
            greeting,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.appColors.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            userName.isNotEmpty ? userName : 'there',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: context.appColors.primaryDark,
              letterSpacing: -0.3,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 14),

          // ── Status overview card ──────────────────────────────────
          _StatusOverviewCard(
            urgent: urgent,
            expired: expired,
            totalItems: items.length,
          ),
          const SizedBox(height: 10),

          // ── Quick stats 2-col ─────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: _QuickStatTile(
                  label: 'Due soon',
                  count: dueSoon,
                  icon: Icons.hourglass_top_rounded,
                  color: context.appColors.warn,
                  bgColor: context.appColors.accentSoft,
                  onTap: () => onOpenList('due-soon'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuickStatTile(
                  label: 'Upcoming',
                  count: upcoming,
                  icon: Icons.calendar_today_rounded,
                  color: context.appColors.blue,
                  bgColor: context.appColors.blueSoft,
                  onTap: () => onOpenList('upcoming'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ── Spending insight ──────────────────────────────────────
          _SpendingInsightTile(totalSpent: totalSpent),
          const SizedBox(height: 18),

          // ── Upcoming expiries ─────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'Upcoming expiries',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              TextButton(
                onPressed: () => onOpenList('all'),
                style: TextButton.styleFrom(
                  foregroundColor: context.appColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text(
                  'See all',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (isLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (displayItems.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.appColors.surface,
                borderRadius: AppRadius.mdBorder,
                border: Border.all(color: context.appColors.border),
              ),
              child: Center(
                child: Text(
                  "You're all caught up. Add your first item to start staying ahead.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, color: context.appColors.textMuted),
                ),
              ),
            )
          else
            ...displayItems.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _UpcomingItemRow(
                  item: item,
                  onTap: () => onOpenItem(item),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

bool _isTrackableDashboardItem(_PrototypeItem item) {
  return !_terminalActionStatuses.contains(item.status) &&
      item.status != 'Archived';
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
    required this.priceController,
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
    required this.familyMembers,
    required this.isExtracting,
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
  final TextEditingController priceController;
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
  final List<FamilyMember> familyMembers;
  final bool isExtracting;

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
          priceController: priceController,
          customPersonController: customPersonController,
          assignedTo: assignedTo,
          familyMembers: familyMembers,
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
          isExtracting: isExtracting,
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
    required this.priceController,
    required this.customPersonController,
    required this.assignedTo,
    required this.familyMembers,
    required this.onAssignedToChanged,
    required this.onContinue,
  });

  final TextEditingController itemNameController;
  final TextEditingController notesController;
  final TextEditingController priceController;
  final TextEditingController customPersonController;
  final String assignedTo;
  final List<FamilyMember> familyMembers;
  final ValueChanged<String> onAssignedToChanged;
  final VoidCallback onContinue;

  List<String> get _options => [
    'Me',
    ...familyMembers.map((m) => m.name),
    'Custom Person',
  ];

  @override
  Widget build(BuildContext context) {
    final options = _options;
    // Ensure assignedTo is always a valid option to avoid dropdown assertion.
    final safeValue = options.contains(assignedTo) ? assignedTo : options.first;
    return _WizardCard(
      icon: Icons.note_add_rounded,
      title: 'Add Item',
      subtitle: 'Start with a name, owner, and any helpful notes.',
      child: Column(
        children: [
          TextField(
            controller: itemNameController,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: 'Item name',
              hintText: 'e.g. Health Insurance',
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: safeValue,
            decoration: const InputDecoration(labelText: 'Assigned to'),
            items: options
                .map(
                  (option) =>
                      DropdownMenuItem(value: option, child: Text(option)),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) onAssignedToChanged(value);
            },
          ),
          if (assignedTo == 'Custom Person') ...[
            const SizedBox(height: 14),
            TextField(
              controller: customPersonController,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Custom person',
                hintText: 'e.g. Grandma',
                counterText: '',
              ),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            controller: notesController,
            minLines: 3,
            maxLines: 4,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Notes optional',
              hintText: 'Policy number, storage place, or family context',
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: priceController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Purchase price',
              hintText: 'Optional, or we can detect it from a receipt',
              prefixText: '₱ ',
              helperText: 'Leave blank if the upload already has the price.',
              counterText: '',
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
      title: 'Upload or Scan',
      subtitle:
          'Add a receipt, warranty card, medicine label, document, or screenshot. StayOn will help extract useful details.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.appColors.primarySoft,
              borderRadius: AppRadius.mdBorder,
              border: Border.all(color: context.appColors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: context.appColors.surface,
                    borderRadius: AppRadius.iconTileBorder,
                  ),
                  child: Icon(
                    Icons.upload_file_rounded,
                    color: context.appColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Receipts and labels can prefill dates, notes, and purchase price when readable.',
                    style: TextStyle(
                      color: context.appColors.text,
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _showUploadOptions(context),
            icon: const Icon(Icons.add_photo_alternate_rounded),
            label: Text(
              attachments.isEmpty ? 'Add upload' : 'Add another upload',
            ),
          ),
          if (attachments.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(
              'Selected',
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: context.appColors.textMuted),
            ),
            const SizedBox(height: 10),
            ...attachments.map(
              (file) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _FileRow(fileName: file),
              ),
            ),
          ],
          const SizedBox(height: 20),
          ElevatedButton(onPressed: onContinue, child: const Text('Continue')),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(onPressed: onSkip, child: const Text('Skip for now')),
              const SizedBox(width: 6),
              TextButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Back'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showUploadOptions(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.appColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: AppRadius.lg),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: sheetContext.appColors.border,
                    borderRadius: AppRadius.pillBorder,
                  ),
                ),
                const SizedBox(height: 18),
                _UploadOptionTile(
                  icon: Icons.camera_alt_rounded,
                  title: 'Take a Photo',
                  subtitle: 'Use the camera for receipts, labels, or cards.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onTakePhoto();
                  },
                ),
                _UploadOptionTile(
                  icon: Icons.image_rounded,
                  title: 'Upload Image',
                  subtitle: 'Choose an existing photo or screenshot.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onUploadImage();
                  },
                ),
                _UploadOptionTile(
                  icon: Icons.upload_file_rounded,
                  title: 'Upload File',
                  subtitle: 'Attach a PDF or document from your device.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onUploadFile();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ExtractedDetailsStep extends StatelessWidget {
  const _ExtractedDetailsStep({
    required this.controllers,
    required this.isExtracting,
    required this.onBack,
    required this.onContinue,
  });

  final Map<String, TextEditingController> controllers;
  final bool isExtracting;
  final VoidCallback onBack;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    return _WizardCard(
      icon: Icons.auto_awesome_rounded,
      title: 'Review Extracted Details',
      subtitle: isExtracting
          ? 'Scanning your document…'
          : 'Here is what we found. Please review and edit if needed.',
      child: Column(
        children: [
          if (isExtracting)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: LinearProgressIndicator(),
            ),
          ...controllers.entries.map(
            (entry) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextField(
                controller: entry.value,
                maxLength: 500,
                decoration: InputDecoration(
                  labelText: entry.key,
                  counterText: '',
                ),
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

class _CalendarTab extends StatefulWidget {
  const _CalendarTab({required this.items, required this.onOpenItem});

  final List<_PrototypeItem> items;
  final ValueChanged<_PrototypeItem> onOpenItem;

  @override
  State<_CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<_CalendarTab> {
  late DateTime _displayMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayMonth = DateTime(now.year, now.month);
  }

  void _prevMonth() => setState(() {
    _displayMonth = DateTime(_displayMonth.year, _displayMonth.month - 1);
  });

  void _nextMonth() => setState(() {
    _displayMonth = DateTime(_displayMonth.year, _displayMonth.month + 1);
  });

  List<_PrototypeItem> get _monthItems {
    return widget.items
        .where(
          (item) =>
              item.date.year == _displayMonth.year &&
              item.date.month == _displayMonth.month,
        )
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  @override
  Widget build(BuildContext context) {
    final year = _displayMonth.year;
    final month = _displayMonth.month;
    final firstDay = DateTime(year, month, 1);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    // weekday: Mon=1…Sun=7 → offset so Sunday=0 … Saturday=6
    final startOffset = firstDay.weekday % 7;
    final totalCells = ((startOffset + daysInMonth + 6) ~/ 7) * 7;
    final monthItems = _monthItems;
    final now = DateTime.now();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        const _ScreenTitle(
          title: 'Calendar',
          subtitle: 'See what is coming up.',
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 16),
          decoration: _softDecoration(),
          child: Column(
            children: [
              // Month navigation header
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left_rounded),
                    color: StayOnTheme.primaryGreen,
                    onPressed: _prevMonth,
                  ),
                  Expanded(
                    child: Text(
                      '${_monthNames[month - 1]} $year',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right_rounded),
                    color: StayOnTheme.primaryGreen,
                    onPressed: _nextMonth,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Day-of-week header row
              Row(
                children: _dayNames
                    .map(
                      (name) => Expanded(
                        child: Center(
                          child: Text(
                            name,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: StayOnTheme.textMain.withValues(
                                alpha: 0.55,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),
              // Calendar grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: totalCells,
                itemBuilder: (context, index) {
                  final dayNum = index - startOffset + 1;
                  if (dayNum < 1 || dayNum > daysInMonth) {
                    return const SizedBox.shrink();
                  }
                  final dayItems = monthItems
                      .where((item) => item.date.day == dayNum)
                      .toList();
                  final isToday =
                      year == now.year &&
                      month == now.month &&
                      dayNum == now.day;
                  final hasUrgent = dayItems.any(
                    (item) =>
                        item.dashboardStatus == 'Expired' ||
                        item.dashboardStatus == 'Due Soon',
                  );
                  return _CalendarDayCell(
                    day: dayNum,
                    isToday: isToday,
                    itemCount: dayItems.length,
                    hasUrgent: hasUrgent,
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (monthItems.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: _softDecoration(),
            child: Text(
              'No items in ${_monthNames[month - 1]} $year.',
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: StayOnTheme.textMain.withValues(alpha: 0.6),
              ),
            ),
          )
        else
          ...monthItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ItemCard(
                item: item,
                onTap: () => widget.onOpenItem(item),
              ),
            ),
          ),
      ],
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.isToday,
    required this.itemCount,
    required this.hasUrgent,
  });

  final int day;
  final bool isToday;
  final int itemCount;
  final bool hasUrgent;

  @override
  Widget build(BuildContext context) {
    Color? bgColor;
    Color textColor = StayOnTheme.textMain;

    if (isToday) {
      bgColor = StayOnTheme.primaryGreen;
      textColor = Colors.white;
    } else if (itemCount > 0) {
      bgColor = hasUrgent
          ? StayOnTheme.errorRed.withValues(alpha: 0.14)
          : StayOnTheme.primaryGreen.withValues(alpha: 0.13);
    }

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: itemCount > 0 && !isToday
              ? (hasUrgent ? StayOnTheme.errorRed : StayOnTheme.primaryGreen)
                    .withValues(alpha: 0.28)
              : Colors.transparent,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$day',
            style: TextStyle(
              fontSize: 13,
              fontWeight: isToday ? FontWeight.w900 : FontWeight.w500,
              color: textColor,
            ),
          ),
          if (itemCount > 0 && !isToday)
            Container(
              width: 4,
              height: 4,
              margin: const EdgeInsets.only(top: 2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasUrgent
                    ? StayOnTheme.errorRed
                    : StayOnTheme.primaryGreen,
              ),
            ),
        ],
      ),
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

// ── M3 Dashboard widgets ─────────────────────────────────────────────────────

class _ThemeToggleButton extends StatelessWidget {
  const _ThemeToggleButton();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = context.isDark;
    return GestureDetector(
      onTap: ThemeService.instance.toggle,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: colors.primarySoft,
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: colors.border),
        ),
        child: Icon(
          isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          color: colors.primary,
          size: 18,
        ),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.hasAlert});

  final bool hasAlert;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: context.appColors.border),
          ),
          child: Icon(
            Icons.notifications_outlined,
            color: context.appColors.text,
            size: 18,
          ),
        ),
        if (hasAlert)
          Positioned(
            top: 6,
            right: 8,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: context.appColors.warn,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: context.appColors.surface, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _StatusOverviewCard extends StatelessWidget {
  const _StatusOverviewCard({
    required this.urgent,
    required this.expired,
    required this.totalItems,
  });

  final int urgent;
  final int expired;
  final int totalItems;

  @override
  Widget build(BuildContext context) {
    final pillText = urgent == 0
        ? 'All caught up · $totalItems active'
        : '$expired expired · $totalItems active';

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: context.appColors.primary,
        borderRadius: AppRadius.lgBorder,
        boxShadow: AppShadow.fab,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'THIS WEEK',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 1.3,
              color: Colors.white70,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                urgent.toString(),
                style: const TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'items due soon',
                style: TextStyle(fontSize: 14, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: AppRadius.pillBorder,
            ),
            child: Text(
              pillText,
              style: const TextStyle(fontSize: 11.5, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStatTile extends StatelessWidget {
  const _QuickStatTile({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.bgColor,
    this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appColors.surface,
      borderRadius: AppRadius.mdBorder,
      child: InkWell(
        borderRadius: AppRadius.mdBorder,
        onTap: onTap,
        child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: AppRadius.mdBorder,
        border: Border.all(color: context.appColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: AppRadius.iconTileBorder,
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 8),
          Text(
            count.toString(),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: context.appColors.text,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(fontSize: 11.5, color: context.appColors.textMuted),
          ),
        ],
      ),
        ),
      ),
    );
  }
}

class _SpendingInsightTile extends StatelessWidget {
  const _SpendingInsightTile({required this.totalSpent});

  final double totalSpent;

  @override
  Widget build(BuildContext context) {
    final hasSpend = totalSpent > 0;
    final label = hasSpend
        ? '₱${totalSpent.toStringAsFixed(2)}'
        : 'No spend tracked yet';
    final sub = hasSpend
        ? 'Total across all tracked items'
        : 'Add a purchase price when creating an item';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: AppRadius.mdBorder,
        border: Border.all(color: context.appColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: context.appColors.primarySoft,
              borderRadius: AppRadius.iconTileBorder,
            ),
            child: Icon(
              Icons.payments_rounded,
              color: context.appColors.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: hasSpend
                        ? context.appColors.primaryDark
                        : context.appColors.textMuted,
                  ),
                ),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.appColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingItemRow extends StatelessWidget {
  const _UpcomingItemRow({required this.item, required this.onTap});

  final _PrototypeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = item.dashboardStatus;
    final urgencyColor = (status == 'Expired' || status == 'Due Soon')
        ? context.appColors.warn
        : context.appColors.blue;

    final days = item.daysAway;
    final subText = days < 0
        ? 'Expired ${days.abs()} days ago'
        : days == 0
        ? 'Due today'
        : days <= 7
        ? 'Expires in $days days'
        : 'Renewal in $days days';

    return InkWell(
      borderRadius: AppRadius.mdBorder,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: context.appColors.surface,
          borderRadius: AppRadius.mdBorder,
          border: Border.all(color: context.appColors.border),
        ),
        child: Row(
          children: [
            Hero(
              tag: 'item-icon-${item.id}',
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: context.appColors.categoryIconBg(item.category),
                  borderRadius: AppRadius.iconTileBorder,
                ),
                child: Icon(
                  item.categoryIcon,
                  color: context.appColors.categoryIconColor(item.category),
                  size: 20,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: context.appColors.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subText,
                    style: TextStyle(
                      fontSize: 12,
                      color: urgencyColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              _shortDate(item.date),
              style: TextStyle(
                fontSize: 11.5,
                color: context.appColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _shortDate(DateTime date) {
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
  return '${months[date.month - 1]} ${date.day}';
}

// ─────────────────────────────────────────────────────────────────────────────

class _CenterFabBar extends StatelessWidget {
  const _CenterFabBar({
    required this.tabIndex,
    required this.onHome,
    required this.onCalendar,
    required this.onAdd,
    required this.onAlerts,
    required this.onFamily,
  });

  final int tabIndex;
  final VoidCallback onHome;
  final VoidCallback onCalendar;
  final VoidCallback onAdd;
  final VoidCallback onAlerts;
  final VoidCallback onFamily;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 72,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        border: Border(top: BorderSide(color: context.appColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _BottomNavItem(
            icon: Icons.home_rounded,
            label: 'Home',
            selected: tabIndex == 0,
            onTap: onHome,
          ),
          _BottomNavItem(
            icon: Icons.calendar_month_rounded,
            label: 'Calendar',
            selected: tabIndex == 1,
            onTap: onCalendar,
          ),
          // Center FAB
          GestureDetector(
            onTap: onAdd,
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: context.appColors.primary,
                shape: BoxShape.circle,
                boxShadow: AppShadow.fab,
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
          _BottomNavItem(
            icon: Icons.notifications_rounded,
            label: 'Alerts',
            selected: tabIndex == 3,
            onTap: onAlerts,
          ),
          _BottomNavItem(
            icon: Icons.family_restroom_rounded,
            label: 'Family',
            selected: tabIndex == 4,
            onTap: onFamily,
          ),
        ],
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? context.appColors.primary : context.appColors.textMuted;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoHeader extends StatelessWidget {
  const _LogoHeader({this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Logo(variant: LogoVariant.wordmark, size: compact ? 32.0 : 38.0),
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

class _UploadOptionTile extends StatelessWidget {
  const _UploadOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: AppRadius.mdBorder,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.appColors.bg,
            borderRadius: AppRadius.mdBorder,
            border: Border.all(color: context.appColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: context.appColors.primarySoft,
                  borderRadius: AppRadius.iconTileBorder,
                ),
                child: Icon(icon, color: context.appColors.primary, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: context.appColors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.appColors.textMuted,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: context.appColors.primary),
            ],
          ),
        ),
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
            Hero(
              tag: 'item-icon-${item.id}',
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: item.categoryColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: AppIcon(
                  _protoIconName(item.category),
                  color: item.categoryColor,
                  size: 22,
                ),
              ),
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

// Maps a prototype category string to an AppIconName for the Hero tile.
AppIconName _protoIconName(String category) {
  final l = category.toLowerCase();
  if (l.contains('insurance') ||
      l.contains('document') ||
      l.contains('passport') ||
      l.contains('license') ||
      l.contains('warranty')) {
    return AppIconName.doc;
  }
  if (l.contains('medicine') || l.contains('medical') || l.contains('health')) {
    return AppIconName.pill;
  }
  if (l.contains('grocery') || l.contains('food')) {
    return AppIconName.cart;
  }
  if (l.contains('subscription') ||
      l.contains('digital') ||
      l.contains('membership')) {
    return AppIconName.pie;
  }
  if (l.contains('bill') || l.contains('payment')) {
    return AppIconName.doc;
  }
  return AppIconName.shield;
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
    this.price,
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
  final double? price;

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

  _PrototypeItem copyWith({String? status, DateTime? date, double? price}) {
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
      price: price ?? this.price,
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

const _monthNames = [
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

const _dayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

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
    price: item.price,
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
      'Purchase price',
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
      'Purchase price',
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
      'Purchase price',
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
      'Purchase price',
      'Maintenance date',
      'Warranty date',
      'Serial number optional',
      'Notes',
    ];
  }
  return [
    'Item name',
    'Important date',
    'Purchase price',
    'Reminder date',
    'Notes',
    'Attachment',
  ];
}

bool _isAmountField(String fieldLower) {
  return fieldLower.contains('price') ||
      fieldLower.contains('amount') ||
      fieldLower.contains('premium') ||
      fieldLower.contains('total');
}

double? _extractPriceFromText(String text) {
  final normalized = text.replaceAll(',', '');
  final labeledAmount = RegExp(
    r'(?:total|amount|premium|price|subtotal|paid)\s*[:\-]?\s*(?:₱|php|p)?\s*(\d+(?:\.\d{1,2})?)',
    caseSensitive: false,
  ).firstMatch(normalized);
  final labeledValue = labeledAmount == null
      ? null
      : double.tryParse(labeledAmount.group(1)!);
  if (labeledValue != null && labeledValue > 0) {
    return labeledValue;
  }

  final currencyAmount = RegExp(
    r'(?:₱|php|p)\s*(\d+(?:\.\d{1,2})?)',
    caseSensitive: false,
  ).firstMatch(normalized);
  final currencyValue = currencyAmount == null
      ? null
      : double.tryParse(currencyAmount.group(1)!);
  if (currencyValue != null && currencyValue > 0) {
    return currencyValue;
  }

  return null;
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

class _UpgradePromptSheet extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: AppRadius.pillBorder,
              ),
            ),
          ),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: AppRadius.iconTileBorder,
            ),
            child: Icon(Icons.lock_outline_rounded, color: colors.primary, size: 28),
          ),
          const SizedBox(height: 16),
          Text(
            'Unlock unlimited tracking',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: colors.text,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'You\'ve reached the ${PlanService.freeItemLimit}-item limit on the free plan. Upgrade to add unlimited items, advanced reminders, smart scan, and more family tools.',
            style: TextStyle(fontSize: 14, color: colors.textMuted, height: 1.5),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Premium upgrade coming soon!')),
              );
            },
            child: const Text('Upgrade'),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Maybe later', style: TextStyle(color: colors.textMuted)),
          ),
        ],
      ),
    );
  }
}

const _softShadow = [
  BoxShadow(color: Color(0x140F3D3E), blurRadius: 24, offset: Offset(0, 10)),
];
