import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/family_member.dart';

class FamilyStorageService {
  FamilyStorageService._();

  static const String storageKey = 'stayon_family_members';

  static Future<List<FamilyMember>> loadFamilyMembers() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final savedMembers = preferences.getString(storageKey);
      if (savedMembers == null || savedMembers.isEmpty) {
        final members = defaultFamilyMembers();
        await saveFamilyMembers(members);
        return members;
      }

      final decodedMembers = jsonDecode(savedMembers) as List<dynamic>;
      final members = decodedMembers
          .map(
            (member) => FamilyMember.fromJson(member as Map<String, dynamic>),
          )
          .toList();

      if (members.isEmpty) {
        final defaults = defaultFamilyMembers();
        await saveFamilyMembers(defaults);
        return defaults;
      }

      return members;
    } catch (error) {
      debugPrint(
        'StayOn: Could not load family members. Using defaults. $error',
      );
      final defaults = defaultFamilyMembers();
      await saveFamilyMembers(defaults);
      return defaults;
    }
  }

  static Future<void> saveFamilyMembers(List<FamilyMember> members) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        storageKey,
        jsonEncode(members.map((member) => member.toJson()).toList()),
      );
    } catch (error) {
      debugPrint('StayOn: Could not save family members. $error');
    }
  }

  static List<FamilyMember> defaultFamilyMembers() {
    final now = DateTime.now();
    return [
      FamilyMember(
        id: 'me',
        name: 'Me',
        relationship: 'Me',
        avatarEmoji: '🙂',
        colorHex: '#6DBF7B',
        createdAt: now,
        updatedAt: now,
      ),
      FamilyMember(
        id: 'mom',
        name: 'Mom',
        relationship: 'Parent',
        avatarEmoji: '👩',
        colorHex: '#FFD166',
        createdAt: now,
        updatedAt: now,
      ),
      FamilyMember(
        id: 'dad',
        name: 'Dad',
        relationship: 'Parent',
        avatarEmoji: '👨',
        colorHex: '#7CC5F2',
        createdAt: now,
        updatedAt: now,
      ),
      FamilyMember(
        id: 'child',
        name: 'Child',
        relationship: 'Child',
        avatarEmoji: '🧒',
        colorHex: '#FF8A7A',
        createdAt: now,
        updatedAt: now,
      ),
      FamilyMember(
        id: 'spouse',
        name: 'Spouse',
        relationship: 'Spouse',
        avatarEmoji: '🏠',
        colorHex: '#8EC6A5',
        createdAt: now,
        updatedAt: now,
      ),
    ];
  }
}
