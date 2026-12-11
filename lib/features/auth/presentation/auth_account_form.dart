import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/models/auth_validation.dart';
import 'auth_access_view_model.dart';

class AuthAccountForm extends StatefulWidget {
  const AuthAccountForm({
    required this.model,
    required this.codeRevision,
    super.key,
  });

  final AuthAccessViewModel model;
  final int codeRevision;

  @override
  State<AuthAccountForm> createState() => _AuthAccountFormState();
}

class _AuthAccountFormState extends State<AuthAccountForm> {
  late final _email = TextEditingController(text: widget.model.email);
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _code = TextEditingController();
  bool _obscure = true;

  @override
  void didUpdateWidget(AuthAccountForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.codeRevision != widget.codeRevision) _code.clear();
  }

  @override
  void dispose() {
    _email.dispose();
    _name.dispose();
    _password.dispose();
    _confirmation.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.model;
    final screen = vm.screen;
    final (title, caption, submit) = switch (screen) {
      AuthScreen.register => (
        'Crea tu cuenta',
        'Usa tu correo institucional para acceder a UL Express.',
        'Crear cuenta',
      ),
      AuthScreen.verify => (
        'Verifica tu correo',
        'Ingresa el código que recibiste en ${vm.email}. Vence en 15 minutos. Si no lo ves, revisa el correo no deseado.',
        'Verificar cuenta',
      ),
      AuthScreen.forgot => (
        'Recupera tu contraseña',
        'Ingresa tu correo institucional para solicitar un código.',
        'Solicitar código',
      ),
      AuthScreen.reset => (
        'Cambia tu contraseña',
        'Ingresa el código enviado a ${vm.email} y elige una contraseña nueva. El código vence en 15 minutos.',
        'Actualizar contraseña',
      ),
      AuthScreen.login => throw StateError(
        'Login se muestra en su propia pantalla.',
      ),
    };
    final hasCode = screen == AuthScreen.verify || screen == AuthScreen.reset;
    final hasPassword =
        screen == AuthScreen.register || screen == AuthScreen.reset;
    final retry = switch (screen) {
      AuthScreen.forgot => vm.forgotSeconds(_email.text),
      AuthScreen.register => vm.registerSeconds(_email.text),
      _ => vm.submitSeconds,
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) vm.back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('UL Express'),
          leading: IconButton(
            icon: const BackButtonIcon(),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: vm.busy ? null : vm.back,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 390),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Image.asset(
                      'assets/images/icono_ulimaexpress',
                      height: 80,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      caption,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    const SizedBox(height: 16),
                    if (vm.notice case final notice?)
                      _Feedback(message: notice, isError: false),
                    if (hasCode)
                      TextField(
                        key: const Key('authCode'),
                        controller: _code,
                        enabled: !vm.busy,
                        keyboardType: TextInputType.number,
                        autocorrect: false,
                        enableSuggestions: false,
                        autofillHints: null,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Código de seis dígitos',
                          hintText: '000000',
                        ),
                      ),
                    AutofillGroup(
                      onDisposeAction: AutofillContextAction.cancel,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (screen == AuthScreen.register)
                            _field(
                              key: const Key('authFullName'),
                              controller: _name,
                              label: 'Nombres y apellidos',
                              hints: const [AutofillHints.name],
                            ),
                          if (screen == AuthScreen.register ||
                              screen == AuthScreen.forgot)
                            _field(
                              key: const Key('authEmail'),
                              controller: _email,
                              label: 'Correo institucional',
                              keyboard: TextInputType.emailAddress,
                              hints: const [AutofillHints.email],
                            ),
                          if (hasPassword) ...[
                            _field(
                              key: const Key('authPassword'),
                              controller: _password,
                              label: screen == AuthScreen.reset
                                  ? 'Nueva contraseña'
                                  : 'Contraseña',
                              password: true,
                              hints: const [AutofillHints.newPassword],
                            ),
                            _field(
                              key: const Key('authConfirmation'),
                              controller: _confirmation,
                              label: 'Confirma la contraseña',
                              password: true,
                              hints: const [AutofillHints.newPassword],
                            ),
                            const Text(
                              passwordPolicyHint,
                              style: TextStyle(color: AppColors.muted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (vm.failure case final failure?)
                      _Feedback(message: failure.message, isError: true),
                    const SizedBox(height: 16),
                    FilledButton(
                      key: const Key('authSubmit'),
                      onPressed:
                          vm.busy ||
                              retry > 0 ||
                              (hasCode && !isCompleteAuthCode(_code.text))
                          ? null
                          : _submit,
                      child: vm.busy
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                                semanticsLabel: 'Procesando solicitud',
                              ),
                            )
                          : Text(retry > 0 ? 'Reintenta en $retry s' : submit),
                    ),
                    if (hasCode) ...[
                      const SizedBox(height: 8),
                      TextButton(
                        key: const Key('authResend'),
                        onPressed: vm.busy || _resendWait(vm, screen) > 0
                            ? null
                            : screen == AuthScreen.verify
                            ? vm.resend
                            : () => vm.forgot(vm.email),
                        child: Text(
                          _resendWait(vm, screen) > 0
                              ? 'Reenviar código en ${_resendWait(vm, screen)} s'
                              : 'Reenviar código',
                        ),
                      ),
                      if (screen == AuthScreen.verify)
                        const Text(
                          'Si recibes un código nuevo, el anterior deja de ser válido.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.muted),
                        ),
                      TextButton(
                        onPressed: vm.busy ? null : vm.back,
                        child: const Text('Cambiar correo'),
                      ),
                    ],
                    TextButton(
                      onPressed: vm.busy ? null : () => vm.go(AuthScreen.login),
                      child: const Text('Volver al inicio de sesión'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  int _resendWait(AuthAccessViewModel vm, AuthScreen screen) =>
      screen == AuthScreen.verify
      ? vm.resendSeconds
      : vm.forgotSeconds(vm.email);

  Widget _field({
    required Key key,
    required TextEditingController controller,
    required String label,
    bool password = false,
    TextInputType? keyboard,
    List<String>? hints,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      key: key,
      controller: controller,
      enabled: !widget.model.busy,
      obscureText: password && _obscure,
      autofillHints: hints,
      keyboardType: keyboard,
      autocorrect: false,
      enableSuggestions: !password,
      onChanged: keyboard == TextInputType.emailAddress
          ? (_) => setState(() {})
          : null,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: password
            ? IconButton(
                tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
      ),
    ),
  );

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final vm = widget.model;
    switch (vm.screen) {
      case AuthScreen.register:
        await vm.register(
          fullName: _name.text,
          address: _email.text,
          password: _password.text,
          confirmation: _confirmation.text,
        );
      case AuthScreen.verify:
        await vm.verify(_code.text);
      case AuthScreen.forgot:
        await vm.forgot(_email.text);
      case AuthScreen.reset:
        await vm.reset(
          code: _code.text,
          password: _password.text,
          confirmation: _confirmation.text,
        );
      case AuthScreen.login:
        break;
    }
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isError ? AppColors.errorSoft : AppColors.orangeSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: isError ? AppColors.error : AppColors.orangeDark,
        ),
      ),
    ),
  );
}
