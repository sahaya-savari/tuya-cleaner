import 'package:material_ui/material_ui.dart';

import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';
import '../widgets/tuya_motion.dart';

class LegalSection {
  const LegalSection({required this.title, required this.body});
  final String title;
  final String body;
}

class LegalDocuments {
  static const String repoUrl = 'https://github.com/sahaya-savari/tuya-cleaner';
  static const String issuesUrl = '$repoUrl/issues';
  static const String contributingUrl = '$repoUrl/blob/main/CONTRIBUTING.md';
  static const String licenseUrl = '$repoUrl/blob/main/LICENSE';

  static const List<LegalSection> privacyPolicy = [
    LegalSection(
      title: '1. Zero Data Collection',
      body: 'Tuya does not collect, sell, upload, or share personal information, files, photos, app lists, telemetry, crash analytics, or advertising IDs.',
    ),
    LegalSection(
      title: '2. 100% On-Device Processing',
      body: 'Storage analysis, duplicate hashing (SHA-256 & perceptual dHash), leftover scanning, media compression, rule matching, and scheduling run strictly on your device. No account or cloud sync is required.',
    ),
    LegalSection(
      title: '3. Permissions Used',
      body:
          '• Media Access: Scans photos, videos, and audio in Storage Analyzer, Deduplicator, Swiper, Large Files, and Media Squeeze.\n'
          '• Partial Media Access (Android 14+): Respects your selected-photo choice.\n'
          '• Notifications (Optional): Alerts for scheduled scans you enable.\n'
          '• Usage Access (Optional): Reads real per-app storage & cache sizes.\n'
          '• All-Files Access (Optional): Deeper temp/APK/empty-folder scans in non-Play builds.\n'
          '• Shizuku (Optional): Shell-level Android/data, Android/obb, and cache trimming without root.',
    ),
    LegalSection(
      title: '4. Network Usage',
      body: 'Tuya contains no ad networks or background trackers. The only network call happens when you manually tap Check for Updates to read public GitHub Releases metadata.',
    ),
    LegalSection(
      title: '5. Exports & Local Storage',
      body: 'Preferences, Protected Paths, custom rules, and cleaning reports stay in Android SharedPreferences on your phone. JSON exports are written only to the folder you pick via Android SAF.',
    ),
    LegalSection(
      title: '6. Open Source Transparency',
      body: 'This policy and Tuya\'s complete source code are publicly inspectable at github.com/sahaya-savari/tuya-cleaner.',
    ),
  ];

  static const List<LegalSection> termsConditions = [
    LegalSection(
      title: '1. Open-Source License (GPL-3.0)',
      body: 'Tuya Cleaner is free, open-source software licensed under the GNU General Public License v3.0. You are free to inspect, study, modify, and share the code under the terms of GPL-3.0.',
    ),
    LegalSection(
      title: '2. Safety Defaults & Responsibility',
      body: 'Tuya uses Android Trash first for supported media files across the Review Queue, Deduplicator, Swiper, and Media Squeeze. Protected Paths (/WhatsApp/Databases and /Documents) are always enforced, and Review First items are never pre-selected. Permanent deletion of non-media files or manual Delete actions always asks for confirmation.',
    ),
    LegalSection(
      title: '3. Optional Shizuku & Accessibility Tools',
      body: 'Shizuku integration is optional and only runs when you install, start, and authorize Shizuku. The pm trim-caches command requests Android to reclaim eligible temporary caches and may clear temporary offline app content. Any optional Accessibility Helper in non-Play builds requires explicit opt-in consent.',
    ),
    LegalSection(
      title: '4. No Warranty',
      body: 'Consistent with GPL-3.0, Tuya is provided "AS IS" without warranty of any kind, express or implied, across different Android versions and OEM customizations.',
    ),
    LegalSection(
      title: '5. Independent Project',
      body: 'Tuya is an independent open-source application and is not affiliated with, endorsed by, or cloned from SD Maid SE or any commercial cleaner app. All trademarks belong to their respective owners.',
    ),
  ];
}

class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.sections,
    this.externalUrl,
  });

  final String title;
  final String subtitle;
  final List<LegalSection> sections;
  final String? externalUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SiftixPalette.of(context).canvas,
      appBar: AppBar(
        backgroundColor: SiftixPalette.of(context).canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(title, style: Theme.of(context).textTheme.titleLarge),
        actions: [
          if (externalUrl != null)
            IconButton(
              tooltip: 'Open on GitHub',
              icon: const Icon(Icons.open_in_new_rounded, size: 20),
              onPressed: () => NativeStorageBridge().openUrl(externalUrl!),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12.5,
              color: SiftixPalette.of(context).muted,
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(sections.length, (i) {
            final section = sections[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TuyaStaggeredReveal(
                delay: Duration(milliseconds: (i * 35).clamp(0, 210)),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: SiftixPalette.of(context).surface,
                    borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
                    boxShadow: SiftixShadows.card,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        section.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: SiftixPalette.of(context).ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        section.body,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.48,
                          color: SiftixPalette.of(context).inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 6),
          Text(
            'Available offline · Last updated December 25, 2026',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              color: SiftixPalette.of(context).muted,
            ),
          ),
        ],
      ),
    );
  }
}

class AboutCollaborateScreen extends StatelessWidget {
  const AboutCollaborateScreen({super.key, required this.onReplayOnboarding});

  final VoidCallback onReplayOnboarding;

  @override
  Widget build(BuildContext context) {
    final bridge = NativeStorageBridge();

    return Scaffold(
      backgroundColor: SiftixPalette.of(context).canvas,
      appBar: AppBar(
        backgroundColor: SiftixPalette.of(context).canvas,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'About & Collaborate',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          TuyaStaggeredReveal(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: SiftixPalette.of(context).surface,
                borderRadius: BorderRadius.circular(SiftixRadii.card),
                boxShadow: SiftixShadows.card,
              ),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: SiftixPalette.of(context).ink,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Image.asset(
                      'assets/branding/tuya_logo_light.png',
                      fit: BoxFit.contain,
                      semanticLabel: '$kAppName logo',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '$kAppName Cleaner',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: SiftixPalette.of(context).greenSoft,
                      borderRadius: BorderRadius.circular(SiftixRadii.pill),
                    ),
                    child: Text(
                      'v1.0.0 · Open Source · GPL-3.0',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: SiftixPalette.of(context).green,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'A calm, privacy-first Android storage cleaner built without ads, paywalls, or root requirements. Built openly with the community.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: SiftixPalette.of(context).inkSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Collaborate', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          _CardGroup(
            children: [
              _ActionRow(
                icon: Icons.code_rounded,
                title: 'Source Code on GitHub',
                subtitle: 'sahaya-savari/tuya-cleaner',
                onTap: () => bridge.openUrl(LegalDocuments.repoUrl),
              ),
              _ActionRow(
                icon: Icons.bug_report_outlined,
                title: 'Report a Bug or Safety Issue',
                subtitle: 'Help improve compatibility across Android 11–16',
                onTap: () => bridge.openUrl(LegalDocuments.issuesUrl),
              ),
              _ActionRow(
                icon: Icons.handshake_outlined,
                title: 'Contribute & Pull Requests',
                subtitle: 'Read CONTRIBUTING.md for setup & safety rules',
                onTap: () => bridge.openUrl(LegalDocuments.contributingUrl),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Legal & Transparency',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          _CardGroup(
            children: [
              _ActionRow(
                icon: Icons.description_outlined,
                title: 'Terms & Conditions',
                subtitle: 'License, safety defaults & disclaimer',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LegalDocumentScreen(
                      title: 'Terms & Conditions',
                      subtitle: 'Tuya Cleaner · GPL-3.0 open-source terms',
                      sections: LegalDocuments.termsConditions,
                      externalUrl: LegalDocuments.licenseUrl,
                    ),
                  ),
                ),
              ),
              _ActionRow(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                subtitle: 'Zero telemetry, zero ads, local-only scans',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LegalDocumentScreen(
                      title: 'Privacy Policy',
                      subtitle: 'Tuya Cleaner · Local-first privacy guarantee',
                      sections: LegalDocuments.privacyPolicy,
                      externalUrl: LegalDocuments.repoUrl,
                    ),
                  ),
                ),
              ),
              _ActionRow(
                icon: Icons.gavel_rounded,
                title: 'Open-Source Licenses',
                subtitle: 'Flutter, Shizuku, Media3, HeifWriter & OFL fonts',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: '$kAppName Cleaner',
                  applicationVersion: '1.0.0',
                  applicationLegalese: 'Licensed under GNU GPL-3.0',
                ),
              ),
              _ActionRow(
                icon: Icons.waving_hand_outlined,
                title: 'Replay Welcome & Permissions',
                subtitle: 'Review setup steps and permission status',
                onTap: () {
                  Navigator.pop(context);
                  onReplayOnboarding();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CardGroup extends StatelessWidget {
  const _CardGroup({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(SiftixRadii.card),
        boxShadow: SiftixShadows.card,
      ),
      child: Material(
        color: SiftixPalette.of(context).surface,
        borderRadius: BorderRadius.circular(SiftixRadii.card),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: List.generate(children.length, (i) {
            return Column(
              children: [
                if (i > 0)
                  Divider(
                    height: 1,
                    indent: 56,
                    endIndent: 16,
                    color: SiftixPalette.of(context).divider,
                  ),
                children[i],
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: SiftixPalette.of(context).surfaceSoft,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, size: 19, color: SiftixPalette.of(context).ink),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: SiftixPalette.of(context).ink,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 11.5,
          color: SiftixPalette.of(context).muted,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 19,
        color: SiftixPalette.of(context).mutedLight,
      ),
    );
  }
}
