# Flutter 디자인 시스템

참조: `../ochat/docs/design-system.md`, `../ochat/web/src/styles/tokens.css` (서버 `126ae78`).

- `lib/core/design/ochat_design.dart`: PC의 웜 뉴트럴 표면·텍스트 3단계·오렌지 강조를 `OchatPalette` ThemeExtension으로 연결한다. 위젯은 `context.colors`를 사용한다.
- 다크/라이트/시스템 테마와 글자 크기는 설정에서 선택하고 저장한다.
- Pretendard Regular/Medium/SemiBold/Bold를 앱에 번들한다. `assets/fonts/OFL.txt`에 라이선스를 포함한다.
- 모서리 8/10/12px, 기본 터치 영역 44px, 입력 힌트 14px. 토글은 50×32px 시각 영역과 44px 터치 높이를 분리한다.
- 채팅 입력은 한 줄부터 최대 5줄, 엔터는 줄바꿈, 전송은 32px 버튼으로만 한다. 입력창 아래 여백은 16px + SafeArea이다.
- 모바일에서는 PC의 호버·마우스 드래그 대신 메뉴, 길게 누르기, 재정렬 목록을 사용한다.
