import 'package:flutter/material.dart';

import '../theme/stayon_theme.dart';

class CategoryTemplate {
  const CategoryTemplate({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.isDefault,
    this.dateFieldLabel = 'Important Date',
    this.helperText = 'Save any date your household wants to remember.',
    this.attachmentHelperText =
        'Attach a helpful photo, receipt, document, or note.',
    this.reminderOptions = const [
      '30 days before',
      '7 days before',
      '1 day before',
    ],
    this.notesPlaceholder =
        'e.g. Why this matters, who owns it, or what to do next',
  });

  final String id;
  final String name;
  final String icon;
  final String color;
  final bool isDefault;
  final String dateFieldLabel;
  final String helperText;
  final String attachmentHelperText;
  final List<String> reminderOptions;
  final String notesPlaceholder;

  IconData get iconData => _iconForName(icon);
  Color get colorValue => _colorFromHex(color);

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'color': color,
      'isDefault': isDefault ? 1 : 0,
    };
  }

  factory CategoryTemplate.fromMap(Map<String, Object?> map) {
    return CategoryTemplate(
      id: map['id'] as String,
      name: map['name'] as String,
      icon: map['icon'] as String,
      color: map['color'] as String,
      isDefault: (map['isDefault'] as int? ?? 0) == 1,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'icon': icon,
      'color': color,
      'isDefault': isDefault,
    };
  }

  factory CategoryTemplate.fromJson(Map<String, Object?> json) {
    return CategoryTemplate(
      id: json['id'] as String,
      name: json['name'] as String,
      icon: json['icon'] as String,
      color: json['color'] as String,
      isDefault: json['isDefault'] as bool? ?? false,
    );
  }

  static IconData _iconForName(String name) {
    switch (name) {
      case 'medicine':
        return Icons.medical_services_rounded;
      case 'grocery':
        return Icons.shopping_basket_rounded;
      case 'subscription':
        return Icons.credit_card_rounded;
      case 'document':
        return Icons.description_rounded;
      case 'insurance':
        return Icons.health_and_safety_rounded;
      case 'warranty':
        return Icons.shield_rounded;
      case 'bill':
        return Icons.receipt_long_rounded;
      case 'license':
        return Icons.badge_rounded;
      default:
        return Icons.folder_rounded;
    }
  }

  static Color _colorFromHex(String value) {
    final normalized = value.replaceFirst('#', '');
    final parsed = int.tryParse('FF$normalized', radix: 16);
    return parsed == null ? StayOnTheme.primaryGreen : Color(parsed);
  }
}

class CategoryTemplates {
  static const List<CategoryTemplate> all = [
    CategoryTemplate(
      id: 'medicine',
      name: 'Medicine',
      icon: 'medicine',
      color: '#FF8A7A',
      isDefault: true,
      dateFieldLabel: 'Expiry Date',
      helperText:
          'Track medicines, supplements, appointments, and health documents before they become stressful.',
      attachmentHelperText:
          'Attach a medicine label, prescription, receipt, or health document.',
      reminderOptions: ['30 days before', '7 days before', '1 day before'],
      notesPlaceholder:
          'e.g. Dosage, storage notes, pharmacy, or doctor instructions',
    ),
    CategoryTemplate(
      id: 'grocery',
      name: 'Grocery',
      icon: 'grocery',
      color: '#FFD166',
      isDefault: true,
      dateFieldLabel: 'Expiry Date',
      helperText:
          'Keep pantry, fridge, and household food dates easy to check.',
      attachmentHelperText:
          'Attach a receipt, product label, or food package photo.',
      reminderOptions: ['3 days before', '1 day before', 'On the day'],
      notesPlaceholder: 'e.g. Fridge shelf, batch size, or who it is for',
    ),
    CategoryTemplate(
      id: 'subscription',
      name: 'Subscription',
      icon: 'subscription',
      color: '#7CC6F2',
      isDefault: true,
      dateFieldLabel: 'Next Billing Date',
      helperText:
          'Remember renewals before another subscription quietly charges.',
      attachmentHelperText:
          'Attach a billing email screenshot, invoice, or receipt.',
      reminderOptions: ['7 days before', '3 days before', '1 day before'],
      notesPlaceholder: 'e.g. Plan, price, login owner, or cancellation note',
    ),
    CategoryTemplate(
      id: 'document',
      name: 'Document',
      icon: 'document',
      color: '#7CC6F2',
      isDefault: true,
      dateFieldLabel: 'Expiry Date',
      helperText:
          'Track important documents early enough for travel, school, and official forms.',
      attachmentHelperText: 'Attach a passport, ID, visa, or permit photo.',
      reminderOptions: [
        '6 months before',
        '3 months before',
        '1 month before',
        '7 days before',
      ],
      notesPlaceholder:
          'e.g. Passport number, country, appointment, or renewal steps',
    ),
    CategoryTemplate(
      id: 'insurance',
      name: 'Insurance',
      icon: 'insurance',
      color: '#6DBF7B',
      isDefault: true,
      dateFieldLabel: 'Renewal Date',
      helperText:
          'Stay ahead of policy renewals for your family, home, car, or health coverage.',
      attachmentHelperText:
          'Attach a policy document, renewal letter, or receipt.',
      reminderOptions: [
        '60 days before',
        '30 days before',
        '7 days before',
        '1 day before',
      ],
      notesPlaceholder:
          'e.g. Policy number, provider, premium, or contact person',
    ),
    CategoryTemplate(
      id: 'warranty',
      name: 'Warranty',
      icon: 'warranty',
      color: '#FFD166',
      isDefault: true,
      dateFieldLabel: 'Warranty End Date',
      helperText:
          'Keep warranty and purchase details close before coverage ends.',
      attachmentHelperText:
          'Attach a receipt, warranty card, product box, or invoice.',
      reminderOptions: ['30 days before', '7 days before', '1 day before'],
      notesPlaceholder: 'e.g. Store, serial number, model, or return window',
    ),
    CategoryTemplate(
      id: 'bill',
      name: 'Bill',
      icon: 'bill',
      color: '#FFD166',
      isDefault: true,
      dateFieldLabel: 'Due Date',
      helperText:
          'Track household bills and shared responsibilities without the last-minute rush.',
      attachmentHelperText:
          'Attach a bill, statement, invoice, or meter reading.',
      reminderOptions: [
        '7 days before',
        '3 days before',
        '1 day before',
        'On the day',
      ],
      notesPlaceholder:
          'e.g. Amount, account number, payment method, or household owner',
    ),
    CategoryTemplate(
      id: 'license',
      name: 'License',
      icon: 'license',
      color: '#7CC6F2',
      isDefault: true,
      dateFieldLabel: 'Renewal Date',
      helperText:
          'Stay ahead of vehicle, registration, license, and legal renewal dates.',
      attachmentHelperText:
          'Attach a registration paper, license, reminder notice, or receipt.',
      reminderOptions: ['30 days before', '7 days before', '1 day before'],
      notesPlaceholder:
          'e.g. Plate number, agency, inspection note, or renewal link',
    ),
    CategoryTemplate(
      id: 'custom',
      name: 'Custom',
      icon: 'custom',
      color: '#8A8F98',
      isDefault: true,
    ),
  ];

  static CategoryTemplate defaultTemplate = all.last;

  static CategoryTemplate forName(String? category) {
    final normalizedCategory = _normalize(category);
    for (final template in all) {
      if (_normalize(template.name) == normalizedCategory ||
          _normalize(template.id) == normalizedCategory) {
        return template;
      }
    }

    switch (normalizedCategory) {
      case 'medical':
      case 'medicine / health':
        return all[0];
      case 'groceries / food':
      case 'food / grocery':
      case 'grocery':
        return all[1];
      case 'subscriptions':
        return all[2];
      case 'passport / id':
      case 'documents':
      case 'school / work documents':
        return all[3];
      case 'warranty / purchases':
        return all[5];
      case 'bills / household':
        return all[6];
      case 'vehicle / legal renewal':
        return all[7];
      default:
        return all.last;
    }
  }

  static String _normalize(String? value) {
    return (value ?? '').trim().toLowerCase();
  }
}
