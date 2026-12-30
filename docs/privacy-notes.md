# 개인정보처리방침의 근거와 상점 답안

[한국어 방침](privacy.md)과 [영어 방침](privacy.en.md)을 이렇게 쓴 까닭입니다. 2026-12-30에 코드와 빌드한 파일을 보고 적었습니다. 법률 자문이 아니므로, 내놓기 전에 [개인정보 포털](https://www.privacy.go.kr)의 작성 안내와 한 번 견주세요.

## 정해야 하는 것

| 자리 | 권하는 답 |
|---|---|
| 만든 사람의 이름 | 구글 플레이와 스팀에 적을 이름과 똑같이. 다르면 구글이 돌려보냅니다 |
| 문의 메일 | **새로 만든 국내 메일.** 평소 쓰는 주소는 모두에게 보이게 됩니다. 국내 메일이면 "나라 밖으로 옮김"을 따로 적지 않아도 됩니다([제28조의8](https://www.law.go.kr/법령/개인정보보호법/제28조의8)) |
| 메일을 간직하는 기간 | 1년 |
| 보호책임자 | 혼자 만들면 본인 ([제30조](https://www.law.go.kr/법령/개인정보보호법/제30조) 제1항 제6호) |
| 올려 둘 주소 | 누구나 로그인 없이 볼 수 있는 웹 쪽. 구글은 PDF를 받지 않습니다. 이 저장소가 공개라서 GitHub Pages로도 됩니다 |

방침을 채운 다음에는 **게임 안에서도 볼 수 있어야 합니다**([구글 정책](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en)). 지금은 없습니다. 설정에 한 줄을 넣고, 주소는 글로도 보여 줍니다.

## 방침의 글과 그 근거

| 방침의 글 | 확인한 것 |
|---|---|
| 아무것도 보내지 않는다 | `src`와 `scenes`에 웹 요청, 기기 번호 읽기, 분석 도구가 없음. 빌드한 윈도우 게임을 빈 폴더에서 첫 화면에 42초 켜 두고 0.7초마다 보았을 때 TCP 연결과 UDP 창구가 하나도 없음 |
| 방을 열거나 찾을 때만 네트워크를 쓴다 | `src/link/nearby.gd`, `src/link/link.gd`. 진짜 와이파이의 두 기기 사이에서 오가는 것을 엿보아 확인하지는 않음 |
| '시간 우체통'의 글, '빛 편지', 직접 적은 내 행성의 이름은 빼고 보낸다 | `src/link/wire.gd`의 `_without_letter` |
| 그림은 누를 때만 사진 폴더에 넣는다 | `scenes/ui/light_sheet.gd`의 `_keep`, `scenes/ui/post_sheet.gd`의 `send`, `src/ui/gallery.gd`. 안드로이드의 권한은 늘지 않음(보관증 그림을 넣을 때 가상 휴대폰에서 확인) |
| 그림을 읽는 것은 사용자가 고른 한 장뿐이다 | `scenes/main/main.gd`의 `pick_card`(기기의 파일 고르기 창), `paste_card`(단추를 누를 때만 클립보드의 그림), `_on_dropped`(창에 끌어다 놓은 그림). 사진 폴더를 훑는 코드는 없음 |
| 그림 엽서에 직접 적은 이름이 없다 | `src/home/postcard.gd`의 `pack`. `tests/suites/test_postcard.gd`가 확인 |
| 손님의 기기에는 함께한 여행이 남지 않는다 | `src/core/session.gd`의 `save_game` |
| 권한 네 가지 | 빌드한 APK에서 읽음 |
| 구글 백업에 들어갈 수 있다 | APK의 `allowBackup=true`. 끄려면 `export_presets.cfg`의 `user_data_backup/allow`. 기기를 바꿔도 여행이 이어지므로 켜 두기를 권함 |

방침이 맞는 것은 **에픽 기능이 꺼진 판**뿐입니다. 지금 빌드는 모두 꺼져 있습니다(`epic_keys.txt`가 없음).

## 구글 플레이 답안 (에픽 기능이 꺼진 판)

- **데이터 보안**: "사용자 데이터를 수집하거나 공유합니까?" → 아니요. 기기 안에서만 다루는 것은 적지 않아도 됩니다([안내](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en)). 문의 메일은 앱 밖의 일입니다. 방침 주소는 그래도 적습니다. 같은 와이파이로 주고받는 자료를 어떻게 적는지는 안내에서 찾지 못했으니 설문의 도움말을 한 번 더 봅니다.
- **광고** 없음, **로그인** 없음, **앱 내 구매** 없음.
- **대상 연령**: 전 연령이 하는 게임이므로 어린이를 빼면 사실과 다릅니다. 어린이를 넣으면 [가족 정책](https://support.google.com/googleplay/android-developer/answer/9893335?hl=en)이 걸리는데, 광고도 계정도 글 보내기도 없어 지킬 것이 적습니다.
- **콘텐츠 등급 설문**: 폭력, 공포, 욕설, 약물 없음. 다른 사람과 만나는 기능은 "있음(같은 와이파이, 정해진 카드와 춤만)". **행성 돌림판과 깃발 대결의 도전장은 숨기지 말고 적습니다.** 돌림판은 거는 것이 없고, 도전장은 그 판에서 딴 깃발을 겁니다. 돈이나 재화로 바꿀 수 없습니다.

## 에픽 기능을 켤 때

**첫 판은 끈 채로 내기를 권합니다.** 까닭은 셋입니다.

1. 켜면 "아무것도 모으지 않는다"고 말할 수 없습니다. 에픽이 만든 번호, 인터넷 주소, 순위표의 기록과 나라가 에픽에 갑니다.
2. 어린이가 대상에 들어 있으면 구글은 어린이용으로 승인되지 않은 외부 도구를 넣지 못하게 합니다. 에픽 온라인 서비스가 그 승인을 받았는지 찾지 못했습니다. 만 14세 미만의 개인정보를 동의받아 다루려면 보호자의 동의와 그 확인이 필요합니다([제22조의2](https://www.law.go.kr/법령/개인정보보호법/제22조의2)). 나라마다 나이와 방법이 다릅니다.
3. 두 사람이 진짜 인터넷으로 해 본 적이 아직 없습니다.

지금 APK에는 기능이 꺼져 있어도 에픽의 프로그램 조각(`libEOSSDK.so` 25.7 MB, `libeosg…so` 2.4 MB, 압축 전)이 들어 있습니다. **안드로이드 첫 판은 이 조각까지 빼고 만들어야** 심사에서 물을 것이 없고 용량도 줄어듭니다. 아직 빼지 않았습니다.

켜기로 하면 방침의 2번 뒤에 아래를 넣고, "짧게 말하면"의 첫 줄과 구글의 데이터 보안 답을 함께 고칩니다.

> **인터넷으로 같이 놀거나 순위표를 볼 때**
>
> 이 기능을 누르기 전에는 아무것도 보내지 않습니다. 누르면 Epic Games, Inc.(미국)의 에픽 온라인 서비스로 다음이 갑니다. 에픽 계정은 필요하지 않습니다.
>
> - 이어 주기: 에픽이 이 기기에 새로 만들어 주는 번호, 인터넷 주소(IP), 방 번호와 사람 수, 놀이를 하는 동안 오가는 자료
> - '순위표에 올리기'를 눌렀을 때만: 기록의 값, 직접 고른 나라, 이름표의 낱말 번호
>
> 순위표의 기록은 【지워 달라고 할 때까지】 남습니다. 지우고 싶으면 문의 메일로 이름표와 기록을 알려 주세요. 보내고 싶지 않으면 이 기능을 쓰지 않으면 됩니다. 혼자 하기와 한 화면, 같은 와이파이 놀이는 그대로 할 수 있습니다.

> **Playing over the internet and leaderboards**
>
> Nothing is sent until you choose one of these features. When you do, the following goes to Epic Online Services, run by Epic Games, Inc. (United States). You don't need an Epic account.
>
> - To connect players: an ID that Epic creates for this device, your internet address (IP), the room number and number of players, and data exchanged while you play
> - Only when you choose to post to a leaderboard: your score, the country you picked, and the word numbers of your name tag
>
> Leaderboard entries stay 【until you ask for them to be deleted】. To have one deleted, email us your name tag and score. If you would rather not send this data, don't use these features. Playing alone, on one screen or on the same Wi-Fi works without them.

그 전에 확인할 것: 에픽 개발자 포털에서 한 사람의 기록을 지울 수 있는지, 에픽이 자료를 얼마나 간직하는지, 어린이가 쓰는 게임에 대한 에픽의 약관.
