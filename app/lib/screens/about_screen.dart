import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_version.dart';

import '../core/glass.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  bool _qrisExists = false;
  String _version = AppVersion.version;
  String _buildNumber = AppVersion.buildNumber;

  @override
  void initState() {
    super.initState();
    _checkQris();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    await AppVersion.load();
    if (!mounted) return;
    setState(() {
      _version = AppVersion.version;
      _buildNumber = AppVersion.buildNumber;
    });
  }

  Future<void> _checkQris() async {
    try {
      await rootBundle.load('assets/images/qris.png');
      if (!mounted) return;
      setState(() => _qrisExists = true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _qrisExists = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(title: Text(L10n.t('about.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
        children: [
          SoftCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Image.asset('assets/icon/cat.png', width: 64, height: 64),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'ServerSaku',
                        style: context.theme.textTheme.displaySmall?.copyWith(
                          color: context.text,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Kelola VPS dari saku — monitoring, layanan, file, terminal, '
                  'dan asisten AI dalam satu aplikasi.',
                  style: TextStyle(
                    color: context.textSoft,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SoftCard(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Icon(
                  Icons.engineering_rounded,
                  color: context.isDark ? Palette.lavender : Glass.blue,
                  size: 32,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dibuat oleh',
                        style: TextStyle(
                          color: context.textSoft,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        'Sahrul Adami',
                        style: context.theme.textTheme.titleLarge?.copyWith(
                          color: context.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Dukung pengembangan',
            style: context.theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Scan QRIS berikut untuk memberi dukungan. Terima kasih!',
            style: context.theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Glass.ink, width: 1.4),
            ),
            child: _qrisExists
                ? AspectRatio(
                    aspectRatio: 1200 / 1700,
                    child: Image.asset(
                      'assets/images/qris.png',
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (context, _, _) => _qrisFallback(context),
                    ),
                  )
                : _qrisFallback(context),
          ),
          const SizedBox(height: 24),
          SoftCard(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text:
                          'ServerSaku v${_version.isEmpty ? '…' : _version}'
                          '${_buildNumber.isNotEmpty ? '+$_buildNumber' : ''}'
                          ' • Made with ',
                    ),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(
                        Icons.local_cafe_rounded,
                        size: 16,
                        color: context.text,
                      ),
                    ),
                    const TextSpan(text: ' di Indonesia'),
                  ],
                ),
                style: context.theme.textTheme.bodyLarge?.copyWith(
                  color: context.text,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _qrisFallback(BuildContext context) {
    return Column(
      children: [
        const Icon(Icons.qr_code_rounded, size: 72, color: Glass.ink),
        const SizedBox(height: 12),
        const Text(
          'QRIS RADAR KOPI',
          style: TextStyle(
            color: Palette.ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text('NMID: ID1026642652113', style: context.theme.textTheme.bodySmall),
        const SizedBox(height: 14),
        Text(
          'Letakkan file QRIS di assets/images/qris.png lalu build ulang '
          'untuk menampilkan gambar aslinya.',
          textAlign: TextAlign.center,
          style: context.theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}
