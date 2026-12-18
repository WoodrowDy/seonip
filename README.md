# Seonip (선입 목록)

월드 오브 워크래프트: 포에버용 애드온입니다. 창 하나에 탭이 두 개 있고, 두 탭은 같은 방식으로 씁니다. 인스턴스를 고르고, 사람을 고르고, 아이템 이름을 검색해 클릭하면 목록에 들어가고, "공유"로 채팅에 올립니다.

- **선입**: 던전 파티에서 진행자가 파티원의 선입 아이템을 기록하고, 파티말이나 공대말로 한 번에 공유합니다.
- **공격대 분배 이력**: 공격대장이 공대원에게 분배한 아이템을 레이드 한 번 단위로 기록하고, 메모를 붙여 공유합니다. 메모에 골드를 적으면 합계와 인당 금액을 계산해 같이 공유합니다.

기록, 계산, 공유만 합니다. 골드 거래와 입찰 규칙은 다루지 않습니다.

## 선입 사용법

1. `/선입` 또는 `/seonip` 으로 창을 엽니다.
2. 던전을 고릅니다. 목록 위쪽에 던전, 그 아래에 공격대가 나옵니다. 던전 안에서 창을 열면 그 던전이 자동으로 선택됩니다. 목록에 없는 던전은 안에 들어가서 "현재 인스턴스 추가"로 넣을 수 있습니다.
3. 선입자를 고릅니다. 파티원 이름이 목록에 나옵니다.
4. 아이템을 넣습니다.
   - 검색창에 이름 일부를 입력하고 결과를 클릭합니다.
   - 검색창을 클릭한 상태에서 아이템을 Shift+클릭합니다.
   - 아이템 ID를 입력하고 Enter를 누릅니다.
5. "공유"를 누르면 선입자와 아이템 링크가 한 줄씩 채팅에 올라갑니다.
6. "복사"를 누르면 선입된 아이템 이름만 쉼표로 이어져 뜹니다. Ctrl+C로 복사해 다른 곳에 붙여 넣을 수 있습니다.

공격대면 공대말, 파티면 파티말로 보냅니다. 혼자일 때는 내 채팅창에만 표시합니다.

검색은 선택한 던전의 드랍 목록 안에서만 합니다. 목록에 없는 아이템도 링크나 ID로 넣을 수 있고, 한 번 넣은 아이템은 그 던전의 검색 결과에 계속 나옵니다. 월드 드랍은 드랍 목록에 넣지 않습니다.

## 공격대 분배 이력 사용법

창 위쪽의 "공격대 분배 이력" 탭이나 `/선입 이력` 으로 엽니다. 쓰는 순서는 선입 탭과 같습니다.

1. 공격대를 고릅니다. 공격대 안에서 탭을 열면 그 공격대가 자동으로 선택됩니다.
2. 받는 사람을 고릅니다.
3. 아이템을 넣습니다. 이름 검색, 링크 Shift+클릭, 아이템 ID 입력 모두 선입 탭과 같습니다.
4. 메모를 붙이려면 목록에서 줄을 클릭하고 메모 칸에 적은 뒤 Enter를 누릅니다. 방금 넣은 줄은 이미 선택돼 있습니다. 메모는 아이템 옆에 표시되고 공유할 때도 같이 올라갑니다.
5. "공유"는 "받은 사람 - 아이템 링크 (메모)" 형식으로 한 줄씩 채팅에 올립니다. "복사"는 "받은 사람, 아이템 이름, 메모"를 줄 단위 텍스트로 띄웁니다.

### 골드 합계와 인당 금액

메모에 적은 첫 숫자를 골드로 봅니다. 쉼표는 무시합니다. "1,500골 주사위 98"은 1,500골로 계산하므로, 골드를 메모 맨 앞에 적어 주세요. 숫자가 없는 메모는 계산에서 빠집니다.

- 목록 아래 "인원" 칸의 수로 합계를 나눕니다. 처음에는 기록할 때의 파티·공격대 인원이 들어가고, 숫자를 고치고 Enter를 누르면 그 값으로 바뀝니다.
- 인당 금액은 골드 단위로 내림하고, 나누고 남은 금액은 따로 표시합니다.
- 공유와 복사의 마지막 줄에 "합계 2,300골 · 20명 · 인당 115골" 형식으로 붙습니다. 메모에 골드가 하나도 없으면 이 줄은 붙지 않습니다.

그 밖의 동작은 이렇습니다.

- **기록 묶음**: 기록은 "날짜 공격대 이름" 단위로 묶입니다. 같은 공격대에서 마지막 기록 후 6시간 안에 넣은 것은 같은 묶음에 들어갑니다. 목록 위의 선택 칸에서 지난 묶음을 골라 볼 수 있습니다.
- **거래 자동 기록**: 파티나 공격대에 속한 상태에서 거래로 아이템을 넘기면, 거래가 성사됐을 때 받은 사람과 아이템이 자동으로 기록됩니다. 희귀 등급 이상만 기록하고, 취소된 거래는 기록하지 않습니다. 공격대를 나온 뒤 3시간 안에 넘긴 것은 그 공격대의 묶음에 들어갑니다.
- **삭제**: 줄 끝의 X는 그 줄을, "이 기록 삭제"는 선택한 묶음 전체를 지웁니다.

## 명령어

| 명령어 | 동작 |
|---|---|
| `/선입`, `/seonip` | 선입 탭 열기·닫기 |
| `/선입 공유` | 선입 목록을 채팅으로 공유 |
| `/선입 추가 이름 아이템링크` | 창 없이 선입 추가 |
| `/선입 복사` | 선입된 아이템 이름만 띄워 복사 (Ctrl+C) |
| `/선입 초기화` | 선입 목록 비우기 |
| `/선입 이력` | 공격대 분배 이력 탭 열기·닫기 |
| `/선입 분배 이름 아이템링크 메모` | 창 없이 분배 이력 추가. 메모는 생략 가능 |
| `/선입 내보내기` | 직접 넣어 쌓인 던전별 아이템을 `db/instances.toml` 형식으로 표시 |
| `/선입 ej` | 클라이언트에 모험 안내서 데이터가 있는지 점검 |

## 저장되는 것

`SeonipDB` 에 현재 선입 목록, 던전별로 직접 넣은 아이템, 공격대 분배 이력이 저장됩니다. 계정 공통입니다.

## 드랍 목록 데이터

- 기본 목록은 [Lootified Continued](https://github.com/atr2982/Lootified-Continued)(GPL-3.0)의 던전 데이터에서 보스·희귀 몹·잡몹 드랍의 아이템 ID를 가져온 것입니다. `db/lootified.json` 에 가져온 시점의 커밋과 기준 게임 빌드가 적혀 있습니다.
- 신규 공격대(하이잘 정상, The Barrow Deeps)와 오닉시아 둥지의 포에버 신규 드랍은 [Dungeon Crawler Forever](https://github.com/perweum/dungeon-crawler-forever)(GPL-3.0-or-later)의 드랍 표에서 아이템 ID를 가져와 보충합니다. `db/dcf.json` 에 가져온 시점의 커밋이 적혀 있습니다. 가져올 공격대는 `scripts/import_dcf.py` 의 `TARGETS` 에 적습니다.
- 클래식 던전 일부는 클래식 자료 기준이라 포에버 실제 드랍과 다를 수 있습니다. 해당 던전은 검색 결과 줄에 "클래식 기준 목록"이라고 표시됩니다.
- 던전 이름은 게임이 주는 지역 이름을 씁니다. 인스턴스 ID가 아직 알려지지 않은 던전은 영어 이름으로 나옵니다.
- 추가·보정은 `db/instances.toml` 에 적습니다. 넣는 기준과 형식은 파일 머리말에 있습니다.
- `python scripts/build_data.py generate` 가 세 파일을 합쳐 `Data/Instances.lua` 를 만듭니다.
- 빠졌거나 틀린 드랍은 GitHub 이슈로 받습니다. `/선입 내보내기` 결과를 붙여 주세요.

## 개발

```
pip install -r requirements-dev.txt
python -m unittest discover -s tests -v
python scripts/build_data.py check
```

드랍 목록을 새로 가져올 때는 원본 저장소를 받아 둔 경로를 넘깁니다.

```
python scripts/import_lootified.py ../Lootified-Continued
python scripts/import_dcf.py ../dungeon-crawler-forever
python scripts/build_data.py generate
```

두 버전 사이에 추가·제거된 아이템은 이렇게 봅니다.

```
git show HEAD:db/lootified.json > /tmp/old.json
python scripts/diff_data.py /tmp/old.json db/lootified.json ../Lootified-Continued
```

## 배포

CurseForge 프로젝트: Seonip (프로젝트 ID 1864587)

### 새 버전 올리기

1. `CHANGELOG.md` 맨 위에 새 버전 항목을 적습니다. 이 내용이 CurseForge와 GitHub 릴리스의 변경 내역으로 올라갑니다.
2. 커밋하고 푸시한 뒤 버전 태그를 올립니다.

```
git add -A
git commit -m "변경 내용"
git push
git tag v0.4.0
git push origin v0.4.0
```

3. `release` 워크플로가 테스트를 돌리고, BigWigs 패키저(v2.7.0)로 `Seonip-<태그>-forever.zip` 을 만들어 CurseForge와 GitHub 릴리스에 올립니다.

버전은 `주.부.수` 입니다. 기능 변경은 부 버전, 드랍 목록만 바뀐 배포는 수 버전을 올립니다.

### 드랍 목록 자동 갱신

1. `data-watch` 가 매일 아침 Lootified Continued 와 Dungeon Crawler Forever 를 다시 가져옵니다. 예약은 07:47(한국 시간)이지만 GitHub 사정으로 몇 시간 늦게 돌 수 있습니다.
2. 드랍 목록이 달라졌으면 변경 이력에 새 수 버전 항목을 적고 PR을 엽니다. PR 본문에 던전별로 추가·제거된 아이템이 나옵니다.
3. 슬랙으로 PR 주소가 옵니다.
4. PR 화면에서 **Approve workflows to run** 을 눌러 테스트를 돌립니다. 봇이 연 PR이라 테스트가 승인을 기다립니다.
5. 테스트가 통과하면 PR을 병합합니다. 병합하면 `auto-release` 가 그 버전으로 태그를 찍고 CurseForge 와 GitHub 릴리스에 올립니다. 끝나면 슬랙으로 알려 줍니다.

아이템 수가 이전의 80% 아래로 줄면 원본에 문제가 있는 것으로 보고 PR을 열지 않습니다.

### 워크플로

| 워크플로 | 실행 시점 | 하는 일 |
|---|---|---|
| `ci` | `main` 푸시, PR | 데이터 파일 일치 검사와 테스트 |
| `release` | `v*` 태그 푸시 | 테스트 후 패키징, CurseForge·GitHub 릴리스 업로드 |
| `data-watch` | 매일 07:47(한국 시간) 예약, 수동 실행 | 드랍 목록이 달라졌으면 PR 생성과 슬랙 알림 |
| `auto-release` | `data-watch` 가 연 PR 병합 | 태그 생성, 패키징, 업로드, 슬랙 알림 |

### 설정

- CurseForge 프로젝트 ID는 `Seonip.toc` 의 `## X-Curse-Project-ID` 에 있습니다.
- CurseForge API 토큰은 저장소 Secrets 의 `CF_API_TOKEN` 에 있습니다. 토큰이 없으면 `release` 는 CurseForge 업로드만 건너뛰고 성공으로 끝납니다. 토큰을 바꾼 뒤에는 Actions 에서 해당 실행을 "Re-run all jobs" 로 다시 돌리면 됩니다.
- 슬랙 알림은 저장소 Secrets 의 `SLACK_WEBHOOK_URL` 에 있는 수신 웹훅 주소로 보냅니다. 없으면 알림만 건너뜁니다.
- `data-watch` 가 PR을 열려면 저장소 Settings → Actions → General 의 "Allow GitHub Actions to create and approve pull requests" 가 켜져 있어야 합니다.
- CurseForge 프로젝트 설명의 원본은 `docs/curseforge-description.md` 입니다. 패키저는 설명을 올리지 않으므로 고친 뒤 CurseForge 화면에 직접 붙여 넣습니다.
- 로컬에서 업로드 없이 패키징만 해 보려면 [BigWigsMods/packager](https://github.com/BigWigsMods/packager) 를 받아 저장소 루트에서 `release.sh -d` 를 실행합니다.

## 라이선스와 출처

GPL-3.0 입니다. 전문은 [LICENSE](LICENSE) 에 있습니다.

던전 드랍 목록은 Lootified Continued(원작 Lootified by Alen, GPL-3.0)의 데이터를 가져와 아이템 ID만 추린 것입니다.

신규 공격대 드랍은 Dungeon Crawler Forever(GPL-3.0-or-later)의 드랍 표에서 아이템 ID만 가져온 것입니다. 그 표는 AtlasLoot Forever(sliccer, GPL-2.0)의 드랍 자료에서 만들어졌습니다.

포에버에서 새로 생긴 도면(Blueprint) 26종의 드랍 던전은 Wowhead 포에버의 드랍 기록을 정리한 공개 가이드를 보고 `db/instances.toml` 에 직접 넣었습니다.

## 변경 이력

[CHANGELOG.md](CHANGELOG.md)
