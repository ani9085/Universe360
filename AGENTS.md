# Dear Universe 작업 규칙

이 저장소는 Claude Code 단독 개발 구조입니다. 병렬 개발을 전제로 한 원본 규칙은 `docs/spec/AGENTS.md`에 남아 있습니다.

먼저 [README.md](README.md), [CONTRACT.md](CONTRACT.md), [docs/design.md](docs/design.md)를 읽습니다. 화면·글·규칙을 정할 때의 기준은 `docs/design.md`이고,
원본 명세 `docs/spec/MVP_SPEC.md`와 달라진 점은 README에 적혀 있습니다.

- **게임의 결**: 아기자기하고 전 연령이 즐길 수 있어야 합니다. 침략·전투는 없습니다. 화면 글은 쉬운 한국어(해요체)로 쓰고,
  같은 것은 늘 같은 이름으로 부릅니다(이웃, 친밀도, 연료, 편지, 우표첩, 기지, 숨은 물건). `tests/suites/test_content.gd`가 말투를 검사합니다.
- **다른 말**: 화면 글은 `Say.t("우리말")`로만 내보냅니다. 글을 고치면 `python tools/build_lang.py all`로 열한 말이 빠지지 않았는지 보고, 화면은 `TONGUE=en`과 글이 긴 `TONGUE=de`, `TONGUE=ru`로도 찍어 봅니다.
  폴란드말과 러시아말은 수 뒤의 이름이 바뀌므로, 옮긴 글에는 다섯일 때의 꼴로 적고("%d лет") 새 이름은 `src/core/say.gd`의 `FORMS`에 넣습니다.
  이름이나 수를 끼워 넣는 문장은 `Say.named`, `Say.fit`, `Say.placed`, `Say.both`, `Say.listed`를 지나야 말마다 맞는 꼴이 됩니다.
  라벨의 글을 `Ui.text`를 거치지 않고 바로 바꿀 때는 `Say.tight`를 씌워 관사("de el Sol" → "del Sol")를 합칩니다.
- **화면 모양**: 항공서간 종이 화면을 씁니다. 빨강은 지금 할 일 하나에만, 종이는 한 번에 한 장만 펼칩니다.
  틀·게이지·아이콘은 우체국에 있을 법한 물건으로 만들고, 고칠 때마다 `docs/design.md` 8절의 다섯 물음을 봅니다. 색·글꼴·크기는 `src/ui/ui_kit.gd`의 이름으로만 씁니다.
- **상태 변경은 명령으로만**: 화면은 `Session.dispatch(command)`만 부르고 상태를 직접 고치지 않습니다. 규칙은 `src/`의 순수 로직에 두고 테스트를 붙입니다.
- **결정성**: tick 로직에는 난수·시스템 시각·네트워크를 쓰지 않습니다. 화면 연출(캐릭터 걸음, 꾸밈)만 난수를 씁니다.
- **실제 데이터와 상상의 구분**: 관측값·모델값·게임 설정을 섞지 않습니다. 수치는 출처·조회 시각과 함께 `tools/build_catalog.py`·`tools/catalog_far.py`에 적고,
  확인하지 못한 값은 `null`로 둡니다. 글로 적은 사실은 `docs/data-sources.md`에 확인한 곳을 남깁니다. 이웃·지형·자원은 상상임을 화면에 밝힙니다.
- **자산**: 모형은 `tools/models/`의 도형식으로 빚고 삼각형을 줄여 굽습니다(`make.sh`. 줄인 다음에는 `rough.py`로 색이 거친 곳을, `bent.py`로 뜯긴 면을 재고 `compare.gd`로 앞뒤 사진을 견줍니다. 창·문·곡선을 빚는 법은 `docs/design.md` 10절). 아이콘은 코드로 만듭니다. 효과음은 가락이 있는 것(발소리, 편지, 도장)은 `tools/music/steps.py`로 악기 녹음을 구워 `assets/sfx/`에 두고, 나머지는 `src/ui/sfx.gd`가 코드로 만듭니다. 음악은 `tools/music/songs.py`에 새로 지어 진짜 악기 녹음으로 굽고(`bake.py`), 구운 다음에는 `check.py`로 잽니다. 이미 있는 노래의 가락은 쓰지 않습니다. 물건 아이콘은 `tools/models/things.py`로 빚어 `things.gd`로 찍습니다. `t_`로 시작하는 모형은 아이콘을 찍는 데만 쓰고 앱에 담기지 않으므로 게임에서 부르지 않습니다. 외부 자산은 글꼴 셋(과 거기서 만든 유럽 글자), 행성 카드 사진 스무 장(`tools/photos.py`), 음악과 효과음에 쓴 악기 녹음(`docs/data-sources.md` 음악 절)뿐이며, 더 넣어야 하면 라이선스와 출처를 기록합니다.
  다른 게임의 캐릭터·디자인을 따라 하지 않습니다.
- **검증**: 고친 뒤 `tools/check_scripts.sh` → 헤드리스 테스트 → `tools/smoke.sh`(실제 창) 순으로 확인합니다. 놀이를 고쳤으면 `tools/games_check.sh <이름>`,
  화면을 고쳤으면 `tools/shots.sh`로 찍어 눈으로 봅니다. 물건을 놓는 방식이나 캐릭터의 걸음·자세·무대 자리를 고쳤으면 `tools/overlap_check.sh`로 서로 파고드는 곳을 잽니다. 재미와 헷갈림은 자동 검사가 찾지 못하므로 `tools/hands.sh`로 몇 초씩 직접 해 봅니다.
  커밋하기 전에는 고른 단계만이 아니라 처음부터 끝까지(`tools/smoke_split.sh`) 돌립니다. 같이 놀기만 보고 넘어갔다가 저장이 멈추는 버그를 놓친 적이 있습니다.
  문법 오류가 있으면 Godot이 끝나지 않으므로 자동화할 때는 시간 제한을 겁니다. 실행하지 않은 것을 됐다고 적지 않습니다.
  누르는 것을 고쳤으면 `TOUCH=phone SIZE=2400x1080`과 `TOUCH=pad SIZE=1920x1200`으로도 `tools/smoke.sh`를 돌립니다. 크기나 자리를 고쳤으면 `TOUCH=phone`, `TOUCH=pad`로 찍은 화면도 봅니다.
  오프닝(`scenes/title/opening_view.gd`)을 고쳤으면 `tools/shots.sh 폴더 opening=1,opening=3,…,opening=39`처럼 2초마다 찍어 처음부터 끝까지 봅니다(`opening=0-41`은 끝까지 틀고 마지막 한 장만 찍습니다). 장면의 때는 곡의 마디에 맞춰져 있습니다. 플레이 영상은 `tools/film.sh`로 찍습니다.
  창을 띄우는 검사는 소리 없이 돕니다(`--audio-driver Dummy`). 소리를 들어야 할 때만 `SOUND=1`을 앞에 붙입니다.
- **같이 놀기**: 다른 컴퓨터와는 `src/link/`으로만 이어집니다. 방을 연 선장의 컴퓨터가 규칙을 돌리고, 친구의 컴퓨터는 같은 명령을 같은 차례로 따라 합니다. 받은 글은 `Wire`가 검사해서
  모르는 모양이면 버립니다. 방을 열거나 찾기 전에는 아무것도 내보내지 않고, 이름·글을 적어 보내는 기능은 넣지 않습니다(정해진 말카드 여덟 장, 춤·표정, 이름표 낱말의 번호만). 이름표의 낱말(`data/nicknames.json`)은 뒤에만 덧붙이고 차례를 바꾸지 않습니다. 번호로 오가기 때문입니다. 고쳤으면 `tools/link_check.sh`로 창 없는 게임 셋을 이어 확인하고, `LATE=75`를 앞에 붙여 인터넷처럼 늦게 닿는 길로도 돌립니다.
- **휴대폰과 태블릿**: `docs/design.md` 8절의 "휴대폰과 태블릿"을 따릅니다. 손가락은 `scenes/ui/fingers.gd`로만 받고, 크기는 `Touch.mm`과 `Touch.grow`로 정하고, 크기가 바뀌면 다시 맞추도록 `Touch.FITS` 무리에 넣습니다. 앱은 `tools/android/export.sh`로 만듭니다.
- **우리 서버·유료 API·LLM은 쓰지 않습니다.** 밖으로 이어지는 길은 셋뿐입니다: 같은 와이파이의 친구, 에픽 온라인 서비스의 방 번호와 순위표(사용자가 2026-12-27에 정함. 플러그인과 `epic_keys.txt`가 있을 때), 스팀 친구(GodotSteam 플러그인과 게임 번호가 있을 때).
  순위표는 펼치기 전에는 아무것도 묻지 않고, 기록은 올리기를 눌렀을 때만 수와 나라와 이름표 번호로 나갑니다.
  `epic_keys.txt`와 에픽 플러그인의 파일은 저장소에 올리지 않습니다. 에픽 가입, 약관 동의, 값 옮겨 적기는 사용자가 직접 합니다(`docs/epic-setup.md`). 파일 내려받기, 삭제, 환경 변경 같은 일은 사용자에게 먼저 묻습니다.
- 작은 단위로 구현·검증·커밋합니다. `main` 병합은 사용자 승인 후에 합니다.
