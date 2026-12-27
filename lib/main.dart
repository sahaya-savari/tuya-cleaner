import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'screens/app_control_screen.dart';
import 'screens/cleaner_screen.dart';
import 'screens/devices_settings_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/schedule_screen.dart';
import 'screens/swiper_screen.dart';
import 'services/native_storage_bridge.dart';
import 'state/cleaner_controller.dart';
import 'theme/siftix_theme.dart';
import 'widgets/floating_nav_bar.dart';
import 'widgets/feature_tour.dart';
import 'widgets/quick_action_sheet.dart';
import 'widgets/tuya_motion.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: SiftixColors.canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const SiftixApp());
}

class SiftixApp extends StatefulWidget {
  const SiftixApp({super.key});

  @override
  State<SiftixApp> createState() => _SiftixAppState();
}

class _SnackBarClearingObserver extends NavigatorObserver {
  void _clear(Route<dynamic>? route) {
    final ctx = route?.navigator?.context ?? navigator?.context;
    if (ctx == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ScaffoldMessenger.maybeOf(ctx)?.clearSnackBars();
    });
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _clear(previousRoute ?? route);
    super.didPush(route, previousRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _clear(previousRoute ?? route);
    super.didPop(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _clear(newRoute ?? oldRoute);
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _clear(previousRoute ?? route);
    super.didRemove(route, previousRoute);
  }
}

class _SiftixAppState extends State<SiftixApp> {
  static const _shortcutChannel = MethodChannel('com.tuya.cleaner/shortcuts');
  final CleanerController _controller = CleanerController();
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  final _SnackBarClearingObserver _snackObserver = _SnackBarClearingObserver();

  @override
  void initState() {
    super.initState();
    _shortcutChannel.setMethodCallHandler((call) async {
      if (call.method == 'onShortcutAction') {
        final action = call.arguments as String?;
        if (action != null && action.isNotEmpty) {
          _dispatchShortcutAction(action);
        }
      }
    });
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _handleShortcutAction(),
    );
  }

  Future<void> _handleShortcutAction() async {
    try {
      final action = await _shortcutChannel.invokeMethod<String>(
        'getInitialShortcutAction',
      );
      if (!mounted || action == null || action.isEmpty) return;
      _dispatchShortcutAction(action);
    } catch (_) {
      // No shortcut plugin available (e.g. widget tests / non-Android)
    }
  }

  void _dispatchShortcutAction(String action) {
    if (!mounted) return;
    final ctx = _navKey.currentContext;
    switch (action) {
      case 'onetap':
        _controller.setTab(0);
        _controller.runQuickScan();
        break;
      case 'swiper':
        if (ctx != null && ctx.mounted) {
          Navigator.of(ctx).push(
            MaterialPageRoute(
              builder: (_) => SwiperScreen(
                controller: _controller,
                bridge: NativeStorageBridge(),
              ),
            ),
          );
        }
        break;
      case 'appcontrol':
        if (ctx != null && ctx.mounted) {
          Navigator.of(ctx).push(
            MaterialPageRoute(
              builder: (_) => AppControlScreen(bridge: NativeStorageBridge()),
            ),
          );
        }
        break;
      case 'corpsefinder':
        _controller.setTab(1);
        break;
      case 'review':
        _controller.setTab(1);
        break;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => MaterialApp(
        navigatorKey: _navKey,
        navigatorObservers: [_snackObserver],
        title: kAppName,
        debugShowCheckedModeBanner: false,
        theme: SiftixTheme.light(),
        darkTheme: SiftixTheme.dark(),
        themeMode: switch (_controller.themeModePreference) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        home: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final showOnboarding =
                _controller.onboardingLoaded && !_controller.onboardingDone;
            return AnimatedSwitcher(
              duration: TuyaMotion.reduceMotion(context)
                  ? Duration.zero
                  : TuyaMotion.standard,
              child: showOnboarding
                  ? OnboardingScreen(
                      key: const ValueKey('onboarding'),
                      onFinish: (runScan) =>
                          _controller.completeOnboarding(runScan: runScan),
                    )
                  : _SiftixShell(
                      key: const ValueKey('shell'),
                      controller: _controller,
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _SiftixShell extends StatefulWidget {
  const _SiftixShell({super.key, required this.controller});

  final CleanerController controller;

  @override
  State<_SiftixShell> createState() => _SiftixShellState();
}

class _SiftixShellState extends State<_SiftixShell> {
  late int _lastTab;
  late final PageController _pageController;
  bool _tourPromptQueued = false;

  CleanerController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastTab = controller.activeTab;
    _pageController = PageController(initialPage: controller.activeTab);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (!_tourPromptQueued &&
            controller.onboardingLoaded &&
            controller.onboardingDone &&
            !controller.featureTourSeen) {
          _tourPromptQueued = true;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            if (!mounted) return;
            final start = await showDialog<bool>(
              context: context,
              barrierDismissible: false,
              builder: (dialogContext) => AlertDialog(
                title: const Text('Take a quick tour?'),
                content: const Text(
                  'See the main tabs, safe cleanup review, and shortcuts in under a minute.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Maybe later'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Show me'),
                  ),
                ],
              ),
            );
            await controller.markFeatureTourSeen();
            if (!context.mounted) return;
            if (start == true) await showFeatureTour(context);
          });
        }
        if (_lastTab != controller.activeTab) {
          _lastTab = controller.activeTab;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted &&
                _pageController.hasClients &&
                _pageController.page?.round() != controller.activeTab) {
              _pageController.animateToPage(
                controller.activeTab,
                duration: TuyaMotion.reduceMotion(context)
                    ? Duration.zero
                    : TuyaMotion.fast,
                curve: Curves.easeOutCubic,
              );
            }
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
          });
        }
        final toast = controller.lastToastMessage;
        if (toast != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            controller.clearToast();
            final messenger = ScaffoldMessenger.maybeOf(context);
            messenger?.clearSnackBars();
            messenger?.showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                duration: const Duration(milliseconds: 3200),
                backgroundColor: SiftixPalette.of(context).ink,
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 102),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                content: Text(
                  toast,
                  style: TextStyle(
                    color: contrastForeground(
                      SiftixPalette.of(context).ink,
                    ),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            );
          });
        }

        final pages = [
          HomeScreen(key: const ValueKey('home'), controller: controller),
          CleanerScreen(key: const ValueKey('cleaner'), controller: controller),
          ScheduleScreen(
            key: const ValueKey('schedule'),
            controller: controller,
          ),
          DevicesSettingsScreen(
            key: const ValueKey('devices'),
            controller: controller,
          ),
        ];

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final palette = SiftixPalette.of(context);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: isDark
                ? Brightness.light
                : Brightness.dark,
            systemNavigationBarColor: palette.canvas,
            systemNavigationBarIconBrightness: isDark
                ? Brightness.light
                : Brightness.dark,
          ),
          child: Scaffold(
            backgroundColor: palette.canvas,
            body: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 540;
                final appBody = Container(
                  width: isWide ? 430 : double.infinity,
                  height: isWide
                      ? constraints.maxHeight.clamp(680, 920)
                      : double.infinity,
                  decoration: BoxDecoration(
                    color: SiftixPalette.of(context).canvas,
                    borderRadius: isWide
                        ? BorderRadius.circular(36)
                        : BorderRadius.zero,
                    boxShadow: isWide
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 42,
                              offset: const Offset(0, 18),
                            ),
                          ]
                        : null,
                  ),
                  clipBehavior: isWide ? Clip.antiAlias : Clip.none,
                  child: SafeArea(
                    bottom: false,
                    child: Stack(
                      children: [
                        PageView(
                          controller: _pageController,
                          onPageChanged: controller.setTab,
                          children: pages,
                        ),
                        // Subtle bottom fade behind floating navigation pill
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 118,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  stops: const [0.0, 0.45, 1.0],
                                  colors: [
                                    SiftixPalette.of(context).canvas
                                        .withValues(alpha: 0.0),
                                    SiftixPalette.of(context).canvas
                                        .withValues(alpha: 0.88),
                                    SiftixPalette.of(context).canvas,
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: FloatingNavBar(
                            activeIndex: controller.activeTab,
                            onSelect: controller.setTab,
                            onLongPress: (index) =>
                                _showTabShortcuts(context, index),
                            onAddPressed: () =>
                                showQuickActionSheet(context, controller),
                          ),
                        ),
                      ],
                    ),
                  ),
                );

                if (isWide) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: appBody,
                    ),
                  );
                }
                return appBody;
              },
            ),
          ),
        );
      },
    );
  }

  void _showTabShortcuts(BuildContext context, int index) {
    HapticFeedback.selectionClick();
    final actions = switch (index) {
      0 => [
        (
          'Run a scan',
          Icons.radar_rounded,
          () {
            controller.setTab(0);
            controller.runQuickScan();
          },
        ),
        (
          'Review cleanup',
          Icons.cleaning_services_rounded,
          () => controller.setTab(1),
        ),
      ],
      1 => [
        (
          'Scan storage',
          Icons.radar_rounded,
          () {
            controller.setTab(0);
            controller.runQuickScan();
          },
        ),
        ('Open Clean hub', Icons.dashboard_rounded, () => controller.setTab(1)),
      ],
      2 => [
        (
          'Open schedules',
          Icons.calendar_today_rounded,
          () => controller.setTab(2),
        ),
        ('Go to settings', Icons.settings_rounded, () => controller.setTab(3)),
      ],
      _ => [
        (
          'Open protected paths',
          Icons.shield_outlined,
          () => controller.setTab(3),
        ),
        (
          'Open Clean hub',
          Icons.cleaning_services_rounded,
          () => controller.setTab(1),
        ),
      ],
    };
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Text(
                  '${['Home', 'Clean', 'Schedule', 'Settings'][index]} shortcuts',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              for (final action in actions)
                ListTile(
                  minTileHeight: 48,
                  leading: Icon(action.$2),
                  title: Text(action.$1),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    action.$3();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
