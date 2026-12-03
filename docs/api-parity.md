# 서버 API 대응표

기준 서버 `126ae78`, 원본 Capacitor `d9d0ae1`. 구현 추적표이며 테스트 범위와 외부 설정은 `flutter-migration.md`를 참고한다.

| 메서드 | API | Flutter 구현 | 비고 |
|---|---|---|---|
| GET | `/api/admin/users` | `lib/features/settings/admin_page.dart` |  |
| GET | `/api/admin/storage` | `lib/features/settings/admin_page.dart` |  |
| POST | `/api/admin/create-user` | `lib/features/settings/admin_page.dart` |  |
| GET | `/api/admin/audit-logs` | `lib/features/settings/admin_page.dart` |  |
| DELETE | `/api/admin/users/:username` | `lib/features/settings/admin_page.dart` |  |
| POST | `/api/admin/users/:username/reset-password` | `lib/features/settings/admin_page.dart` |  |
| PUT | `/api/admin/users/:username/role` | `lib/features/settings/admin_page.dart` |  |
| POST | `/api/admin/kick/:username` | `lib/features/settings/admin_page.dart` |  |
| DELETE | `/api/admin/channels/:id` | `lib/features/settings/admin_page.dart` |  |
| GET | `/api/ai/status` | `lib/features/settings/server_tools_page.dart` |  |
| POST | `/api/ai/refresh` | `lib/features/settings/server_tools_page.dart` |  |
| GET | `/api/attendance/today` | `lib/features/activity/attendance_page.dart` |  |
| POST | `/api/attendance/clock-in` | `lib/features/activity/attendance_page.dart` |  |
| POST | `/api/attendance/clock-out` | `lib/features/activity/attendance_page.dart` |  |
| GET | `/api/attendance/mine` | `lib/features/activity/attendance_page.dart` |  |
| GET | `/api/attendance/all` | `lib/features/activity/attendance_page.dart` |  |
| POST | `/api/auth/login` | `lib/core/api/ochat_api.dart` |  |
| POST | `/api/auth/logout` | `lib/core/api/ochat_api.dart` |  |
| GET | `/api/auth/me` | `lib/core/api/ochat_api.dart` |  |
| POST | `/api/auth/change-password` | `lib/core/api/ochat_api.dart` |  |
| PUT | `/api/auth/profile` | `lib/core/api/ochat_api.dart` |  |
| GET | `/api/channels` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| POST | `/api/channels` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| PUT | `/api/channels/:id/rename` | `lib/features/chat/channel_settings_page.dart` |  |
| PUT | `/api/channels/:id/alias` | `lib/features/chat/channel_settings_page.dart` |  |
| DELETE | `/api/channels/:id/alias` | `lib/features/chat/channel_settings_page.dart` |  |
| PUT | `/api/channels/order` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| POST | `/api/channels/:id/read` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/channels/:id/members` | `lib/features/chat/channel_settings_page.dart` |  |
| POST | `/api/channels/:id/members` | `lib/features/chat/channel_settings_page.dart` |  |
| DELETE | `/api/channels/:id/members/:username` | `lib/features/chat/channel_settings_page.dart` |  |
| PUT | `/api/channels/:id/owner` | `lib/features/chat/channel_settings_page.dart` |  |
| GET | `/api/dashboard/summary` | `lib/features/home/home_dashboard.dart` |  |
| POST | `/api/dm/open` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/dm/channels` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/drive/home` | `lib/features/files/files_page.dart` |  |
| GET | `/api/drive/browse` | `lib/features/files/files_page.dart` |  |
| POST | `/api/drive/folders` | `lib/features/files/files_page.dart` |  |
| GET | `/api/drive/folders/tree` | `lib/features/files/files_page.dart` |  |
| GET | `/api/drive/files/:id/download` | `lib/features/files/files_page.dart` |  |
| PATCH | `/api/drive/folders/:id` | `lib/features/files/files_page.dart` |  |
| PATCH | `/api/drive/files/:id` | `lib/features/files/files_page.dart` |  |
| POST | `/api/drive/items/move` | `lib/features/files/files_page.dart` |  |
| POST | `/api/drive/items/delete` | `lib/features/files/files_page.dart` |  |
| DELETE | `/api/drive/folders/:id` | `lib/features/files/files_page.dart` |  |
| POST | `/api/drive/folders/:id/restore` | `lib/features/files/files_page.dart` |  |
| DELETE | `/api/drive/folders/:id/permanent` | `lib/features/files/files_page.dart` |  |
| POST | `/api/drive/upload` | `lib/features/files/files_page.dart` |  |
| PUT | `/api/drive/files/:id/favorite` | `lib/features/files/files_page.dart` |  |
| DELETE | `/api/drive/files/:id` | `lib/features/files/files_page.dart` |  |
| POST | `/api/drive/files/:id/restore` | `lib/features/files/files_page.dart` |  |
| DELETE | `/api/drive/files/:id/permanent` | `lib/features/files/files_page.dart` |  |
| DELETE | `/api/drive/trash` | `lib/features/files/files_page.dart` |  |
| GET | `/api/drive/items/:type/:id/permissions` | `lib/features/files/share_page.dart` |  |
| PUT | `/api/drive/items/:type/:id/permissions/:principalType/:principalId` | `lib/features/files/share_page.dart` |  |
| DELETE | `/api/drive/items/:type/:id/permissions/:principalType/:principalId` | `lib/features/files/share_page.dart` |  |
| PUT | `/api/drive/items/:type/:id/general-access` | `lib/features/files/share_page.dart` |  |
| POST | `/api/drive/items/:type/:id/transfer-owner` | `lib/features/files/share_page.dart` |  |
| POST | `/api/files/upload` | `lib/core/api/ochat_api.dart` | 네이티브 채팅 업로드는 upload-base64 사용 |
| POST | `/api/files/upload-base64` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/files/:id` | `lib/core/widgets/attachment_view.dart` | 서버 반환 첨부 URL로 인증 다운로드 |
| PATCH | `/api/messages/:id` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| DELETE | `/api/messages/:id` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/messages/search` | `lib/features/chat/search_page.dart` |  |
| GET | `/api/channels/:id/messages/:messageId/context` | `lib/features/chat/search_page.dart` |  |
| GET | `/api/channels/:id/messages` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/notifications` | `lib/features/activity/notifications_page.dart` |  |
| GET | `/api/notifications/unread-count` | `lib/core/api/ochat_api.dart` | 미읽음은 더 상세한 unread-summary로 대체 |
| GET | `/api/notifications/unread-summary` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/notification-mutes` | `lib/features/chat/channel_settings_page.dart` |  |
| PUT | `/api/notification-mutes/:channelId` | `lib/features/chat/channel_settings_page.dart` |  |
| DELETE | `/api/notification-mutes/:channelId` | `lib/features/chat/channel_settings_page.dart` |  |
| POST | `/api/push/register` | `lib/core/session/native_push.dart` | APNs/FCM 외부 구성 필요 |
| DELETE | `/api/push/register` | `lib/core/session/native_push.dart` | APNs/FCM 외부 구성 필요 |
| PATCH | `/api/notifications/:id/read` | `lib/features/activity/notifications_page.dart` |  |
| POST | `/api/notifications/read-all` | `lib/features/activity/notifications_page.dart` |  |
| DELETE | `/api/notifications/:id` | `lib/features/activity/notifications_page.dart` |  |
| DELETE | `/api/notifications` | `lib/features/activity/notifications_page.dart` |  |
| GET | `/api/schedules/mine` | `lib/features/schedule/schedule_page.dart` |  |
| POST | `/api/schedules` | `lib/features/schedule/schedule_page.dart` |  |
| DELETE | `/api/schedules/:id` | `lib/features/schedule/schedule_page.dart` |  |
| PUT | `/api/schedules/:id` | `lib/features/schedule/schedule_page.dart` |  |
| GET | `/api/health` | `lib/features/settings/server_tools_page.dart` |  |
| GET | `/api/server-code` | `lib/features/settings/server_tools_page.dart` |  |
| GET | `/.well-known/ochat-push.json` | `lib/features/settings/server_tools_page.dart` |  |
| GET | `/api/todos` | `TodoPage → TodoViewModel → ApiTodoRepository → OchatApi` | 2026-10-05: 공통 Dio 경로, 화면·세션 범위 취소 |
| POST | `/api/todos` | `TodoPage → TodoViewModel → ApiTodoRepository → OchatApi` | 생성 상태는 서버의 active 계약 유지 |
| PUT | `/api/todos/:id` | `TodoPage → TodoViewModel → ApiTodoRepository → OchatApi` | 날짜 YYYY-MM-DD, 기존 active/completed 계약 유지 |
| DELETE | `/api/todos/:id` | `TodoPage → TodoViewModel → ApiTodoRepository → OchatApi` | 실패 시 목록 유지, 중복 작업 제한 |
| GET | `/api/users` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/users/online` | `lib/core/api/ochat_api.dart + lib/features/chat/chat_controller.dart` |  |
| GET | `/api/users/:username/avatar` | `lib/features/home/home_shell.dart` |  |
