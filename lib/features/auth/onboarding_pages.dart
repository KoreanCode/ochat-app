import 'package:flutter/material.dart';
import '../../core/api/ochat_api.dart';
import '../../core/design/ochat_design.dart';
import '../../core/session/ochat_session.dart';

class SetupPage extends StatefulWidget {
  const SetupPage({super.key, required this.session});
  final OchatSession session;
  @override
  State<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends State<SetupPage> {
  final input = TextEditingController();
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => OnboardingScaffold(
    title: '서버 연결',
    subtitle: '서버 관리자에게 받은 접속 주소를 입력하세요.',
    child: Column(
      children: [
        TextField(
          controller: input,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            labelText: "O'chat 서버 주소",
            hintText: 'https://host-xxxx.overrangechat.com',
          ),
        ),
        if (error != null) ErrorText(error!),
        SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () async {
            try {
              await widget.session.saveServer(input.text);
            } on ApiException catch (exception) {
              setState(() => error = exception.message);
            }
          },
          icon: Icon(Icons.arrow_forward),
          label: Text('연결 후 시작'),
        ),
        SizedBox(height: 14),
        Text(
          '주소에 https://가 없으면 자동으로 추가합니다.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    ),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.session});
  final OchatSession session;
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final username = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    username.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit({bool force = false}) async {
    if (username.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = '사용자명과 비밀번호를 입력해주세요.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.session.login(username.text, password.text, force: force);
    } on AlreadyOnlineException {
      if (!mounted) return;
      final proceed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('이미 접속 중입니다'),
          content: Text('다른 기기의 접속을 종료하고 여기서 로그인할까요?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text('로그인'),
            ),
          ],
        ),
      );
      if (proceed == true) await submit(force: true);
    } on ApiException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = '서버에 연결할 수 없습니다. 주소와 네트워크 상태를 확인해주세요.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OnboardingScaffold(
    title: '다시 오신 것을 환영해요',
    subtitle: '계정에 로그인하여 팀과 소통하세요.',
    child: Column(
      children: [
        TextField(
          controller: username,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: '사용자명'),
        ),
        SizedBox(height: 12),
        TextField(
          controller: password,
          obscureText: true,
          onSubmitted: (_) => submit(),
          decoration: InputDecoration(labelText: '비밀번호'),
        ),
        if (error != null) ErrorText(error!),
        SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : submit,
          child: busy
              ? SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text('로그인'),
        ),
        TextButton(
          onPressed: busy ? null : widget.session.changeServer,
          child: Text('서버 URL 변경'),
        ),
      ],
    ),
  );
}

class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });
  final String title;
  final String subtitle;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 82,
                      child: Image.asset(
                        'assets/images/ochat-logo.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    SizedBox(height: 24),
                    Text(
                      "O'chat",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    SizedBox(height: 24),
                    Text(title, style: Theme.of(context).textTheme.titleLarge),
                    SizedBox(height: 6),
                    Text(subtitle, style: TextStyle(color: Colors.white60)),
                    SizedBox(height: 24),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class ErrorText extends StatelessWidget {
  const ErrorText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 10),
    child: Text(text, style: TextStyle(color: context.colors.danger)),
  );
}
