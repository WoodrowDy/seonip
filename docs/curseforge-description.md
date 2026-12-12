# Seonip

A reserve list addon for World of Warcraft: Forever.

"Seonip" (선입) is the Korean term for reserving an item before a dungeon run: a party member calls the item in advance and keeps the right to bid on it when it drops. This addon lets the run organizer record each member's reserved item and post the whole list to party or raid chat in one click. Items are posted as links, so everyone can click them to check.

The interface text is in Korean. The `/seonip` command works on any client language.

## Features

- Pick a dungeon and search its drops by part of the item name to add a reserve
- Add an item directly by Shift+clicking its link or typing its item ID
- Share the list to party or raid chat, one line per player with the item link
- Copy the reserved item names as comma-separated text
- Remembers items you added by hand, per dungeon
- Raid loot history: a second tab that works the same way. Pick the raid and the player, search the item, and it is logged per raid run with an optional note, then shared to chat. Completed trades are logged automatically. If you put gold amounts in the notes, the total and the per-player split are added to the shared list

It only records, calculates and shares. It does not trade gold or enforce bidding rules.

## Usage

Open the window with `/seonip` or `/선입`. Choose the dungeon and the player, add the item, then press "공유" (Share).

The window has two tabs: "선입" (reserves) and "공격대 분배 이력" (raid loot history). `/seonip history` opens the second one.

## Feedback

If an item is missing from a dungeon's drop list, please open a GitHub issue. Typing `/seonip export` in game prints text you can paste into the issue.

## Credits and license

GPL-3.0. Dungeon drop lists use data from Lootified Continued (original Lootified by Alen, GPL-3.0). Drops for the new raids use data from Dungeon Crawler Forever (GPL-3.0-or-later), which is built from AtlasLoot Forever by sliccer (GPL-2.0).

---

# 선입 목록

월드 오브 워크래프트: 포에버용 선입 목록 애드온입니다.

던전 파티를 모을 때 진행자가 파티원의 선입 아이템을 기록하고, 파티말이나 공대말로 한 번에 공유합니다. 공유되는 아이템은 링크로 올라가서 파티원이 바로 눌러 볼 수 있습니다.

## 기능

- 던전을 고르고 아이템 이름 일부로 검색해 선입 추가
- 아이템 링크 Shift+클릭이나 아이템 ID로 직접 추가
- 선입자와 아이템 링크를 한 줄씩 파티말·공대말로 공유
- 선입된 아이템 이름을 쉼표로 이어 복사
- 직접 넣은 아이템을 던전별로 기억
- 공격대 분배 이력: 선입과 같은 방식으로 쓰는 두 번째 탭. 공격대와 받는 사람을 고르고 아이템을 검색해 넣으면 레이드 한 번 단위로 기록되고, 줄마다 메모를 붙여 채팅으로 공유. 성사된 거래는 자동으로 기록. 메모에 골드를 적으면 합계와 인당 금액을 계산해 같이 공유

기록, 계산, 공유만 합니다. 골드 거래와 입찰 규칙은 다루지 않습니다.

## 사용법

`/선입` 또는 `/seonip` 으로 창을 엽니다. 던전과 선입자를 고르고 아이템을 넣은 뒤 "공유"를 누르면 됩니다.

창에는 "선입"과 "공격대 분배 이력" 두 탭이 있습니다. `/선입 이력` 으로 두 번째 탭을 바로 엽니다.

## 제보

드랍 목록에 빠진 아이템은 GitHub 이슈로 알려 주세요. 게임에서 `/선입 내보내기` 를 입력하면 붙여 넣을 내용이 나옵니다.

## 출처와 라이선스

GPL-3.0 입니다. 던전 드랍 목록은 Lootified Continued(원작 Lootified by Alen, GPL-3.0)의 데이터를 사용합니다. 신규 공격대 드랍은 Dungeon Crawler Forever(GPL-3.0-or-later)의 데이터를 사용하며, 그 자료는 AtlasLoot Forever(sliccer, GPL-2.0)에서 만들어졌습니다.
