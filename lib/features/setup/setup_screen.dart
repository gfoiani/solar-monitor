import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../account_actions.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/fox_ess/fox_ess_client.dart';
import '../../core/api/fox_ess/fox_ess_models.dart';
import '../../core/api/solar_edge/solar_edge_client.dart';
import '../../core/data/app_settings.dart';
import '../../core/data/key_value_store.dart';
import '../../providers.dart';
import '../../shared/section_card.dart';
import '../../shared/storage_guard.dart';
import '../../shared/where_to_find.dart';
import 'disconnect_button.dart';

const _keepsSaved = 'Già salvata: lascia vuoto per non cambiarla.';

const _solarEdgeSteps = [
  'Email e password sono quelle con cui entri nell\'app mySolarEdge.',
  'Per il Site ID apri monitoring.solaredge.com nel browser, meglio da un computer, ed entra con la '
      'stessa email e password.',
  'Guarda l\'indirizzo in alto: il Site ID è il numero dopo «site». Per esempio, in /site/1234567/ è 1234567.',
  'Se non lo trovi, chiedilo a chi ha installato l\'impianto.',
];

const _foxEssSteps = [
  'Nel browser di questo telefono apri\ndeveloper-eu.foxesscloud.com/apiKeys',
  'Entra con lo stesso account dell\'app FoxCloud.',
  'Premi «Generate API Key», copia subito la chiave e incollala qui: dopo potresti non rivederla per intero.',
  'Se ne hai già una, usa quella: crearne un\'altra può disattivarla.',
  'Trattala come una password: non mandarla a nessuno.',
];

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
  String? _problem;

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

  Future<void> _submit() async {
    final isValid = _form.currentState?.validate() ?? false;
    if (!isValid) return setState(() => _problem = null);
    if (!_hasSolarEdge && !_hasFoxEss) {
      return setState(() => _problem = 'Compila almeno uno dei due servizi.');
    }
    setState(() {
      _isBusy = true;
      _problem = null;
    });
    try {
      final settings = await _checkedSettings();
      if (settings != null && mounted) await _save(settings);
    } on StorageException catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } on ApiException catch (e) {
      if (mounted) setState(() => _problem = '$e');
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  /// Null when the user did not choose an inverter or left.
  Future<AppSettings?> _checkedSettings() async {
    final checker = ref.read(accountCheckerProvider);
    final solarEdge = _hasSolarEdge
        ? SolarEdgeAccount(email: _email.text.trim(), password: _effectivePassword, siteId: _siteId.text.trim())
        : null;
    if (solarEdge != null) await checker.checkSolarEdge(solarEdge);
    if (!_hasFoxEss) return AppSettings(solarEdge: solarEdge, prices: _current?.prices);

    final apiKey = _effectiveKey;
    final device = await _chooseDevice(await checker.foxDevices(apiKey));
    if (device == null) return null;
    return AppSettings(
      solarEdge: solarEdge,
      foxEss: FoxEssAccount(apiKey: apiKey, serial: device.serial),
      prices: _current?.prices,
    );
  }

  Future<FoxDevice?> _chooseDevice(List<FoxDevice> devices) async {
    if (devices.isEmpty) {
      throw const ResponseApiException(ApiService.foxEss, 'in questo account non c\'è nessun inverter.');
    }
    if (!mounted) return null;
    if (devices.length == 1) return devices.first;
    return showDialog<FoxDevice>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('A quale inverter è collegata la batteria?'),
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

  String? _required(String? text) => _hasSolarEdge && (text ?? '').trim().isEmpty ? 'Campo obbligatorio' : null;

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    return Scaffold(
      appBar: AppBar(title: const Text('Collega l\'impianto')),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              const Text(
                'Le credenziali restano cifrate su questo telefono e vengono inviate '
                'solo a SolarEdge e a FoxESS.',
              ),
              SectionCard(
                title: 'Pannelli: SolarEdge',
                child: Column(
                  spacing: 14,
                  children: [
                    TextFormField(
                      controller: _email,
                      enabled: !_isBusy,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      enableIMEPersonalizedLearning: false,
                      decoration: const InputDecoration(
                        labelText: 'Email SolarEdge',
                        hintText: 'nome@esempio.it',
                        helperText: 'Quella con cui entri nell\'app mySolarEdge',
                      ),
                      validator: _required,
                    ),
                    _SecretField(
                      controller: _password,
                      isEnabled: !_isBusy,
                      label: 'Password SolarEdge',
                      secretName: 'password',
                      help: _current?.solarEdge == null ? 'La stessa dell\'app mySolarEdge' : _keepsSaved,
                      validator: (_) => _required(_effectivePassword),
                    ),
                    TextFormField(
                      controller: _siteId,
                      enabled: !_isBusy,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Site ID SolarEdge',
                        hintText: 'Per esempio 1234567',
                        helperText: 'Il numero nell\'indirizzo di monitoring.solaredge.com dopo l\'accesso',
                      ),
                      validator: (text) =>
                          _required(text) ??
                          (_hasSolarEdge && !SolarEdgeClient.isValidSiteId((text ?? '').trim())
                              ? 'È un numero, senza lettere'
                              : null),
                    ),
                    const WhereToFind(question: 'Dove trovo questi dati?', steps: _solarEdgeSteps),
                    if (_canDisconnect) DisconnectButton(service: ApiService.solarEdge, isEnabled: !_isBusy),
                  ],
                ),
              ),
              SectionCard(
                title: 'Batteria: FoxESS',
                child: Column(
                  spacing: 14,
                  children: [
                    _SecretField(
                      controller: _apiKey,
                      isEnabled: !_isBusy,
                      label: 'Chiave API FoxESS',
                      secretName: 'chiave',
                      help: _current?.foxEss != null
                          ? _keepsSaved
                          : 'Si crea sul sito di FoxESS. Puoi aggiungerla anche dopo.',
                      validator: (_) => _hasFoxEss && !FoxEssClient.isValidKey(_effectiveKey)
                          ? 'Contiene caratteri non validi: copiala di nuovo'
                          : null,
                    ),
                    const WhereToFind(question: 'Dove trovo la chiave?', steps: _foxEssSteps),
                    if (_canDisconnect) DisconnectButton(service: ApiService.foxEss, isEnabled: !_isBusy),
                  ],
                ),
              ),
              if (problem != null) NoticeCard(message: problem, isProblem: true),
              FilledButton(
                onPressed: _isBusy ? null : _submit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(_isBusy ? 'Controllo in corso…' : 'Verifica e salva'),
                ),
              ),
              if (_current == null)
                TextButton(
                  onPressed: _isBusy
                      ? null
                      : () => reportStorageFailure(context, () => _save(const AppSettings(isDemo: true))),
                  child: const Text('Guarda con dati di esempio'),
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
    required this.secretName,
    required this.validator,
    this.help,
  });

  final TextEditingController controller;
  final bool isEnabled;
  final String label;
  final String secretName;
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
        tooltip: '${_isHidden ? 'Mostra' : 'Nascondi'} ${widget.secretName}',
        icon: Icon(_isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
        onPressed: () => setState(() => _isHidden = !_isHidden),
      ),
    ),
    validator: widget.validator,
  );
}
