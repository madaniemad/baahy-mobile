import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart' show SharePlus, ShareParams;
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/app_config_provider.dart';
import '../../../core/utils/l10n.dart';
import '../../../shared/theme/app_theme.dart';

class QrProfileScreen extends ConsumerStatefulWidget {
  const QrProfileScreen({super.key});

  @override
  ConsumerState<QrProfileScreen> createState() => _QrProfileScreenState();
}

class _QrProfileScreenState extends ConsumerState<QrProfileScreen> {
  Future<void> _share(String username, int reward) async {
    final tr = context.tr;
    final unit = context.s.lydUnit;
    final link = _link(username, reward);
    // No welcome gift (0): the line promising it is left out, never «0 د.ل».
    final text = reward > 0
        ? tr('أضفني على تطبيق باهي 👋\nستحصل على $reward د.ل عند إتمام أول طلب 🎁\n$link',
            "Add me on the Baahy app 👋\nYou'll get $reward $unit when you complete your first order 🎁\n$link")
        : tr('أضفني على تطبيق باهي 👋\n$link', 'Add me on the Baahy app 👋\n$link');
    try {
      await SharePlus.instance.share(ShareParams(text: text));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('تم نسخ الرابط', 'Link copied'), style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']))),
        );
      }
    }
  }

  static String _link(String username, int reward) =>
      'https://baahy.com/u/$username${reward > 0 ? '?reward=$reward' : ''}';

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final username = user?.username ?? '';
    // What the friend gets is the welcome gift (after her first order is delivered), not the inviter's reward.
    final reward = ref.watch(appConfigProvider).welcomeBonusAmount.round();

    return Scaffold(
      backgroundColor: context.col.bg,
      appBar: AppBar(
        backgroundColor: context.col.surface,
        elevation: 0,
        title: Text(context.tr('كود QR الخاص بي', 'My QR Code'),
          style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontWeight: FontWeight.w800)),
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: context.col.ink0),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (username.isEmpty) ...[
                Icon(Icons.qr_code_outlined, size: 80, color: context.col.ink3),
                const SizedBox(height: 16),
                Text(
                  context.tr('أنت بحاجة إلى اسم مستخدم أولاً', 'You need a username first'),
                  style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], color: context.col.ink2, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => context.push('/username-setup'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary, foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  ),
                  child: Text(context.tr('اختر اسم مستخدم', 'Set Username'),
                    style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontWeight: FontWeight.w700)),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.col.border),
                    boxShadow: AppShadows.shadowLifted,
                  ),
                  child: QrImageView(
                    data: _link(username, reward),
                    version: QrVersions.auto,
                    size: 220,
                  ),
                ),
                const SizedBox(height: 24),
                Text('@$username',
                  style: TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontSize: 18, fontWeight: FontWeight.w800, color: context.col.ink0)),
                const SizedBox(height: 8),
                Text(
                  context.tr('اسمح لأصدقائك بمسح هذا الكود لإضافتك', 'Let friends scan this to add you'),
                  style: TextStyle(fontSize: 13, color: context.col.ink3, fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal']),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  icon: const Icon(Icons.share_outlined),
                  label: Text(context.tr('مشاركة', 'Share'),
                    style: const TextStyle(fontFamily: 'Manrope', fontFamilyFallback: ['Tajawal'], fontWeight: FontWeight.w700)),
                  onPressed: () => _share(username, reward),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
