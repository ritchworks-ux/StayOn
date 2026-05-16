import 'package:shared_preferences/shared_preferences.dart';

class PlanService {
  PlanService._();
  static final instance = PlanService._();

  static const _premiumKey = 'is_premium';
  static const int freeItemLimit = 15;

  bool _isPremium = false;
  bool get isPremium => _isPremium;

  Future<void> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    _isPremium = prefs.getBool(_premiumKey) ?? false;
  }

  Future<void> setPremium(bool value) async {
    _isPremium = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_premiumKey, value);
  }

  bool canAddItem(int currentActiveCount) =>
      _isPremium || currentActiveCount < freeItemLimit;

  int get maxItems => _isPremium ? -1 : freeItemLimit;
}
