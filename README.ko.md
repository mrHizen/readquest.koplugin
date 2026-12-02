<p align="center">
<a href="README.md">🇬🇧 ENGLISH</a> &nbsp;|&nbsp; <a href="README.vi.md">🇻🇳 TIẾNG VIỆT</a> &nbsp;|&nbsp; <a href="README.zh-CN.md">🇨🇳 简体中文</a> &nbsp;|&nbsp; <a href="README.ko.md"><strong>🇰🇷 한국어</strong></a> &nbsp;|&nbsp; <a href="README.ja.md">🇯🇵 日本語</a>
</p>

# ReadQuest UX — KOReader 서재 관리, 독서 추적 및 Reader Passport

ReadQuest 3.5.xx는 기존 ReadQuest 경험을 크게 재설계한 버전입니다. 기존 RPG 방식에서 벗어나 실제 서재와 독서 기록을 중심에 둡니다. 책 탐색 및 정리, 독서 세션 기록, To Be Read (TBR) 목록 관리, 독서 계획 작성, 주간 독서 챌린지 참여, 장기 진행 상황 확인을 지원합니다.

<p align="center">
  <img width="1200" height="896" alt="ReadQuest UX" src="https://github.com/user-attachments/assets/7e63a154-6b7c-43a7-a5bb-5c3f45202525" />
</p>

[![Support via PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://www.paypal.com/paypalme/sinhsoi)
[![Latest Release](https://img.shields.io/github/v/release/mrHizen/readquest.koplugin?display_name=tag)](https://github.com/mrHizen/readquest.koplugin/releases)


> **플랫폼:** KOReader  
> **인터페이스:** ReadQuest UX 및 설정 가능한 KOReader 연동  
> **라이선스:** GNU GPL v3.0 — [`LICENSE`](LICENSE) 참조

**Repository:** https://github.com/mrHizen/readquest.koplugin

---

## 목차

- [주요 특징](#highlights)
- [v3.5.66 스크린샷 및 사용 가이드](#screenshots-and-user-guide--v3566)
- [시작하기](#getting-started)
- [Book Collection 서재 관리](#book-collection)
- [독서 및 알림](#reading-and-notifications)
- [Reader 프로필 및 진행 상황](#reader-profile)
- [목표 및 챌린지](#goals-and-challenges)
- [설정 및 백업](#settings-and-backups)
- [기능](#features)
- [설치 및 업데이트](#installation)
- [데이터 저장 및 개인정보 보호](#data-storage-and-privacy)
- [문제 해결](#troubleshooting)
- [v3.4.0 RPG 이전 문서](README.md#archived-edition-readquest-v340--rpg-game-rank)

---

<a id="screenshots-and-user-guide--v3566"></a>
## v3.6.5 변경 사항 (v3.5.73 대비)

ReadQuest **v3.6.5**는 새로운 Coverflow 라이브러리 보기, 빠른 제어·홈 및 탐색·통계 데이터 소스에 대한 더 깊은 사용자 지정, 최근 30일 독서 열정 게이지가 추가된 독자 프로필, 그리고 한눈에 보는 주간 독서 목표 화면을 통해 ReadQuest UX 경험을 한층 다듬었습니다.

| 항목 | v3.5.73 | v3.6.5 |
|---|---|---|
| **라이브러리 보기 모드** | 그리드(Grid) 및 목록(List) 보기 | 하단 썸네일 바 및 빠른 열기 버튼이 포함된 **Coverflow / 캐러셀 보기** 추가 |
| **상단 상태 헤더** | 기본 제목 표시줄 | 현재 시각, 날짜, 배터리 잔량, **빠른 제어** 버튼, 탭하여 여는 **등급 배지** 표시 |
| **라이브러리 사이드바** | 태그, 저자, 시리즈, 상태, 컬렉션 | 루트 폴더로 바로 이동하는 **Home folder...** 바로가기 추가 |
| **독자 프로필** | 등급, Top 5 도서, 빠른 통계 | **최근 30일 독서 열정(Reading Enthusiasm)** 게이지(0–100 척도) 추가 |
| **도서 상세** | 도서 정보 및 기본 작업 | **KOReader 읽기 상태**(*읽는 중, 보류, 완독, 초기화*) 직접 지정 및 *좋아요, TBR, 다시 읽기, 컬렉션, 숨기기, 파일 삭제* 지원 |
| **주간 독서 목표** | 단순 주간 페이지 카운터 | 4개의 주간 목표 카드(*꾸준한 페이지, 성실한 독서가, 라이브러리 탐험가, 매일의 규율*)로 확장 |
| **통계 데이터 소스** | 고정/자동 형식 필터링 | **KOReader 지원 55개 파일 형식**별 세밀한 선택 가능(*전자책*; *PDF, 고정 레이아웃 및 만화* 등) |
| **빠른 제어 및 탐색** | 고정 시스템 토글 및 기본 바로가기 | 빠른 제어에 **+ 플러그인**, 탐색에 **+ KOReader 플러그인 바로가기 추가** 지원 및 이름/아이콘/라벨 표시 설정 가능 |

---

## 스크린샷 및 사용자 가이드 — v3.6.5

> **스크린샷 안내:** 아래 화면 이미지는 KOReader의 ReadQuest **v3.6.5**에서 캡처되었습니다. 레이아웃과 메뉴 명칭은 향후 버전에서 달라질 수 있습니다.

### 서재, 독자 프로필 및 도서 상세

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143005" src="https://github.com/user-attachments/assets/5d9a5ab9-3c4e-42a1-a304-d330b9794f54" /></p>
  <p><strong>01 — 사이드바가 있는 Coverflow 보기 및 선택된 도서 패널</strong></p>
  <p>그리드 및 목록 보기 외에 <strong>서재(Book Collection)</strong>에 <strong>Coverflow / 캐러셀</strong> 모드가 추가되었습니다. 상단 헤더에 시각, 날짜, 배터리, <strong>빠른 제어</strong> 버튼과 <strong>등급 배지</strong>(<code>LV 2 · Apprentice reader</code>)가 표시되며, 왼쪽 사이드바에는 <strong>Home folder</strong>, 좌측 하단 패널에는 선택한 책과 <strong>열기, 좋아요, TBR, 편집, 숨기기</strong> 버튼이 있습니다.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143011" src="https://github.com/user-attachments/assets/18d5d33b-6e3b-4578-8505-3735def0d4ea" /></p>
  <p><strong>02 — 전체 너비 Coverflow 보기</strong></p>
  <p>사이드바를 접어 Coverflow 화면을 넓게 사용할 수 있습니다. 좌우 화살표나 하단 썸네일 바로 표지를 넘기고 진행률 배지와 위치 표시(<code>1/111</code>)를 확인한 뒤 <strong>OPEN</strong> 버튼으로 바로 책을 열 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143020" src="https://github.com/user-attachments/assets/4c4507ff-a1a2-43fb-98bf-4da2d0d16eee" /></p>
  <p><strong>03 — 독자 프로필 및 독서 열정 게이지</strong></p>
  <p><strong>독자 프로필</strong>에서 현재 등급과 다음 등급까지의 진행도(<code>Rank 2 · Apprentice reader</code>, <code>9 / 15 books</code>), 통과한 레벨, 완독 권수, 독서 시간, <strong>내가 읽은 Top 5 도서</strong>, <strong>빠른 통계</strong>를 볼 수 있습니다. v3.6.5에는 <strong>최근 30일 독서 열정</strong> 게이지(<code>0–100</code>)와 <strong>독자 프로필 공유</strong> 버튼이 추가되었습니다.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143044" src="https://github.com/user-attachments/assets/d9e1b948-2c7d-4c56-9df4-b4d28c70be7d" /></p>
  <p><strong>04 — Coverflow 보기에서 Home folder 필터링</strong></p>
  <p>왼쪽 사이드바에서 <strong>Home folder...</strong>를 선택하면 지정한 홈 폴더 내 도서만 모아 보면서 검색, 정렬, 보기 전환 및 선택 도서 작업 패널을 그대로 활용할 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143049" src="https://github.com/user-attachments/assets/05bc9eec-32b0-4132-879f-66770ffb16dd" /></p>
  <p><strong>05 — 도서 상세 및 KOReader 읽기 상태</strong></p>
  <p><strong>도서 상세</strong> 화면에는 표지, 제목, 저자, 읽기 정보(총 페이지, 읽은 비율, 시간, 시작/완독/최근 읽은 날짜, 파일 크기) 및 설명이 표시됩니다. 버튼으로 <strong>KOReader 읽기 상태</strong>(<em>읽는 중, 보류, 완독, 초기화</em>)를 설정하거나 <strong>좋아요, TBR, 다시 읽기, 컬렉션, 숨기기, 파일 삭제</strong>를 실행할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143100" src="https://github.com/user-attachments/assets/1a9978bc-d537-4151-ab08-f4e304beee4c" /></p>
  <p><strong>06 — 빠른 제어 사용자 지정</strong></p>
  <p>읽기 패널 버튼을 구성하고 <strong>+ Plugin</strong>으로 활성화된 KOReader 플러그인의 최상위 작업을 추가할 수 있습니다. 라벨 표시를 끄면 더 큰 아이콘으로 볼 수 있으며, <strong>밝기 슬라이더</strong>나 <strong>따뜻한 조명 슬라이더</strong> 설정 및 순서 변경·편집·삭제가 가능합니다.</p>
</td>
</tr>
</table>

### 탐색, 주간 독서 목표, 통계 데이터 소스 및 리더 서랍

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143107" src="https://github.com/user-attachments/assets/7bc649f8-9f90-4ca7-a315-5730776656be" /></p>
  <p><strong>07 — 홈 및 탐색 바로가기</strong></p>
  <p><strong>시작 시 ReadQuest 열기</strong>와 <strong>탐색 라벨 표시</strong>를 전환할 수 있으며, <strong>+ KOReader 플러그인 바로가기 추가</strong>로 외부 플러그인(예: <em>News</em>, <em>Z-library</em>)을 하단 탐색 바에 고정하고 아이콘·라벨 편집 및 제거를 할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143122" src="https://github.com/user-attachments/assets/12ab5fac-91fe-456c-b5b7-3e2c4ec69c6c" /></p>
  <p><strong>08 — 주간 독서 목표 및 주간 목표 카드</strong></p>
  <p>주 단위를 이동하며 <strong>이번 주 페이지</strong>, <strong>읽은 날</strong>, <strong>기록된 시간</strong>을 확인하고 4개의 <strong>주간 독서 목표(Weekly Reading Objectives)</strong> 카드(<em>Pages of Perseverance</em>, <em>Steady Scholar</em>, <em>Library Explorer</em>, <em>Daily Discipline</em>)로 달성 현황을 추적할 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143131" src="https://github.com/user-attachments/assets/4d4c674a-6c6d-4d0e-aa23-8ecad4c2c723" /></p>
  <p><strong>09 — 통계 데이터 소스: 전자책 형식</strong></p>
  <p>독자 레벨, 어워드, 독서 타임라인에 반영할 파일 형식을 선택하거나 <strong>KOReader 지원 전체 형식</strong>을 선택할 수 있습니다(이미지는 <code>36 of 55 formats selected</code> 상태). 1/7 페이지에는 <code>.AZW</code>, <code>.EPUB</code>, <code>.EPUB3</code>, <code>.FB2</code>, <code>.MOBI</code>, <code>.PDB</code>, <code>.PRC</code> 등 전자책 형식이 표시됩니다.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143133" src="https://github.com/user-attachments/assets/10738620-bd8e-4237-bb60-2686674f1bda" /></p>
  <p><strong>10 — 통계 데이터 소스: PDF, 고정 레이아웃 및 만화</strong></p>
  <p>2/7 페이지는 <strong>PDF, 고정 레이아웃 및 만화</strong> 형식(<code>.CBR</code>, <code>.CBT</code>, <code>.CBZ</code>, <code>.DJV</code>, <code>.DJVU</code>, <code>.PDF</code>, <code>.XPS</code>)을 다루며, 만화나 고정 레이아웃 문서를 독서 통계에 포함하거나 제외할 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_Reader_Drawer_Binh pháp Tôn Tử và hơn 200 trận đánh nổi tiếng trong lịch sử Trung Quốc - Ngô Như Tung EPUB_p276_2026-12-02_143216" src="https://github.com/user-attachments/assets/babca7ef-ab82-445d-80da-c9b9811a1568" /></p>
  <p><strong>11 — 읽기 중 ReadQuest 리더 서랍</strong></p>
  <p>KOReader에서 책을 읽는 도중 서랍 패널을 열어 표지, 제목, 저자, 현재/전체 페이지 및 진행 바를 확인하고, 특정 페이지로 이동하거나 설정한 바로가기 및 빠른 제어를 실행할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143233" src="https://github.com/user-attachments/assets/b9be1ccd-bd14-4c20-b343-50ea5a1b2521" /></p>
  <p><strong>12 — 읽기 세션 제어 화면 (v3.6.5)</strong></p>
  <p>KOReader 읽기 세션 중 캡처된 화면(<code>143233</code>)으로, 독서 중 빠른 제어 동작을 보여줍니다.</p>
</td>
</tr>
</table>
## v3.5.66 스크린샷 및 사용 가이드

ReadQuest는 KOReader 안에 서재 관리 및 독서 추적 공간을 제공합니다. 책 탐색과 정리, 독서 목록 작성 외에도 독자 프로필, 완독 도서 수에 따른 등급, 업적, 활동 캘린더, 독서 보고서, 목표 및 주간 챌린지를 제공합니다.

> **스크린샷 안내:** 아래 인터페이스 이미지는 KOReader에서 ReadQuest **v3.5.66**을 실행해 촬영했습니다. 이후 버전에서는 레이아웃이나 메뉴 이름이 변경될 수 있습니다.

<a id="getting-started"></a>

## 시작하기

1. 플러그인을 `koreader/plugins/` 폴더에 설치한 다음 KOReader를 다시 시작합니다.
2. **Tools → ReadQuest**를 엽니다. KOReader 레이아웃에 따라 파일 브라우저 또는 리더의 Tools 메뉴에 있을 수 있습니다.
3. ReadQuest는 **Book Collection**으로 열립니다. 하단 탐색 바에서 **Reader**를 선택해 독서 진행 상황을 확인하거나 **Settings**에서 플러그인을 설정합니다.
4. 책을 선택해 열거나 세부 정보를 확인하고, Like/TBR/Again으로 표시하거나 Collection에 추가합니다.

<a id="book-collection"></a>

## Book Collection — 서재 관리

Book Collection에서는 서재의 책을 탐색하고 정리할 수 있습니다. 검색과 정렬, Grid/List 레이아웃 전환, 독서 상태·작가·시리즈·태그/장르·컬렉션별 필터링을 지원합니다.

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/546d1985-b95e-4263-ab09-4d9f25e1a5a2" alt="Book Collection: 기본 서재" width="340" /></p>
<p><strong>01 — Book Collection: 기본 서재</strong></p>
<p>서재를 탐색하는 기본 화면입니다. 상단에는 All, Like, TBR, Again, Series 빠른 필터가 있으며 도구 모음에서 검색, 정렬, 보기 방식을 조정할 수 있습니다. 왼쪽 사이드바는 장르/태그, 작가, 시리즈, 독서 상태, 컬렉션별로 책을 분류합니다. 책을 선택하면 Selected book 패널에 표지, 작가, 읽기 비율, 페이지 수, 독서 시간과 Open, Like, TBR, Edit, Hide 작업이 표시됩니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/b7149a3e-85bb-4821-8641-43086ff467ab" alt="확장 Grid 보기" width="340" /></p>
<p><strong>02 — 확장 Grid 보기</strong></p>
<p>사이드바를 접어 책 표지를 표시할 공간을 넓힙니다. 한 줄에 더 많은 표지가 나타나며 각 표지의 퍼센트 라벨로 독서 진행률을 빠르게 확인할 수 있습니다. 도구 모음의 보기 전환 버튼을 사용해 서재를 그리드로 표시합니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/108a960d-e844-49f4-8556-2195ba8596b3" alt="List 보기: 행 단위 진행률" width="340" /></p>
<p><strong>03 — List 보기: 행 단위 진행률</strong></p>
<p>큰 표지 대신 책 제목, 작가, 진행률 막대를 중심으로 보려면 List 보기로 전환합니다. 각 행에는 Open 버튼이 있고 진행률 막대 옆에 읽기 비율이 표시되어 여러 권을 한 번에 확인하기 편리합니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a2c55b92-c040-4ce6-b0c4-580a0f0c61d0" alt="사이드바 필터가 있는 List 보기" width="340" /></p>
<p><strong>04 — 사이드바 필터가 있는 List 보기</strong></p>
<p>간결한 목록과 카테고리 사이드바를 함께 사용합니다. 책 행을 선택하면 왼쪽 아래 패널에 해당 책의 세부 정보가 표시됩니다. 이곳에서 책을 열거나 Like/TBR로 표시하고, 편집하거나 숨길 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/546a281a-d7a4-4254-a6c4-c716469838fd" alt="빠른 필터: Again (다시 읽기)" width="340" /></p>
<p><strong>05 — 빠른 필터: Again (다시 읽기)</strong></p>
<p>Again 탭에는 다시 읽도록 표시한 책이 모입니다. 스크린샷에는 진행률이 100%인 책이 표시되어 있습니다. 책을 선택해 통계를 확인하고 다시 읽으려면 Open을 누릅니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a24ba21b-4d3d-47a2-9384-f34f6cdf106e" alt="Reading Status 필터" width="340" /></p>
<p><strong>06 — Reading Status 필터</strong></p>
<p>상태 팝업에서 All statuses, Currently Reading, Planned, Finished, Unread, To Be Read, Reading Again, Hidden 상태별로 서재를 필터링할 수 있습니다. 상태를 선택하면 직접 검색하지 않고도 해당 독서 상태의 책만 볼 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/37042c33-97ff-4277-b2fa-9792f067648d" alt="Tags &amp; genres: 최대 4개 고정" width="340" /></p>
<p><strong>07 — Tags & genres: 최대 4개 고정</strong></p>
<p>태그/장르 목록은 페이지로 나뉩니다. 항목 옆의 북마크 아이콘을 눌러 고정하거나 해제합니다. 팝업 안내에 따라 자주 사용하는 태그를 최대 4개까지 고정해 빠르게 접근할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/eb371e45-85ab-427c-812f-4c67aeef06e1" alt="My Collections: 빈 컬렉션 화면" width="340" /></p>
<p><strong>08 — My Collections: 빈 컬렉션 화면</strong></p>
<p>My Collections에는 사용자가 직접 만든 컬렉션이 표시됩니다. 스크린샷은 아직 책이 없는 컬렉션을 보여 줍니다. ReadQuest는 비어 있음 상태를 안내하고 책을 추가할 수 있는 + Add books 버튼을 제공합니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/17aeeea5-937d-4adc-97c5-59c4119cda4d" alt="Collection에 여러 책 추가" width="340" /></p>
<p><strong>09 — Collection에 여러 책 추가</strong></p>
<p>특정 컬렉션에 넣을 책을 선택하는 화면입니다. 행이나 체크박스를 눌러 여러 책을 선택하거나 선택 해제할 수 있습니다. 페이지 이동이 가능하며 Done (n)은 확인 전에 선택한 책의 수를 보여 줍니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/cc3eed33-c31a-4995-b352-a183dea75608" alt="Book Details: 책 정보" width="340" /></p>
<p><strong>10 — Book Details: 책 정보</strong></p>
<p>상세 페이지에는 표지, 제목/작가, 전체 페이지 수, 읽기 비율, 독서 시간, 시작일, 완료일, 최근 읽은 날짜, 파일 크기와 설명이 표시됩니다. 아래 작업은 Open / Resume, Like, TBR, Read again, Collections, Hide, Delete file입니다. Hide와 Delete file은 다릅니다. 파일을 삭제하면 기기 저장소에서 책이 제거될 수 있습니다.</p>
</td>
</tr>
</table>

### 자주 사용하는 작업

- **책 찾기:** `Search books...`에 책 제목을 입력하고 정렬 버튼으로 순서를 변경합니다.
- **보기 방식 변경:** 표지를 보려면 Grid를, 제목·작가·진행률 막대를 보려면 List를 선택합니다.
- **상태별 필터링:** `Reading Status`를 열고 확인할 독서 상태를 선택합니다.
- **태그/장르 고정:** `Tags & genres`를 열고 고정할 항목 옆의 북마크 아이콘을 누릅니다. 최대 4개까지 고정할 수 있습니다.
- **Collection 만들기:** `My Collections`에서 컬렉션을 만들거나 선택하고 `Add books`를 누른 뒤 책을 선택하고 `Done`을 누릅니다.
- **책 정보 확인:** 책을 선택하고 `Book Details`를 엽니다. `Hide`와 `Delete file`은 서로 다른 작업입니다. 기기에서 책 파일을 실제로 삭제하려는 경우에만 `Delete file`을 사용하세요.

<a id="reading-and-notifications"></a>

## 독서 및 알림

KOReader에서 책을 열면 ReadQuest가 리더 내 제어 패널을 표시하고 독서 활동을 기록하며 페이지 넘김 알림과 세션 요약을 제공할 수 있습니다. 업적 팝업은 Screenshot 버튼으로 캡처할 수 있습니다.

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/ed57817d-c8eb-4694-b59d-52949590a9ba" alt="ReadQuest Reader Drawer" width="340" /></p>
<p><strong>11 — ReadQuest Reader Drawer</strong></p>
<p>독서 중 표시되는 제어 패널입니다. 상단에는 표지, 제목, 작가, 현재 페이지/전체 페이지, 진행률 막대가 표시됩니다. Jump to page로 원하는 위치로 이동할 수 있습니다. 아이콘 행은 리더 바로가기이며 아래에는 Quick Controls와 밝기 슬라이더가 있습니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/8877b7da-993a-40d7-8538-983d83391963" alt="KOReader/기기 Quick Controls" width="340" /></p>
<p><strong>12 — KOReader/기기 Quick Controls</strong></p>
<p>이 화면은 ReadQuest 전용 화면이 아니라 기기/KOReader의 Quick Controls 패널입니다. Wi-Fi, 전면 조명, 야간 모드, 화면 회전, LocalSend, 절전, 밝기 슬라이더 등의 시스템 바로가기를 보여 줍니다. 앞선 스크린샷의 Reader Drawer 상황에서 열린 패널입니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/948cd79d-ec1f-4bca-8883-b32d0dcd9023" alt="Session Summary: 독서 세션 요약" width="340" /></p>
<p><strong>13 — Session Summary: 독서 세션 요약</strong></p>
<p>독서 세션이 끝나면 이 팝업에 책 제목, 독서 시간, 읽은 페이지, 기록으로 인정된 페이지, 다음 마일스톤까지의 진행 상황이 요약됩니다. Screenshot을 눌러 요약 카드를 캡처하고 화면을 다시 누르면 팝업이 닫힙니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4859bb28-e4ab-47d4-98f3-685f7ff02503" alt="일일 독서 목표 달성" width="340" /></p>
<p><strong>14 — 일일 독서 목표 달성</strong></p>
<p>일일 독서 목표에 도달하면 ReadQuest가 축하 메시지와 목표 페이지 수, 기록된 독서 시간을 표시합니다. Screenshot을 눌러 성과를 저장하거나 화면을 눌러 계속 진행합니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/e6481e96-613f-4180-8ed4-b6d721cd9450" alt="Reader Milestone 달성 알림" width="340" /></p>
<p><strong>15 — Reader Milestone 달성 알림</strong></p>
<p>새 독서 마일스톤을 달성했음을 알리는 팝업입니다. 마일스톤 이름은 선택한 인터페이스 언어에 따라 표시됩니다(스크린샷의 현지화 명칭은 “처음 10페이지”를 뜻합니다). 새로 해제된 마일스톤 수와 성과 캡처 버튼도 표시됩니다.</p>
</td>
<td width="50%"></td>
</tr>
</table>

<a id="reader-profile"></a>

## Reader — 프로필 및 진행 상황

**Reader** 영역은 장기적인 독서 여정에 초점을 맞춥니다. Reader 페이지에서 프로필, 업적, 등급 진행 경로, 독서 보고서, 캘린더, 주간 목표 및 독서 계획에 접근할 수 있습니다.

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/d256aec3-26bb-4698-8d89-08050a83ce78" alt="Reader Profile: 독자 프로필" width="340" /></p>
<p><strong>16 — Reader Profile: 독자 프로필</strong></p>
<p>현재 등급, 다음 마일스톤까지의 진행률, 달성한 등급 수, 완독 책 수, 총 독서 시간이 요약됩니다. My Top 5 Read Books는 대표 도서를 보여 주며 Quick Stats는 페이지, 활동일, 최장 연속 독서, 업적, 작가, 태그를 요약합니다. Share Reader Profile로 프로필을 공유할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/94589412-857d-447a-8dba-1b263e416eda" alt="Reader: 탐색 및 진행 대시보드" width="340" /></p>
<p><strong>17 — Reader: 탐색 및 진행 대시보드</strong></p>
<p>Reader 영역의 기본 탐색 화면입니다. 상단에 Rank와 다음 마일스톤까지의 진행률이 표시되고, 이어서 오늘의 독서 목표, 완독 책 수, 기록된 페이지, 최장 연속 독서가 나옵니다. 아래 항목에서 Achievements & timeline, Milestone path, Reading summary, Reading calendar, Weekly reading goal, Reading plan, Advanced를 열 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/e7acb688-fb2e-4981-bab9-7ad21f29517a" alt="Achievements: 개요" width="340" /></p>
<p><strong>18 — Achievements: 개요</strong></p>
<p>Overview 탭에는 독자 등급, 완독 책 수, 추적한 페이지, 작가, 태그가 모여 있습니다. Reading Highlights에는 하루 최다 페이지, 최장 연속 독서, 총 독서 시간, 가장 긴 책, 대표 태그 등의 기록이 표시됩니다. 하단 작업은 Share achievement card와 Sync KOReader history입니다. 상단 탭에는 Achievements와 Timeline도 있으며 이 스크린샷은 Overview를 보여 줍니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/93699268-c6b7-43cd-a7ad-2bf3ac24377a" alt="Achievements: 완독 권수 마일스톤" width="340" /></p>
<p><strong>19 — Achievements: 완독 권수 마일스톤</strong></p>
<p>Achievements 탭은 완독 책 수에 따른 마일스톤(예: 1, 5, 10, 25, 50, 100, 250, 500권)을 나열합니다. 진행률 막대와 카운터로 현재 진행 상황을 확인하고 체크 표시는 달성한 마일스톤을 나타냅니다. 목록은 페이지로 나뉘며 해제한 업적의 총수도 표시됩니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/021db863-3d3a-476a-97e2-edddd6893cfc" alt="Achievements: 연속 독서 마일스톤" width="340" /></p>
<p><strong>20 — Achievements: 연속 독서 마일스톤</strong></p>
<p>이 업적 페이지는 Reading streak 마일스톤에 초점을 둡니다. 연속 7, 14, 30, 60, 100, 180, 365, 500일이 기준입니다. 진행률 막대와 현재 연속 독서 일수로 장기적인 독서 습관을 추적할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4aeadbb9-8710-49a4-93b8-c72761e4e502" alt="Reader Milestone Path: 등급 진행 경로" width="340" /></p>
<p><strong>21 — Reader Milestone Path: 등급 진행 경로</strong></p>
<p>완독 책 총수, 현재 등급, 다음 마일스톤을 보여 줍니다. 다음 등급마다 필요한 완독 책 수가 정해져 있습니다. 진행률 막대에서 다음 칭호까지 몇 권이 더 필요한지 확인할 수 있습니다. 전체 경로를 볼 수 있도록 목록은 여러 페이지로 구성됩니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/61316e51-7ac6-42e5-a7b6-ba25af86ba25" alt="Reading Summary: 월간 통계" width="340" /></p>
<p><strong>22 — Reading Summary: 월간 통계</strong></p>
<p>Month 탭을 선택하면 해당 월의 읽은 페이지, 독서 시간, 활동일, 완독 책 수를 확인할 수 있습니다. 아래 목록은 책별로 기록 날짜, 페이지, 시간, 독서 시간대를 보여 줍니다. 페이지 이동, 업적 카드 내보내기 버튼, Reading Calendar 바로가기가 있습니다. 탭에는 Week 보기 모드도 있지만 제공된 스크린샷에는 해당 탭의 내용이 없습니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/f82f1865-5d40-4964-b6b4-aec918431dbf" alt="Reading Summary: 연간 통계" width="340" /></p>
<p><strong>23 — Reading Summary: 연간 통계</strong></p>
<p>Year 탭은 한 해 전체의 총 페이지, 독서 시간, 활동일, 완독 책 수를 요약합니다. 연간 책 목록은 월간 보고서와 비슷한 방식으로 표시됩니다. 화살표 버튼으로 보고 기간을 바꾸고 페이지 이동으로 목록을 탐색합니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/1ab146e0-beae-4390-933d-58678035e972" alt="Reading Calendar: 독서 활동 캘린더" width="340" /></p>
<p><strong>24 — Reading Calendar: 독서 활동 캘린더</strong></p>
<p>히트맵 캘린더는 색상 농도로 낮음, 보통, 높음의 독서 활동과 목표 달성일을 나타냅니다. 날짜를 선택하면 읽은 페이지, 독서 시간, 목표 달성 상태, 그날 읽은 책을 확인할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/77721ccd-9e45-45e4-ab07-669e7e1f4d85" alt="Reading Plans: 계획 및 TBR 목록" width="340" /></p>
<p><strong>25 — Reading Plans: 계획 및 TBR 목록</strong></p>
<p>이 화면에는 Plans와 To Be Read (TBR) 두 탭이 있습니다. 상단의 세 카운터는 진행 중인 계획, 기한이 지난 계획, 읽기 목록에 남은 책 수를 보여 줍니다. 현재 열려 있는 책을 TBR에 추가하거나 ReadQuest가 이미 추적 중인 책을 선택해 독서 계획을 만들 수 있습니다.</p>
</td>
</tr>
</table>

<a id="goals-and-challenges"></a>

## 목표 및 챌린지

ReadQuest에는 목적이 서로 다른 두 가지 주간 기능이 있습니다.

- **Weekly reading goal**은 일일 페이지 목표를 기준으로 계산된 주간 목표를 추적합니다. 보상형 챌린지가 아니라 개인 진행 상황을 확인하는 도구입니다.
- **Weekly Challenge**는 별도의 챌린지입니다. 팝업에 주간 조건이 표시되며 **Accept** 또는 **Skip**을 선택할 수 있습니다. 스크린샷의 조건은 기록된 페이지 150쪽, 서로 다른 5일 독서, 최소 3권 읽기, 최소 2일 일일 목표 달성입니다. 팝업은 Reader 모드가 독서 진행만 추적하며 EXP, Boss 또는 RPG 아이템은 포함하지 않는다는 점도 안내합니다.

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/bb38b2b8-c0e4-4b57-b138-f09a8148412b" alt="Weekly Reading Goal: 주간 독서 목표" width="340" /></p>
<p><strong>26 — Weekly Reading Goal: 주간 독서 목표</strong></p>
<p>주간 목표 대비 총 페이지 수, 독서 활동일, 완독 책 수, 기록된 독서 시간을 추적합니다. 주간 목표는 일일 페이지 목표를 기준으로 계산됩니다. 이는 개인 진행 상황 추적 기능이며 Weekly Challenge나 보상형 퀘스트가 아닙니다.</p>
</td>
<td width="50%"></td>
</tr>
</table>

### KOReader 또는 다른 UI 플러그인에서 Weekly Challenge 사용

ReadQuest는 여러 인터페이스 위에 Weekly Challenge 초대 팝업을 표시할 수 있습니다. ReadQuest의 사용자 지정 인터페이스 대신 다른 플러그인의 인터페이스를 계속 사용하려면 **Reader → Advanced**에서 **ReadQuest UX** 스위치를 끄세요. 그러면 ReadQuest UX 인터페이스가 비활성화되고 ReadQuest에는 **Weekly Challenge 기능만 남습니다**. 챌린지 팝업은 계속 작동하므로 **BookShelf, ZenOS, SimpleUI** 또는 다른 인터페이스/플러그인을 기본 UI로 사용할 수 있습니다.

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/43344d31-c42b-408e-af89-855dd07a7c74" alt="Weekly Challenge: Book Collection 초대" width="340" /></p>
<p><strong>27 — Weekly Challenge: Book Collection 초대</strong></p>
<p>새 주간 챌린지를 소개하고 진행 기간과 네 가지 조건을 표시하는 팝업입니다. 스크린샷의 조건은 기록 페이지 150쪽, 서로 다른 5일 독서, 최소 3권 읽기, 최소 2일 일일 페이지 목표 달성입니다. 참여하려면 Accept challenge, 건너뛰려면 Skip this week를 선택합니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/83886d2d-61fe-4fe2-a433-5acb864d00e6" alt="Weekly Challenge: KOReader 파일 브라우저" width="340" /></p>
<p><strong>28 — Weekly Challenge: KOReader 파일 브라우저</strong></p>
<p>KOReader 기본 파일 브라우저를 사용하는 중에도 같은 주간 챌린지 팝업이 나타납니다. Book Collection으로 돌아가지 않고 이 화면에서 챌린지를 수락하거나 건너뛸 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a5ad59e3-34f1-476d-a6e8-980e4e7898ad" alt="BookShelf 인터페이스의 Weekly Challenge" width="340" /></p>
<p><strong>29 — BookShelf 인터페이스의 Weekly Challenge</strong></p>
<p>BookShelf 인터페이스 플러그인을 사용하는 동안 Weekly Challenge가 표시된 예입니다. ReadQuest UX를 끄면 ReadQuest가 BookShelf를 대체할 필요가 없으며, 챌린지 팝업은 현재 인터페이스 위에 표시되어 Accept 또는 Skip할 수 있습니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/ff392064-07f4-437a-882c-4ec9f2a0419d" alt="ZenOS 인터페이스의 Weekly Challenge" width="340" /></p>
<p><strong>30 — ZenOS 인터페이스의 Weekly Challenge</strong></p>
<p>ZenOS와의 연동 예입니다. ReadQuest UX로 전환하지 않아도 Weekly Challenge가 ZenOS 홈 화면에 표시됩니다. 팝업에서 바로 챌린지를 수락하거나 건너뛸 수 있습니다.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/1b2f56b1-0cc6-4af3-b7a1-6419798fca91" alt="SimpleUI Currently Reading의 Weekly Challenge" width="340" /></p>
<p><strong>31 — SimpleUI Currently Reading의 Weekly Challenge</strong></p>
<p>SimpleUI의 Currently Reading 영역에 Weekly Challenge가 표시된 예입니다. 같은 챌린지와 동일한 조건이며 ReadQuest가 현재 사용 중인 인터페이스 위에 초대를 표시합니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/beab8721-3f85-4f85-8163-5df08a066b3b" alt="Advanced Settings: 다른 인터페이스 사용을 위해 ReadQuest UX 끄기" width="340" /></p>
<p><strong>32 — Advanced Settings: 다른 인터페이스 사용을 위해 ReadQuest UX 끄기</strong></p>
<p>ReadQuest UX 스위치를 끄면 ReadQuest 사용자 지정 인터페이스가 비활성화됩니다. 이때 ReadQuest에는 **Weekly Challenge 기능만 남습니다**. 챌린지 팝업은 BookShelf, ZenOS, SimpleUI 또는 선택한 다른 인터페이스 플러그인 위에 계속 표시됩니다. UX를 끄면 ReadQuest 전용 인터페이스 설정인 Quick controls와 Home & Navigation은 더 이상 표시되지 않습니다.</p>
</td>
</tr>
</table>

<a id="settings-and-backups"></a>

## 설정 및 백업

**Reader → Advanced** 또는 Settings 버튼을 열어 설정 페이지로 이동합니다. 버전 3.5.66에서 확인할 수 있는 옵션은 다음과 같습니다.

- **Language:** 인터페이스 언어를 선택합니다.
- **ReadQuest UX:** ReadQuest 사용자 지정 인터페이스를 켜거나 끕니다. 끄면 ReadQuest UX가 비활성화되고 ReadQuest에는 **Weekly Challenge**만 남아 BookShelf, ZenOS, SimpleUI 또는 다른 인터페이스 플러그인을 사용할 수 있습니다. 켜면 ReadQuest 인터페이스를 설정하는 `Quick controls` 및 `Home & Navigation` 항목이 나타납니다.
- **Show reading progress on status bar:** 상태 표시줄에 독서 진행률을 표시합니다.
- **Notify when turning a page:** 페이지를 넘길 때 알림을 켜거나 끕니다.
- **End-of-session summary:** 세션 종료 요약 팝업을 켜거나 끕니다.
- **Hide book titles and authors:** 지원되는 영역에서 책 제목과 작가를 숨깁니다.
- **Notification display duration:** 알림이 표시되는 시간을 조정합니다.
- **Minimum time per page:** 페이지가 독서량으로 인정되기 위한 최소 시간을 설정합니다.
- **Daily reading goal:** 하루 독서 페이지 목표를 설정합니다.
- **Backup:** 백업 화면을 엽니다. **Data from KOReader**와 **Reset**은 서로 다른 작업이므로 사용 전에 내용을 주의 깊게 확인하세요.

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/3ebf1545-ddf4-4628-952c-ee72868d00d9" alt="Advanced Settings: ReadQuest UX 켜기" width="340" /></p>
<p><strong>33 — Advanced Settings: ReadQuest UX 켜기</strong></p>
<p>Advanced Settings 페이지에는 언어 선택기와 ReadQuest UX 스위치가 있습니다. UX를 켜면 Quick controls와 Home & Navigation 설정이 추가로 표시됩니다. 그 밖에 상태 표시줄 진행률, 페이지 넘김 알림, 세션 종료 요약, 책 제목/작가 숨기기, 알림 표시 시간, 페이지당 최소 시간, 일일 독서 목표가 있습니다. 하단 버튼은 Update, Backup, Data from KOReader, Reset입니다. 스크린샷은 3.5.66 버전입니다.</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4ec40bf0-38a7-47ab-b77c-9ff51493e743" alt="Backup &amp; Restore: 오프라인 백업" width="340" /></p>
<p><strong>34 — Backup & Restore: 오프라인 백업</strong></p>
<p>Create Backup Now를 사용해 진행 상황, 설정, 독서 캘린더, 세션 기록을 로컬에 백업합니다. 스크린샷에 표시된 백업 폴더는 `./settings/readquest_backups`입니다. `.rqbackup` 파일을 다른 컴퓨터/기기에 복사하고 복원할 때 같은 폴더에 다시 넣을 수 있습니다. ReadQuest는 최신 백업 20개를 보관합니다.</p>
</td>
</tr>
</table>

### 백업 및 복원

1. **Advanced → Backup**을 엽니다.
2. **Create Backup Now**를 선택해 백업을 만듭니다.
3. `./settings/readquest_backups`의 `.rqbackup` 파일을 컴퓨터나 다른 기기에 복사해 안전하게 보관합니다.
4. 복원하려면 백업 파일을 해당 폴더에 다시 넣고 Backup & Restore 화면의 복원 기능을 사용합니다.

ReadQuest는 이 폴더에 최신 백업 최대 20개를 보관합니다. 플러그인 업데이트, 기기 변경 또는 Reset 실행 전에 데이터를 백업하는 것이 좋습니다.

## 참고 사항

- 통계 수치는 ReadQuest/KOReader가 기기에 저장한 독서 기록에 따라 달라집니다. 이전 버전이나 오래된 데이터 소스에는 일부 통계 항목이 없을 수 있습니다.
- BookShelf, ZenOS, SimpleUI 또는 다른 UI 플러그인을 사용하면서 Weekly Challenge만 유지하려면 Advanced Settings에서 `ReadQuest UX`를 끄세요.
- Quick Controls 스크린샷은 ReadQuest의 독립 관리 화면이 아니라 KOReader/기기의 시스템 제어 패널을 보여 줍니다.
- 문제를 보고할 때는 [GitHub Issues](https://github.com/mrHizen/readquest.koplugin/issues)에 KOReader 버전, ReadQuest 버전, 기기 모델 및 관련 로그를 첨부하세요.

---

<a id="highlights"></a>

## 주요 특징

- **Book Collection 홈:** 책 표지, 그리드/목록 보기, 검색, 정렬, 필터 및 책 세부 정보를 통해 KOReader 서재를 탐색합니다.
- **Reader Passport:** 독자 등급, 독서 마일스톤, 수상 기록, 완독 도서 타임라인 및 공유 가능한 프로필 카드.
- **독서 기록 및 분석:** 페이지와 시간 합계, 세션 기록, 활동일, 독서 캘린더, 독서 속도 및 주간/월간/연간 요약.
- **독서 계획 및 TBR:** 읽을 책 목록을 유지하고 책별 마감일을 설정하며 목표일까지 필요한 진행 상황을 추적합니다.
- **주간 독서 챌린지:** 페이지 수, 독서 활동일, 도서 수 및 일일 목표를 기준으로 한 독자 중심 목표.
- **KOReader Statistics 가져오기:** 해당 데이터베이스에 쓰기 작업을 하지 않고 KOReader Statistics의 기존 독서 기록을 사용합니다.
- **사용자 지정 컨트롤:** Quick Controls, 탐색 바로가기, 상태 표시줄 진행률, 알림 및 독서 환경 설정.
- **로컬 백업 및 업데이트 도구:** ReadQuest 백업을 만들거나 복원하고 프로젝트 GitHub 저장소의 릴리스를 확인합니다.

<a id="migration"></a>

## 기존 v3.4.0 클래식 버전과 달라진 점

클래식 v3.4.0은 독서를 RPG 게임으로 구성했습니다. EXP, 레벨, 일일 목표 보너스와 연속 독서 보너스, 책 Boss 전투, 전리품, 인벤토리/트로피, RPG 업적이 핵심이었습니다. ReadQuest 3.5.xx는 실제 독서 기록과 서재 관리로 방향을 바꿨습니다. 홈 화면은 Book Collection이며, Reader 등급은 완독 도서 수에 따라 진행됩니다. 보상은 Reader 업적, 마일스톤, 주간 독서 챌린지 및 독서 요약으로 바뀌었고, TBR·컬렉션·태그·시리즈·독서 계획으로 책을 정리합니다.

| 항목 | 클래식 v3.4.0 | ReadQuest 3.5.xx |
|---|---|---|
| 중심 기능 | 독서에 RPG 성장 요소 추가 | 실제 독서 기록과 서재 관리 |
| 성장 시스템 | EXP, 레벨, 연속 독서 보너스, Boss 보상 | 완독 도서 수에 따른 Reader 등급과 페이지 마일스톤 |
| 책 사용 방식 | 책을 Boss 전투로 취급 | 책 탐색, 검색, 필터, 메타데이터 편집, 정리 및 추적 |
| 보상 | Boss 승리, 무작위 전리품, 인벤토리, 트로피 | Reader 업적, 마일스톤, 주간 챌린지, 요약 |
| 독서 정리 | 게임 진행 및 업적 중심 | TBR, 사용자 지정 컬렉션, 태그, 시리즈, 독서 계획 |
| 통계 | RPG 중심 요약과 세션 EXP | 페이지, 시간, 세션, 활동일, 독서 속도 및 기간별 추세 |

**3.5.xx는 Reader 전용 릴리스입니다.** EXP, Boss 전투, 전리품, 인벤토리, 기존 Gamer/RPG 성장 시스템은 현재 Reader Passport에 포함되지 않습니다. 새 Reader 등급은 누적 EXP가 아닌 완독 도서 수에 따라 결정됩니다. 주간 챌린지는 독서 목표이며 RPG 보상 시스템이 아닙니다.

### 중요 업그레이드 안내

이전 Gamer/RPG 설치에서 3.5.xx로 업데이트하면 호환되는 독서 데이터는 마이그레이션되고, 기존 Gamer/RPG 진행 필드는 **ReadQuest 자체 저장소에서** 제거됩니다. 새 Reader 데이터 모델과 호환되는 독서 합계와 기록, 세션, 독서 계획, TBR 데이터 및 Book Collection 메타데이터는 유지됩니다.

**기존 EXP, Boss, 전리품, 인벤토리 및 RPG 업적 진행 상황은 Reader Passport 진행 상황으로 이전되지 않습니다.** 이전 설치 상태의 사본이 필요하면 업데이트 전에 ReadQuest 데이터를 백업하세요. 마이그레이션은 KOReader Statistics 데이터베이스, 책별 DocSettings 또는 원본 책 파일을 수정하지 않습니다.

<a id="features"></a>

## 기능

### 1. Book Collection
Book Collection은 ReadQuest의 홈 화면이며 KOReader에서 사용할 수 있는 책을 중심으로 서재 보기를 제공합니다.
- 책 표지를 그리드 또는 목록 레이아웃으로 탐색합니다.
- 책 정보로 검색하고 사용 가능한 필드로 서재를 정렬합니다.
- 독서 상태, 즐겨찾기, TBR, 다시 읽기 상태, 작가, 장르/태그, 시리즈 및 사용자 지정 컬렉션으로 필터링합니다.
- 책 세부 정보를 열어 메타데이터와 독서 진행 상황을 확인합니다.
- 원본 파일 이름을 바꾸지 않고 제목, 작가, 태그, 장르, 시리즈 등의 ReadQuest 메타데이터를 편집합니다.
- 책을 즐겨찾기, TBR, 다시 읽기로 표시하거나 숨기고 하나 이상의 사용자 지정 컬렉션에 추가합니다.
- 사용자 지정 컬렉션을 만들고 이름을 바꾸거나 삭제합니다. 컬렉션은 분류이며 책을 이동하거나 삭제하지 않습니다.
- 서재 변경 사항을 감지하고 Book Collection 인덱스를 새로 고칩니다.

**컬렉션을 삭제해도 책은 삭제되지 않습니다.** ReadQuest에서 컬렉션과 소속 연결만 제거됩니다. 실제 책 파일 삭제는 책 관리 화면에서 별도로 실행해야 합니다. 이전 버전의 수면 카드 이미지도 Book Collection 보기에서 제외하지만, 이미지 파일이나 사용자 파일을 삭제하지는 않습니다.

### 2. Reader Passport
Reader Passport는 독서 활동을 RPG 캐릭터 시트가 아닌 개인 독서 기록으로 정리합니다. Reader 등급은 완독한 책 수에 따라 올라가며, 페이지 마일스톤과 독서 수상 기록은 독서 성과를 기록합니다. 완독 도서 타임라인에는 ReadQuest가 기록한 책과 완료 날짜가 표시되고, 일치하는 로컬 책을 찾으면 표지도 표시됩니다. 개요에는 완독 도서, 페이지, 시간, 활동일 등 지표가 모이며 프로필 카드를 이미지로 내보내 공유할 수 있습니다.

**ReadQuest 3.5.xx는 사용자 지정 수면 화면을 제공하지 않으며 기기가 절전 상태가 될 때 프로필 이미지를 생성하지 않습니다.** 이전 버전의 수면 화면 연동은 비활성화되었습니다. 업그레이드 마이그레이션은 사용자가 이후 선택한 다른 설정을 덮어쓰지 않으면서 이전 KOReader 설정을 복원하려고 시도합니다.

### 3. 독서 기록 및 분석
ReadQuest는 독서 세션을 기록하고 시간에 따른 독서 활동을 집계합니다. 사용 가능한 기록에 따라 읽은 페이지 수와 시간, 세션 기록, 활동일, 일일 목표 달성, 연속 독서, 평균 독서 속도, 독서 캘린더, 주/월/연 요약, 책별 페이지 및 시간, 기간 비교와 추세를 확인할 수 있습니다. 추세 차트는 기록된 독서 활동을 설명하며 독자의 주관적인 흥미나 즐거움을 측정하지 않습니다.

### 4. KOReader Statistics 기록
ReadQuest는 KOReader 로컬 `statistics.sqlite3` 데이터베이스의 기존 정보를 사용해 Reader Passport 기록을 만들 수 있습니다. 가져오기는 데이터베이스를 읽기만 하며 수정하지 않습니다. 가능한 경우 기록을 ReadQuest의 로컬 책 정보와 대조합니다. 지원되지 않거나 제외된 형식은 완독 책 수에 반영되지 않을 수 있으며, 확실히 일치시킬 수 없는 책은 임의로 연결하지 않습니다.

### 5. 독서 계획 및 TBR
책을 To Be Read (TBR) 목록에 추가하고, 책별 독서 계획과 목표 완료 날짜를 설정할 수 있습니다. 현재 페이지와 계획 진행 상황을 추적하며 정보가 충분하면 마감일에 필요한 하루 페이지 수를 추정합니다. 우선순위가 바뀌면 계획을 완료하거나 취소할 수 있습니다. TBR과 계획은 ReadQuest 메타데이터이며 실제 책 파일을 이동·이름 변경·복사하지 않습니다.

### 6. 주간 독서 챌린지
Reader 중심 주간 챌린지는 ReadQuest에 기록된 독서 활동을 사용합니다. 목표에는 지정 페이지 수 읽기, 정해진 날짜에 독서하기, 한 주 동안 여러 권 읽기, 여러 날 일일 목표 달성이 포함될 수 있습니다. Reader 전용 챌린지에는 보스 전투, 전리품 또는 EXP 보상이 없습니다.

### 7. ReadQuest UX 및 사용자 지정
전자잉크 가독성을 고려한 흑백 인터페이스, KOReader 연동, 지원되는 기기 동작을 위한 Quick Controls, 탐색 바로가기, 선택적 상태 영역 진행률, 페이지 넘김 알림, 세션 종료 요약, 일일 페이지 목표 및 페이지 인정 시간 기준을 제공합니다. 하드웨어 관련 Quick Controls의 사용 가능 여부는 기기와 KOReader 빌드에 따라 다릅니다.

### 8. 백업 및 업데이트
플러그인에서 로컬 백업을 만들고 이전 백업을 복원할 수 있습니다. 복원 전 백업을 검증하고 현재 상태의 안전 백업을 먼저 만듭니다. 내장 업데이트 도구로 GitHub 릴리스를 확인하거나 수동 설치할 수 있습니다. 업데이트 확인/다운로드에는 네트워크가 필요하며 일반 독서 기록과 플러그인 상태는 KOReader 데이터/설정 영역에 로컬 저장됩니다.

<a id="installation"></a>

## 설치

## 설치

1. `ReadQuest-3.5.xx.zip` 릴리스 패키지를 다운로드하고 압축을 풉니다.
2. 전체 `readquest.koplugin` 폴더를 KOReader의 `plugins` 디렉터리에 복사합니다. 폴더 구조는 다음과 같아야 합니다.

```text
koreader/
└── plugins/
    └── readquest.koplugin/
        ├── _meta.lua
        ├── main.lua
        ├── readquest_core.lua
        ├── readquest_i18n.lua
        ├── readquest_icons.lua
        ├── readquest_ui.lua
        ├── readquest_updater.lua
        └── icon_pack_LICENSES.txt
```

3. KOReader를 다시 시작합니다.
4. KOReader 플러그인/도구 메뉴에서 ReadQuest를 엽니다. 시작 시 자동으로 열리도록 설정할 수도 있습니다.

`plugins` 디렉터리 위치는 KOReader 설치 방식과 기기에 따라 다릅니다. 플러그인 폴더를 다른 `readquest.koplugin` 폴더 안에 중첩하지 마세요.

## 이전 버전에서 업데이트

1. 플러그인의 백업 도구로 ReadQuest 데이터를 백업하거나 KOReader 설정/데이터 디렉터리를 복사합니다.
2. KOReader를 종료합니다.
3. 기존 `readquest.koplugin` 디렉터리를 새 릴리스 폴더로 교체합니다. KOReader 설정/데이터 디렉터리는 삭제하지 마세요.
4. KOReader를 시작하고 마이그레이션이 완료될 때까지 기다립니다.

기존 Gamer/RPG 버전에서 업그레이드하는 경우 이전 RPG 성장 데이터는 ReadQuest 저장소에서 제거되지만 호환되는 독서 기록과 서재 메타데이터는 유지됩니다.

<a id="data-storage-and-privacy"></a>


## 데이터 저장 및 개인정보 보호

- ReadQuest는 자체 설정, 독서 기록, 계획, TBR 항목, Book Collection 메타데이터 및 백업을 KOReader 데이터/설정 영역에 로컬 저장합니다.
- Book Collection은 로컬 서재 파일을 색인하고 필요한 메타데이터/표지를 읽지만 책을 이동하거나 복사하지 않습니다.
- KOReader Statistics 기록은 로컬 `statistics.sqlite3`에서 읽으며 ReadQuest는 여기에 쓰지 않습니다.
- 사용자 지정 컬렉션 삭제는 컬렉션과 소속 기록만 제거하며 원본 책은 삭제하지 않습니다.
- 업데이트 확인/다운로드 시 내장 업데이트 도구가 GitHub에 연결합니다.
- 독서 기능에는 ReadQuest 계정이나 클라우드 서비스가 필요하지 않습니다.

<a id="troubleshooting"></a>

## 문제 해결

- **KOReader에 ReadQuest가 표시되지 않음:** 폴더 이름이 `readquest.koplugin`인지, `plugins` 바로 아래에 있는지, `_meta.lua`와 Lua 소스가 있는지 확인하고 KOReader를 다시 시작합니다.
- **Book Collection에서 책이 누락됨:** KOReader가 파일을 열 수 있고 현재 서재 색인 위치에 있는지 확인한 다음 Book Collection을 새로 고칩니다.
- **과거 통계가 불완전함:** KOReader가 Statistics 데이터베이스에 세션을 기록했는지 확인합니다. 저장되지 않았거나 신뢰성 있게 연결되지 않는 기록은 복원할 수 없습니다.
- **표지/메타데이터 누락:** 일부 파일 형식은 전체 메타데이터를 제공하지 않습니다. 인터페이스에서 지원하면 ReadQuest 메타데이터를 편집할 수 있습니다.
- **업데이트 실패:** 릴리스를 수동 설치하고 플러그인 폴더가 기존 폴더 안에 중첩되지 않고 완전히 교체되었는지 확인합니다.

문제를 보고할 때 KOReader 버전, 기기/펌웨어, ReadQuest 버전, 재현 단계 및 관련 로그를 포함하세요. 공개를 원하지 않는 책 제목이나 파일 경로는 공유 전에 로그에서 제거하세요.

## 프로젝트 파일 및 감사의 말

- [`LICENSE`](LICENSE) — 프로젝트 라이선스.
- [`icon_pack_LICENSES.txt`](icon_pack_LICENSES.txt) — 포함된 아이콘 리소스의 라이선스 고지.

ReadQuest는 [KOReader](https://koreader.rocks/)용으로 개발되었습니다. KOReader 프로젝트와 오픈 소스 기여자들에게 감사드립니다.

**ReadQuest 3.5.xx — 서재와 독서 기록, 그리고 다음 책에 집중하는 독서 동반자.**

<a id="archived-edition-readquest-v340--rpg-game-rank"></a>

## v3.4.0 RPG 이전 문서(보관)

<p>v3.4.0 RPG 기능 설명은 이전 버전 참고 자료로 영어 기본 README에 보관되어 있으며, 현재 3.5.xx Reader 버전의 기능을 의미하지 않습니다. <a href="README.md#archived-edition-readquest-v340--rpg-game-rank">영문 보관 문서 보기</a>.</p>

---

**ReadQuest for KOReader** · [GitHub Repository](https://github.com/mrHizen/readquest.koplugin) · Screenshots: **3.5.66**
