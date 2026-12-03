import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/design/ochat_design.dart';
import 'core/session/ochat_session.dart';
import 'core/session/session_providers.dart';
import 'core/widgets/async_feedback.dart';
import 'features/auth/onboarding_pages.dart';
import 'features/home/home_shell.dart';

class OchatApp extends StatelessWidget {
  const OchatApp({super.key});
  @override
  Widget build(BuildContext context) =>
      const ProviderScope(child: _OchatApplication());
}

class _OchatApplication extends ConsumerStatefulWidget {
  const _OchatApplication();
  @override
  ConsumerState<_OchatApplication> createState() => _OchatAppState();
}

class _OchatAppState extends ConsumerState<_OchatApplication> {
  late final OchatSession session;
  @override
  void initState() {
    super.initState();
    session = ref.read(ochatSessionProvider);
    session.restore();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: session,
    builder: (context, _) => MaterialApp(
      title: "O'chat",
      debugShowCheckedModeBanner: false,
      theme: ochatLightTheme(),
      darkTheme: ochatTheme(),
      themeMode: session.themeMode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(session.textScale)),
        child: child!,
      ),
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: switch (session.phase) {
        SessionPhase.loading => const Scaffold(
          body: Center(
            child: CircularProgressIndicator(color: OchatColor.primary),
          ),
        ),
        SessionPhase.setup => SetupPage(session: session),
        SessionPhase.unavailable => Scaffold(
          body: Center(
            child: AsyncFeedback(
              message: '서버에 연결할 수 없습니다. 연결 상태를 확인해주세요.',
              onRetry: session.retryServerConnection,
            ),
          ),
        ),
        SessionPhase.login => LoginPage(session: session),
        SessionPhase.ready => HomeShell(session: session),
      },
    ),
  );
}
