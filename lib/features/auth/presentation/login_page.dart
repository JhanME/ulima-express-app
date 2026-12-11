import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import 'login_view_model.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    this.initialEmail = '',
    this.notice,
    this.onRegister,
    this.onForgot,
    this.onVerify,
    super.key,
  });

  final String initialEmail;
  final String? notice;
  final ValueChanged<String>? onRegister;
  final ValueChanged<String>? onForgot;
  final ValueChanged<String>? onVerify;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _remember = true;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    await context.read<LoginViewModel>().login(
      email: _email.text,
      password: _password.text,
      rememberSession: _remember,
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LoginViewModel>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: Column(
                children: [
                  Image.asset(
                    'assets/images/ulima-logo.png',
                    width: 232,
                    height: 96,
                    semanticLabel: 'Universidad de Lima',
                  ),
                  const Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'UL',
                          style: TextStyle(color: AppColors.orange),
                        ),
                        TextSpan(text: ' Express'),
                      ],
                    ),
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 26),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.line),
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.white,
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x12111111),
                          blurRadius: 40,
                          offset: Offset(0, 16),
                        ),
                      ],
                    ),
                    child: AutofillGroup(
                      onDisposeAction: AutofillContextAction.cancel,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Inicia sesión',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 16),
                          const _Label('Correo institucional'),
                          TextField(
                            key: const Key('emailField'),
                            controller: _email,
                            enabled: !vm.isLoading,
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [
                              AutofillHints.username,
                              AutofillHints.email,
                            ],
                            textInputAction: TextInputAction.next,
                            autocorrect: false,
                            decoration: const InputDecoration(
                              hintText: 'nombre@aloe.ulima.edu.pe',
                            ),
                          ),
                          const SizedBox(height: 14),
                          const _Label('Contraseña'),
                          TextField(
                            key: const Key('passwordField'),
                            controller: _password,
                            enabled: !vm.isLoading,
                            obscureText: _obscure,
                            autofillHints: const [AutofillHints.password],
                            autocorrect: false,
                            enableSuggestions: false,
                            onSubmitted: (_) => _submit(),
                            decoration: InputDecoration(
                              hintText: 'Ingresa tu contraseña',
                              suffixIcon: IconButton(
                                tooltip: _obscure
                                    ? 'Mostrar contraseña'
                                    : 'Ocultar contraseña',
                                onPressed: () =>
                                    setState(() => _obscure = !_obscure),
                                icon: Icon(
                                  _obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Checkbox(
                                value: _remember,
                                visualDensity: VisualDensity.compact,
                                onChanged: vm.isLoading
                                    ? null
                                    : (value) => setState(
                                        () => _remember = value ?? true,
                                      ),
                              ),
                              const Expanded(
                                child: Text(
                                  'Recordar sesión',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.muted,
                                  ),
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  minimumSize: Size.zero,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 8,
                                  ),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed:
                                    vm.isLoading || widget.onForgot == null
                                    ? null
                                    : () => widget.onForgot!(_email.text),
                                child: const Text('Olvidé mi contraseña'),
                              ),
                            ],
                          ),
                          if (vm.errorMessage != null)
                            _LoginError(message: vm.errorMessage!),
                          if (widget.notice case final notice?)
                            Text(
                              notice,
                              style: const TextStyle(
                                color: AppColors.orangeDark,
                              ),
                            ),
                          if (vm.unverifiedEmail case final address?)
                            TextButton(
                              onPressed: widget.onVerify == null || vm.isLoading
                                  ? null
                                  : () => widget.onVerify!(address),
                              child: const Text('Verificar cuenta'),
                            ),
                          FilledButton(
                            key: const Key('loginButton'),
                            onPressed: vm.isLoading || vm.retrySeconds > 0
                                ? null
                                : _submit,
                            child: vm.isLoading
                                ? const SizedBox.square(
                                    dimension: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    vm.retrySeconds > 0
                                        ? 'Reintenta en ${vm.retrySeconds} s'
                                        : 'Iniciar sesión',
                                  ),
                          ),
                          const SizedBox(height: 18),
                          Center(
                            child: TextButton(
                              onPressed:
                                  vm.isLoading || widget.onRegister == null
                                  ? null
                                  : () => widget.onRegister!(_email.text),
                              child: const Text('Crear cuenta'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );
}

class _LoginError extends StatelessWidget {
  const _LoginError({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Container(
    key: const Key('loginError'),
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    margin: const EdgeInsets.only(bottom: 14),
    decoration: BoxDecoration(
      color: AppColors.errorSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline, size: 18, color: AppColors.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(color: AppColors.error, fontSize: 12),
          ),
        ),
      ],
    ),
  );
}
