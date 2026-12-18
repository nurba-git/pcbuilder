import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../l10n/tr.dart';
import '../models/pc_build.dart';
import '../models/service_request.dart';
import '../providers/auth_provider.dart';
import '../providers/saved_builds_provider.dart';
import '../providers/service_provider.dart';
import '../routes/app_router.dart';
import '../services/api_service.dart' show ApiException;
import '../themes/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/error_widget.dart';
import '../widgets/ui.dart';

String _day(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Screens of the service center connection. They need an account there, so
/// every page is wrapped in [ServiceGate].
class ServiceGate extends StatelessWidget {
  const ServiceGate({super.key, required this.title, required this.builder});

  final String title;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final service = context.watch<ServiceProvider>();
    return Scaffold(
      appBar: AppBar(
        title: TrText(title),
        leading: ModalRoute.of(context)?.canPop ?? false
            ? null
            : CloseButton(onPressed: () => context.go(AppRoutes.home)),
      ),
      body: !service.isAvailable
          ? const EmptyState(
              icon: Icons.build_outlined,
              title: 'Not available in this build',
              message: 'The address of the service center is not configured. See “Service center” in README.',
            )
          : service.isSignedIn
          ? builder(context)
          : const _SignInForm(),
    );
  }
}

/// Reloads while the page is open, so a new status appears by itself.
class _AutoRefresh extends StatefulWidget {
  const _AutoRefresh({required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<_AutoRefresh> createState() => _AutoRefreshState();
}

class _AutoRefreshState extends State<_AutoRefresh> with WidgetsBindingObserver {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused) widget.onRefresh();
    });
    widget.onRefresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.onRefresh();
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(onRefresh: widget.onRefresh, child: widget.child);
}

class _SignInForm extends StatefulWidget {
  const _SignInForm();

  @override
  State<_SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<_SignInForm> {
  final _form = GlobalKey<FormState>();
  late final _account = context.read<AuthProvider>().account;
  late final _name = TextEditingController(text: _account?.name);
  late final _email = TextEditingController(text: _account?.email);
  final _password = TextEditingController();
  bool _creating = true;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    final service = context.read<ServiceProvider>();
    String? message;
    var creating = _creating;
    try {
      if (!_creating) {
        await service.signIn(_email.text, _password.text);
      } else if (!await service.signUp(_name.text, _email.text, _password.text)) {
        message = 'Open the link in the email we sent you, then sign in.';
        creating = false;
      }
    } on ApiException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _creating = creating;
      _message = message;
    });
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(Insets.screen),
    children: [
      TrText(_creating ? 'Create a service account' : 'Sign in to the service center', style: context.text.titleMedium),
      const SizedBox(height: Insets.xs),
      TrText(
        'A technician needs to know whose computer it is. This online account is separate from the one on this phone.',
        style: context.text.bodySmall,
      ),
      const SizedBox(height: Insets.xl),
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_creating) ...[
              TextFormField(
                controller: _name,
                decoration: InputDecoration(labelText: tr('Name')),
                validator: AuthProvider.validateName,
              ),
              const SizedBox(height: Insets.lg),
            ],
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(labelText: tr('Email')),
              validator: AuthProvider.validateEmail,
            ),
            const SizedBox(height: Insets.lg),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(labelText: tr('Password')),
              validator: AuthProvider.validatePassword,
              onFieldSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
      if (_message != null) ...[
        const SizedBox(height: Insets.md),
        TrText(_message!, style: context.text.bodyMedium?.copyWith(color: context.tokens.error)),
      ],
      const SizedBox(height: Insets.xl),
      FilledButton(onPressed: _busy ? null : _submit, child: TrText(_creating ? 'Create account' : 'Sign in')),
      const SizedBox(height: Insets.sm),
      TextButton(
        onPressed: _busy
            ? null
            : () => setState(() {
                _creating = !_creating;
                _message = null;
              }),
        child: TrText(_creating ? 'I already have a service account' : 'Create a service account'),
      ),
    ],
  );
}

/// Settings > Assembly requests.
class ServiceRequestsScreen extends StatelessWidget {
  const ServiceRequestsScreen({super.key});

  @override
  Widget build(BuildContext context) => ServiceGate(
    title: 'Assembly requests',
    builder: (context) {
      final service = context.watch<ServiceProvider>();
      final requests = service.requests;
      return _AutoRefresh(
        onRefresh: service.refresh,
        child: !service.isLoaded
            ? service.error == null
                  ? const Center(child: CircularProgressIndicator())
                  : AppErrorWidget(message: service.error!, onRetry: service.refresh)
            : requests.isEmpty
            ? EmptyState(
                icon: Icons.build_outlined,
                title: 'No requests yet',
                message: 'Open a saved build and choose “Request assembly”.',
                action: FilledButton(
                  onPressed: () => context.go(AppRoutes.savedBuilds),
                  child: const TrText('Saved builds'),
                ),
              )
            : ListView(
                children: [
                  if (service.error != null) InlineNotice(icon: Icons.cloud_off_rounded, text: service.error!),
                  DividedColumn(
                    children: [
                      for (final r in requests)
                        ListTile(
                          title: TrText(r.computerName),
                          subtitle: TrText('${tr(r.statusLabel)}\n${r.displayId} · ${_day(r.createdAt)}'),
                          trailing: TrText(Formatters.kzt(r.totalCost), style: AppText.price(context, size: 15)),
                          onTap: () => context.push(AppRoutes.serviceRequest(r.id)),
                        ),
                    ],
                  ),
                ],
              ),
      );
    },
  );
}

/// Sends a saved build to the service center.
class RequestAssemblyScreen extends StatelessWidget {
  const RequestAssemblyScreen({super.key, required this.buildId});

  final String buildId;

  @override
  Widget build(BuildContext context) => ServiceGate(
    title: 'Request assembly',
    builder: (context) {
      final pcBuild = context.watch<SavedBuildsProvider>().findById(buildId);
      return pcBuild == null || pcBuild.isEmpty
          ? const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'Nothing to send',
              message: 'The build was deleted or has no components.',
            )
          : _RequestForm(pcBuild);
    },
  );
}

class _RequestForm extends StatefulWidget {
  const _RequestForm(this.pcBuild);

  final PcBuild pcBuild;

  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  /// Created once per form: pressing "Send" again after a lost connection
  /// repeats the same request instead of creating a second one.
  final String _id = _newUuid();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  final _address = TextEditingController();
  bool _delivery = false;
  String _time = _times.first;
  bool _busy = false;

  static const _times = ['Any time', 'Morning, 10:00–14:00', 'Afternoon, 14:00–18:00', 'Evening, 18:00–21:00'];
  String? _error;

  static String _newUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  @override
  void dispose() {
    _phone.dispose();
    _notes.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_delivery && _address.text.trim().length < 5) {
      return setState(() => _error = 'Enter the delivery address: street, house and flat.');
    }
    if (_delivery && _phone.text.trim().isEmpty) {
      return setState(() => _error = 'The courier needs your phone number.');
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final router = GoRouter.of(context);
    try {
      final request = await context.read<ServiceProvider>().send(
        _id,
        widget.pcBuild,
        phone: _phone.text,
        notes: _notes.text,
        deliveryAddress: _delivery ? _address.text : null,
        deliveryTime: _delivery ? _time : null,
      );
      if (mounted) router.pushReplacement(AppRoutes.serviceRequest(request.id));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.pcBuild;
    return ListView(
      padding: const EdgeInsets.all(Insets.screen),
      children: [
        TrText(b.name, style: context.text.titleMedium),
        const SizedBox(height: Insets.sm),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
          child: DividedColumn(
            children: [
              for (final MapEntry(key: category, value: product) in b.components.entries)
                KeyValueRow(label: category.label, value: product.name),
              KeyValueRow(label: 'Components', value: Formatters.kzt(b.totalPrice), emphasize: true),
            ],
          ),
        ),
        const SizedBox(height: Insets.sm),
        TrText(
          tr(
            _delivery
                ? 'The service center adds the price of the assembly and the delivery. You see the total after sending.'
                : 'The service center adds the price of the assembly. You see the total after sending.',
          ),
          style: context.text.bodySmall,
        ),
        const SizedBox(height: Insets.xl),
        TrText('How do you get the computer?', style: context.text.titleSmall),
        const SizedBox(height: Insets.sm),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.storefront_outlined), label: TrText('Pickup')),
            ButtonSegment(value: true, icon: Icon(Icons.local_shipping_outlined), label: TrText('Delivery')),
          ],
          selected: {_delivery},
          onSelectionChanged: _busy ? null : (value) => setState(() => _delivery = value.first),
        ),
        if (_delivery) ...[
          const SizedBox(height: Insets.lg),
          TextField(
            controller: _address,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: tr('Address'), hintText: tr('Street, house, flat')),
          ),
          const SizedBox(height: Insets.lg),
          DropdownButtonFormField<String>(
            initialValue: _time,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('Convenient time')),
            items: [for (final t in _times) DropdownMenuItem(value: t, child: TrText(t))],
            onChanged: (value) => setState(() => _time = value ?? _times.first),
          ),
        ],
        const SizedBox(height: Insets.lg),
        TextField(
          controller: _phone,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(labelText: tr(_delivery ? 'Phone for the courier' : 'Phone (optional)')),
        ),
        const SizedBox(height: Insets.lg),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: tr('Wishes for the technician (optional)')),
        ),
        if (_error != null) ...[
          const SizedBox(height: Insets.md),
          TrText(_error!, style: context.text.bodyMedium?.copyWith(color: context.tokens.error)),
        ],
        const SizedBox(height: Insets.xl),
        FilledButton(onPressed: _busy ? null : _send, child: TrText(_busy ? 'Sending…' : 'Send request')),
      ],
    );
  }
}

/// Status, price and history of one request.
class ServiceRequestScreen extends StatelessWidget {
  const ServiceRequestScreen({super.key, required this.requestId});

  final String requestId;

  @override
  Widget build(BuildContext context) => ServiceGate(title: 'Request', builder: (context) => _RequestDetails(requestId));
}

class _RequestDetails extends StatefulWidget {
  const _RequestDetails(this.id);

  final String id;

  @override
  State<_RequestDetails> createState() => _RequestDetailsState();
}

class _RequestDetailsState extends State<_RequestDetails> {
  List<RequestEvent> _history = [];
  DigitalPassport? _passport;

  Future<void> _load() async {
    final service = context.read<ServiceProvider>();
    await service.refresh();
    try {
      final history = await service.api.fetchHistory(widget.id);
      final passport = await service.api.fetchPassport(orderId: widget.id);
      if (mounted) {
        setState(() {
          _history = history;
          _passport = passport;
        });
      }
    } on ApiException {
      return; // the provider already shows the connection error
    } on FormatException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = context.watch<ServiceProvider>();
    final r = service.findById(widget.id);
    return _AutoRefresh(
      onRefresh: _load,
      child: r == null
          ? service.isLoaded
                ? const EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'Request not found',
                    message: 'It does not exist or belongs to another account.',
                  )
                : service.error != null
                ? AppErrorWidget(message: service.error!, onRetry: _load)
                : const Center(child: CircularProgressIndicator())
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(Insets.screen),
              children: [
                if (service.error != null) InlineNotice(icon: Icons.cloud_off_rounded, text: service.error!),
                TrText(r.computerName, style: context.text.titleLarge),
                const SizedBox(height: Insets.xs),
                TrText(r.statusLabel, style: context.text.titleMedium?.copyWith(color: context.colors.primary)),
                if (r.cancelReason != null) TrText(tr('Reason: {0}', [r.cancelReason]), style: context.text.bodyMedium),
                if (!r.status.isClosed) ...[
                  const SizedBox(height: Insets.md),
                  ThinBar(value: (r.status.index + 1) / (RequestStatus.completed.index + 1)),
                ],
                if (r.isDelivery) ...[const SizedBox(height: Insets.lg), _DeliveryCard(r)],
                if (_passport != null) ...[
                  const SizedBox(height: Insets.lg),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: const TrText('Digital PC Passport'),
                      subtitle: TrText(_passport!.code),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push(AppRoutes.passport(_passport!.code)),
                    ),
                  ),
                ],
                const SizedBox(height: Insets.lg),
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
                  child: DividedColumn(
                    children: [
                      KeyValueRow(label: 'Number', value: r.displayId),
                      KeyValueRow(label: 'Sent', value: Formatters.dateTime(r.createdAt)),
                      KeyValueRow(label: 'Technician', value: r.technicianName ?? 'Not assigned yet'),
                      KeyValueRow(
                        label: 'Estimated completion',
                        value: r.deadline == null ? 'Not set yet' : _day(r.deadline!),
                      ),
                      KeyValueRow(label: 'Components', value: Formatters.kzt(r.componentCost)),
                      KeyValueRow(label: 'Service', value: Formatters.kzt(r.serviceCost - r.deliveryFee)),
                      if (r.isDelivery) KeyValueRow(label: 'Delivery', value: Formatters.kzt(r.deliveryFee)),
                      if (r.discount > 0) KeyValueRow(label: 'Discount', value: Formatters.kzt(-r.discount)),
                      KeyValueRow(label: 'Total', value: Formatters.kzt(r.totalCost), emphasize: true),
                      KeyValueRow(label: 'Payment', value: r.isPaid ? 'Paid' : 'Not paid'),
                    ],
                  ),
                ),
                for (final (title, text) in [
                  ('Your wishes', r.notes),
                  ('Message from the technician', r.technicianNotes),
                ])
                  if (text.isNotEmpty) ...[
                    const SizedBox(height: Insets.lg),
                    TrText(title, style: context.text.titleSmall),
                    TrText(text, style: context.text.bodyMedium),
                  ],
                if (_history.isNotEmpty) ...[
                  const SizedBox(height: Insets.xl),
                  TrText('History', style: context.text.titleMedium),
                  for (final e in _history.reversed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: TrText(e.status.label),
                      subtitle: TrText([Formatters.dateTime(e.at), ?e.note].join('\n')),
                    ),
                ],
              ],
            ),
    );
  }
}

/// Where the computer goes; after the handover, the courier's photo.
class _DeliveryCard extends StatefulWidget {
  const _DeliveryCard(this.request);

  final ServiceRequest request;

  @override
  State<_DeliveryCard> createState() => _DeliveryCardState();
}

class _DeliveryCardState extends State<_DeliveryCard> {
  Future<Uint8List>? _photo;
  String? _photoPath;

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final path = r.deliveryPhoto;
    if (path != _photoPath) {
      _photoPath = path;
      _photo = path == null ? null : context.read<ServiceProvider>().api.fetchDeliveryPhoto(path);
    }
    final note = switch (r.status) {
      RequestStatus.delivering => 'The courier is on the way.',
      RequestStatus.completed =>
        r.deliveredAt == null ? 'Delivered.' : tr('Delivered {0}.', [Formatters.dateTime(r.deliveredAt!)]),
      RequestStatus.cancelled => 'The request was cancelled.',
      _ => 'The courier brings the computer after the quality control.',
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: const Icon(Icons.local_shipping_outlined),
            title: TrText(r.deliveryAddress ?? 'Delivery'),
            subtitle: TrText([?r.deliveryTime, note].join('\n')),
          ),
          if (_photo != null)
            FutureBuilder<Uint8List>(
              future: _photo,
              builder: (context, snapshot) => AspectRatio(
                aspectRatio: 4 / 3,
                child: snapshot.hasData
                    ? Image.memory(
                        snapshot.data!,
                        fit: BoxFit.cover,
                        semanticLabel: tr('Photo of the delivered computer'),
                      )
                    : Center(
                        child: snapshot.hasError
                            ? TrText('The photo could not be loaded.', style: context.text.bodySmall)
                            : const CircularProgressIndicator(),
                      ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Digital PC Passport, also opened by narxoz://service/passport/CODE.
class PassportScreen extends StatelessWidget {
  const PassportScreen({super.key, required this.code});

  final String code;

  @override
  Widget build(BuildContext context) =>
      ServiceGate(title: 'PC Passport', builder: (context) => _Passport(code.toUpperCase()));
}

class _Passport extends StatefulWidget {
  const _Passport(this.code);

  final String code;

  @override
  State<_Passport> createState() => _PassportState();
}

class _PassportState extends State<_Passport> {
  late Future<(DigitalPassport, PassportExtras)?> _future = _load();

  Future<(DigitalPassport, PassportExtras)?> _load() async {
    final api = context.read<ServiceProvider>().api;
    final passport = await api.fetchPassport(code: widget.code);
    return passport == null ? null : (passport, await api.fetchPassportExtras(passport.id));
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) {
        return AppErrorWidget(
          message: '${snapshot.error}',
          onRetry: () => setState(() {
            _future = _load();
          }),
        );
      }
      final data = snapshot.data;
      if (data == null) {
        return const EmptyState(
          icon: Icons.lock_outline_rounded,
          title: 'Passport not available',
          message: 'It does not exist, or it belongs to another account.',
        );
      }
      return _content(context, data.$1, data.$2);
    },
  );

  Widget _content(BuildContext context, DigitalPassport p, PassportExtras extras) {
    Widget section(String title, List<Widget> rows) => Padding(
      padding: const EdgeInsets.only(top: Insets.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TrText(title, style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: Insets.lg),
            child: DividedColumn(children: rows),
          ),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.all(Insets.screen),
      children: [
        TrText(p.computerName, style: context.text.titleLarge),
        SelectableText(p.code, style: AppText.spec(context)),
        section('Assembly', [
          if (p.assembledOn != null) KeyValueRow(label: 'Date', value: _day(p.assembledOn!)),
          KeyValueRow(label: 'Technician', value: p.technicianName),
          KeyValueRow(
            label: 'Next maintenance',
            value: p.nextMaintenance == null ? 'Not planned' : _day(p.nextMaintenance!),
          ),
        ]),
        section('Components', [
          for (final c in p.components)
            KeyValueRow(label: c.category, value: [c.name, if (c.serial != null) 'S/N ${c.serial}'].join('\n')),
        ]),
        section('Quality control', [
          for (final t in p.tests)
            KeyValueRow(
              label: t.name,
              value: [
                t.status.isEmpty ? '' : t.status[0].toUpperCase() + t.status.substring(1),
                t.value,
                if (t.isSample) 'sample data',
              ].where((s) => s.isNotEmpty).join(' · '),
            ),
        ]),
        if (extras.warranties.isNotEmpty)
          section('Warranty', [
            for (final w in extras.warranties)
              KeyValueRow(label: w.title, value: w.until == null ? '' : tr('until {0}', [_day(w.until!)])),
          ]),
        if (extras.visits.isNotEmpty)
          section('Service history', [
            for (final v in extras.visits) KeyValueRow(label: v.date == null ? '' : _day(v.date!), value: v.services),
          ]),
        if (p.recommendations.isNotEmpty) ...[
          const SizedBox(height: Insets.xl),
          TrText('Recommendations', style: context.text.titleMedium),
          const SizedBox(height: Insets.sm),
          TrText(p.recommendations, style: context.text.bodyMedium),
        ],
      ],
    );
  }
}
