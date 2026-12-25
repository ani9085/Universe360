# Dear Universe 작업 규칙

이 저장소는 Claude Code 단독 개발 구조입니다. 병렬 개발을 전제로 한 원본 규칙은 `docs/spec/AGENTS.md`에 남아 있습니다.

먼저 [README.md](README.md), [CONTRACT.md](CONTRACT.md), [docs/design.md](docs/design.md)를 읽습니다. 화면·글·규칙을 정할 때의 기준은 `docs/design.md`이고,
원본 명세 `docs/spec/MVP_SPEC.md`와 달라진 점은 README에 적혀 있습니다.

- **게임의 결**: 아기자기하고 전 연령이 즐길 수 있어야 합니다. 침략·전투는 없습니다. 화면 글은 쉬운 한국어(해요체)로 쓰고,
  같은 것은 늘 같은 이름으로 부릅니다(이웃, 친밀도, 연료, 편지, 우표첩, 기지, 숨은 물건). `tests/suites/test_content.gd`가 말투를 검사합니다.
- **다른 말**: 화면 글은 `Say.t("우리말")`로만 내보냅니다. 글을 고치면 `python tools/build_lang.py all`로 일곱 말이 빠지지 않았는지 보고, 화면은 `TONGUE=en`과 글이 긴 `TONGUE=de`로도 찍어 봅니다.
  이름이나 수를 끼워 넣는 문장은 `Say.named`, `Say.fit`, `Say.placed`, `Say.both`, `Say.listed`를 지나야 말마다 맞는 꼴이 됩니다.
  라벨의 글을 `Ui.text`를 거치지 않고 바로 바꿀 때는 `Say.tight`를 씌워 관사("de el Sol" → "del Sol")를 합칩니다.
- **화면 모양**: 항공서간 종이 화면을 씁니다. 빨강은 지금 할 일 하나에만, 종이는 한 번에 한 장만 펼칩니다. 색·글꼴·크기는 `src/ui/ui_kit.gd`의 이름으로만 씁니다.
- **상태 변경은 명령으로만**: 화면은 `Session.dispatch(command)`만 부르고 상태를 직접 고치지 않습니다. 규칙은 `src/`의 순수 로직에 두고 테스트를 붙입니다.
- **결정성**: tick 로직에는 난수·시스템 시각·네트워크를 쓰지 않습니다. 화면 연출(캐릭터 걸음, 꾸밈)만 난수를 씁니다.
- **실제 데이터와 상상의 구분**: 관측값·모델값·게임 설정을 섞지 않습니다. 수치는 출처·조회 시각과 함께 `tools/build_catalog.py`·`tools/catalog_far.py`에 적고,
  확인하지 못한 값은 `null`로 둡니다. 글로 적은 사실은 `docs/data-sources.md`에 확인한 곳을 남깁니다. 이웃·지형·자원은 상상임을 화면에 밝힙니다.
- **자산**: 모형은 `tools/models/`의 도형식으로 빚고, 소리와 아이콘은 코드로 만듭니다. 외부 자산은 글꼴 셋(과 거기서 만든 악센트 글자)뿐이며, 더 넣어야 하면 라이선스와 출처를 기록합니다.
  다른 게임의 캐릭터·디자인을 따라 하지 않습니다.
- **검증**: 고친 뒤 `tools/check_scripts.sh` → 헤드리스 테스트 → `tools/smoke.sh`(실제 창) 순으로 확인합니다. 놀이를 고쳤으면 `tools/games_check.sh <이름>`,
  화면을 고쳤으면 `tools/shots.sh`로 찍어 눈으로 봅니다.
  문법 오류가 있으면 Godot이 끝나지 않으므로 자동화할 때는 시간 제한을 겁니다. 실행하지 않은 것을 됐다고 적지 않습니다.
- **외부 서버·유료 API·LLM·비밀키는 쓰지 않습니다.** 파일 내려받기, 삭제, 환경 변경 같은 일은 사용자에게 먼저 묻습니다.
- 작은 단위로 구현·검증·커밋합니다. `main` 병합은 사용자 승인 후에 합니다.
