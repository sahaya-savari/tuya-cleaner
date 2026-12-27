import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/cleaner_modules.dart';
import '../services/native_storage_bridge.dart';
import '../theme/siftix_theme.dart';
import '../widgets/tuya_motion.dart';
import 'legal_about_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onFinish, this.bridge});

  final ValueChanged<bool> onFinish; // true = also start first scan
  final NativeStorageBridge? bridge;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with WidgetsBindingObserver {
  final PageController _pageCtrl = PageController();
  late final NativeStorageBridge _bridge;
  int _page = 0;
  DeviceCapabilities? _caps;
  bool _capsSupported = false;

  @override
  void initState() {
    super.initState();
    _bridge = widget.bridge ?? NativeStorageBridge();
    WidgetsBinding.instance.addObserver(this);
    _refreshCaps();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshCaps();
    }
  }

  Future<void> _refreshCaps() async {
    final res = await _bridge.getCapabilities();
    if (!mounted) return;
    setState(() {
      _capsSupported = res.supported;
      _caps = res.data;
    });
  }

  Future<void> _requestRuntime() async {
    await _bridge.requestRuntimePermissions();
    await _refreshCaps();
  }

  Future<void> _requestShizuku() async {
    await _bridge.requestShizukuPermission();
    await _refreshCaps();
  }

  void _goToPage(int index) {
    HapticFeedback.selectionClick();
    _pageCtrl.animateToPage(
      index,
      duration: TuyaMotion.standard,
      curve: TuyaMotion.easeOut,
    );
  }

  int get _grantedCount {
    final c = _caps;
    if (c == null) return 0;
    int n = 0;
    if (c.hasMediaPermission) n++;
    if (c.hasNotificationPermission) n++;
    if (c.hasUsageAccess) n++;
    if (c.hasAllFilesAccess) n++;
    return n;
  }

  double get _readiness => _grantedCount / 4.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SiftixPalette.of(context).canvas,
      body: SafeArea(
        child: Column(
          children: [
            // Top skip bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
              child: Row(
                children: [
                  if (_page > 0)
                    IconButton(
                      tooltip: 'Back',
                      onPressed: () => _goToPage(_page - 1),
                      icon: Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                        color: SiftixPalette.of(context).ink,
                      ),
                    )
                  else
                    const SizedBox(width: 48),
                  const Spacer(),
                  TextButton(
                    onPressed: () => widget.onFinish(false),
                    style: TextButton.styleFrom(
                      foregroundColor: SiftixPalette.of(context).inkSecondary,
                    ),
                    child: const Text(
                      'Skip for now',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Pages
            Expanded(
              child: PageView(
                controller: _pageCtrl,
                onPageChanged: (i) {
                  setState(() => _page = i);
                  if (i == 1) _refreshCaps();
                },
                children: [
                  _buildWelcomePage(context),
                  _buildPermissionsPage(context),
                  _buildReadyPage(context),
                ],
              ),
            ),

            // Animated dot indicator + CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: TuyaMotion.fast,
                        curve: TuyaMotion.easeOut,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? SiftixPalette.of(context).ink
                              : SiftixPalette.of(context).mutedLight,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  if (_page < 2)
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: () => _goToPage(_page + 1),
                        style: FilledButton.styleFrom(
                          backgroundColor: SiftixPalette.of(context).ink,
                          foregroundColor: contrastForeground(
                            SiftixPalette.of(context).ink,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              SiftixRadii.pill,
                            ),
                          ),
                        ),
                        child: Text(
                          _page == 0 ? 'Continue' : 'Next',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else ...[
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: () => widget.onFinish(true),
                        style: FilledButton.styleFrom(
                          backgroundColor: SiftixPalette.of(context).orange,
                          foregroundColor: contrastForeground(
                            SiftixPalette.of(context).orange,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              SiftixRadii.pill,
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.radar_rounded, size: 19),
                        label: const Text(
                          'Start & Scan Phone',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => widget.onFinish(false),
                      child: Text(
                        'Go to Home without scanning',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: SiftixPalette.of(context).inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomePage(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      children: [
        Center(
          child: TuyaStaggeredReveal(
            child: Container(
              width: 84,
              height: 84,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: SiftixPalette.of(context).ink,
                borderRadius: BorderRadius.circular(26),
                boxShadow: SiftixShadows.floatingNav,
              ),
              child: Image.asset(
                'assets/branding/tuya_logo_light.png',
                fit: BoxFit.contain,
                semanticLabel: '$kAppName logo',
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        TuyaStaggeredReveal(
          delay: const Duration(milliseconds: 50),
          child: Text(
            'Welcome to $kAppName',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontSize: 29),
          ),
        ),
        const SizedBox(height: 8),
        TuyaStaggeredReveal(
          delay: const Duration(milliseconds: 90),
          child: Text(
            'A calm, open-source storage cleaner built for safety, clarity, and total control.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.45,
              color: SiftixPalette.of(context).inkSecondary,
            ),
          ),
        ),
        const SizedBox(height: 26),
        TuyaStaggeredReveal(
          delay: const Duration(milliseconds: 130),
          child: _PromiseTile(
            icon: Icons.lock_outline_rounded,
            iconBg: SiftixPalette.of(context).greenSoft,
            iconColor: SiftixPalette.of(context).green,
            title: '100% Local & Ad-Free',
            subtitle: 'No accounts, no trackers, no cloud uploads. Ever.',
          ),
        ),
        const SizedBox(height: 8),
        TuyaStaggeredReveal(
          delay: const Duration(milliseconds: 170),
          child: _PromiseTile(
            icon: Icons.shield_outlined,
            iconBg: SiftixPalette.of(context).orangeSoft,
            iconColor: SiftixPalette.of(context).orange,
            title: 'Trash-First & Protected Paths',
            subtitle: 'Chat backups and Documents stay protected. Review before deleting.',
          ),
        ),
        const SizedBox(height: 8),
        TuyaStaggeredReveal(
          delay: const Duration(milliseconds: 210),
          child: _PromiseTile(
            icon: Icons.layers_outlined,
            iconBg: SiftixPalette.of(context).blueSoft,
            iconColor: SiftixPalette.of(context).blue,
            title: 'No Root Required',
            subtitle: 'Works with standard Android APIs. Shizuku is strictly optional.',
          ),
        ),
        const SizedBox(height: 22),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 2,
          children: [
            Text(
              'By continuing you acknowledge our',
              style: TextStyle(
                fontSize: 11.5,
                color: SiftixPalette.of(context).muted,
              ),
            ),
            InkWell(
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
              child: Text(
                'Terms',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: SiftixPalette.of(context).ink,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
            Text(
              'and',
              style: TextStyle(
                fontSize: 11.5,
                color: SiftixPalette.of(context).muted,
              ),
            ),
            InkWell(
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
              child: Text(
                'Privacy Policy',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: SiftixPalette.of(context).ink,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPermissionsPage(BuildContext context) {
    final c = _caps ?? const DeviceCapabilities();
    final shizukuSubtitle = !c.shizukuInstalled
        ? 'Not installed · Optional for Android/data & Trim Caches'
        : c.shizukuPermissionGranted
        ? 'Authorized & ready'
        : c.shizukuRunning
        ? 'Running · Tap Authorize to connect'
        : 'Installed (stopped) · Start Shizuku anytime';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      children: [
        Row(
          children: [
            TuyaProgressRing(
              progress: _readiness,
              size: 54,
              strokeWidth: 5,
              color: _grantedCount >= 2
                  ? SiftixPalette.of(context).green
                  : SiftixPalette.of(context).orange,
              child: Text(
                '$_grantedCount/4',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: SiftixPalette.of(context).ink,
                  fontFeatures: SiftixTheme.tabularNumbers,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Permissions',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'All permissions are optional. Skip any you don\'t need and change them anytime in Settings.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: SiftixPalette.of(context).muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (!_capsSupported)
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: SiftixPalette.of(context).surfaceSoft,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              'Permission prompts are active on Android devices.',
              style: TextStyle(
                fontSize: 12.5,
                color: SiftixPalette.of(context).inkSecondary,
              ),
            ),
          ),
        _PermissionCard(
          icon: Icons.photo_library_outlined,
          title: 'Media Access',
          badge: 'Recommended',
          subtitle: 'Required for Deduplicator, Swiper, Large Files & Squeeze.',
          granted: c.hasMediaPermission,
          actionLabel: 'Allow',
          onAction: _requestRuntime,
        ),
        const SizedBox(height: 8),
        _PermissionCard(
          icon: Icons.notifications_outlined,
          title: 'Notifications',
          badge: 'Optional',
          subtitle: 'Alerts when scheduled background scans complete.',
          granted: c.hasNotificationPermission,
          actionLabel: 'Allow',
          onAction: _requestRuntime,
        ),
        const SizedBox(height: 8),
        _PermissionCard(
          icon: Icons.data_usage_rounded,
          title: 'Usage Access',
          badge: 'Optional',
          subtitle: 'Enables real per-app cache & storage sizes in AppControl.',
          granted: c.hasUsageAccess,
          actionLabel: 'Open',
          onAction: () => _bridge.openUsageAccessSettings(),
        ),
        const SizedBox(height: 8),
        _PermissionCard(
          icon: Icons.folder_open_rounded,
          title: 'All-Files Access',
          badge: 'Optional',
          subtitle: 'Unlocks deep temp, APK & verified empty-folder scans.',
          granted: c.hasAllFilesAccess,
          actionLabel: 'Open',
          onAction: () => _bridge.openAllFilesSettings(),
        ),
        const SizedBox(height: 8),
        _PermissionCard(
          icon: Icons.terminal_rounded,
          title: 'Shizuku',
          badge: 'Advanced',
          subtitle: shizukuSubtitle,
          granted: c.shizukuPermissionGranted,
          actionLabel: c.shizukuRunning ? 'Authorize' : 'Info',
          onAction: c.shizukuRunning
              ? _requestShizuku
              : () {
                  showDialog<void>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: SiftixPalette.of(context).surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      title: const Text(
                        'About Optional Shizuku',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      content: Text(
                        c.shizukuInstalled
                            ? 'Shizuku is installed on this device but currently stopped.\n\n'
                                  '• Standard cleaning (Media, Duplicates, Swiper, Large Files, Media Squeeze) works without Shizuku.\n'
                                  '• Starting Shizuku via Wireless Debugging unlocks Android/data, Android/obb leftover checks, and optional Trim Caches - with no root required.'
                            : 'Shizuku is completely optional.\n\n'
                                  '• Standard Android APIs handle Photos, Videos, Duplicates, Large Files, Swiper, and AppControl.\n'
                                  '• All-Files Access unlocks deep temp, APK, and empty-folder scans.\n'
                                  '• Installing & starting Shizuku later (no root) unlocks Android/data cache cleaning and optional Trim Caches.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: SiftixPalette.of(context).inkSecondary,
                        ),
                      ),
                      actions: [
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: SiftixPalette.of(context).ink,
                          ),
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Got it'),
                        ),
                      ],
                    ),
                  );
                },
        ),
      ],
    );
  }

  Widget _buildReadyPage(BuildContext context) {
    final c = _caps ?? const DeviceCapabilities();
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      children: [
        Center(
          child: TuyaProgressRing(
            progress: _grantedCount == 0 ? 0.25 : _readiness,
            size: 92,
            strokeWidth: 7,
            color: c.hasMediaPermission
                ? SiftixPalette.of(context).green
                : SiftixPalette.of(context).orange,
            child: Icon(
              c.hasMediaPermission
                  ? Icons.check_rounded
                  : Icons.cleaning_services_rounded,
              size: 38,
              color: c.hasMediaPermission
                  ? SiftixPalette.of(context).green
                  : SiftixPalette.of(context).orange,
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'You\'re ready to go',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: 28),
        ),
        const SizedBox(height: 8),
        Text(
          c.hasMediaPermission
              ? 'Media access is enabled and your safety rules are active.'
              : 'You can start in Standard mode and grant permissions anytime from Modules or Settings.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: SiftixPalette.of(context).inkSecondary,
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: SiftixPalette.of(context).surface,
            borderRadius: BorderRadius.circular(SiftixRadii.card),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            children: [
              _StatusLine('Media Access', c.hasMediaPermission),
              Divider(height: 18, color: SiftixPalette.of(context).divider),
              _StatusLine('Notifications', c.hasNotificationPermission),
              Divider(height: 18, color: SiftixPalette.of(context).divider),
              _StatusLine('Usage Access', c.hasUsageAccess),
              Divider(height: 18, color: SiftixPalette.of(context).divider),
              _StatusLine('All-Files Access', c.hasAllFilesAccess),
              Divider(height: 18, color: SiftixPalette.of(context).divider),
              _StatusLine('Protected Paths (WhatsApp & Documents)', true),
            ],
          ),
        ),
      ],
    );
  }
}

class _PromiseTile extends StatelessWidget {
  const _PromiseTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: SiftixPalette.of(context).surface,
        borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
        boxShadow: SiftixShadows.card,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: SiftixPalette.of(context).ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: SiftixPalette.of(context).muted,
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

class _PermissionCard extends StatelessWidget {
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.badge,
    required this.subtitle,
    required this.granted,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String badge;
  final String subtitle;
  final bool granted;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final stackAction =
            !granted && (constraints.maxWidth < 290 || textScale >= 1.15);
        final actionWidget = !granted
            ? FilledButton(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: SiftixPalette.of(context).ink,
                  foregroundColor: contrastForeground(
                    SiftixPalette.of(context).ink,
                  ),
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(SiftixRadii.pill),
                  ),
                ),
                child: Text(
                  actionLabel,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              )
            : Icon(
                Icons.verified_rounded,
                color: SiftixPalette.of(context).green,
                size: 20,
              );

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: SiftixPalette.of(context).surface,
            borderRadius: BorderRadius.circular(SiftixRadii.cardSm),
            border: Border.all(
              color: granted
                  ? SiftixPalette.of(context).green.withValues(alpha: 0.35)
                  : SiftixPalette.of(context).border,
            ),
            boxShadow: SiftixShadows.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: granted
                          ? SiftixPalette.of(context).greenSoft
                          : SiftixPalette.of(context).surfaceSoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      granted ? Icons.check_rounded : icon,
                      size: 20,
                      color: granted
                          ? SiftixPalette.of(context).green
                          : SiftixPalette.of(context).ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: SiftixPalette.of(context).ink,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: granted
                                    ? SiftixPalette.of(context).greenSoft
                                    : SiftixPalette.of(context).surfaceSoft,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                granted ? 'Granted' : badge,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: granted
                                      ? SiftixPalette.of(context).green
                                      : SiftixPalette.of(context).muted,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.32,
                            color: SiftixPalette.of(context).muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!stackAction) ...[
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: actionWidget,
                    ),
                  ],
                ],
              ),
              if (stackAction) ...[
                const SizedBox(height: 8),
                Align(alignment: Alignment.centerRight, child: actionWidget),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine(this.label, this.active);

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          active ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 18,
          color: active
              ? SiftixPalette.of(context).green
              : SiftixPalette.of(context).mutedLight,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: SiftixPalette.of(context).ink,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          active ? 'Active' : 'Skipped',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active
                ? SiftixPalette.of(context).green
                : SiftixPalette.of(context).muted,
          ),
        ),
      ],
    );
  }
}
