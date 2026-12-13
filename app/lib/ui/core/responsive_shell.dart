import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/user_role.dart';
import '../features/auth/view_models/auth_controller.dart';
import 'apk_download_banner.dart';

class NavItem {
  const NavItem({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

List<NavItem> navItemsForRole(UserRole role) {
  final items = <NavItem>[
    const NavItem(
      path: '/',
      label: 'Ringkasan',
      icon: Icons.dashboard_outlined,
      selectedIcon: Icons.dashboard,
    ),
    const NavItem(
      path: '/transactions',
      label: 'Transaksi',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
    ),
    const NavItem(
      path: '/reports',
      label: 'Laporan',
      icon: Icons.assessment_outlined,
      selectedIcon: Icons.assessment,
    ),
  ];

  if (role != UserRole.anggota) {
    items.add(
      const NavItem(
        path: '/periods',
        label: 'Periode',
        icon: Icons.event_available_outlined,
        selectedIcon: Icons.event_available,
      ),
    );
  }

  if (role.canViewAuditLogs) {
    items.add(
      const NavItem(
        path: '/audit',
        label: 'Audit',
        icon: Icons.verified_user_outlined,
        selectedIcon: Icons.verified_user,
      ),
    );
  }

  if (role.canManageUsers) {
    items.add(
      const NavItem(
        path: '/manage',
        label: 'Kelola',
        icon: Icons.admin_panel_settings_outlined,
        selectedIcon: Icons.admin_panel_settings,
      ),
    );
  }

  items.add(
    const NavItem(
      path: '/security',
      label: 'Keamanan',
      icon: Icons.security_outlined,
      selectedIcon: Icons.security,
    ),
  );

  return items;
}

class ResponsiveShell extends ConsumerWidget {
  const ResponsiveShell({
    required this.location,
    required this.child,
    super.key,
  });

  final String location;
  final Widget child;

  static const double desktopBreakpoint = 840;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).user;
    if (user == null) {
      return Scaffold(body: child);
    }

    final items = navItemsForRole(user.role);
    final selectedIndex = _resolveSelectedIndex(items, location);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= desktopBreakpoint;
        if (isWide) {
          return _buildDesktopLayout(context, user.fullName, user.role, items, selectedIndex);
        }
        return _buildMobileLayout(context, user.fullName, user.role, items, selectedIndex);
      },
    );
  }

  int _resolveSelectedIndex(List<NavItem> items, String currentLocation) {
    for (var i = items.length - 1; i >= 0; i--) {
      final path = items[i].path;
      if (path == '/' && currentLocation == '/') return i;
      if (path != '/' && currentLocation.startsWith(path)) return i;
    }
    return 0;
  }

  Widget _buildDesktopLayout(
    BuildContext context,
    String fullName,
    UserRole role,
    List<NavItem> items,
    int selectedIndex,
  ) {
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            extended: true,
            minExtendedWidth: 220,
            backgroundColor: Colors.white,
            selectedIndex: selectedIndex,
            onDestinationSelected: (idx) => context.go(items[idx].path),
            leading: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryRed,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        AppConfig.appName,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    role.label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.primaryRed,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            destinations: items
                .map(
                  (item) => NavigationRailDestination(
                    icon: Icon(item.icon),
                    selectedIcon: Icon(item.selectedIcon, color: AppTheme.primaryRed),
                    label: Text(item.label),
                  ),
                )
                .toList(),
            trailing: const Expanded(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: ApkDownloadCard(compact: true),
              ),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(
    BuildContext context,
    String fullName,
    UserRole role,
    List<NavItem> items,
    int selectedIndex,
  ) {
    // Keep mobile BottomNavigationBar clean (max 5 items; overflow accessible via drawer)
    final visibleTabs = items.length <= 5 ? items : items.sublist(0, 4);
    final overflowItems = items.length <= 5 ? const <NavItem>[] : items.sublist(4);
    final bottomIndex =
        selectedIndex < visibleTabs.length ? selectedIndex : visibleTabs.length;

    return Scaffold(
      drawer: overflowItems.isEmpty
          ? null
          : Drawer(
              child: SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      color: AppTheme.primaryRed,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            AppConfig.appName,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$fullName · ${role.label}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (final item in items)
                      ListTile(
                        leading: Icon(
                          location == item.path ? item.selectedIcon : item.icon,
                          color: location == item.path ? AppTheme.primaryRed : null,
                        ),
                        title: Text(item.label),
                        selected: location == item.path,
                        onTap: () {
                          Navigator.of(context).pop();
                          context.go(item.path);
                        },
                      ),
                  ],
                ),
              ),
            ),
      body: child,
      bottomNavigationBar: Builder(
        builder: (scaffoldCtx) => NavigationBar(
          selectedIndex: bottomIndex,
          onDestinationSelected: (idx) {
            if (overflowItems.isNotEmpty && idx == visibleTabs.length) {
              Scaffold.of(scaffoldCtx).openDrawer();
              return;
            }
            context.go(visibleTabs[idx].path);
          },
          destinations: [
            for (final item in visibleTabs)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.selectedIcon, color: AppTheme.primaryRed),
                label: item.label,
              ),
            if (overflowItems.isNotEmpty)
              const NavigationDestination(
                icon: Icon(Icons.menu),
                selectedIcon: Icon(Icons.menu_open, color: AppTheme.primaryRed),
                label: 'Menu',
              ),
          ],
        ),
      ),
    );
  }
}
