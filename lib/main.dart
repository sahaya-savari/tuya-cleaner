import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/cleaner_screen.dart';
import 'screens/devices_settings_screen.dart';
import 'screens/home_screen.dart';
import 'screens/schedule_screen.dart';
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

class _SiftixAppState extends State<SiftixApp> {
  final CleanerController _controller = CleanerController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: SiftixTheme.light(),
      home: _SiftixShell(controller: _controller),
    );
  }
}

class _SiftixShell extends StatelessWidget {
  const _SiftixShell({required this.controller});

  final CleanerController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final toast = controller.lastToastMessage;
        if (toast != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            controller.clearToast();
            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                duration: const Duration(milliseconds: 2200),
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
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: pages[controller.activeTab],
                      ),
                      // Subtle bottom fade behind floating navigation pill
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 112,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  SiftixColors.canvas.withValues(alpha: 0.0),
                                  SiftixColors.canvas.withValues(alpha: 0.92),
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
