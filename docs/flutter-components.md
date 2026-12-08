# Flutter 디자인 시스템 사용법

`docs/Ochat-Design-System.md`가 정한 규격을 Flutter 코드로 옮긴 층이다. 화면 코드는 `package:ochat_app/core/ochat_ui.dart` 하나만 가져오면 토큰과 공용 컴포넌트를 모두 쓸 수 있다.

## 세 층

| 층 | 위치 | 하는 일 |
|---|---|---|
| 토큰 | `lib/core/design/ochat_design.dart` | 색, 간격, 모서리, 글자 값 |
| 테마 | 같은 파일의 `_theme` | Material 위젯(버튼, 입력, 칩, 시트, 다이얼로그, 목록 줄)의 기본 모양 |
| 컴포넌트 | `lib/core/widgets/` | 여러 화면이 같이 쓰는 조합 위젯 |

모양을 바꿀 때는 위에서부터 본다. 값이면 토큰, Material 위젯의 기본 모양이면 테마, 조합이면 컴포넌트를 고친다. 화면에서 `styleFrom`이나 `TextStyle`로 따로 맞추지 않는다.

## 토큰

| 종류 | 쓰는 법 | 비고 |
|---|---|---|
| 색 | `context.colors.primary` | `OchatPalette`. 다크와 라이트가 같은 이름을 쓴다 |
| 간격 | `OchatSpace.x4`, `OchatGap.h3`, `OchatGap.w2` | 4 단위. `OchatGap`은 빈칸용 `SizedBox` |
| 모서리 | `OchatCorners.control`, `surface`, `dialog`, `pill` | `BorderRadius` 값 |
| 글자 | `OchatText.heading2`, `body`, `label`, `caption` | 앱 글꼴(Pretendard)이 들어 있다 |

색을 더할 때는 `OchatPalette`에 필드를 추가하고 다크, 라이트, `lerp` 세 곳을 함께 채운다.

## 컴포넌트

| 필요할 때 | 쓰는 것 |
|---|---|
| 화면이나 탭의 제목과 설명 | `OchatPageHeading` |
| 목록 묶음 위 작은 제목, 개수, 오른쪽 동작 | `OchatSectionHeader` |
| 여러 줄을 한 덩어리로 묶는 바탕 | `OchatPanel` (`crossAxisAlignment`로 정렬) |
| 화면에 계속 남는 오류와 다시 시도 | `OchatBanner` |
| 카드로 띄운 목록 한 줄(길게 눌러 선택) | `OchatListCard` |
| 가로로 미는 필터, 탭 칩 | `OchatFilterBar`, `OchatFilterBar.labels` |
| 안 읽은 수 배지 | `OchatCountBadge` (`compact`는 아이콘 위) |
| 상태, 분류 꼬리표 | `OchatTag` (`emphasized`는 강조) |
| 켜고 끄는 설정 한 줄 | `OchatSwitchTile`, `OchatSwitch` |
| 하단 시트 | `showOchatSheet` + `OchatSheetBody` |
| 목록에서 하나 고르기, 항목의 동작 메뉴 | `pickOption` (`icon`은 줄 아이콘, `title`과 `message`는 머리말) |
| 확인 받기, 글자 입력 받기 | `confirmAction`(삭제는 `destructive: true`), `promptText` |
| 잠깐 뜨는 안내와 오류 | `showNotice`(`actionLabel`, `onAction`으로 동작 버튼), ViewModel 오류는 `listenForError` |
| 불러오는 중, 비어 있음, 실패 | `OchatLoading`, `OchatButtonSpinner`, `OchatEmpty`, `AsyncFeedback` |

## 규칙

- 화면에 `Color(0x...)`, `Colors.white`, `Colors.black`을 쓰지 않는다. 필요한 색이 없으면 팔레트에 추가한다.
- 화면에서 `AlertDialog`, `SnackBar`, 시트 손잡이를 직접 만들지 않는다. 위 표의 함수를 쓴다.
- 하단 시트는 `showModalBottomSheet`를 직접 부르지 않고 `showOchatSheet`나 `pickOption`을 쓴다. 높이가 고정된 목록 시트(참여자 목록)만 예외다.
- 간격은 4 단위 값이면 `OchatSpace`, `OchatGap`을 쓴다. 4 단위가 아닌 값(5, 6, 10, 14 등)이 아직 화면에 남아 있고, 그 화면의 모양을 손볼 때 함께 맞춘다.
- 같은 모양이 두 화면에 나오면 `lib/core/widgets/`로 옮기고 `ochat_ui.dart`에 내보낸다. 한 화면에서만 쓰는 조각은 그 화면 파일에 private 위젯으로 둔다.
- 색 바탕 위에 `ListTile`을 올릴 때는 `Container`가 아니라 `Material`(또는 `OchatPanel`, `Card`)에 색을 칠한다. 그래야 눌림 효과가 보인다.
- 컴포넌트를 추가하거나 바꾸면 `test/design_system_test.dart`에 다크와 라이트 양쪽 확인을 더한다.
