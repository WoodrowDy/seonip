# Seonip (선입 목록)

월드 오브 워크래프트: 포에버용 애드온입니다. 던전 파티에서 진행자가 파티원의 선입 아이템을 기록하고, 파티말이나 공대말로 한 번에 공유합니다.

기록과 공유만 합니다. 누가 먹었는지, 차비 처리, 입찰 규칙은 다루지 않습니다.

## 사용법

1. `/선입` 또는 `/seonip` 으로 창을 엽니다.
2. 던전을 고릅니다. 던전 안에서 창을 열면 그 던전이 자동으로 선택됩니다. 목록에 없는 던전은 안에 들어가서 "현재 던전 추가"로 넣을 수 있습니다.
3. 선입자를 고릅니다. 파티원 이름이 목록에 나옵니다.
4. 아이템을 넣습니다.
   - 검색창에 이름 일부를 입력하고 결과를 클릭합니다.
   - 검색창을 클릭한 상태에서 아이템을 Shift+클릭합니다.
   - 아이템 ID를 입력하고 Enter를 누릅니다.
5. "공유"를 누르면 선입자와 아이템 링크가 한 줄씩 채팅에 올라갑니다.
6. "복사"를 누르면 선입된 아이템 이름만 한 줄에 하나씩 뜹니다. Ctrl+C로 복사해 다른 곳에 붙여 넣을 수 있습니다.

공격대면 공대말, 파티면 파티말로 보냅니다. 혼자일 때는 내 채팅창에만 표시합니다.

검색은 선택한 던전의 드랍 목록 안에서만 합니다. 목록에 없는 아이템도 링크나 ID로 넣을 수 있고, 한 번 넣은 아이템은 그 던전의 검색 결과에 계속 나옵니다. 월드 드랍은 드랍 목록에 넣지 않습니다.

## 명령어

| 명령어 | 동작 |
|---|---|
| `/선입`, `/seonip` | 창 열기·닫기 |
| `/선입 공유` | 선입 목록을 채팅으로 공유 |
| `/선입 추가 이름 아이템링크` | 창 없이 선입 추가 |
| `/선입 복사` | 선입된 아이템 이름만 띄워 복사 (Ctrl+C) |
| `/선입 초기화` | 선입 목록 비우기 |
| `/선입 내보내기` | 직접 넣어 쌓인 던전별 아이템을 `db/instances.toml` 형식으로 표시 |
| `/선입 ej` | 클라이언트에 모험 안내서 데이터가 있는지 점검 |

## 저장되는 것

`SeonipDB` 에 현재 선입 목록과 던전별로 직접 넣은 아이템이 저장됩니다. 계정 공통입니다.

## 드랍 목록 데이터

- 기본 목록은 [Lootified Continued](https://github.com/atr2982/Lootified-Continued)(GPL-3.0)의 던전 데이터에서 보스·희귀 몹·잡몹 드랍의 아이템 ID를 가져온 것입니다. `db/lootified.json` 에 가져온 시점의 커밋과 기준 게임 빌드가 적혀 있습니다.
- 클래식 던전 일부는 클래식 자료 기준이라 포에버 실제 드랍과 다를 수 있습니다. 해당 던전은 검색 결과 줄에 "클래식 기준 목록"이라고 표시됩니다.
- 던전 이름은 게임이 주는 지역 이름을 씁니다. 인스턴스 ID가 아직 알려지지 않은 던전은 영어 이름으로 나옵니다.
- 추가·보정은 `db/instances.toml` 에 적습니다. 넣는 기준과 형식은 파일 머리말에 있습니다.
- `python scripts/build_data.py generate` 가 두 파일을 합쳐 `Data/Instances.lua` 를 만듭니다.
- 빠졌거나 틀린 드랍은 GitHub 이슈로 받습니다. `/선입 내보내기` 결과를 붙여 주세요.

## 개발

```
pip install -r requirements-dev.txt
python -m unittest discover -s tests -v
python scripts/build_data.py check
```

기본 목록을 새로 가져올 때는 Lootified Continued 저장소를 받아 둔 경로를 넘깁니다.

```
python scripts/import_lootified.py ../Lootified-Continued
python scripts/build_data.py generate
```

## 배포

- `data-watch` 워크플로가 매주 Lootified Continued 저장소를 확인합니다. 드랍 목록이 달라졌으면 바뀐 내용을 담은 PR을 엽니다.
- `v0.2.0` 같은 태그를 올리면 `release` 워크플로가 BigWigs 패키저(v2.7.0)로 zip을 만들어 CurseForge와 GitHub 릴리스에 올립니다.
- 버전은 `주.부.수` 입니다. 기능 변경은 부 버전, 드랍 목록만 바뀐 배포는 수 버전을 올립니다.

처음 한 번 필요한 설정입니다.

1. CurseForge에 프로젝트를 만들고 `Seonip.toc` 에 `## X-Curse-Project-ID: 프로젝트ID` 줄을 넣습니다.
2. 저장소 Secrets에 `CF_API_TOKEN` 을 등록합니다.
3. 저장소 Settings → Actions → General 에서 "Allow GitHub Actions to create and approve pull requests" 를 켭니다.
4. CurseForge 프로젝트 설명에는 `docs/curseforge-description.md` 내용을 붙여 넣습니다.

## 라이선스와 출처

GPL-3.0 입니다. 전문은 [LICENSE](LICENSE) 에 있습니다.

던전 드랍 목록은 Lootified Continued(원작 Lootified by Alen, GPL-3.0)의 데이터를 가져와 아이템 ID만 추린 것입니다.

포에버에서 새로 생긴 도면(Blueprint) 26종의 드랍 던전은 Wowhead 포에버의 드랍 기록을 정리한 공개 가이드를 보고 `db/instances.toml` 에 직접 넣었습니다.

## 변경 이력

[CHANGELOG.md](CHANGELOG.md)
