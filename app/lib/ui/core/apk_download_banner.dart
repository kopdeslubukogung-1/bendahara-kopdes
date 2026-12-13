import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';

Future<void> openExternalUrl(BuildContext context, String url) async {
  final uri = Uri.parse(url);
  final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Gagal membuka tautan unduhan.')),
    );
  }
}

/// Displayed only on Flutter Web so cooperative members can download the Android APK.
class ApkDownloadCard extends StatelessWidget {
  const ApkDownloadCard({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();

    if (compact) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: OutlinedButton.icon(
          onPressed: () =>
              openExternalUrl(context, AppConfig.androidApkDownloadUrl),
          icon: const Icon(Icons.android, color: AppTheme.incomeGreen, size: 18),
          label: const Text('Unduh APK', style: TextStyle(fontSize: 12)),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.android, color: AppTheme.incomeGreen, size: 22),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Aplikasi Android Bendahara Kopdes',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Gunakan aplikasi Android untuk keamanan ekstra (Biometrik, Auto-Lock, & Draft Offline saat sinyal desa lemah).',
              style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.incomeGreen,
                    ),
                    onPressed: () => openExternalUrl(
                      context,
                      AppConfig.androidApkDownloadUrl,
                    ),
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Unduh APK Android'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => openExternalUrl(
                    context,
                    AppConfig.androidReleasesPageUrl,
                  ),
                  child: const Text('SHA-256'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
