# Capacitor → Flutter 반영 기록

이 문서의 아래 내용은 기존 이식 작업 당시의 기록입니다. 2026-10-05 이후 아키텍처 개선과 현재 검증 결과는 `FLUTTER_IMPLEMENTATION_PROGRESS.md`를 확인하세요. 기존 기능을 유지하면서 공통 Dio 통신과 할 일 Riverpod·MVVM·Repository 전환을 적용했습니다.

작업 위치: `ochat-app` (Flutter/Dart). 참조: `ochat-mobile`의 `d9d0ae1`, PC/서버 `126ae78`.
기존 Flutter 소스는 `/tmp/ochat-flutter-before-port`에 백업했다. 이 프로젝트는 작업 전부터 첫 커밋이 없는 상태였으며, 이번 작업에서 push하지 않았다.

## 반영 범위

- PC 의미 색상·Pretendard·라이트/다크/시스템 테마, 글자 크기, 작은 토글 및 입력 힌트.
- 채팅 진입/재진입 시 최신 메시지, 한 줄 입력 시작·엔터 줄바꿈·작은 전송 버튼·하단 여백, 키보드 높이 변경 대응.
- 이전 메시지, 읽음 표시, 메시지 수정/삭제/복사/답장, 서버 전체 검색과 검색 문맥, 첨부 업로드·미리보기·다운로드.
- 공개/비공개 채널 생성, 별칭·이름·터치 순서 변경, 채널 알림, 멤버 초대/내보내기/나가기/방장 위임.
- AI DM 및 스트림 시작/청크/종료/취소/오류, 최근 대화 요약.
- 파일함 홈/최근/내 파일/채팅 첨부/즐겨찾기/공유받은 파일/휴지통, 파일·폴더 공유 권한·일반 액세스·소유권 이전, 이름·이동·다중 선택 삭제·복원·영구 삭제.
- 기본 시스템 폴더도 공유 설정 제공. 하위 폴더는 별도 Flutter 경로로 열어 헤더 뒤로가기를 제공한다.
- 일정 월/주/일 보기, 시간 비례 일정·겹침 열 배치, 연결 채널 선택/이동, 일정 길이 보존. PC의 마우스 드래그 이동/크기 조절은 모바일 편집 화면으로 제공한다.
- 출퇴근 기록·월간 내 기록·관리자 전체 직원 출결.
- 알림 목록·필터·읽음·모두 읽음·삭제·채널 이동.
- 관리자 사용자 생성·역할·비밀번호 초기화·접속 종료·삭제, 채널 삭제, 저장공간·감사 로그.
- 서버/AI/푸시 공개키 상태, 프로필·최신 아바타·비밀번호·서버 설정.
- iOS APNs 및 Android FCM 네이티브 채널, 서버 토큰 등록/해제, 알림 클릭, 알림 종류·소리·수신 시간 설정.

## 검증

- `flutter analyze`: No issues found.

- Flutter 위젯 테스트: 짧은 입력창/줄바꿈/전송, 이미 로드된 채팅 하단 이동, 시스템 폴더 공유 변경, 뷰어 수정 차단, 일정의 원래 채널 이동, 작은 토글, 첫 실행.
- `tool/verify_local_api.dart`: 실제 백엔드를 별도 DB/4107 포트로 실행해 통합 검증 20개 통과. 사용자 데이터가 있는 4000 서버에 테스트 쓰기를 하지 않았다.
- iPhone 14 Pro iOS 26.2 시뮬레이터 빌드·실행, 로그인 이후 홈 화면 확인.
- Android 디버그 APK 빌드 통과 (`build/app/outputs/flutter-apk/app-debug.apk`).
- API 목록은 `api-parity.md` 참고. 목록 연결은 모든 API에 대한 종단간 테스트를 의미하지 않는다.

## 외부 설정 및 검증 범위

- iOS 번들 ID는 기존 Flutter의 `com.orangefactory.ochatApp`을 유지한다. APNs 서버/게이트웨이에서 이 앱 ID와 서명 팀·키를 설정해야 실제 푸시를 수신한다. Debug는 development, Release/Profile은 production entitlement이다.
- Android 패키지는 기존 `com.orangefactory.ochat_app`을 유지한다. 이에 맞는 Firebase Android 앱의 `android/app/google-services.json`이 필요하다. Capacitor 설정은 `com.orangefactory.ochat.mobile`용이므로 그대로 복사하지 않았다. 설정이 없으면 등록 화면이 구성 필요 메시지를 표시한다.
- 실제 기기의 APNs/FCM 수신, 실제 AI 제공자 응답은 이번 테스트에 포함하지 않았다.
- 최근 대화 AI 요약은 Capacitor와 동일하게 `channelId` 기반이다. 읽지 않은 메시지 기준 요약과 감사 로그 조건 검색은 원본 Capacitor에서도 미완료였던 범위다.

## 실행

```sh
cd /Users/suhyeon/Desktop/repository/ochat-app
flutter run -d 6DD9BB08-8605-44E0-9C5F-400120229FCB
```

실행 중 `r`은 Dart hot reload, `R`은 hot restart이다. Swift/Kotlin 변경은 다시 빌드해야 한다.
시뮬레이터 접속 URL: `http://127.0.0.1:4000`.
Desktop 동기화가 빌드 결과에 Finder 메타데이터를 붙여 codesign을 방해하므로 이 Mac의 `build`는 `/tmp/ochat-flutter-build-output`을 가리킨다. Git에서는 제외한다.
