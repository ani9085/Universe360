# 출시 절차 (안드로이드 · 스팀 · 에픽)

2026-12-27에 확인한 내용입니다. 요금과 규칙은 바뀌므로 신청하기 전에 링크를 다시 봅니다.
에픽의 안내 페이지는 이 컴퓨터에서 열리지 않아 검색 결과에 나온 내용만 적었습니다(※ 표시).

가입, 약관 동의, 본인 확인, 결제, 서명 열쇠 만들기는 모두 사용자가 직접 합니다.

## 권하는 순서

기다리는 시간이 긴 것부터 시작합니다.

1. **사업자와 게임제작업 등록**: 파는 게임을 만드는 사람은 게임제작업을 시·군·구청에 등록해야 합니다([게임산업법 제25조](https://www.law.go.kr/법령/게임산업진흥에관한법률/제25조)).
2. **구글 플레이와 스팀 가입을 함께**: 구글은 시험 참가자 12명과 14일, 스팀은 신원·세금 확인과 21일이 걸립니다.
3. **안드로이드 비공개 테스트**: 진짜 휴대폰에서 처음 돌려 보는 기회도 됩니다. 여기서 나온 문제를 고칩니다.
4. **스팀 상점 페이지를 "출시 예정"으로 공개**: 찜하기를 모읍니다. 그동안 한국 등급분류를 신청합니다.
5. **안드로이드 출시 → 스팀 출시 → 에픽 출시**: 에픽은 스팀에 낸 판을 거의 그대로 씁니다.

## 1. 한국 등급분류

- 한국에서 게임을 유통하려면 등급분류를 받아야 합니다([게임산업법 제21조](https://www.law.go.kr/법령/게임산업진흥에관한법률/제21조)). 개인이 단순 공개를 목적으로 만든 비영리 게임은 예외입니다(시행령 제11조의3).
- **구글 플레이와 에픽**: 스토어가 등급을 매깁니다. 구글은 IARC 설문에 답하면 한국 등급까지 나옵니다([구글 안내](https://support.google.com/googleplay/android-developer/answer/9859655?hl=en)). 에픽게임즈코리아는 자체등급분류사업자로 지정됐습니다([기사](https://zdnet.co.kr/view/?no=20210104110646)).
- **스팀**: 찾은 기사들(2021~2024년)에서는 스팀이 자체등급분류사업자가 아닙니다([기사](https://www.inews24.com/view/1435322)). 그래서 [게임콘텐츠등급분류위원회](https://www.gcrb.or.kr)에 직접 신청합니다. 2026년에 바뀌었는지는 확인하지 못했습니다.
- 수수료는 [요금표](https://www.gcrb.or.kr/Institution/EtcForm01.aspx)에서 종류, 네트워크 대전 여부, 장르, 한글화를 곱해 정합니다. 내려받는 게임으로 보면 100~300 MB의 바탕 금액이 8만 원이고 300 MB부터 36만 원입니다. PC·온라인 게임으로 보면 용량과 상관없이 바탕 금액이 36만 원입니다. **어느 쪽으로 보는지는 위원회에 먼저 물어봅니다.**

## 2. 안드로이드 (구글 플레이)

1. [Play Console 가입](https://support.google.com/googleplay/android-developer/answer/6112435?hl=en): 만 18세 이상, 한 번 25달러, 신분증과 법적 이름의 카드. 개인 계정은 Play Console 앱으로 기기도 확인합니다.
2. 앱을 만들고 AAB 파일을 올립니다. 업로드 열쇠는 사용자가 만들고 따로 보관합니다. 지금 `tools/android/export.sh`는 시험용 열쇠로 서명한 APK를 만들므로, 이때 AAB와 진짜 열쇠를 쓰도록 바꿉니다.
3. 새 앱은 Android 16(API 36)을 겨냥해야 합니다([안내](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)). 우리 앱은 이미 36입니다.
4. 상점 글과 그림, 개인정보처리방침, 광고 여부, 콘텐츠 등급 설문, 대상 연령을 채웁니다. 어린이를 대상에 넣으면 가족 정책도 지켜야 합니다.
5. 새 개인 계정은 [비공개 테스트](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en)에 12명 이상이 14일 동안 이어서 참여해야 출시를 신청할 수 있습니다. 심사는 보통 7일 안에 끝납니다.

## 3. 스팀

1. [Steamworks 가입](https://partner.steamgames.com/doc/gettingstarted/onboarding): 계약 동의, 은행 계좌, 세금 설문, 신원 확인.
2. 게임마다 [100달러](https://partner.steamgames.com/doc/gettingstarted/appfee)를 냅니다. 매출이 1,000달러를 넘으면 돌려받습니다. 낸 날부터 21일이 지나야 출시할 수 있습니다.
3. 게임 번호가 나오면 스팀 친구 초대를 켤 수 있습니다. GodotSteam 플러그인이 더 필요합니다.
4. [콘텐츠 설문](https://partner.steamgames.com/doc/gettingstarted/contentsurvey): **AI로 만든 것이 게임에 들어 있으면 밝혀야 합니다.** 이 게임은 코드, 모형을 빚는 식, 글, 번역을 Claude로 만들었으니 적습니다.
5. 상점 그림, 스크린샷, 예고편 한 편 이상, 설명, 값을 넣고 [심사](https://partner.steamgames.com/doc/store/review_process)를 받습니다. 상점 페이지는 영업일 3~5일, 게임 파일은 1~5일 걸립니다.
6. 상점 페이지를 "출시 예정"으로 [2주 이상](https://partner.steamgames.com/doc/store/releasing) 공개한 다음, 사용자가 출시 단추를 누릅니다.

## 4. 에픽게임즈 스토어 ※

1. [개발자 포털](https://dev.epicgames.com/docs/epic-games-store/get-started/get-started-steps/onboarding)에서 계약과 세금 정보를 내고 게임마다 100달러를 냅니다. 인터넷 같이 놀기에 쓸 열쇠도 같은 포털에서 받습니다([에픽 연결 준비](epic-setup.md)).
2. 상점 페이지를 먼저 심사받고, 게임 파일을 올려 심사받은 다음 [출시](https://dev.epicgames.com/docs/epic-games-store/get-started/get-started-steps/release-your-product)합니다.
3. 여럿이 하는 게임은 다른 PC 스토어의 사용자와도 함께 놀 수 있어야 합니다. 우리 게임의 방 번호는 스토어를 가리지 않습니다.
4. 다른 스토어에 도전 과제가 있으면 에픽에도 있어야 합니다. 지금은 어디에도 없습니다.
5. [수익](https://store.epicgames.com/distribution/revenue-programs/revenue-share)은 게임마다 해마다 첫 100만 달러까지 모두 개발자 몫이고, 그다음부터 88%입니다.

## 우리 게임에 아직 필요한 것

- 진짜 휴대폰, 다른 PC, 컴퓨터 두 대로 해 보기
- 개인정보처리방침. 순위표에 기록을 올리면 기록, 나라, 이름표 번호가 에픽에 남는다는 것을 적습니다.
- 상점 그림과 예고편, 열두 말의 상점 설명
- 번역을 모국어로 쓰는 사람에게 보이기
