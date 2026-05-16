import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../theme/app_colors_ext.dart';
import '../theme/tokens.dart';
import '../widgets/logo.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  final _nameController = TextEditingController();
  int _page = 0;

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _advance() async {
    if (_page == 0) {
      final name = _nameController.text.trim();
      if (name.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_first_name', name);
      }
      _pageController.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeInOut,
      );
    } else if (_page == 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeInOut,
      );
    } else {
      await _requestNotificationsAndFinish();
    }
  }

  Future<void> _skip() async {
    await _finish();
  }

  Future<void> _requestNotificationsAndFinish() async {
    await NotificationService.requestReminderPermissions();
    await _finish();
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('seen_onboarding_v1', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Stack(
          children: [
            PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                _WelcomePage(nameController: _nameController),
                const _PromisePage(),
                const _PermissionsPage(),
              ],
            ),
            // Skip — top right
            Positioned(
              top: 8,
              right: 20,
              child: TextButton(
                onPressed: _skip,
                child: Text(
                  'Skip',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Page dots
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(3, (i) {
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _page == i ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _page == i ? colors.primary : colors.primarySoft,
                      borderRadius: AppRadius.pillBorder,
                    ),
                  );
                }),
              ),
              const SizedBox(height: 16),
              // CTA button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: _advance,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.primary,
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(_ctaLabel),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _ctaLabel => switch (_page) {
        0 => 'Get started',
        1 => 'Continue',
        _ => 'Enable notifications',
      };
}

// ── Page 1: Welcome ───────────────────────────────────────────────────────────

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({required this.nameController});

  final TextEditingController nameController;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mark
          Logo(variant: LogoVariant.mark, size: 72),
          const SizedBox(height: 24),
          // Headline
          Text(
            'Never miss\nwhat matters.',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: colors.primaryDark,
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Track expiry dates, renewals, documents and reminders — all in one place.',
            style: TextStyle(
              fontSize: 15,
              color: colors.textMuted,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 36),
          // Name input
          Text(
            "What's your first name?",
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colors.textMuted,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: nameController,
            autofocus: false,
            textCapitalization: TextCapitalization.words,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: colors.text,
            ),
            decoration: InputDecoration(
              hintText: 'e.g. Rohan',
              hintStyle: TextStyle(color: colors.textMuted),
              filled: true,
              fillColor: colors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: AppRadius.mdBorder,
                borderSide: BorderSide(color: colors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppRadius.mdBorder,
                borderSide: BorderSide(color: colors.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppRadius.mdBorder,
                borderSide: BorderSide(color: colors.primary, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Optional — you can skip this.',
            style: TextStyle(fontSize: 12, color: colors.textMuted),
          ),
        ],
      ),
    );
  }
}

// ── Page 2: Privacy Promise ───────────────────────────────────────────────────

class _PromisePage extends StatelessWidget {
  const _PromisePage();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final promises = [
      (
        icon: Icons.phonelink_lock_rounded,
        title: 'All on-device.',
        body: 'Your photos and documents are read on your phone. Nothing is sent to a server.',
      ),
      (
        icon: Icons.cloud_off_rounded,
        title: 'No cloud sync.',
        body: 'All data lives locally in SQLite. Backup & Restore exports to a location you choose.',
      ),
      (
        icon: Icons.analytics_outlined,
        title: 'No analytics SDK.',
        body: "We don't track usage. Your habits are yours.",
      ),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: AppRadius.iconTileBorder,
            ),
            child: Icon(Icons.shield_rounded, color: colors.primary, size: 32),
          ),
          const SizedBox(height: 24),
          Text(
            'Private\nby design.',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: colors.primaryDark,
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'StayOn was built with one rule: your data stays with you.',
            style: TextStyle(fontSize: 15, color: colors.textMuted, height: 1.5),
          ),
          const SizedBox(height: 32),
          ...promises.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.primarySoft,
                      borderRadius: AppRadius.iconTileBorder,
                    ),
                    child: Icon(p.icon, color: colors.primary, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          p.body,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textMuted,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Page 3: Notifications Permission ─────────────────────────────────────────

class _PermissionsPage extends StatelessWidget {
  const _PermissionsPage();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    const perks = [
      '7 days before expiry',
      'On the day it expires',
      'Custom reminders you set',
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 56, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colors.primarySoft,
              borderRadius: AppRadius.iconTileBorder,
            ),
            child: Icon(
              Icons.notifications_active_rounded,
              color: colors.primary,
              size: 32,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            "Get reminded\nbefore it's too late.",
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: colors.primaryDark,
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'StayOn will notify you so nothing slips past you.',
            style: TextStyle(fontSize: 15, color: colors.textMuted, height: 1.5),
          ),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: AppRadius.mdBorder,
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: perks.map((perk) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: colors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        perk,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: colors.text,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            "You'll see a system prompt next. Tap Allow to stay ahead.",
            style: TextStyle(fontSize: 13, color: colors.textMuted, height: 1.5),
          ),
        ],
      ),
    );
  }
}
