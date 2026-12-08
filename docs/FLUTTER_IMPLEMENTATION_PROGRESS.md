# Flutter 아키텍처 적용 진행 기록

## 2026-12-08 채팅 Riverpod 전환

- `ChatController`(ChangeNotifier)와 `ChannelDirectory`를 지우고 세션별 Notifier인 `ChatViewModel`, `ChannelDirectoryViewModel`로 교체. 보고 있는 채널의 메시지, 읽음, 전송은 `ChatViewModel`이, 채널, DM, 안 읽은 수, 접속자, 사용자 목록은 `ChannelDirectoryViewModel`이 소유.
- 소켓은 `ChatViewModel`이 `chatSocketFactoryProvider`로 만들고 Provider가 폐기될 때 정리. `HomeShell`이 일정 알림을 구독해 로그인 동안 두 Provider를 유지.
- 화면은 필요한 값만 구독. 홈 셸은 선택 채널과 안 읽은 합계, 채팅방은 채팅 상태 전체와 사용자 목록, 채널 목록은 목록 상태 전체와 선택 채널, 로딩 여부, 홈 대시보드는 목록 상태 전체, 일정 편집기와 채널 설정은 채널 목록만 본다. 검색 화면은 구독하지 않고 누를 때 읽는다.
- 사용자에게 보이는 동작은 그대로 유지. 옛 `ChatController` 테스트 13개는 `chat_view_model_test.dart`, `channel_directory_view_model_test.dart`로 옮겨져 있어 삭제. 채팅 위젯 테스트는 가짜 서버와 가짜 소켓(`ChatHarness`)으로 전환.
- 검증: `dart format` 변경 없음, `flutter analyze` 문제 없음, 전체 133개 테스트 통과. 임시 QA 서버와 두 계정으로 하는 기기 확인은 미실행.
- 남은 일: `OchatSession`(ChangeNotifier)을 Riverpod으로 전환, 소켓을 세션 단위 서비스로 분리. 홈 셸이 떠 있는 채로 세션(서버 주소, 사용자, revision)이 바뀌면 `ChatViewModel`이 다시 build되며 소켓과 타이머를 정리하지만 `start()`를 다시 부르는 곳이 없음. 지금은 세션이 바뀔 때마다 홈 셸이 내려가 문제가 없지만, `OchatSession` 전환이나 소켓의 세션 서비스 분리 때 함께 처리 필요.

## 2026-10-11 채팅 목록 화면 전환

- 하단 채팅 탭과 채팅방 헤더 뒤로가기는 사이드바 대신 전체 너비 채팅 목록 표시. 목록에서는 하단 내비게이션 노출, 방에서는 숨김 유지.
- 기존 채널/DM/안 읽은 뱃지/생성 권한 로직을 목록 화면에 재사용. 채팅방 전용 헤더 액션은 목록에서 숨김. 다른 화면의 메뉴 사이드바는 유지.
- 기존 showChannelList 동작을 사용하므로 재입장은 기존 최신/안 읽은 위치 정책을 따름. 작성 중 입력 및 스크롤 위치 보존은 이번 범위에 포함하지 않음.

## 2026-10-11 채팅 더보기 메뉴 정리

- 헤더 액션 순서를 알림 → 검색 → 참여자 → 더보기로 변경하여 더보기를 오른쪽 끝에 배치.
- 채팅 더보기에서 최근 대화 AI 요약 항목 및 선택 핸들러 제거. 채널 설정 메뉴는 유지. 백엔드 변경 없음.

## 2026-10-11 짧은 채팅 목록 상단 정렬

- 화면을 채우지 못하는 메시지 목록은 상단부터 표시하고 새 메시지는 아래로 추가. 긴 목록의 최신/안 읽은 위치 이동과 이전 메시지 자동 조회는 유지.
- 짧은 목록의 첫 위치·추가 후 위치 회귀 테스트 추가. 채팅 목록 테스트 7개 통과, flutter analyze 문제 없음.

## 2026-10-11 이전 메시지 자동 조회

- 이전 메시지 보기 버튼 제거. 과거 메시지 방향 끝에서 160px 이내로 스크롤하면 기존 API로 자동 조회하고, 조회 중 작은 로딩 표시 제공.
- 중복 요청과 동일 커서의 반복 조회 방지. 실패 후 다시 스크롤하면 재시도 가능.
- 최신 메시지 기준/안 읽은 메시지 기준 모두 추가 조회 전후 읽던 위치 유지.
- 채팅 목록 위젯 테스트 6개 통과, flutter analyze 문제 없음. iPhone 시뮬레이터 hot reload 완료. 실서버 다량 메시지 수동 검증은 별도 필요.

## 2026-10-11 멘션 입력 및 표시 개선

- Flutter 채팅 입력에 전용 MentionInputController와 삭제 Formatter 적용. 완성된 사용자 멘션은 프라이머리 오렌지 13pt로 표시하며 입력 박스 배경은 사용하지 않음.
- 멘션 일부 삭제 시 사용자 단위로 제거. 다른 멘션·공백·일반 텍스트 유지, 한글 조합 중에는 개입하지 않음. 전송 문자열은 기존 @username 유지.
- 말풍선 멘션은 흰색 18% 배경과 좌우 4pt 여백 적용. 긴 메시지 접힌 상태에서도 강조 유지.
- 멘션 자동 테스트 3개 통과, flutter analyze 문제 없음. 실기기 키보드 및 큰 글자 검증은 미완료.


작업일: 2026-10-05. 대상: `ochat-app`. 기준: 아키텍처 계획서·Ochat 디자인 시스템·기존 Flutter 구현.

## 추가 작업: 채팅 입장 위치·최신 메시지 이동

- 채팅 입장 전 서버 안 읽은 수를 조회·보존하고, 첫 안 읽은 메시지가 초기 화면 상단에 오도록 적용. 없으면 최신 메시지부터 표시한다.
- 안 읽은 내역이 초기 조회 범위를 넘으면 기존 이전 메시지 API로 추가 조회한다. 내 메시지·삭제 메시지·시스템 메시지는 안 읽은 위치 계산에서 제외한다.
- `chat_message_list.dart`로 스크롤 UI를 분리했다. lazy sliver의 기준점을 메시지 ID로 유지하며, 위로 이동하면 최신 메시지 이동 버튼을 표시한다.
- 지난 메시지를 읽는 중 수신한 메시지는 자동 스크롤하지 않고, 최신 위치에서 수신하거나 직접 전송하면 최신 위치를 유지한다.
- 백엔드·React 소스 변경 없음. 기존 채널 입장 시 읽음 처리 정책은 유지한다.
- 자동 검증: 전체 34개 테스트 통과(신규 스크롤 위젯 3개), 정적 분석 문제 없음. 실제 서버의 다량 안 읽은 내역·동시 수신·실기기 검증은 미실행. 채팅 전체 MVVM·Socket 전환 완료를 의미하지 않는다.

## 1. 이번 작업 범위

### 후속 채팅 기능 동등성 개선 (2026-10-05)

| 기능 | 이번 반영 | 검증·남은 범위 |
|---|---|---|
| 읽음 | 최신 메시지가 실제로 보이고 앱이 활성 상태인 경우에만 처리, 로컬 전송 대기는 제외. API 성공 후 카운터 반영 | 뷰포트·백그라운드·실패·중복 호출 테스트. 드로어·다른 Route가 가린 화면은 제외 |
| 전송 실패 | ACK 15초 타임아웃, 실패 표시·직접 재전송 버튼, 같은 clientTempId/본문/첨부/답장 유지 | 타임아웃·수동 재전송·조회 확인 중복 제거 테스트. 실제 서버 ACK 단절 검증은 미실행 |
| 연결 복구 | 재접속 및 앱 복귀 시 after 커서로 누락 내역 반복 조회, ID 중복 제거, 이전 채널 응답 무시 | 병합·늦은 응답 테스트. Socket은 여전히 기존 ChatController 소유이며 목표 구조 전환과 구분 |
| 답장 | parentMessageId 모델 보존, 원문 미리보기·원문 위치 이동, 왼쪽 스와이프 답장 | 모델 테스트. 실제 서버 답장·검색 종단간은 미실행 |
| 멘션 | 입력 커서의 @ 검색·사용자 후보 선택, 서버에는 username 전송하고 화면에서는 닉네임 강조 | 표시·입력 위젯 테스트 |
| 검색 | 현재 채널 검색 범위 선택, 문맥 화면에서 실제 채팅 메시지 위치로 이동 | API 연결·분석 확인. 실서버 검색 종단간 미실행 |
| 첨부 | 업로드 후 초안 보관, 탭 미리보기·제거, 본문과 함께 전송. 채널 변경 후 업로드 결과 방어 | 초안 제거 위젯/단위 테스트. 파일 선택·업로드 실기기 미실행. 제거한 업로드는 서버 기존 정리 정책 사용 |
| 긴 메시지 | 접기·펼치기 | 위젯 테스트 |
| 모바일 인증 | 로그인에 clientType=mobile 명시 | 요청 본문 테스트. 기존 저장 세션은 다음 로그인 전까지 종전 정책 유지 |
| 푸시·실기기 | 기존 네이티브 코드 유지 | 외부 설정 필요: Android com.orangefactory.ochat_app용 google-services.json 없음. iOS com.orangefactory.ochatApp 서명 팀·APNs 설정·실기기 수신 검증 필요. 백엔드 설정 변경은 별도 승인 |

수정 파일: ChatController·ChatPage·ChatMessageList·MentionText/ExpandableMentionText·SearchPage·HomeShell·OchatMessage·OchatApi 및 관련 테스트. 백엔드·React·Capacitor는 수정하지 않았다.

검증: 전체 48개 자동 테스트, 정적 분석, iOS 시뮬레이터·Android 디버그 빌드로 확인한다. 실제 데이터가 있는 서버에 테스트 메시지·사용자·파일을 생성하지 않는다. 시뮬레이터 설치와 실제 서버 업무 흐름 확인은 구분한다.

서버 커서는 시각 기반이며 동일 createdAt 내역이 서버 한 페이지 한도를 넘는 극단적인 경우 복구 한계가 있다. 현재 API 계약을 유지했고, 이 경우를 보장하려면 복합 커서(createdAt+message ID) 또는 서버 커서가 필요하다. 백엔드는 승인 없이 수정하지 않는다. 채팅 전체 Riverpod·Repository 전환, 인증 보안 저장소·Flavor·출시 전략은 이번 UI 동등성 작업의 완료 항목이 아니다.

기존 앱 기능을 유지하면서 공통 통신 기반과 기존 할 일 기능을 첫 전환 대상으로 적용했다. 백엔드와 React·Capacitor 소스는 변경하지 않았다. 커밋·푸시·배포는 수행하지 않았다.

변경 전 정적 분석은 통과했다. 기존 `build` 심볼릭 링크가 가리키는 `/tmp/ochat-flutter-build-output`이 없어 테스트가 시작되지 않았으므로 출력 폴더만 복구했다. 변경 전 기존 테스트 7개가 모두 통과한 상태를 기준으로 작업했다.

## 2. 적용 구조와 파일

```text
TodoPage / TodoEditor
  → TodoViewModel (Riverpod 자동 해제, 화면 상태·작업 중복 방지)
  → TodoRepository (계약) / ApiTodoRepository (세션별 요청·해제)
  → OchatApi (기존 API·JSON 계약)
  → DioHttpClient (타임아웃·취소·통신 오류)
```

| 파일 | 변경 내용 |
|---|---|
| `lib/app.dart`, `lib/core/session/session_providers.dart` | ProviderScope·앱 세션 소유 및 세션 식별자 Provider 연결 |
| `lib/core/network/dio_http_client.dart` | 세션당 Dio 재사용, 연결 10초·전송/수신 20초, 업로드 2분, 요청 취소·정리 |
| `lib/core/network/api_errors.dart` | 인증 만료, 권한 부족, 연결 실패, 취소 오류 구분 |
| `lib/core/api/ochat_api.dart` | 기존 HTTP 호출을 공통 Dio 어댑터로 연결, 할 일 화면 범위 취소 지원 |
| `lib/core/session/ochat_session.dart` | 세션 revision, 이전 응답 무시, 오프라인 복원 시 로그인 대신 연결 오류·재시도 제공 |
| `lib/core/session/native_push.dart` | 앱 세션 폐기 시 등록된 플랫폼 핸들러 정리 |
| `lib/features/todo/domain/todo_repository.dart` | Repository 계약·저장 입력 모델 분리 |
| `lib/features/todo/data/api_todo_repository.dart` | 기존 API 기반 구현, 화면·세션 범위 종료 시 요청 취소 |
| `lib/features/todo/presentation/todo_view_model.dart` | 목록·필터·검색·CRUD 상태, 중복 작업 방지, 늦은 응답 방어 |
| `lib/features/todo/presentation/todo_sheets.dart` | 기존 상세·편집 시트 분리, 높이·키보드 대응, 시트 내 오류 표시 |
| `lib/features/todo/todo_page.dart` | 직접 API 호출·중복 목록 상태 제거, 실제 ViewModel 구독·사용 |
| `lib/core/widgets/async_feedback.dart` | 공통 오류·빈 상태·새로고침 UI, 접근성 알림 |
| `pubspec.yaml`, `pubspec.lock` | Dio·Riverpod 직접 의존성 적용 |

## 3. 유지한 동작과 개선

- 기존 할 일 검색·상태/우선순위/카테고리 필터, 상세 보기, 등록·수정·삭제·완료 전환을 유지했다.
- 오렌지 완료 표시, 필터 텍스트 강조·탭 효과 제거, 카테고리 표시, 한국어 날짜 선택을 유지했다.
- 마감일은 기존 서버 계약인 `YYYY-MM-DD`로 전송한다. 신규 할 일은 서버가 `active`로 생성하므로 생성 요청에는 상태를 추가하지 않고, 수정 요청에서 상태를 전달한다.
- 실패 시 기존 목록과 작성 입력을 유지하며 재시도할 수 있다. 빈 목록도 새로고침할 수 있다.
- 목록 상태는 ViewModel 하나가 소유한다. 폼 컨트롤러는 편집 시트가 소유하고 닫힐 때 해제한다.
- 화면 구독 종료·세션 변경 시 Repository 요청을 취소한다. 진행 중 저장과 중복 완료/삭제를 제한하고, 이전 조회 결과가 새 저장 결과를 덮지 않도록 한다.
- 연결 실패는 자동 로그아웃하지 않으며, 401은 기존 세션 종료 흐름을 사용한다. 403은 권한 오류로 표시한다. 쓰기 요청은 자동 재전송하지 않는다.
- 기존 메뉴 순서·채팅 맞춤 UI·테마 설정은 이번 작업에서 변경하지 않았다.

## 4. 검증 상태

| 검증 | 결과 |
|---|---|
| 변경 전 `flutter analyze` | 문제 없음 |
| 변경 전 `flutter test --no-pub` | 기존 7개 통과 |
| 변경 후 전체 테스트 | 31개 통과: 기존 7 + 통신 5 + ViewModel 9 + 세션 4 + 할 일 위젯 4 + 실제 Provider 수명 2 |
| 변경 후 최종 `flutter analyze --no-pub` | 문제 없음 |
| `flutter build apk --debug --no-pub` | 통과. `build/app/outputs/flutter-apk/app-debug.apk` 생성 |
| `flutter build ios --simulator --no-pub` | 통과. `build/ios/iphonesimulator/Runner.app` 생성 |
| 실서버 통합 검증 | 이번 단계 미실행. 운영 데이터에 테스트 쓰기 없음 |
| iOS·Android 실기기 | 이번 단계 미실행 |

신규 테스트는 실제 Ochat 서버 대신 가짜 Repository·Dio 어댑터를 사용한다. 통신 본문 직렬화·쿠키·멀티파트·날짜 계약, 권한/타임아웃 분류, 중복 제출, 저장/삭제 실패와 재시도, 상태 필터, 취소·늦은 응답, 오프라인 복원, 좁은 라이트 화면·키보드 상태를 검증했다.

Provider 수명 테스트에서는 실제 Repository Provider 연결을 사용하고 API만 대체했다. 서버·사용자 변경 시 이전 요청 토큰 취소 및 목록 교체, 같은 사용자의 정보 갱신 시 불필요한 조회 없이 필터 유지까지 확인했다. 양 OS 빌드 성공은 설치·실행·실서버 통신 성공을 의미하지 않는다.

## 5. 이행 중인 영역과 다음 단계

1. OchatSession은 아직 ChangeNotifier다. Riverpod이 앱 수명과 할 일 기능을 관리하지만 인증 전체를 Notifier·AuthRepository로 옮긴 상태는 아니다. 다음 단계에서 인증 저장·복원·폐기 책임을 분리한다.
2. 쿠키는 아직 기존 SharedPreferences에 저장한다. OS 보안 저장소 도입 시 기존 저장 데이터 이행·실기기 동작을 함께 검증한다. 서버는 쿠키 인증이므로 Refresh Token을 임의 도입하지 않는다.
3. OchatApi는 기존 디코더와 호출 계약을 유지하기 위해 `http.BaseClient` 호환 Dio 어댑터를 사용한다. 각 기능을 typed API로 옮긴 뒤 기존 어댑터·중앙 API를 축소한다. 요청 실행은 Dio지만 `http` 패키지는 아직 필요하다.
4. 아바타·첨부 위젯과 파일 다운로드의 독립 `http.get` 경로는 이번에 전환하지 않았다. 공통 인증·다운로드 서비스 전환 때 함께 연결한다. 업로드는 기존처럼 메모리에 본문을 준비하므로 대용량 스트리밍 개선이 남아 있다.
5. Socket은 기존 ChatController 소유를 유지한다. 단일 세션 서비스 분리, 재접속 동기화·중복 방지·앱 복귀 검증은 다음 단계다.
6. 홈은 탭 재진입 시 기존 서버 요약을 다시 조회한다. 홈·할 일 공유 Repository와 실시간 요약 동기화는 추가 작업이다.
7. 화면 전역 디자인 토큰 대조, 큰 글자·스크린 리더·실기기 검증, Flavor·CI·릴리스 구성은 아직 완료되지 않았다.

다음 작업은 인증·보안 저장소와 Socket을 먼저 조사한 뒤 범위와 테스트 계획을 제시한다. 이번 자동 테스트 통과를 전체 기능 동등성 또는 운영 출시 승인으로 간주하지 않는다.
