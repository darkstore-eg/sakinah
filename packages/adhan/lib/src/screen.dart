/// The adhan settings screen: one switch per prayer, plus an honest line
/// about what the operating system is currently allowing.
library;

import 'package:material_ui/material_ui.dart';
import 'package:sakina_design_system/sakina_design_system.dart';
import 'package:sakina_prayer_logic/prayer_logic.dart';

import 'controller.dart';
import 'preferences.dart';

class AdhanSettingsScreen extends StatelessWidget {
  const AdhanSettingsScreen({
    super.key,
    required this.controller,
    required this.city,
    required this.configKey,
  });

  final AdhanController controller;
  final City city;
  final String configKey;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          appBar: AppBar(title: const Text('تنبيه الأذان')),
          body: SafeArea(
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final preferences = controller.preferences;
                final result = controller.lastResult;
                return ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SakinaSpacing.page,
                    vertical: SakinaSpacing.md,
                  ),
                  children: [
                    SakinaCard(
                      child: Text(
                        'تنبيه محلي على الجهاز وقت كل صلاة في ${city.nameAr}. '
                        'المواقيت محسوبة على الجهاز، والتنبيه بيتعاد حسابه كل '
                        'ما تتغيّر المدينة أو طريقة الحساب أو اليوم.',
                        style: SakinaType.body,
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.md),
                    if (result != null && result.isBlockedByPermission)
                      _Notice(
                        icon: Icons.notifications_off_outlined,
                        text: 'الإشعارات مقفولة من إعدادات النظام، فمفيش تنبيه '
                            'هيوصل. اختياراتك محفوظة، ولما تسمح بالإشعارات من '
                            'إعدادات التطبيق في النظام التنبيه هيرجع يشتغل.',
                      ),
                    if (result != null && result.didWork && !result.exact)
                      _Notice(
                        icon: Icons.schedule_outlined,
                        text: 'النظام مش سامح بالمنبهات الدقيقة، فالتنبيه ممكن '
                            'يتأخر دقايق. تقدر تسمح بيه من إعدادات النظام.',
                      ),
                    SakinaCard(
                      padding: const EdgeInsets.symmetric(
                        vertical: SakinaSpacing.sm,
                      ),
                      child: Column(
                        children: [
                          for (final prayer in adhanPrayers)
                            SwitchListTile(
                              value: preferences.isEnabled(prayer),
                              onChanged: controller.busy
                                  ? null
                                  : (on) => controller.setPrayer(
                                        prayer,
                                        on,
                                        city: city,
                                        configKey: configKey,
                                      ),
                              title: Text(
                                prayerLabelAr(prayer),
                                style: SakinaType.body.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                preferences.isEnabled(prayer)
                                    ? 'التنبيه مفعّل'
                                    : 'مقفول',
                                style: SakinaType.caption.copyWith(
                                  color: SakinaColors.muted,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: SakinaSpacing.md),
                    Text(
                      'الصوت: نغمة إشعار النظام الافتراضية. مفيش ملف أذان '
                      'مضمَّن في التطبيق — مكانه محدد في الكود لما يتم اعتماد '
                      'ترخيص الصوت.',
                      style: SakinaType.caption
                          .copyWith(color: SakinaColors.muted),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: SakinaSpacing.md),
        child: SakinaCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: SakinaColors.gold),
              const SizedBox(width: SakinaSpacing.sm),
              Expanded(child: Text(text, style: SakinaType.caption)),
            ],
          ),
        ),
      );
}
