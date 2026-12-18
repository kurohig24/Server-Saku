import 'package:flutter/material.dart';

import '../core/confirm.dart';
import '../core/format.dart';
import '../core/l10n.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/dns_models.dart';
import '../services/dns_check_service.dart';

String _formatDate(DateTime? value) {
  if (value == null) return '—';
  final local = value.toLocal();
  const monthsId = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  const monthsEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final months = L10n.current == AppLanguage.en ? monthsEn : monthsId;
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}

String _expiryRelative(int? days) {
  if (days == null) return L10n.t('dns.unknown');
  if (days == 0) return L10n.t('dns.expiredToday');
  if (days < 0) return L10n.t('dns.expiredDays', {'days': '${-days}'});
  return L10n.t('dns.daysLeft', {'days': '$days'});
}

class DomainDnsScreen extends StatefulWidget {
  const DomainDnsScreen({super.key});

  @override
  State<DomainDnsScreen> createState() => _DomainDnsScreenState();
}

class _DomainDnsScreenState extends State<DomainDnsScreen> {
  final _controller = TextEditingController();
  final _service = DnsCheckService();
  DnsCheckReport? _report;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (_loading) return;
    final input = _controller.text.trim();
    final domain = DnsCheckService.normalizeDomain(input);
    if (domain == null) {
      snack(context, L10n.t('dns.invalid'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final report = await _service.check(domain);
      if (!mounted) return;
      setState(() {
        _report = report;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = errText(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      appBar: AppBar(title: Text(L10n.t('dns.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          PageHeader(
            eyebrow: L10n.t('dns.noSsh'),
            title: L10n.t('dns.title'),
            subtitle: L10n.t('dns.subtitle'),
            icon: Icons.travel_explore_rounded,
            accent: Palette.sky,
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _check(),
                  decoration: InputDecoration(
                    labelText: L10n.t('dns.domain'),
                    hintText: L10n.t('dns.hint'),
                    prefixIcon: const Icon(Icons.language_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _loading ? null : _check,
                    icon: _loading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.search_rounded),
                    label: Text(
                      _loading ? L10n.t('dns.checking') : L10n.t('dns.check'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            SoftCard(
              padding: const EdgeInsets.all(14),
              color: Palette.rose.withValues(alpha: 0.12),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, color: Palette.rose),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _error!,
                      style: context.theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_report != null) ...[
            const SizedBox(height: 18),
            _RecordsSection(report: _report!),
            const SizedBox(height: 18),
            _PropagationSection(report: _report!),
            const SizedBox(height: 18),
            _ExpirySection(report: _report!),
            const SizedBox(height: 18),
            _EmailAuthSection(email: _report!.email),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _RecordTypeRow extends StatelessWidget {
  const _RecordTypeRow({
    required this.type,
    required this.values,
    required this.color,
  });

  final String type;
  final List<String> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 54,
            child: _Pill(label: type, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: values.isEmpty
                ? Text(
                    L10n.t('dns.empty'),
                    style: context.theme.textTheme.bodySmall,
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final value in values)
                        SelectableText(
                          value,
                          style: context.theme.textTheme.bodyMedium?.copyWith(
                            fontFamily: 'monospace',
                            fontSize: 11.5,
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _RecordsSection extends StatelessWidget {
  const _RecordsSection({required this.report});

  final DnsCheckReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: L10n.t('dns.records'),
          subtitle: report.domain,
          action: _Pill(
            label: L10n.t(
              report.allConsistent ? 'dns.consistent' : 'dns.inconsistent',
            ),
            color: report.allConsistent ? Palette.pine : Palette.tangerineDeep,
          ),
        ),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _RecordTypeRow(
                type: 'A',
                values: report.a.values,
                color: Palette.sky,
              ),
              _RecordTypeRow(
                type: 'AAAA',
                values: report.aaaa.values,
                color: Palette.lavender,
              ),
              _RecordTypeRow(
                type: 'CNAME',
                values: report.cname.values,
                color: Palette.pine,
              ),
              _RecordTypeRow(
                type: 'TXT',
                values: report.txt,
                color: Palette.tangerineDeep,
              ),
              _RecordTypeRow(
                type: 'MX',
                values: report.mx,
                color: Palette.rose,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PropagationSection extends StatelessWidget {
  const _PropagationSection({required this.report});

  final DnsCheckReport report;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: L10n.t('dns.propagation'),
          subtitle: 'Cloudflare · Google · AdGuard',
        ),
        const SizedBox(height: 8),
        for (final propagation in report.propagations) ...[
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _Pill(label: propagation.type, color: Palette.sky),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        L10n.t(
                          propagation.consistent
                              ? 'dns.consistent'
                              : 'dns.inconsistent',
                        ),
                        style: context.theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: propagation.consistent
                              ? Palette.pine
                              : Palette.tangerineDeep,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final probe in propagation.probes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 86,
                          child: Text(
                            probe.resolver,
                            style: context.theme.textTheme.bodySmall,
                          ),
                        ),
                        Expanded(
                          child: probe.ok
                              ? Text(
                                  probe.records.isEmpty
                                      ? L10n.t('dns.empty')
                                      : probe.records.join('\n'),
                                  style: context.theme.textTheme.bodySmall
                                      ?.copyWith(
                                        fontFamily: 'monospace',
                                        fontSize: 11,
                                      ),
                                )
                              : Text(
                                  '${L10n.t('dns.resolverError')}: ${probe.error}',
                                  style: context.theme.textTheme.bodySmall
                                      ?.copyWith(color: Palette.rose),
                                ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          L10n.t('dns.latency', {'ms': '${probe.latencyMs}'}),
                          style: context.theme.textTheme.bodySmall?.copyWith(
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _ExpirySection extends StatelessWidget {
  const _ExpirySection({required this.report});

  final DnsCheckReport report;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final domainDays = report.expiry.daysLeft(now);
    final tlsDays = report.tls.daysLeft(now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: L10n.t('dns.expiry')),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ExpiryRow(
                icon: Icons.language_rounded,
                title: L10n.t('dns.domainExpiry'),
                date: _formatDate(report.expiry.expiration),
                relative: _expiryRelative(domainDays),
                color: _expiryColor(domainDays),
                detail: report.expiry.registrar == null
                    ? (report.expiry.error == null
                          ? null
                          : '${L10n.t('dns.unknown')} · ${report.expiry.error}')
                    : '${L10n.t('dns.registrar')}: ${report.expiry.registrar}',
              ),
              const Divider(height: 22),
              _ExpiryRow(
                icon: Icons.verified_user_rounded,
                title: L10n.t('dns.tlsExpiry'),
                date: report.tls.available
                    ? _formatDate(report.tls.notAfter)
                    : '—',
                relative: report.tls.available
                    ? _expiryRelative(tlsDays)
                    : L10n.t('dns.tlsUnavailable'),
                color: report.tls.available
                    ? _expiryColor(tlsDays)
                    : Palette.inkSoft,
                detail: report.tls.error,
              ),
            ],
          ),
        ),
      ],
    );
  }

  static Color _expiryColor(int? days) {
    if (days == null) return Palette.inkSoft;
    if (days < 0) return Palette.rose;
    if (days <= 30) return Palette.tangerineDeep;
    return Palette.pine;
  }
}

class _ExpiryRow extends StatelessWidget {
  const _ExpiryRow({
    required this.icon,
    required this.title,
    required this.date,
    required this.relative,
    required this.color,
    this.detail,
  });

  final IconData icon;
  final String title;
  final String date;
  final String relative;
  final Color color;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconBadge(icon: icon, color: color, size: 38, radius: 12),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              Text(date, style: context.theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(
                relative,
                style: context.theme.textTheme.bodySmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (detail != null && detail!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  detail!,
                  style: context.theme.textTheme.bodySmall?.copyWith(
                    fontSize: 10.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _EmailAuthSection extends StatelessWidget {
  const _EmailAuthSection({required this.email});

  final DnsEmailAuth email;

  @override
  Widget build(BuildContext context) {
    final dkimLabel = email.dkimFound
        ? L10n.t('dns.dkimFound', {'selectors': email.dkim.keys.join(', ')})
        : L10n.t('dns.dkimNotFound');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: 'SPF · DKIM · DMARC'),
        const SizedBox(height: 8),
        SoftCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _AuthRow(
                label: L10n.t('dns.spf'),
                value: email.spf ?? L10n.t('dns.missing'),
                status: !email.spfFound
                    ? _AuthStatus.missing
                    : email.spfValid
                    ? _AuthStatus.ok
                    : _AuthStatus.warning,
              ),
              const Divider(height: 20),
              _AuthRow(
                label: L10n.t('dns.dkim'),
                value: email.dkimFound
                    ? [
                        dkimLabel,
                        ...email.dkim.entries.map(
                          (e) => '${e.key}: ${e.value}',
                        ),
                      ].join('\n')
                    : dkimLabel,
                status: !email.dkimFound
                    ? _AuthStatus.missing
                    : email.dkimValid
                    ? _AuthStatus.ok
                    : _AuthStatus.warning,
              ),
              const Divider(height: 20),
              _AuthRow(
                label: L10n.t('dns.dmarc'),
                value: email.dmarc ?? L10n.t('dns.missing'),
                status: !email.dmarcFound
                    ? _AuthStatus.missing
                    : email.dmarcValid
                    ? _AuthStatus.ok
                    : _AuthStatus.warning,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _AuthStatus { ok, warning, missing }

class _AuthRow extends StatelessWidget {
  const _AuthRow({
    required this.label,
    required this.value,
    required this.status,
  });

  final String label;
  final String value;
  final _AuthStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      _AuthStatus.ok => Palette.pine,
      _AuthStatus.warning => Palette.tangerineDeep,
      _AuthStatus.missing => Palette.rose,
    };
    final labelText = switch (status) {
      _AuthStatus.ok => L10n.t('dns.ok'),
      _AuthStatus.warning => L10n.t('dns.warning'),
      _AuthStatus.missing => L10n.t('dns.missing'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: context.theme.textTheme.titleSmall),
            ),
            _Pill(label: labelText, color: color),
          ],
        ),
        const SizedBox(height: 6),
        SelectableText(
          value,
          style: context.theme.textTheme.bodySmall?.copyWith(
            fontFamily: 'monospace',
            fontSize: 10.5,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}
