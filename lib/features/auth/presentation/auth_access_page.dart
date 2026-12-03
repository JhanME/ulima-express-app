import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/models/auth_session.dart';
import '../domain/repositories/auth_repository.dart';
import 'auth_access_view_model.dart';
import 'auth_account_form.dart';
import 'login_page.dart';
import 'login_view_model.dart';

class AuthAccessPage extends StatelessWidget {
  const AuthAccessPage({
    required this.repository,
    required this.onAuthenticated,
    this.initialError,
    this.initialEmail = '',
    super.key,
  });

  final AuthRepository repository;
  final ValueChanged<AuthSession> onAuthenticated;
  final String? initialError;
  final String initialEmail;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => AuthAccessViewModel(repository),
    child: Consumer<AuthAccessViewModel>(
      builder: (_, flow, _) {
        if (flow.screen == AuthScreen.login) {
          return ChangeNotifierProvider(
            create: (_) => LoginViewModel(
              repository,
              initialError: flow.notice == null && flow.email.isEmpty
                  ? initialError
                  : null,
              onAuthenticated: onAuthenticated,
            ),
            child: LoginPage(
              initialEmail: flow.email.isEmpty ? initialEmail : flow.email,
              notice: flow.notice,
              onRegister: (email) =>
                  flow.go(AuthScreen.register, address: email),
              onForgot: (email) => flow.go(AuthScreen.forgot, address: email),
              onVerify: (email) => flow.go(AuthScreen.verify, address: email),
            ),
          );
        }
        return AuthAccountForm(
          key: ValueKey(flow.screen),
          model: flow,
          codeRevision: flow.codeRevision,
        );
      },
    ),
  );
}
