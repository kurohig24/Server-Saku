import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'webview_screen.dart';

class WebAppsScreen extends StatefulWidget {
  const WebAppsScreen({super.key});

  @override
  State<WebAppsScreen> createState() => _WebAppsScreenState();
}

class _WebAppsScreenState extends State<WebAppsScreen> {
  @override
  Widget build(BuildContext context) {
    final apps = context.watch<AppState>().webApps;
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
        children: [
          Text('Web Apps', style: context.theme.textTheme.displaySmall),
          const SizedBox(height: 6),
          Text(
            'Buka panel web server di dalam aplikasi. Aplikasi dengan port '
            'lokal dibuka lewat tunnel SSH.',
            style: context.theme.textTheme.bodyMedium
                ?.copyWith(color: context.textSoft),
          ),
          const SizedBox(height: 22),
          for (final app in apps)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SoftCard(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => WebViewScreen(app: app),
                  ),
                ),
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor:
                          colorFor(app.iconKey).withValues(alpha: 0.16),
                      child: Icon(iconFor(app.iconKey),
                          color: colorFor(app.iconKey), size: 24),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(app.name,
                              style: context.theme.textTheme.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            app.description,
                            style: context.theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            app.isTunneled
                                ? 'Tunnel • ${app.remoteHost}:${app.remotePort}'
                                : app.url,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.theme.textTheme.bodySmall?.copyWith(
                              color: Palette.tangerineDeep,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_forward_ios_rounded, size: 18),
                  ],
                ),
              ),
            ),
          if (apps.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: Text('Belum ada web app. Tambahkan di Pengaturan.')),
            ),
        ],
      ),
    );
  }
}
