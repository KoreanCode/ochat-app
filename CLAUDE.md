# ochat-app 작업 지침

Ochat 사내 메신저의 Flutter 모바일 앱(iOS, Android)이다. 서버와 데스크톱, 웹 클라이언트는 별도 저장소 `../ochat`(api, web, desktop, worker)에 있다.

## main 병합 정책

`../ochat`과 같은 정책이다. `main`에는 **squash + rebase**로만 합친다. 기능이나 수정 하나가 `main`의 커밋 하나가 되고, 이력은 선형으로 유지한다.

1. 작업은 항상 `main`에서 딴 브랜치에서 한다. 브랜치 안에서는 태스크마다 커밋을 나눠도 된다.
2. 합치기 전에 최신 `main`을 받는다: `git switch main && git pull --ff-only origin main`
3. 브랜치 전체를 커밋 하나로 합쳐 `main` 위에 올린다:
   ```bash
   git merge --squash <branch>
   git commit            # 메시지: 브랜치 전체를 요약한 한 줄 제목 + 본문에 태스크별 커밋 목록
   ```
   `main`이 브랜치 분기 이후 앞서 있으면 먼저 `git rebase main <branch>`로 브랜치를 최신 `main` 위로 옮긴 뒤 위 단계를 한다.
4. 합친 결과에서 `flutter analyze`와 `flutter test`를 다시 돌려 기준선과 같은지 확인한다.
5. 브랜치는 `git branch -D <branch>`로 지운다(squash 뒤엔 `-d`가 병합 안 됨으로 판단하므로 `-D`).
6. 일반 `git merge`(merge commit)와 fast-forward로 브랜치 커밋을 그대로 붙이는 방식은 쓰지 않는다. GitHub PR도 "Squash and merge"로 합친다.
7. push는 사용자 확인 후에만 한다.

## 명령

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d <기기 ID>
```

- Flutter 버전은 3.47.9다(CI 기준, `.github/workflows/check.yml`). Xcode 27에서 빌드하려면 이 버전 이상이 필요하다.
- 최소 지원 버전은 iOS 15.0이다.
- 작업을 마치기 전에 `dart format lib test tool`, `flutter analyze`, `flutter test`를 모두 통과시킨다. CI가 같은 검사를 한다.
- `tool/verify_local_api.dart`는 임시 QA 서버(`http://127.0.0.1:4107`) 전용 통합 검증이다. 사용자 데이터가 있는 서버(4000 포트 등)에는 테스트 쓰기를 하지 않는다.

## 구조

```text
lib/
  app.dart, main.dart        ProviderScope, 세션 단계별 첫 화면
  core/
    api/ochat_api.dart       서버 호출 모음(기존 방식)
    network/                 ApiClient(Dio, 타임아웃, 취소), api_errors.dart
    session/                 OchatSession(서버 주소, 쿠키, 사용자, 화면 설정), SessionApi, CookieStore, NativePush
    data/                    여러 기능이 쓰는 Repository(UserRepository)
    models/                  공용 응답 모델, json_helpers
    ochat_ui.dart            토큰과 공용 컴포넌트 묶음(화면은 이것만 가져온다)
    presentation/            ViewModel 공통(SessionGuard)
    design/ochat_design.dart 색, 간격, 글자 토큰과 테마
    widgets/                 공용 컴포넌트
  features/
    auth, home, chat, files, schedule, todo, activity(알림, 출결), settings(설정, 관리자)
test/                        위젯, 단위 테스트(가짜 Repository, Dio 어댑터 사용)
docs/                        설계와 진행 기록
```

## 목표 구조와 현재 상태

목표는 `View → ViewModel(Riverpod) → Repository → OchatApi → Dio`이다. 상세는 `docs/FLUTTER_ARCHITECTURE_PLAN.md`에 있다.

- **적용 완료**: 할 일, 알림과 출결, 관리자와 서버 상태, 채널 설정, 검색, 공유, 파일함, 일정, 설정, 홈 대시보드, 채팅. 새 기능은 `features/activity`의 `domain`, `data`, `presentation` 구성을 본보기로 삼고, ViewModel은 `SessionGuard`(`core/presentation/session_guard.dart`)를 쓴다.
- **위젯에 남기는 상태**: 입력 중인 글자(`TextEditingController`), 고른 탭, 홈 셸의 화면 전환처럼 그 화면 안에서만 쓰는 UI 상태.
- **채팅**: `ChatViewModel`이 보고 있는 채널의 메시지, 읽음, 전송을, `ChannelDirectoryViewModel`이 채널과 사용자 목록을 소유한다. 소켓은 `ChatViewModel`이 `chatSocketFactoryProvider`로 만든다. 두 Provider는 `HomeShell`의 구독으로 로그인 동안 유지된다. 소켓 이벤트 해석은 `data/chat_socket.dart`, 서버 조회는 `data/message_repository.dart`, 메시지 병합과 전송 제한 시간은 `domain/`에 있다.
- **파일 본문**: `OchatApi.download`로 받는다(같은 서버에만 쿠키를 붙인다).

코드를 고칠 때의 규칙:

- 새 코드는 목표 구조로 작성한다. 화면에서 서버를 직접 호출하는 코드를 새로 늘리지 않는다.
- 기존 화면을 고칠 때는 요청받은 범위만 고친다. 구조 전환은 따로 요청받았을 때 한다.
- 응답은 `Map`으로 들고 다니지 않는다. 여러 기능이 쓰는 모델은 `core/models/ochat_models.dart`, 한 기능만 쓰는 모델은 그 기능의 `domain/`에 둔다. JSON 변환은 `core/models/json_helpers.dart`를 쓴다.
- Repository는 `SessionApi`(`core/session/session_api.dart`)로 서버를 호출한다. ViewModel의 오류 처리는 `failureMessage`를 쓴다(401이면 로그아웃).

## 서버 계약

- 인증은 세션 쿠키다. 로그인 응답의 `Set-Cookie`를 저장해 모든 요청과 소켓 연결(`extraHeaders`)에 붙인다. Refresh Token은 없다. 쿠키는 `CookieStore`(`core/session/cookie_store.dart`)로만 읽고 쓴다(OS 보안 저장소).
- 로그인 요청에는 `clientType: 'mobile'`을 보낸다.
- 응답 본문의 `success: false`도 실패로 처리한다. 401은 로그아웃, 403은 권한 오류, 연결 실패는 로그아웃하지 않는다.
- 쓰기 요청은 자동 재전송하지 않는다. 메시지 전송만 `clientTempId`로 중복을 막고 사용자가 직접 재전송한다.
- 메시지 조회 커서는 `createdAt` 기준(`before`, `after`)이다.
- 날짜: 할 일 마감일은 `YYYY-MM-DD`, 일정은 UTC ISO 8601이다.
- 채팅 첨부는 `/api/files/upload-base64`, 파일함 업로드는 multipart `/api/drive/upload`를 쓴다.
- 소켓 이벤트 이름과 엔드포인트 목록은 `../ochat/api/src/domains`가 기준이다. `docs/api-parity.md`는 서버 `126ae78` 기준이라 최신이 아닐 수 있다.

## 세션과 비동기 규칙

- `OchatSession.revision`과 `ChatState.entryRevision`은 늦게 도착한 응답을 버리기 위한 값이다. `await` 뒤에는 revision과 선택된 채널이 그대로인지 확인한 다음 상태를 바꾼다.
- 로그아웃과 서버 변경 때는 진행 중 요청을 취소하고 쿠키, 푸시 토큰을 정리한다.
- 읽음 처리는 최신 메시지가 실제로 보이고 앱이 활성 상태일 때만 한다.

## 디자인

- 화면은 `core/ochat_ui.dart` 하나를 가져와 토큰과 공용 컴포넌트를 쓴다. 사용법과 컴포넌트 목록은 `docs/flutter-components.md`에 있다.
- 색은 `context.colors`(`OchatPalette`)만 쓴다. 화면 코드에 `Color(0x...)`, `Colors.white`를 직접 쓰지 않는다.
- 간격, 모서리, 글자는 `OchatSpace`, `OchatGap`, `OchatCorners`, `OchatText`를 쓴다.
- 버튼, 입력, 칩, 시트, 다이얼로그의 기본 모양은 테마(`_theme`)에서 정한다. 화면에서 따로 꾸미지 않는다.
- 확인 창, 안내, 하단 시트는 `confirmAction`, `showNotice`, `showOchatSheet`를 쓴다.
- 규격 기준 문서는 `docs/Ochat-Design-System.md`와 `../ochat/docs/design-system.md`다.

## 하지 말 것

- 승인 없이 `../ochat`(백엔드, 웹, 데스크톱)을 수정하지 않는다. 서버 변경이 필요하면 이유와 영향을 먼저 보고한다.
- 번들 ID(`com.orangefactory.ochatApp`, `com.orangefactory.ochat_app`)를 바꾸지 않는다.
- 운영 서버에 테스트용 메시지, 사용자, 파일을 만들지 않는다.
- 쿠키, 토큰, 메시지 본문을 로그에 남기지 않는다.
- commit과 push는 사용자가 요청했을 때만 한다.

## 알려진 미완료 항목

- 푸시: `android/app/google-services.json`이 없고 APNs 설정과 실기기 검증이 안 됐다.
- Android release 빌드가 debug 서명을 쓴다.
- 다중 워크스페이스, 업로드 진행률 표시, 앱 안 실시간 알림(`new-notification`)은 아직 없다.
- 간격과 글자 크기를 숫자로 직접 쓴 화면 코드가 아직 남아 있다. 그 화면을 고칠 때 토큰으로 바꾼다.
- Flavor(dev, staging, prod)가 없다.
