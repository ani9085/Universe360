# 로컬 작업 위치

2026-11-29 PC 정리 때 이 저장소의 로컬 작업 폴더를 옮겼습니다. 다음 작업은 새 위치에서 하면 됩니다.

| 새 위치 | 예전 위치 | 비고 |
|---|---|---|
| `C:\dev\universe360` | `%USERPROFILE%\OneDrive\문서\New project\universe360` | 메인 체크아웃, OneDrive에서 빼냄 |
| `C:\dev\Universe360-colony` | `%USERPROFILE%\OneDrive\문서\New project\Universe360-colony` | git worktree |
| `C:\dev\Universe360-integration` | `%USERPROFILE%\OneDrive\문서\New project\Universe360-integration` | git worktree |
| `C:\dev\Universe360-nav` | `%USERPROFILE%\OneDrive\문서\New project\Universe360-nav` | git worktree |

git worktree 연결은 이동 후 `git worktree repair`로 새 경로에 맞춰 두었습니다.
빌드 결과물(target, node_modules, build 등)은 새 위치에서 다시 빌드하면 됩니다.
