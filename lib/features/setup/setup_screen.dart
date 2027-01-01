import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../account_actions.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/fox_ess/fox_ess_client.dart';
import '../../core/api/fox_ess/fox_ess_models.dart';
import '../../core/api/solar_edge/solar_edge_client.dart';
import '../../core/data/app_settings.dart';
import '../../core/data/key_value_store.dart';
import '../../l10n/app_localizations.dart';
import '../../providers.dart';
import '../../shared/failure_texts.dart';
import '../../shared/section_card.dart';
import '../../shared/storage_guard.dart';
import '../../shared/where_to_find.dart';
import '../settings/language_screen.dart';
import 'disconnect_button.dart';

/// Collects the credentials and saves them only after both services accepted them.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _form = GlobalKey<FormState>();
  late final AppSettings? _current = ref.read(settingsProvider).value;
  late final _email = TextEditingController(text: _current?.solarEdge?.email);
  final _password = TextEditingController();
  late final _siteId = TextEditingController(text: _current?.solarEdge?.siteId);
  final _apiKey = TextEditingController();

  bool _isBusy = false;

  /// Put into words on screen, where the language can still change.
  String Function(AppLocalizations texts)? _problem;

  bool _wasChecked = false;
  Locale? _locale;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = Localizations.localeOf(context);
    final hasChanged = _locale != null && _locale != locale;
    _locale = locale;
    if (!hasChanged || !_wasChecked) return;
    // The fields keep the words of their last check.
    WidgetsBinding.instance.addPostFrameCallback((_) => _form.currentState?.validate());
  }

  @override
  void dispose() {
    for (final controller in [_email, _password, _siteId, _apiKey]) {
      controller.dispose();
    }
    super.dispose();
  }

  bool get _hasSolarEdge => [_email, _password, _siteId].any((c) => c.text.trim().isNotEmpty);

  /// Saved secrets are never shown again: an empty field keeps them. A password belongs to
  /// its email.
  String get _effectivePassword => _password.text.isNotEmpty
      ? _password.text
      : _email.text.trim() == _current?.solarEdge?.email
      ? _current?.solarEdge?.password ?? ''
      : '';
  String get _effectiveKey => switch (_apiKey.text.trim()) {
    '' => _current?.foxEss?.apiKey ?? '',
    final typed => typed,
  };
  bool get _hasFoxEss => _effectiveKey.isNotEmpty;

  /// Without the only service left there is nothing to show: for that, everything is erased.
  bool get _canDisconnect => _current?.solarEdge != null && _current?.foxEss != null;

  AppLocalizations get _texts => AppLocalizations.of(context);

  Future<void> _submit() async {
    _wasChecked = true;
    final isValid = _form.currentState?.validate() ?? false;
    if (!isValid) return setState(() => _problem = null);
    if (!_hasSolarEdge && !_hasFoxEss) {
      return setState(() => _problem = (texts) => texts.fillOneService);
    }
    setState(() {
      _isBusy = true;
      _problem = null;
    });
    try {
      final settings = await _checkedSettings();
      if (settings != null && mounted) await _save(settings);
    } on StorageException catch (e) {
      if (mounted) setState(() => _problem = (texts) => describeStorageFailure(e, texts));
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = (texts) => describeApiFailure(e, texts));
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Null when the user did not choose an inverter or left.
  Future<AppSettings?> _checkedSettings() async {
    final current = _current ?? const AppSettings();
    final checker = ref.read(accountCheckerProvider);
    final solarEdge = _hasSolarEdge
        ? SolarEdgeAccount(email: _email.text.trim(), password: _effectivePassword, siteId: _siteId.text.trim())
        : null;
    if (solarEdge != null) await checker.checkSolarEdge(solarEdge);
    if (!_hasFoxEss) return current.withAccounts(solarEdge: solarEdge, foxEss: null);

    final apiKey = _effectiveKey;
    final device = await _chooseDevice(await checker.foxDevices(apiKey));
    if (device == null) return null;
    return current.withAccounts(
      solarEdge: solarEdge,
      foxEss: FoxEssAccount(apiKey: apiKey, serial: device.serial),
    );
  }

  Future<FoxDevice?> _chooseDevice(List<FoxDevice> devices) async {
    if (devices.isEmpty) {
      throw const ResponseApiException(ApiService.foxEss, ApiFailure.noInverter);
    }
    if (!mounted) return null;
    if (devices.length == 1) return devices.first;
    return showDialog<FoxDevice>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(_texts.chooseInverter),
        children: [
          for (final device in devices)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop(device),
              child: Text('${device.model}\n${device.serial}'),
            ),
        ],
      ),
    );
  }

  Future<void> _save(AppSettings settings) async {
    await ref.read(accountActionsProvider).save(settings);
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  String? _required(String? text) => _hasSolarEdge && (text ?? '').trim().isEmpty ? _texts.requiredField : null;

  @override
  Widget build(BuildContext context) {
    final texts = _texts;
    final problem = _problem;
    return Scaffold(
      appBar: AppBar(
        title: Text(texts.setupTitle),
        actions: [
          // The settings cannot be reached from here before the first setup.
          if (_current == null)
            IconButton(
              tooltip: texts.language,
              icon: const Icon(Icons.language),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const LanguageScreen())),
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(texts.setupPrivacy),
              SectionCard(
                title: texts.panelsSection,
                child: Column(
                  spacing: 14,
                  children: [
                    TextFormField(
                      controller: _email,
                      enabled: !_isBusy,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      enableIMEPersonalizedLearning: false,
                      decoration: InputDecoration(
                        labelText: texts.emailLabel,
                        hintText: texts.emailExample,
                        helperText: texts.emailHelp,
                      ),
                      validator: _required,
                    ),
                    _SecretField(
                      controller: _password,
                      isEnabled: !_isBusy,
                      label: texts.passwordLabel,
                      showLabel: texts.showPassword,
                      hideLabel: texts.hidePassword,
                      help: _current?.solarEdge == null ? texts.passwordHelp : texts.secretKept,
                      validator: (_) => _required(_effectivePassword),
                    ),
                    TextFormField(
                      controller: _siteId,
                      enabled: !_isBusy,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: texts.siteIdLabel,
                        hintText: texts.forExample('1234567'),
                        helperText: texts.siteIdHelp,
                      ),
                      validator: (text) =>
                          _required(text) ??
                          (_hasSolarEdge && !SolarEdgeClient.isValidSiteId((text ?? '').trim())
                              ? texts.siteIdInvalid
                              : null),
                    ),
                    WhereToFind(question: texts.loginQuestion, steps: texts.solarEdgeSteps),
                    if (_canDisconnect) DisconnectButton(service: ApiService.solarEdge, isEnabled: !_isBusy),
                  ],
                ),
              ),
              SectionCard(
                title: texts.batterySection,
                child: Column(
                  spacing: 14,
                  children: [
                    _SecretField(
                      controller: _apiKey,
                      isEnabled: !_isBusy,
                      label: texts.keyLabel,
                      showLabel: texts.showKey,
                      hideLabel: texts.hideKey,
                      help: _current?.foxEss != null ? texts.secretKept : texts.keyHelp,
                      validator: (_) => _hasFoxEss && !FoxEssClient.isValidKey(_effectiveKey) ? texts.keyInvalid : null,
                    ),
                    WhereToFind(question: texts.keyQuestion, steps: texts.foxEssSteps),
                    if (_canDisconnect) DisconnectButton(service: ApiService.foxEss, isEnabled: !_isBusy),
                  ],
                ),
              ),
              if (problem != null) NoticeCard(message: problem(texts), isProblem: true),
              FilledButton(
                onPressed: _isBusy ? null : _submit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_isBusy ? texts.checking : texts.checkAndSave),
                ),
              ),
              if (_current == null)
                TextButton(
                  onPressed: _isBusy
                      ? null
                      : () => reportStorageFailure(context, () => _save(const AppSettings(isDemo: true))),
                  child: Text(texts.seeSampleData),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecretField extends StatefulWidget {
  const _SecretField({
    required this.controller,
    required this.isEnabled,
    required this.label,
    required this.showLabel,
    required this.hideLabel,
    required this.validator,
    this.help,
  });

  final TextEditingController controller;
  final bool isEnabled;
  final String label;
  final String showLabel;
  final String hideLabel;
  final String? help;
  final FormFieldValidator<String> validator;

  @override
  State<_SecretField> createState() => _SecretFieldState();
}

class _SecretFieldState extends State<_SecretField> {
  bool _isHidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    enabled: widget.isEnabled,
    obscureText: _isHidden,
    autocorrect: false,
    enableSuggestions: false,
    enableIMEPersonalizedLearning: false,
    decoration: InputDecoration(
      labelText: widget.label,
      helperText: widget.help,
      suffixIcon: IconButton(
        tooltip: _isHidden ? widget.showLabel : widget.hideLabel,
        icon: Icon(_isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
        onPressed: () => setState(() => _isHidden = !_isHidden),
      ),
    ),
    validator: widget.validator,
  );
}
