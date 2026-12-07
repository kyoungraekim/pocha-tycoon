# 포차 타이쿤 공약집 — 해커톤 이후 개발 약속

> **포차 타이쿤: 술게임의 신 (Pocha Tycoon: God of Drinking Games)**
> 개발자: 김경래 (GitHub: kyoungraekim) · 작성일: 2026-12-04
> 이 문서는 해커톤 제출 이후의 개발·운영 약속을 구체적인 일정과 함께 공개하는 공약집입니다. 과장된 수치나 보장 없는 약속은 넣지 않았습니다. 지킬 수 있는 것만 적었고, 일정이 바뀌면 이 문서를 갱신해 이유를 공개하겠습니다.

---

## 1. 현재 상태 (2026-12-06 기준, 검증 완료)

- 게임 본체 완성: Gno.land realm `tavern.gno` — 경영(등록·양조·서빙·체인점), 술게임 12종 이상, 서바이벌 모드, 칵테일 랩, 프리미엄 샵 설계, 랭킹, 단골·랜덤 이벤트 시스템
- 검증: 단위 테스트 **72/72 통과**, 로컬 체인 실전 검증 **363건, 실패 0건**
- 클라이언트: 8개 언어(영어 기본), 캐릭터 선택·상점, 단계별 배경
- 배포: Onyx 테스트넷 배포 완료 (2026-12-05, 높이 1631389, TX `DJRl1nNaK7totdNacvtQuBkQO4wgMp1bbGp492vI9Xg=`), 패키지 승인자 활성화 대기 중 — 활성화 즉시 스모크 테스트(Register/BuyIngredients/StartBrew) 실행. 배포 키 `g13ghwscxa04n67c9x5n83xtmh2n5rshjhsezsrn`
- Gno.land 메인넷 `gnoland-1`은 2026-09-12 출시되어 운영 중

## 2. 메인넷 출시 계획

| 단계 | 일정 | 내용 |
|---|---|---|
| 테스트넷 배포 | 2026-12-05 | Onyx 배포, gnoweb 검증, Register/Buy/Brew 스모크 테스트 |
| 해커톤 제출 | 2026-12-18 10:00 KST 마감 전 | DoraHacks 제출 (배포 링크·공개 저장소·데모 영상) |
| realm v2 | 2026-12-19 ~ 2027-01-15 | 프리미엄 샵 온체인 구매(`BuyItem`) 완성, 신규 게임 3종·서바이벌·칵테일 온체인 반영, 테스트 재검증 |
| 메인넷 준비 | 2027-01-16 ~ 2027-01-31 | 코드 제출 승인 경로(gpao approvals oracle) 확인, 수익 전용 새 지갑 발급(기존 테스트넷 키 재사용 금지), 배포 비용 재산정 |
| **메인넷 출시** | **2027-02월 중** | `gnoland-1` 배포, 공개 플레이 오픈, 시즌 1 리더보드 시작 |

메인넷 배포 비용은 실제 GNOT이 필요하며(파우셋 없음), 현재 규모 기준 약 80 GNOT 수준으로 예상합니다. v2 규모 확정 시 재산정해 공개하겠습니다.

## 3. 업데이트 일정 약속

- **월 1회 정기 업데이트** (매월 첫째 주): 신규 레시피·재료, 시즌 이벤트, 밸런스 조정 중 최소 1개 이상 포함
- **분기 1회 대형 업데이트**: 신규 술게임 1종 이상, 신규 지역/보스, 인테리어·의상 추가
- **시즌 운영**: 시즌 리더보드 주기 운영, 시즌 종료 시 상위 랭커 보상(인게임 칭호·아이템) 지급
- **긴급 패치**: 경제를 깨는 버그(무한 코인 등) 발견 시 72시간 내 수정 배포를 목표로 하며, 패치 사유를 저장소에 공개합니다

첫 3개월 구체 계획:
- **2027-01:** realm v2 + 프리미엄 샵 온체인 완성, 겨울 시즌 이벤트
- **2027-02:** 메인넷 출시 + 시즌 1 시작, 라이어 게임(추리) 추가 검토·개발
- **2027-03:** 신규 지역·보스 1종, 포장마차 실내 메인 화면 개선, 첫 밸런스 리포트 공개

## 4. 지원금 신청 계획

- **Gno.land Grants** (gnolang/grants): 메인넷 출시 후 1개월 내, 마일스톤 기반 제안서를 PR로 제출하겠습니다. 제안 내용: 월간 콘텐츠 업데이트, 신규 술게임 개발, 다국어 커뮤니티 운영. 연락처 grants@tendermint.com
- **Builder Retention** (해커톤 후속 지원, 최대 $30,000 풀): 메인넷 유저 지표와 함께 신청하겠습니다. 지표 산정 시 팀이 자금을 댄 지갑의 활동은 제외하며, 가짜 유저·자동화 활동으로 지표를 부풀리지 않겠습니다
- 지원금을 받으면 **사용 내역을 분기별로 공개**하겠습니다. 받지 못해도 위 업데이트 일정은 유지합니다. 지원금은 가속 수단이지 전제 조건이 아닙니다

## 5. 커뮤니티 운영 약속

- 공개 GitHub 저장소 운영: 이슈·제안 접수, 릴리스 노트 공개
- 버그 제보 채널 유지, 확인된 버그는 이슈로 등록해 진행 상태 공개
- 시즌마다 유저 투표로 다음 신규 술게임 후보를 정하는 이벤트 1회 이상 실시
- 한국어·영어 동시 공지 (게임 내 8개 언어 지원 유지)

## 6. 수익 모델과 공정성 약속

수익 모델은 **GNOT 프리미엄 아이템 샵** 하나입니다. 게임 내 GNOT 수수료는 온체인 `BuyItem`을 통해 **개발자 30% / 시즌 상금풀 70%**로 분배되며, 모든 거래가 체인에 공개됩니다. 상금풀은 시즌 랭킹 실력 기반으로만 지급됩니다(1등 20%, 2등 10%, 3~16등 균등, 시즌 연속 활동 retention 보너스).

공정성 약속:
1. **랭킹 페이투윈 금지:** 랭킹(가게 수·손님 수·매출·명성)은 플레이로 쌓은 지표로만 경쟁합니다. 유료 아이템은 재료·의상·인테리어·편의 부스트이며, 랭킹 점수를 직접 사주는 아이템은 만들지 않습니다
2. **확률 투명성:** 카지노 게임 확률(주사위 90.4%, 하이로우 91.3%)과 가챠 5등급 확률을 게임 내와 문서에 공개하고, realm 코드로 강제합니다. 확률을 몰래 바꾸지 않습니다. 슬롯머신은 데모에서 제거했고 realm v2에서 삭제합니다. 가챠 티켓은 체인 사용 출석으로만 얻을 수 있으며 GNOT으로 구매할 수 없고, 상품은 현금 가치 없는 성장 아이템뿐입니다
3. **검증 가능성:** 게임 결과는 블록 데이터에서 도출되어 누구나 온체인에서 재검증할 수 있습니다. 서버가 결과를 조작할 수 있는 구조를 만들지 않습니다
4. **가격 공지:** 프리미엄 아이템 가격 변경 시 최소 7일 전 공지합니다
5. **실제 음주 유도 금지:** 모든 패널티는 인게임 취기 게이지 등 가상 요소이며, 실제 음주를 요구하거나 권장하는 요소를 넣지 않습니다

## 7. 유지보수 약속

- 최소 **2027년 12월까지** 게임 운영과 월간 업데이트를 유지하겠습니다
- 운영을 중단하게 되는 경우에도, 최소 30일 전 공지하고 realm 코드와 문서를 공개 상태로 유지하겠습니다 (온체인 게임은 코드가 남아 있는 한 누구나 포크해 이어갈 수 있습니다)
- 보안 문제 발견 시 공개 이슈에 악용 방법을 적지 않고, 수정 배포 후 사후 공개하겠습니다

## 8. 하지 않겠다는 약속 (정직한 한계)

- 유저 수·수익·토큰 가격을 보장하지 않습니다. GNOT 가격 변동은 개발자가 통제할 수 없습니다
- 메인넷 일정은 코드 제출 승인 절차 등 외부 요인으로 늦어질 수 있습니다. 늦어지면 이유와 새 일정을 이 문서에 갱신하겠습니다
- 1인 개발입니다. 대형 업데이트 간격이 공지보다 길어질 수 있으며, 그 경우에도 월 1회 진행 상황 공지는 유지하겠습니다

---

## English Summary

**Pocha Tycoon: God of Drinking Games** — post-hackathon pledges by solo developer Kyoungrae Kim (kyoungraekim), written 2026-12-04.

- **Status:** realm complete; 72/72 unit tests pass; 363 live on-chain checks with 0 failures; deployed to Onyx testnet 2026-12-05 (height 1631389), package activation pending — smoke tests run on activation; hackathon submission due 2026-12-18.
- **Mainnet plan:** realm v2 (on-chain premium shop `BuyItem`, new games on-chain) by 2027-01-15; mainnet readiness (code-submission approval path, fresh revenue wallet, cost re-estimate) by 2027-01-31; **mainnet launch on `gnoland-1` in February 2027** with Season 1 leaderboard.
- **Updates:** monthly content updates, quarterly major updates (new party game, new district/boss), seasonal leaderboards with ranker rewards, 72-hour target for economy-breaking bug fixes with public patch notes.
- **Funding:** Gno.land Grants milestone proposal within one month of mainnet launch; Builder Retention application with real usage metrics; quarterly public spending reports if funded. The update schedule does not depend on funding.
- **Fairness pledges:** no pay-to-win in rankings (premium items are ingredients, cosmetics, interiors, convenience — never direct rank score); in-game GNOT fees split 30% developer / 70% season prize pool, paid out by skill-based season ranking only; published odds enforced on-chain (dice 90.4%, high-low 91.3%, five gacha tiers with published probabilities; the slot machine was removed from the demo and is deleted in realm v2); gacha tickets come only from on-chain-activity attendance and can never be bought — prizes are growth items with no cash value; block-derived, publicly verifiable outcomes; 7-day notice before premium price changes; no real-drinking mechanics; team-funded wallet activity is excluded from every usage metric.
- **Maintenance:** operate and update at least through December 2027; 30-day notice before any shutdown, with code and docs remaining public.
- **Honest limits:** no guarantees on users, revenue, or token price; mainnet timing may slip due to the code-submission approval process, with delays and reasons published in this document; solo development, with monthly progress reports maintained regardless.
