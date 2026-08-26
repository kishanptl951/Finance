import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/auth/auth_provider.dart';
import 'features/auth/login_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/loans/borrower_list_screen.dart';
import 'features/fds/fd_list_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/settings_screen.dart' as settings_view;
import 'features/lock/lock_provider.dart';
import 'features/lock/lock_screen.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/app_colors.dart';

class MainNavigationApp extends ConsumerWidget {
  const MainNavigationApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final lockState = ref.watch(lockProvider);
    final themeMode = ref.watch(settings_view.themeModeProvider);

    return MaterialApp(
      title: 'Finance Portfolio Manager',
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      debugShowCheckedModeBanner: false,
      home: _buildHome(authState, lockState),
    );
  }

  Widget _buildHome(AuthState authState, AppLockState lockState) {
    // Show a splash/loading screen while checking token validity on startup
    if (authState.isLoading && !authState.isAuthenticated) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.account_balance_wallet, size: 80, color: AppColors.primaryLight),
              SizedBox(height: 24),
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Verifying session...', style: TextStyle(color: AppColors.textSecondaryLight)),
            ],
          ),
        ),
      );
    }

    if (authState.isAuthenticated) {
      if (lockState.isAppLocked) {
        return const LockScreen();
      }
      return const AppMainShell();
    }

    return const LoginScreen();
  }
}

class AppMainShell extends StatefulWidget {
  const AppMainShell({super.key});

  @override
  State<AppMainShell> createState() => _AppMainShellState();
}

class _AppMainShellState extends State<AppMainShell> with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      // Lock the app if they leave it
      final lockProviderNotifier = ProviderScope.containerOf(context).read(lockProvider.notifier);
      lockProviderNotifier.lockApp();
    }
  }

  final List<Widget> _screens = const [
    DashboardScreen(),
    BorrowerListScreen(),
    FDListScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Borrowers',
          ),
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'FDs',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
