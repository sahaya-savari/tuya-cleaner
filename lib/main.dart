import 'package:flutter/material.dart';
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
import 'widgets/quick_action_sheet.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleShortcutAction());
  }

  Future<void> _handleShortcutAction() async {
    try {
      final action = await _shortcutChannel
          .invokeMethod<String>('getInitialShortcutAction');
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
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navKey,
      navigatorObservers: [_snackObserver],
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: SiftixTheme.light(),
      home: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final showOnboarding =
              _controller.onboardingLoaded && !_controller.onboardingDone;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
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

  CleanerController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastTab = controller.activeTab;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (_lastTab != controller.activeTab) {
          _lastTab = controller.activeTab;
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
                duration: const Duration(milliseconds: 2400),
                backgroundColor: SiftixColors.ink,
                margin: const EdgeInsets.fromLTRB(20, 0, 20, 92),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                content: Text(
                  toast,
                  style: const TextStyle(
                    color: Colors.white,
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
          ScheduleScreen(key: const ValueKey('schedule'), controller: controller),
          DevicesSettingsScreen(
            key: const ValueKey('devices'),
            controller: controller,
          ),
        ];

        return Scaffold(
          backgroundColor: const Color(0xFFE7E5DF),
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth > 540;
              final appBody = Container(
                width: isWide ? 430 : double.infinity,
                height: isWide ? constraints.maxHeight.clamp(680, 920) : double.infinity,
                decoration: BoxDecoration(
                  color: SiftixColors.canvas,
                  borderRadius: isWide ? BorderRadius.circular(36) : BorderRadius.zero,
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
                      IndexedStack(
                        index: controller.activeTab,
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
                                  SiftixColors.canvas.withValues(alpha: 0.0),
                                  SiftixColors.canvas.withValues(alpha: 0.88),
                                  SiftixColors.canvas,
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
        );
      },
    );
  }
}
