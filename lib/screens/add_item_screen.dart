import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../models/category_template.dart';
import '../models/family_member.dart';
import '../models/stayon_item.dart';
import '../models/attachment.dart';
import '../repositories/attachment_repository.dart';
import '../repositories/category_repository.dart';
import '../repositories/family_repository.dart';
import '../repositories/item_repository.dart';
import '../theme/stayon_theme.dart';

class AddItemScreen extends StatefulWidget {
  const AddItemScreen({super.key});

  @override
  State<AddItemScreen> createState() => _AddItemScreenState();
}

class _AddItemScreenState extends State<AddItemScreen> {
  final _itemRepository = ItemRepository();
  final _categoryRepository = CategoryRepository();
  final _familyRepository = FamilyRepository();
  final _attachmentRepository = AttachmentRepository();
  final _formKey = GlobalKey<FormState>();
  final _itemNameController = TextEditingController();
  final _notesController = TextEditingController();
  final _suggestedNameController = TextEditingController();

  String? _selectedCategory;
  final Set<String> _selectedReminders = {};
  DateTime? _expiryDate;
  DateTime? _purchaseDate;
  DateTime? _warrantyEndDate;
  _AttachmentInfo? _attachment;
  _MockSuggestion? _suggestion;
  List<CategoryTemplate> _categories = CategoryTemplates.all;
  List<FamilyMember> _familyMembers = [];
  String? _selectedFamilyMemberId;
  bool _isExtracting = false;

  final ImagePicker _imagePicker = ImagePicker();

  CategoryTemplate get _selectedTemplate {
    return CategoryTemplates.forName(_safeSelectedCategory);
  }

  @override
  void initState() {
    super.initState();
    _loadFamilyMembers();
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _notesController.dispose();
    _suggestedNameController.dispose();
    super.dispose();
  }

  Future<void> _selectExpiryDate() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 10),
    );

    if (pickedDate == null) {
      return;
    }

    setState(() {
      _expiryDate = pickedDate;
    });
  }

  Future<DateTime?> _selectDate({
    required DateTime? initialDate,
    DateTime? firstDate,
    DateTime? lastDate,
  }) {
    final now = DateTime.now();
    return showDatePicker(
      context: context,
      initialDate: initialDate ?? now,
      firstDate: firstDate ?? DateTime(now.year - 5),
      lastDate: lastDate ?? DateTime(now.year + 10),
    );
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

  String _formatOptionalDate(DateTime? date) {
    if (date == null) {
      return 'Not found';
    }

    return _formatDate(date);
  }

  String? _optionalText(String value) {
    final trimmedValue = value.trim();
    return trimmedValue.isEmpty ? null : trimmedValue;
  }

  String get _safeSelectedCategory {
    final selectedCategory = _selectedCategory;
    final categoryExists = _categories.any(
      (template) => template.name == selectedCategory,
    );
    if (selectedCategory != null && categoryExists) {
      return selectedCategory;
    }

    return CategoryTemplates.defaultTemplate.name;
  }

  List<String> get _safeSelectedReminders {
    final options = _selectedTemplate.reminderOptions;
    final selectedReminders = _selectedReminders
        .where(options.contains)
        .toList();
    if (selectedReminders.isNotEmpty) {
      return selectedReminders;
    }

    return [options.first];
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

  Future<void> _saveItem() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid || _expiryDate == null) {
      if (_expiryDate == null) {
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

    final now = DateTime.now();
    final selectedReminders = _safeSelectedReminders;
    final assignedMember = _selectedFamilyMember;
    final item = StayOnItem(
      id: now.microsecondsSinceEpoch.toString(),
      name: _itemNameController.text.trim(),
      categoryId: _selectedTemplate.id,
      assignedPersonId: assignedMember?.id,
      type: _itemTypeForTemplate(_selectedTemplate),
      date: _expiryDate!,
      reminderOffsets: _offsetsForReminderLabels(selectedReminders),
      status: 'active',
      isRecurring: false,
      reminder: selectedReminders.first,
      reminders: selectedReminders,
      createdAt: now,
      updatedAt: now,
      dateLabel: _selectedTemplate.dateFieldLabel,
      assignedTo: assignedMember?.name,
      assignedToId: assignedMember?.id,
      assignedToName: assignedMember?.name,
      notes: _optionalText(_notesController.text),
      attachmentName: _attachment?.name,
      attachmentType: _attachment?.type,
      attachmentPath: _attachment?.path,
      purchaseDate: _purchaseDate,
      warrantyEndDate: _warrantyEndDate,
    );

    await _itemRepository.createItem(item);
    if (_attachment != null) {
      await _attachmentRepository.createAttachment(
        Attachment(
          id: '${item.id}-attachment-${now.microsecondsSinceEpoch}',
          itemId: item.id,
          fileName: _attachment!.name,
          fileUri: _attachment!.path ?? '',
          fileType: _fileTypeForAttachment(_attachment!),
          fileSize: null,
          createdAt: now,
        ),
      );
    }

    if (!mounted) {
      return;
    }
    Navigator.of(context).pop(item);
  }

  Future<void> _takePhoto() async {
    final photo = await _imagePicker.pickImage(source: ImageSource.camera);
    if (photo == null) {
      return;
    }

    setState(() {
      _attachment = _AttachmentInfo(
        name: photo.name,
        type: 'Photo',
        path: photo.path,
        isImage: true,
      );
      _suggestion = null;
    });
  }

  Future<void> _uploadPhoto() async {
    final photo = await _imagePicker.pickImage(source: ImageSource.gallery);
    if (photo == null) {
      return;
    }

    setState(() {
      _attachment = _AttachmentInfo(
        name: photo.name,
        type: 'Image',
        path: photo.path,
        isImage: true,
      );
      _suggestion = null;
    });
  }

  Future<void> _uploadFile() async {
    final result = await FilePicker.pickFiles();
    final file = result?.files.single;
    if (file == null) {
      return;
    }

    final isImage = _isImageFile(file.name);
    setState(() {
      _attachment = _AttachmentInfo(
        name: file.name,
        type: isImage
            ? 'Image'
            : file.extension == null
            ? 'File'
            : '${file.extension!.toUpperCase()} file',
        path: file.path,
        isImage: isImage,
      );
      _suggestion = null;
    });
  }

  Future<void> _showAttachmentOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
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
                    color: StayOnTheme.textMain.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 18),
                _AttachmentOptionTile(
                  icon: Icons.camera_alt_rounded,
                  title: 'Take a Photo',
                  subtitle: 'Use the camera for a receipt, label, or document.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _takePhoto();
                  },
                ),
                _AttachmentOptionTile(
                  icon: Icons.photo_library_rounded,
                  title: 'Upload Image',
                  subtitle: 'Choose a photo or screenshot from your library.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _uploadPhoto();
                  },
                ),
                _AttachmentOptionTile(
                  icon: Icons.upload_file_rounded,
                  title: 'Upload File',
                  subtitle: 'Attach a PDF or document from your device.',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _uploadFile();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _removeAttachment() {
    setState(() {
      _attachment = null;
      _suggestion = null;
    });
  }

  Future<void> _extractDetails() async {
    if (_attachment == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Add an attachment first.')));
      return;
    }

    setState(() {
      _isExtracting = true;
    });

    try {
      if (_canRunOnDeviceOcr(_attachment!)) {
        final rawText = await _recognizeText(_attachment!.path!);
        if (!mounted) {
          return;
        }

        final suggestion = _parseScannedText(rawText);
        setState(() {
          _suggestion = suggestion;
          _suggestedNameController.text = suggestion.itemName;
        });
        return;
      }

      final suggestion = _buildMockSuggestion();
      setState(() {
        _suggestion = suggestion;
        _suggestedNameController.text = suggestion.itemName;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      final suggestion = _buildMockSuggestion(
        confidence: 'Scan unavailable',
        rawText: 'On-device scanning could not read this image.',
      );
      setState(() {
        _suggestion = suggestion;
        _suggestedNameController.text = suggestion.itemName;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isExtracting = false;
        });
      }
    }
  }

  bool _canRunOnDeviceOcr(_AttachmentInfo attachment) {
    if (kIsWeb || !attachment.isImage || attachment.path == null) {
      return false;
    }

    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<String> _recognizeText(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    try {
      final recognizedText = await textRecognizer.processImage(inputImage);
      return recognizedText.text;
    } finally {
      await textRecognizer.close();
    }
  }

  _MockSuggestion _buildMockSuggestion({
    String confidence = 'Needs review',
    String? rawText,
  }) {
    final now = DateTime.now();
    final purchaseDate = DateTime(now.year, now.month, now.day);
    final warrantyEndDate = DateTime(now.year + 1, now.month, now.day);
    final suggestedName = _attachment!.name
        .replaceAll(RegExp(r'\.[^.]+$'), '')
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .trim();

    return _MockSuggestion(
      itemName: suggestedName.isEmpty ? 'Warranty document' : suggestedName,
      purchaseDate: purchaseDate,
      expiryDate: null,
      warrantyEndDate: warrantyEndDate,
      confidence: confidence,
      rawText: rawText ?? 'Mock fallback. No on-device OCR was run.',
    );
  }

  _MockSuggestion _parseScannedText(String rawText) {
    final lines = rawText
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();

    final purchaseDate = _findDateNearLabels(lines, const [
      'purchase',
      'purchased',
      'invoice',
      'receipt',
      'order date',
      'date',
    ]);
    final expiryDate = _findDateNearLabels(lines, const [
      'expiry',
      'expires',
      'expiration',
      'exp',
      'use by',
      'best before',
    ]);
    final warrantyEndDate = _findDateNearLabels(lines, const [
      'warranty',
      'warranty end',
      'valid until',
      'coverage until',
    ]);

    return _MockSuggestion(
      itemName: _findLikelyItemName(lines),
      purchaseDate: purchaseDate,
      expiryDate: expiryDate,
      warrantyEndDate: warrantyEndDate,
      confidence: 'Needs review',
      rawText: rawText.trim().isEmpty
          ? 'No readable text found in this image.'
          : rawText.trim(),
    );
  }

  DateTime? _findDateNearLabels(List<String> lines, List<String> labels) {
    for (var index = 0; index < lines.length; index += 1) {
      final lowerLine = lines[index].toLowerCase();
      final hasLabel = labels.any(lowerLine.contains);
      if (!hasLabel) {
        continue;
      }

      final sameLineDate = _firstDateInText(lines[index]);
      if (sameLineDate != null) {
        return sameLineDate;
      }

      if (index + 1 < lines.length) {
        final nextLineDate = _firstDateInText(lines[index + 1]);
        if (nextLineDate != null) {
          return nextLineDate;
        }
      }
    }

    return null;
  }

  DateTime? _firstDateInText(String text) {
    final numericDate = RegExp(
      r'\b(\d{1,4})[\/\-.](\d{1,2})[\/\-.](\d{2,4})\b',
    ).firstMatch(text);
    if (numericDate != null) {
      return _parseNumericDate(
        numericDate.group(1)!,
        numericDate.group(2)!,
        numericDate.group(3)!,
      );
    }

    final namedDate = RegExp(
      r'\b(jan(?:uary)?|feb(?:ruary)?|mar(?:ch)?|apr(?:il)?|may|jun(?:e)?|jul(?:y)?|aug(?:ust)?|sep(?:t(?:ember)?)?|oct(?:ober)?|nov(?:ember)?|dec(?:ember)?)\.?\s+(\d{1,2}),?\s+(\d{2,4})\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (namedDate != null) {
      final month = _monthNumber(namedDate.group(1)!);
      final day = int.tryParse(namedDate.group(2)!);
      final year = _normalizeYear(namedDate.group(3)!);
      return _safeDate(year, month, day);
    }

    return null;
  }

  DateTime? _parseNumericDate(String first, String second, String third) {
    final firstNumber = int.tryParse(first);
    final secondNumber = int.tryParse(second);
    final year = _normalizeYear(third);
    if (firstNumber == null || secondNumber == null || year == null) {
      return null;
    }

    if (first.length == 4) {
      return _safeDate(firstNumber, secondNumber, int.tryParse(third));
    }

    if (firstNumber > 12) {
      return _safeDate(year, secondNumber, firstNumber);
    }

    return _safeDate(year, firstNumber, secondNumber);
  }

  int? _normalizeYear(String value) {
    final year = int.tryParse(value);
    if (year == null) {
      return null;
    }

    if (value.length == 2) {
      return year >= 70 ? 1900 + year : 2000 + year;
    }

    return year;
  }

  int? _monthNumber(String value) {
    const monthMap = {
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'sept': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
    };

    final key = value.toLowerCase().replaceAll('.', '');
    return monthMap[key.length > 4 ? key.substring(0, 3) : key];
  }

  DateTime? _safeDate(int? year, int? month, int? day) {
    if (year == null || month == null || day == null) {
      return null;
    }

    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return null;
    }

    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }

    return date;
  }

  String _findLikelyItemName(List<String> lines) {
    const ignoredWords = [
      'receipt',
      'invoice',
      'total',
      'subtotal',
      'tax',
      'date',
      'payment',
      'cash',
      'visa',
      'mastercard',
      'warranty',
      'expiry',
      'thank you',
    ];

    for (final line in lines.take(8)) {
      final lowerLine = line.toLowerCase();
      final hasIgnoredWord = ignoredWords.any(lowerLine.contains);
      final hasDate = _firstDateInText(line) != null;
      final hasLetters = RegExp(r'[A-Za-z]').hasMatch(line);
      if (!hasIgnoredWord && !hasDate && hasLetters && line.length >= 3) {
        return line;
      }
    }

    return _attachment?.name
                .replaceAll(RegExp(r'\.[^.]+$'), '')
                .replaceAll(RegExp(r'[_-]+'), ' ')
                .trim()
                .isNotEmpty ==
            true
        ? _attachment!.name
              .replaceAll(RegExp(r'\.[^.]+$'), '')
              .replaceAll(RegExp(r'[_-]+'), ' ')
              .trim()
        : 'Scanned item';
  }

  bool _isImageFile(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    return const {
      'jpg',
      'jpeg',
      'png',
      'heic',
      'heif',
      'webp',
    }.contains(extension);
  }

  Future<void> _editSuggestedPurchaseDate() async {
    final suggestion = _suggestion;
    if (suggestion == null) {
      return;
    }

    final pickedDate = await _selectDate(initialDate: suggestion.purchaseDate);
    if (pickedDate == null) {
      return;
    }

    setState(() {
      _suggestion = suggestion.copyWith(purchaseDate: pickedDate);
    });
  }

  Future<void> _editSuggestedWarrantyEndDate() async {
    final suggestion = _suggestion;
    if (suggestion == null) {
      return;
    }

    final pickedDate = await _selectDate(
      initialDate: suggestion.warrantyEndDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
    );
    if (pickedDate == null) {
      return;
    }

    setState(() {
      _suggestion = suggestion.copyWith(warrantyEndDate: pickedDate);
    });
  }

  Future<void> _editSuggestedExpiryDate() async {
    final suggestion = _suggestion;
    if (suggestion == null) {
      return;
    }

    final pickedDate = await _selectDate(initialDate: suggestion.expiryDate);
    if (pickedDate == null) {
      return;
    }

    setState(() {
      _suggestion = suggestion.copyWith(expiryDate: pickedDate);
    });
  }

  void _applySuggestions() {
    final suggestion = _suggestion;
    if (suggestion == null) {
      return;
    }

    setState(() {
      final suggestedName = _suggestedNameController.text.trim();
      if (suggestedName.isNotEmpty) {
        _itemNameController.text = suggestedName;
      }
      _purchaseDate = suggestion.purchaseDate;
      _warrantyEndDate = suggestion.warrantyEndDate;
      _expiryDate =
          suggestion.expiryDate ?? suggestion.warrantyEndDate ?? _expiryDate;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Suggestions added to the form.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedTemplate = _selectedTemplate;
    final selectedCategory = _safeSelectedCategory;
    final selectedReminders = _safeSelectedReminders;

    return Scaffold(
      appBar: AppBar(title: const Text('Add Item')),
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
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Item Name',
                              hintText: 'e.g. Health insurance',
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
                            validator: (value) {
                              if (value == null) {
                                return 'Please choose a category.';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                          InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: _selectExpiryDate,
                            child: InputDecorator(
                              decoration: InputDecoration(
                                labelText: selectedTemplate.dateFieldLabel,
                                suffixIcon: const Icon(
                                  Icons.calendar_today_rounded,
                                ),
                              ),
                              child: Text(
                                _expiryDate == null
                                    ? 'Choose a date'
                                    : _formatDate(_expiryDate!),
                                style: Theme.of(context).textTheme.bodyLarge
                                    ?.copyWith(
                                      color: _expiryDate == null
                                          ? StayOnTheme.textMain.withValues(
                                              alpha: 0.58,
                                            )
                                          : StayOnTheme.textMain,
                                    ),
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
                            onChanged: (memberId) {
                              setState(() {
                                _selectedFamilyMemberId = memberId;
                              });
                            },
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _notesController,
                            minLines: 3,
                            maxLines: 5,
                            textInputAction: TextInputAction.newline,
                            decoration:
                                const InputDecoration(
                                  labelText: 'Notes',
                                  alignLabelWithHint: true,
                                ).copyWith(
                                  hintText: selectedTemplate.notesPlaceholder,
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
                          const SizedBox(height: 8),
                          Text(
                            'Please review scanned details before saving.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: StayOnTheme.primaryGreen,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 18),
                          ElevatedButton.icon(
                            onPressed: _showAttachmentOptions,
                            icon: const Icon(Icons.add_photo_alternate_rounded),
                            label: Text(
                              _attachment == null
                                  ? 'Add upload'
                                  : 'Replace upload',
                            ),
                          ),
                          if (_attachment != null) ...[
                            const SizedBox(height: 18),
                            _AttachmentPreviewCard(
                              attachment: _attachment!,
                              onRemove: _removeAttachment,
                            ),
                          ],
                          const SizedBox(height: 18),
                          OutlinedButton.icon(
                            onPressed: _isExtracting ? null : _extractDetails,
                            icon: const Icon(Icons.auto_awesome_rounded),
                            label: Text(
                              _isExtracting
                                  ? 'Scanning Image...'
                                  : 'Extract Details',
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: StayOnTheme.primaryGreen,
                              side: const BorderSide(
                                color: StayOnTheme.primaryGreen,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          ),
                          if (_suggestion != null) ...[
                            const SizedBox(height: 18),
                            _SuggestionCard(
                              suggestion: _suggestion!,
                              nameController: _suggestedNameController,
                              formattedPurchaseDate: _formatOptionalDate(
                                _suggestion!.purchaseDate,
                              ),
                              formattedExpiryDate: _formatOptionalDate(
                                _suggestion!.expiryDate,
                              ),
                              formattedWarrantyEndDate: _formatOptionalDate(
                                _suggestion!.warrantyEndDate,
                              ),
                              onEditPurchaseDate: _editSuggestedPurchaseDate,
                              onEditExpiryDate: _editSuggestedExpiryDate,
                              onEditWarrantyEndDate:
                                  _editSuggestedWarrantyEndDate,
                              onApply: _applySuggestions,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  ElevatedButton(
                    onPressed: _saveItem,
                    child: const Text('Save Item'),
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

class _AttachmentInfo {
  const _AttachmentInfo({
    required this.name,
    required this.type,
    required this.isImage,
    this.path,
  });

  final String name;
  final String type;
  final String? path;
  final bool isImage;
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

String _fileTypeForAttachment(_AttachmentInfo attachment) {
  if (attachment.isImage) {
    return 'image';
  }
  final extension = attachment.name.split('.').last.toLowerCase();
  if (extension == 'pdf') {
    return 'pdf';
  }
  if (const {'doc', 'docx', 'txt', 'rtf'}.contains(extension)) {
    return 'document';
  }
  return 'other';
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
    required this.onChanged,
  });

  final List<FamilyMember> familyMembers;
  final String? selectedMemberId;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final selectedValue =
        familyMembers.any((member) => member.id == selectedMemberId)
        ? selectedMemberId
        : null;

    return DropdownButtonFormField<String?>(
      initialValue: selectedValue,
      decoration: const InputDecoration(
        labelText: 'Assigned To',
        hintText: 'Who are you tracking this for?',
      ),
      borderRadius: BorderRadius.circular(18),
      icon: const Icon(Icons.keyboard_arrow_down_rounded),
      items: [
        const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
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
    );
  }
}

class _MockSuggestion {
  const _MockSuggestion({
    required this.itemName,
    required this.purchaseDate,
    required this.expiryDate,
    required this.warrantyEndDate,
    required this.confidence,
    required this.rawText,
  });

  final String itemName;
  final DateTime? purchaseDate;
  final DateTime? expiryDate;
  final DateTime? warrantyEndDate;
  final String confidence;
  final String rawText;

  _MockSuggestion copyWith({
    String? itemName,
    DateTime? purchaseDate,
    DateTime? expiryDate,
    DateTime? warrantyEndDate,
    String? confidence,
    String? rawText,
  }) {
    return _MockSuggestion(
      itemName: itemName ?? this.itemName,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      expiryDate: expiryDate ?? this.expiryDate,
      warrantyEndDate: warrantyEndDate ?? this.warrantyEndDate,
      confidence: confidence ?? this.confidence,
      rawText: rawText ?? this.rawText,
    );
  }
}

class _AttachmentOptionTile extends StatelessWidget {
  const _AttachmentOptionTile({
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
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: StayOnTheme.backgroundLight,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: StayOnTheme.textMain.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: StayOnTheme.primaryGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: StayOnTheme.primaryGreen),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: StayOnTheme.textMain.withValues(alpha: 0.62),
                        height: 1.3,
                      ),
                    ),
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
      ),
    );
  }
}

class _AttachmentPreviewCard extends StatelessWidget {
  const _AttachmentPreviewCard({
    required this.attachment,
    required this.onRemove,
  });

  final _AttachmentInfo attachment;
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.description_rounded,
              color: StayOnTheme.primaryGreen,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attachment.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  attachment.type,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: StayOnTheme.textMain.withValues(alpha: 0.68),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove attachment',
            icon: const Icon(Icons.close_rounded),
            color: StayOnTheme.textMain.withValues(alpha: 0.7),
          ),
        ],
      ),
    );
  }
}

class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({
    required this.suggestion,
    required this.nameController,
    required this.formattedPurchaseDate,
    required this.formattedExpiryDate,
    required this.formattedWarrantyEndDate,
    required this.onEditPurchaseDate,
    required this.onEditExpiryDate,
    required this.onEditWarrantyEndDate,
    required this.onApply,
  });

  final _MockSuggestion suggestion;
  final TextEditingController nameController;
  final String formattedPurchaseDate;
  final String formattedExpiryDate;
  final String formattedWarrantyEndDate;
  final VoidCallback onEditPurchaseDate;
  final VoidCallback onEditExpiryDate;
  final VoidCallback onEditWarrantyEndDate;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: StayOnTheme.primaryGreen.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: StayOnTheme.primaryGreen.withValues(alpha: 0.24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Suggested Details',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: StayOnTheme.accentYellow.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  suggestion.confidence,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: nameController,
            decoration: const InputDecoration(labelText: 'Suggested item name'),
          ),
          const SizedBox(height: 12),
          _SuggestionDateField(
            label: 'Suggested purchase date',
            value: formattedPurchaseDate,
            onTap: onEditPurchaseDate,
          ),
          const SizedBox(height: 12),
          _SuggestionDateField(
            label: 'Suggested expiry date',
            value: formattedExpiryDate,
            onTap: onEditExpiryDate,
          ),
          const SizedBox(height: 12),
          _SuggestionDateField(
            label: 'Suggested warranty end date',
            value: formattedWarrantyEndDate,
            onTap: onEditWarrantyEndDate,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scanned text',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  suggestion.rawText,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: StayOnTheme.textMain.withValues(alpha: 0.72),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: onApply,
            child: const Text('Apply Suggestions'),
          ),
        ],
      ),
    );
  }
}

class _SuggestionDateField extends StatelessWidget {
  const _SuggestionDateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.edit_calendar_rounded),
        ),
        child: Text(value, style: Theme.of(context).textTheme.bodyLarge),
      ),
    );
  }
}
