import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../providers/auth_provider.dart';
import '../providers/language_provider.dart';
import '../providers/product_provider.dart';
import '../providers/security_provider.dart';
import '../providers/service_provider.dart';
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
    final language = context.watch<LanguageProvider>();
    final products = context.watch<ProductProvider>();
    final security = context.watch<SecurityProvider>();
    final account = context.watch<AuthProvider>().account;
    final service = context.watch<ServiceProvider>();

    Widget group(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: Insets.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: Insets.xs, bottom: Insets.sm),
            child: TrText(title, style: AppText.caption(context)),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: DividedColumn(children: children),
          ),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const TrText('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Insets.screen, Insets.sm, Insets.screen, Insets.xxl),
        children: [
          if (account != null)
            group('Account', [
              ListTile(title: TrText(account.name), subtitle: TrText(account.email)),
              ListTile(
                title: const TrText('Log out'),
                trailing: const Icon(Icons.logout_rounded),
                onTap: () => _logout(context),
              ),
            ]),
          if (service.isAvailable)
            group('Service center', [
              ListTile(
                title: const TrText('Assembly requests'),
                subtitle: TrText(service.isSignedIn ? 'Status and PC passports' : 'Sign in to send a build'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push(AppRoutes.serviceRequests),
              ),
              if (service.isSignedIn)
                ListTile(
                  title: const TrText('Sign out of the service center'),
                  onTap: () => context.read<ServiceProvider>().signOut(),
                ),
            ]),
          group('Appearance', [
            Padding(
              padding: const EdgeInsets.all(Insets.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TrText('Theme', style: context.text.bodyLarge),
                  const SizedBox(height: Insets.md),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: TrText('System')),
                      ButtonSegment(value: ThemeMode.light, label: TrText('Light')),
                      ButtonSegment(value: ThemeMode.dark, label: TrText('Dark')),
                    ],
                    selected: {theme.mode},
                    showSelectedIcon: false,
                    // read: an action, not a subscription.
                    onSelectionChanged: (s) => context.read<ThemeProvider>().setMode(s.first),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Insets.lg, 0, Insets.lg, Insets.md),
              // Each language is written in itself, so anyone can find their own.
              child: DropdownButtonFormField<AppLanguage?>(
                initialValue: language.choice,
                isExpanded: true,
                decoration: InputDecoration(labelText: tr('Language')),
                onChanged: language.choose,
                items: [
                  const DropdownMenuItem(value: null, child: TrText('As the phone')),
                  for (final option in AppLanguage.values) DropdownMenuItem(value: option, child: Text(option.label)),
                ],
              ),
            ),
            const ListTile(
              title: TrText('Currency'),
              subtitle: TrText('Kazakhstani tenge (₸). Catalog prices are demonstration values.'),
              trailing: TrText('KZT'),
            ),
          ]),
          group('Data', [
            ListTile(
              title: const TrText('Component catalog'),
              subtitle: TrText(
                [
                  tr('Components: {0}', [products.products.length]),
                  tr(products.isFromCache ? 'cached' : 'live'),
                  if (products.cacheTime != null) Formatters.dateTime(products.cacheTime!),
                ].join(' · '),
              ),
              trailing: IconButton(
                tooltip: tr('Reload from API'),
                icon: const Icon(Icons.refresh_rounded),
                onPressed: () => context.read<ProductProvider>().loadProducts(),
              ),
            ),
            ListTile(
              title: const TrText('Clear cached data'),
              subtitle: const TrText('Removes the offline catalog copy. Builds and favorites are kept.'),
              onTap: () async {
                await context.read<ProductProvider>().clearCache();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: TrText('Catalog cache cleared')));
                }
              },
            ),
            ListTile(
              title: const TrText('Favorites'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(AppRoutes.favorites),
            ),
          ]),
          group('Privacy', [
            SwitchListTile(
              title: const TrText('PIN for saved builds'),
              subtitle: const TrText('Stored encrypted with flutter_secure_storage.'),
              value: security.hasPin,
              onChanged: (enable) => enable ? _setPin(context) : _removePin(context),
            ),
            if (security.hasPin)
              ListTile(
                title: const TrText('Lock now'),
                onTap: () {
                  context.read<SecurityProvider>().lock();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: TrText('Saved builds locked')));
                },
              ),
          ]),
          group('About', [
            ListTile(
              title: const TrText('${AppInfo.name} ${AppInfo.version}'),
              subtitle: const TrText(AppInfo.tagline),
              onTap: () => showAboutDialog(
                context: context,
                applicationName: AppInfo.name,
                applicationVersion: AppInfo.version,
                children: const [
                  TrText(
                    'Choose PC parts, check compatibility, stay within budget and generate builds with a '
                    'transparent rule-based algorithm.',
                  ),
                ],
              ),
            ),
            const ListTile(
              title: TrText('Developer'),
              subtitle: TrText('${AppInfo.developer} · ${AppInfo.university}'),
            ),
            ListTile(
              title: const TrText('Deep link example'),
              subtitle: const Text('${AppInfo.deepLinkScheme}://store/product/cpu_001'),
              onTap: () => context.push(AppRoutes.product('cpu_001')),
            ),
            const ListTile(
              title: TrText('API endpoint'),
              subtitle: TrText(ApiConfig.productsUrl, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ]),
        ],
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final router = GoRouter.of(context);
    final auth = context.read<AuthProvider>();
    context.read<SecurityProvider>().lock();
    // The next person on this phone must not see these requests.
    await context.read<ServiceProvider>().signOut();
    await auth.logout();
    router.go(AppRoutes.auth);
  }

  Future<void> _setPin(BuildContext context) async {
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => TextControllerScope(
        builder: (context, controller) => AlertDialog(
          title: const TrText('Create a 4-digit PIN'),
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
            TextButton(onPressed: () => Navigator.pop(context), child: const TrText('Cancel')),
            FilledButton(
              onPressed: () {
                if (SecurityProvider.isValidPin(controller.text)) Navigator.pop(context, controller.text);
              },
              child: const TrText('Save'),
            ),
          ],
        ),
      ),
    );
    if (pin == null || !context.mounted) return;
    await context.read<SecurityProvider>().setPin(pin);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: TrText('PIN saved securely')));
    }
  }

  Future<void> _removePin(BuildContext context) async {
    final security = context.read<SecurityProvider>();
    if (!security.isUnlocked) {
      context.go(AppRoutes.savedBuilds);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: TrText('Unlock with your PIN first')));
      return;
    }
    await security.removePin();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: TrText('PIN removed')));
    }
  }
}
