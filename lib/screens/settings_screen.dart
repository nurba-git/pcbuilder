import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/product_provider.dart';
import '../providers/security_provider.dart';
import '../providers/theme_provider.dart';
import '../routes/app_router.dart';
import '../themes/app_theme.dart';
import '../utils/constants.dart';
import '../utils/formatters.dart';
import '../widgets/text_controller_scope.dart';
import '../widgets/ui.dart';

/// Screen 8 — Settings: account, appearance, data, privacy, about.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final products = context.watch<ProductProvider>();
    final security = context.watch<SecurityProvider>();
    final account = context.watch<AuthProvider>().account;

    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: Insets.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: Insets.xs, bottom: Insets.sm),
            child: Text(title, style: AppText.caption(context)),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: DividedColumn(children: children),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.sm, Insets.screen, Insets.xxl),
        children: [
          if (account != null)
            group('Account', [
              ListTile(title: Text(account.name), subtitle: Text(account.email)),
              ListTile(
                title: const Text('Log out'),
                trailing: const Icon(Icons.logout_rounded),
                onTap: () => _logout(context),
              ),
            ]),
          group('Appearance', [
            Padding(
              padding: const EdgeInsets.all(Insets.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Theme', style: context.text.bodyLarge),
                  const SizedBox(height: Insets.md),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('System')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Light')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Dark')),
                    ],
                    selected: {theme.mode},
                    showSelectedIcon: false,
                    // read: an action, not a subscription.
                    onSelectionChanged: (s) => context.read<ThemeProvider>().setMode(s.first),
                  ),
                ],
              ),
            ),
            const ListTile(title: Text('Language'), trailing: Text('English')),
            const ListTile(
              title: Text('Currency'),
              subtitle: Text('Kazakhstani tenge (₸). Catalog prices are demonstration values.'),
              trailing: Text('KZT'),
            ),
          ]),
          group('Data', [
            ListTile(
              title: const Text('Component catalog'),
              subtitle: Text(
                '${products.products.length} components · ${products.isFromCache ? 'cached' : 'live'}'
                '${products.cacheTime != null ? ' · ${Formatters.dateTime(products.cacheTime!)}' : ''}',
              ),
              trailing: IconButton(
                tooltip: 'Reload from API',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => context.read<ProductProvider>().loadProducts(),
              ),
            ),
            ListTile(
              title: const Text('Clear cached data'),
              subtitle: const Text('Removes the offline catalog copy. Builds and favorites are kept.'),
              onTap: () async {
                await context.read<ProductProvider>().clearCache();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Catalog cache cleared')));
                }
              },
            ),
            ListTile(
              title: const Text('Favorites'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(AppRoutes.favorites),
            ),
          ]),
          group('Privacy', [
            SwitchListTile(
              title: const Text('PIN for saved builds'),
              subtitle: const Text('Stored encrypted with flutter_secure_storage.'),
              value: security.hasPin,
              onChanged: (enable) => enable ? _setPin(context) : _removePin(context),
            ),
            if (security.hasPin)
              ListTile(
                title: const Text('Lock now'),
                onTap: () {
                  context.read<SecurityProvider>().lock();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved builds locked')));
                },
              ),
          ]),
          group('About', [
            ListTile(
              title: const Text('${AppInfo.name} ${AppInfo.version}'),
              subtitle: const Text(AppInfo.tagline),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: AppInfo.name,
                applicationVersion: AppInfo.version,
                children: const [
                  Text(
                    'Choose PC parts, check compatibility, stay within budget and generate builds with a '
                    'transparent rule-based algorithm.',
                  ),
                ],
              ),
            ),
            const ListTile(title: Text('Developer'), subtitle: Text('${AppInfo.developer} · ${AppInfo.university}')),
            ListTile(
              title: const Text('Deep link example'),
              subtitle: const Text('${AppInfo.deepLinkScheme}://store/product/cpu_001'),
              onTap: () => context.push(AppRoutes.product('cpu_001')),
            ),
            const ListTile(
              title: Text('API endpoint'),
              subtitle: Text(ApiConfig.productsUrl, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ]),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final router = GoRouter.of(context);
    context.read<SecurityProvider>().lock();
    await context.read<AuthProvider>().logout();
    router.go(AppRoutes.auth);
  }

  Future<void> _setPin(BuildContext context) async {
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => TextControllerScope(
        builder: (context, controller) => AlertDialog(
          title: const Text('Create a 4-digit PIN'),
          content: TextField(
            controller: controller,
            autofocus: true,
            obscureText: true,
            maxLength: 4,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(hintText: '••••'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                if (SecurityProvider.isValidPin(controller.text)) Navigator.pop(context, controller.text);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (pin == null || !context.mounted) return;
    await context.read<SecurityProvider>().setPin(pin);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN saved securely')));
    }
  }

  Future<void> _removePin(BuildContext context) async {
    final security = context.read<SecurityProvider>();
    if (!security.isUnlocked) {
      context.go(AppRoutes.savedBuilds);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unlock with your PIN first')));
      return;
    }
    await security.removePin();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('PIN removed')));
    }
  }
}
