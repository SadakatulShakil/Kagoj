import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../../../core/localization/app_translations.dart';
import '../../../../core/responsive/responsive_layout.dart';
import '../../../../core/security/app_lock_service.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/theme/app_theme_colors.dart';
import '../../../../core/utils/bangla_number.dart';
import '../../../../routes/app_routes.dart';
import '../../domen/controllers/settings_controller.dart';
import '../widgets/data_sheets.dart';
import '../widgets/settings_tiles.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<SettingsController>();
    return Scaffold(
      appBar: AppBar(title: Text('settings.title'.tr)),
      body: MaxWidthBox(
        child: ListView(
          key: const Key('settings_list'),
          padding: EdgeInsets.only(bottom: 32.h),
          children: [
            const SettingsSection(titleKey: 'settings.appearance'),
            _Language(c: c),
            _Theme(c: c),
            const SettingsSection(titleKey: 'settings.security'),
            _Security(c: c),
            // Obx only with the service there (it must read an observable).
            if (c.premium != null)
              Obx(
                () => c.showPremium
                    ? Column(
                        children: [
                          const SettingsSection(titleKey: 'settings.premium'),
                          _Premium(c: c),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            const SettingsSection(titleKey: 'settings.notifications'),
            Obx(() {
              final on = c.notificationsOn.value;
              return ListTile(
                key: const Key('settings_notifications'),
                leading: Icon(
                  on == false
                      ? Icons.notifications_off_outlined
                      : Icons.notifications_active_outlined,
                ),
                title: Text('settings.notifications_reminders'.tr),
                subtitle: on == null
                    ? null
                    : Text(
                        (on ? 'settings.notif_on' : 'settings.notif_off').tr,
                        style: on
                            ? null
                            : AppFonts.style(
                                fontSize: 12.sp,
                                color: AppColors.warning,
                              ),
                      ),
                trailing: on == false ? const Icon(Icons.open_in_new) : null,
                onTap: on == false ? c.openNotificationSettings : null,
              );
            }),
            const SettingsSection(titleKey: 'settings.ai'),
            Obx(
              () => SwitchListTile(
                key: const Key('settings_ask_consent'),
                secondary: const Icon(Icons.question_answer_outlined),
                title: Text('settings.ask_consent'.tr),
                subtitle: Text('settings.ask_consent_sub'.tr),
                value: c.askAiConsent.value,
                onChanged: c.setAskAiConsent,
              ),
            ),
            const SettingsSection(titleKey: 'settings.data'),
            ListTile(
              key: const Key('settings_export'),
              leading: const Icon(Icons.archive_outlined),
              title: Text('settings.export'.tr),
              subtitle: Text('settings.export_sub'.tr),
              onTap: () => showExportSheet(c),
            ),
            ListTile(
              key: const Key('settings_delete'),
              leading: const Icon(
                Icons.delete_forever_outlined,
                color: AppColors.danger,
              ),
              title: Text(
                'settings.delete_all'.tr,
                style: const TextStyle(color: AppColors.danger),
              ),
              subtitle: Text('settings.delete_all_sub'.tr),
              onTap: () => showDeleteAllSheet(c),
            ),
            const SettingsSection(titleKey: 'settings.about'),
            ListTile(
              key: const Key('settings_privacy'),
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text('settings.privacy'.tr),
              onTap: () => Get.toNamed<void>(AppRoutes.privacy),
            ),
            ListTile(
              key: const Key('settings_licenses'),
              leading: const Icon(Icons.description_outlined),
              title: Text('settings.licenses'.tr),
              onTap: () => showLicensePage(
                context: context,
                applicationName: 'app.name'.tr,
                applicationVersion: c.appVersion.value,
              ),
            ),
            Obx(
              () => ListTile(
                key: const Key('settings_version'),
                leading: const Icon(Icons.info_outline),
                title: Text('settings.version'.tr),
                subtitle: Text(
                  c.appVersion.value.isEmpty
                      ? '—'
                      : BanglaNumber.localizeDigits(c.appVersion.value),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Language extends StatelessWidget {
  const _Language({required this.c});

  final SettingsController c;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => SettingsChoiceTile<String>(
        key: const Key('settings_language'),
        icon: Icons.translate_rounded,
        titleKey: 'settings.language',
        value: c.locale.language.value,
        options: const {
          AppTranslations.bn: 'বাংলা',
          AppTranslations.en: 'English',
        },
        translateLabels: false,
        onChanged: c.setLanguage,
      ),
    );
  }
}

class _Theme extends StatelessWidget {
  const _Theme({required this.c});

  final SettingsController c;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => SettingsChoiceTile<ThemeMode>(
        key: const Key('settings_theme'),
        icon: Icons.palette_outlined,
        titleKey: 'settings.theme',
        value: c.theme.themeMode.value,
        options: const {
          ThemeMode.system: 'settings.theme_system',
          ThemeMode.light: 'settings.theme_light',
          ThemeMode.dark: 'settings.theme_dark',
        },
        onChanged: c.setTheme,
      ),
    );
  }
}

class _Security extends StatelessWidget {
  const _Security({required this.c});

  final SettingsController c;

  String _delayLabel(int s) => switch (s) {
    0 => 'settings.lock_now'.tr,
    < 60 => 'settings.lock_seconds'.trParams({
      'n': BanglaNumber.localizeDigits('$s'),
    }),
    _ => 'settings.lock_minutes'.trParams({
      'n': BanglaNumber.localizeDigits('${s ~/ 60}'),
    }),
  };

  @override
  Widget build(BuildContext context) {
    final lock = c.lock;
    return Obx(() {
      final on = lock.enabled.value;
      return Column(
        children: [
          SwitchListTile(
            key: const Key('settings_lock'),
            secondary: const Icon(Icons.lock_outline_rounded),
            title: Text('settings.lock'.tr),
            subtitle: Text('settings.lock_sub'.tr),
            value: on,
            onChanged: (v) => v ? c.setUpLock() : c.disableLock(),
          ),
          if (on) ...[
            ListTile(
              key: const Key('settings_change_pin'),
              leading: const Icon(Icons.pin_outlined),
              title: Text('settings.change_pin'.tr),
              onTap: c.setUpLock,
            ),
            if (lock.biometricAvailable.value)
              SwitchListTile(
                key: const Key('settings_biometric'),
                secondary: const Icon(Icons.fingerprint_rounded),
                title: Text('settings.biometric'.tr),
                value: lock.biometricEnabled.value,
                onChanged: c.setBiometric,
              ),
            SettingsChoiceTile<int>(
              key: const Key('settings_lock_delay'),
              icon: Icons.timer_outlined,
              titleKey: 'settings.lock_after',
              value: lock.delaySeconds.value,
              options: {
                for (final s in AppLockService.delayChoices) s: _delayLabel(s),
              },
              translateLabels: false,
              onChanged: c.setLockDelay,
            ),
          ],
        ],
      );
    });
  }
}

class _Premium extends StatelessWidget {
  const _Premium({required this.c});

  final SettingsController c;

  @override
  Widget build(BuildContext context) {
    final s = c.premium!;
    return Obx(() {
      final premium = s.isPremium.value;
      final until = s.premiumUntil.value;
      return ListTile(
        key: const Key('settings_premium'),
        leading: const Icon(
          Icons.workspace_premium_rounded,
          color: AppColors.accent,
        ),
        title: Text(
          (premium ? 'settings.premium_active' : 'settings.premium_free').tr,
        ),
        subtitle: premium && until != null
            ? Text(
                'premium.active_until'.trParams({
                  'date': BanglaNumber.date(until),
                }),
              )
            : Text('settings.premium_sub'.tr),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Get.toNamed<void>(AppRoutes.premium),
      );
    });
  }
}
