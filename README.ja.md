<p align="center">
<a href="README.md">🇬🇧 ENGLISH</a> &nbsp;|&nbsp; <a href="README.vi.md">🇻🇳 TIẾNG VIỆT</a> &nbsp;|&nbsp; <a href="README.zh-CN.md">🇨🇳 简体中文</a> &nbsp;|&nbsp; <a href="README.ko.md">🇰🇷 한국어</a> &nbsp;|&nbsp; <a href="README.ja.md"><strong>🇯🇵 日本語</strong></a>
</p>

# ReadQuest UX — KOReader のライブラリ管理、読書トラッカー、Reader Passport

ReadQuest 3.5.xx は、従来の ReadQuest を大幅に再設計したバージョンです。従来の RPG 形式の進行システムから離れ、実際の蔵書と読書履歴を中心に据えています。書籍の閲覧・整理、読書セッションの記録、To Be Read (TBR) リストの作成、読書計画、週間読書チャレンジへの参加、長期的な進捗の確認ができます。

<p align="center">
  <img width="1200" height="896" alt="ReadQuest UX" src="https://github.com/user-attachments/assets/7e63a154-6b7c-43a7-a5bb-5c3f45202525" />
</p>

[![Support via PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://www.paypal.com/paypalme/sinhsoi)
[![Latest Release](https://img.shields.io/github/v/release/mrHizen/readquest.koplugin?display_name=tag)](https://github.com/mrHizen/readquest.koplugin/releases)


> **プラットフォーム：** KOReader  
> **インターフェース：** ReadQuest UX。KOReader との連携は設定可能  
> **ライセンス：** GNU GPL v3.0 — [`LICENSE`](LICENSE) を参照

**Repository:** https://github.com/mrHizen/readquest.koplugin

---

## 目次

- [主な機能](#highlights)
- [v3.5.66 スクリーンショットと使い方](#screenshots-and-user-guide--v3566)
- [使い始める](#getting-started)
- [Book Collection：ライブラリ管理](#book-collection)
- [読書中の表示と通知](#reading-and-notifications)
- [Reader：プロフィールと進捗](#reader-profile)
- [目標とチャレンジ](#goals-and-challenges)
- [設定とバックアップ](#settings-and-backups)
- [機能の詳細](#features)
- [インストールとアップデート](#installation)
- [データ保存とプライバシー](#data-storage-and-privacy)
- [トラブルシューティング](#troubleshooting)
- [v3.4.0 RPG 旧版ドキュメント](README.md#archived-edition-readquest-v340--rpg-game-rank)

---

<a id="screenshots-and-user-guide--v3566"></a>
## v3.6.5 の新機能（v3.5.73 との比較）

ReadQuest **v3.6.5** では、新しい Coverflow ライブラリ表示の追加、クイックコントロール・ホーム＆ナビゲーション・統計データソースのカスタマイズ強化、30日間の読書意欲ゲージを備えたリーダープロフィール、さらに分かりやすくなった週間読書目標画面が導入されています。

| 項目 | v3.5.73 | v3.6.5 |
|---|---|---|
| **ライブラリ表示モード** | グリッド表示とリスト表示 | 下部サムネイルバーとクイック開くボタン付きの **Coverflow / カルーセル表示** を追加 |
| **上部ステータスヘッダー** | 基本的なタイトルバー | 現在時刻・日付・バッテリー残量・**クイックコントロール**ボタン・タップで開く**ランクバッジ**を表示 |
| **ライブラリサイドバー** | タグ、著者、シリーズ、ステータス、コレクション | ルートフォルダへ直接アクセスできる **Home folder...** ショートカットを追加 |
| **リーダープロフィール** | ランク、Top 5 書籍、クイック統計 | **直近30日間の読書意欲（Reading Enthusiasm）** ゲージ（0〜100）を追加 |
| **書籍詳細** | 書籍情報と基本操作 | **KOReader 読書ステータス**（*読書中、保留、完了、リセット*）の直接切替や、*お気に入り、TBR、再読、コレクション、非表示、ファイル削除*に対応 |
| **週間読書目標** | 週間ページ数のシンプルな表示 | 4つの週間目標カード（*継続ページ、コツコツ読書、ライブラリ探検家、毎日の習慣*）を追加 |
| **統計データソース** | 固定または自動の形式フィルタ | **KOReader 対応の全55ファイル形式**から細かく選択可能（*電子書籍*、*PDF・固定レイアウト・コミック* など） |
| **クイックコントロール＆ナビゲーション** | 固定システム切替と基本ショートカット | クイックコントロールに **+ プラグイン**、ナビゲーションに **+ KOReader プラグインショートカット** を追加し、名称・アイコン・ラベル表示も調整可能 |

---

## スクリーンショットとユーザーガイド — v3.6.5

> **スクリーンショットについて：** 以下の画面は KOReader 上の ReadQuest **v3.6.5** で撮影しています。レイアウトや項目名は今後のアップデートで変更される場合があります。

### ライブラリ、リーダープロフィール、書籍詳細

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143005" src="https://github.com/user-attachments/assets/5d9a5ab9-3c4e-42a1-a304-d330b9794f54" /></p>
  <p><strong>01 — サイドバー付き Coverflow 表示と選択中の本パネル</strong></p>
  <p>グリッド／リストに加え、<strong>ブックコレクション</strong>に <strong>Coverflow / カルーセル</strong> 表示が追加されました。上部には時刻・日付・バッテリー・<strong>クイックコントロール</strong>・タップ可能な<strong>ランクバッジ</strong>（<code>LV 2 · Apprentice reader</code>）を表示し、左サイドバーに <strong>Home folder</strong>、左下パネルに選択中の本と操作ボタン（<strong>開く、お気に入り、TBR、編集、非表示</strong>）を配置しています。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143011" src="https://github.com/user-attachments/assets/18d5d33b-6e3b-4578-8505-3735def0d4ea" /></p>
  <p><strong>02 — 全幅 Coverflow 表示</strong></p>
  <p>サイドバーを折りたたむと Coverflow 表示が画面幅いっぱいに広がります。左右の矢印や下部のサムネイルバーで大きな表紙を閲覧し、進捗バッジや位置表示（<code>1/111</code>）を確認して <strong>OPEN</strong> ボタンからすぐ開けます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143020" src="https://github.com/user-attachments/assets/4c4507ff-a1a2-43fb-98bf-4da2d0d16eee" /></p>
  <p><strong>03 — リーダープロフィールと読書意欲ゲージ</strong></p>
  <p><strong>リーダープロフィール</strong>では現在のランクと次のランクまでの進捗（<code>Rank 2 · Apprentice reader</code>、<code>9 / 15 books</code>）、到達レベル、完了冊数、読書時間、<strong>読んだ本 Top 5</strong>、<strong>クイック統計</strong>を確認できます。v3.6.5 では<strong>直近30日間の読書意欲</strong>ゲージ（<code>0–100</code>）と<strong>プロフィール共有</strong>ボタンが追加されました。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143044" src="https://github.com/user-attachments/assets/d9e1b948-2c7d-4c56-9df4-b4d28c70be7d" /></p>
  <p><strong>04 — Coverflow 表示での Home folder フィルタ</strong></p>
  <p>左サイドバーの <strong>Home folder...</strong> を選ぶと、設定したホームフォルダ内の書籍に絞り込みつつ、検索・並び替え・表示切替・選択中パネルをそのまま利用できます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143049" src="https://github.com/user-attachments/assets/05bc9eec-32b0-4132-879f-66770ffb16dd" /></p>
  <p><strong>05 — 書籍詳細と KOReader 読書ステータス</strong></p>
  <p><strong>書籍詳細</strong>画面には表紙、タイトル、著者、読書情報（ページ数、読了率、時間、開始日・完了日・最終閲覧日、ファイルサイズ）、説明が表示されます。下部ボタンから <strong>KOReader 読書ステータス</strong>（<em>読書中、保留、完了、リセット</em>）の変更や、<strong>お気に入り、TBR、再読、コレクション、非表示、ファイル削除</strong>を行えます。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143100" src="https://github.com/user-attachments/assets/1a9978bc-d537-4151-ab08-f4e304beee4c" /></p>
  <p><strong>06 — クイックコントロールのカスタマイズ</strong></p>
  <p>読書パネルに表示するボタンを設定し、<strong>+ Plugin</strong> から有効な KOReader プラグインのトップレベル操作を追加できます。ラベル表示の切替による大きなアイコン表示、<strong>明るさスライダー</strong>や<strong>暖色ライトスライダー</strong>の切替、並び替え・編集・削除にも対応しています。</p>
</td>
</tr>
</table>

### ナビゲーション、週間読書目標、統計データソース、リーダードロワー

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143107" src="https://github.com/user-attachments/assets/7bc649f8-9f90-4ca7-a315-5730776656be" /></p>
  <p><strong>07 — ホーム＆ナビゲーションショートカット</strong></p>
  <p><strong>起動時に ReadQuest を開く</strong>や<strong>ナビゲーションラベルを表示</strong>を切り替えられるほか、<strong>+ KOReader プラグインショートカットを追加</strong>から外部プラグイン（<em>News</em> や <em>Z-library</em> など）を下部ナビゲーションバーに固定し、アイコン・ラベル変更や削除を行えます。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143122" src="https://github.com/user-attachments/assets/12ab5fac-91fe-456c-b5b7-3e2c4ec69c6c" /></p>
  <p><strong>08 — 週間読書目標と週間目標カード</strong></p>
  <p>週を切り替えて<strong>今週のページ数</strong>、<strong>読書日数</strong>、<strong>記録時間</strong>を確認でき、4つの<strong>週間読書目標（Weekly Reading Objectives）</strong>カード（<em>Pages of Perseverance</em>、<em>Steady Scholar</em>、<em>Library Explorer</em>、<em>Daily Discipline</em>）で達成状況を把握できます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143131" src="https://github.com/user-attachments/assets/4d4c674a-6c6d-4d0e-aa23-8ecad4c2c723" /></p>
  <p><strong>09 — 統計データソース：電子書籍形式</strong></p>
  <p>リーダーレベル・アワード・読書タイムラインに反映するファイル形式を選択するか、<strong>KOReader 対応の全形式</strong>を有効化できます（図は <code>36 of 55 formats selected</code>）。1/7 ページでは <code>.AZW</code>、<code>.EPUB</code>、<code>.EPUB3</code>、<code>.FB2</code>、<code>.MOBI</code>、<code>.PDB</code>、<code>.PRC</code> などの電子書籍形式を設定できます。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143133" src="https://github.com/user-attachments/assets/10738620-bd8e-4237-bb60-2686674f1bda" /></p>
  <p><strong>10 — 統計データソース：PDF・固定レイアウト・コミック</strong></p>
  <p>2/7 ページでは <strong>PDF・固定レイアウト・コミック</strong> 向けに <code>.CBR</code>、<code>.CBT</code>、<code>.CBZ</code>、<code>.DJV</code>、<code>.DJVU</code>、<code>.PDF</code>、<code>.XPS</code> を選択でき、マンガやコミック、固定レイアウト文書を統計に含めるか除外するかを設定できます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_Reader_Drawer_Binh pháp Tôn Tử và hơn 200 trận đánh nổi tiếng trong lịch sử Trung Quốc - Ngô Như Tung EPUB_p276_2026-12-02_143216" src="https://github.com/user-attachments/assets/babca7ef-ab82-445d-80da-c9b9811a1568" /></p>
  <p><strong>11 — 読書中の ReadQuest リーダードロワー</strong></p>
  <p>KOReader で読書中にドロワーを開くと、表紙・タイトル・著者・現在ページ/総ページ数・進捗バーの確認、ページジャンプ、設定済みショートカットやクイックコントロールの実行が可能です。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143233" src="https://github.com/user-attachments/assets/b9be1ccd-bd14-4c20-b343-50ea5a1b2521" /></p>
  <p><strong>12 — 読書セッション中のコントロール画面（v3.6.5）</strong></p>
  <p>KOReader での読書セッション中に撮影された画面（<code>143233</code>）で、読書中のクイック操作の様子を示しています。</p>
</td>
</tr>
</table>
## v3.5.66 スクリーンショットと使い方

ReadQuest は KOReader 内に、ライブラリ管理と読書記録のためのワークスペースを追加します。書籍の閲覧・整理や読書リストの作成に加え、読者プロフィール、読了冊数に応じたランク、実績、アクティビティカレンダー、読書レポート、目標、週間チャレンジを利用できます。

> **スクリーンショットについて：** 以下の画面は KOReader 上で ReadQuest **v3.5.66** を実行して撮影したものです。今後のバージョンではレイアウトやメニュー名が変更される場合があります。

<a id="getting-started"></a>

## 使い始める

1. プラグインを `koreader/plugins/` にインストールし、KOReader を再起動します。
2. **Tools → ReadQuest** を開きます。KOReader のレイアウトによっては、ファイルブラウザーまたはリーダーの Tools メニュー内にあります。
3. ReadQuest は **Book Collection** で開きます。下部ナビゲーションから **Reader** を選ぶと読書の進捗を確認でき、**Settings** からプラグインを設定できます。
4. 書籍を選択して開く、詳細を確認する、Like/TBR/Again を付ける、または Collection に追加します。

<a id="book-collection"></a>

## Book Collection — ライブラリ管理

Book Collection は、ライブラリ内の書籍を閲覧・整理する場所です。検索、並べ替え、Grid/List 表示の切り替えに加え、読書状態、著者、シリーズ、タグ/ジャンル、コレクションによる絞り込みができます。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/546d1985-b95e-4263-ab09-4d9f25e1a5a2" alt="Book Collection：メインライブラリ" width="340" /></p>
<p><strong>01 — Book Collection：メインライブラリ</strong></p>
<p>メインのライブラリ閲覧画面です。上部には All、Like、TBR、Again、Series のクイックフィルターがあり、ツールバーから検索、並べ替え、表示形式を操作できます。左サイドバーではジャンル/タグ、著者、シリーズ、読書状態、コレクション別に書籍を分類します。書籍を選ぶと Selected book パネルに表紙、著者、読書率、ページ数、読書時間と Open、Like、TBR、Edit、Hide の操作が表示されます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/b7149a3e-85bb-4821-8641-43086ff467ab" alt="拡張 Grid 表示" width="340" /></p>
<p><strong>02 — 拡張 Grid 表示</strong></p>
<p>サイドバーを折りたたんで、書影の表示スペースを広げます。1 行により多くの表紙が並び、表紙上のパーセント表示で読書の進捗をすばやく確認できます。ツールバーの表示切り替えボタンでライブラリをグリッド表示にします。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/108a960d-e844-49f4-8556-2195ba8596b3" alt="List 表示：行ごとの進捗" width="340" /></p>
<p><strong>03 — List 表示：行ごとの進捗</strong></p>
<p>大きな表紙よりも書名、著者、進捗バーを重視する場合は List 表示に切り替えます。各行に Open ボタンがあり、進捗バーの横に読書率が表示されるため、多くの書籍をまとめて確認できます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a2c55b92-c040-4ce6-b0c4-580a0f0c61d0" alt="サイドバーフィルター付き List 表示" width="340" /></p>
<p><strong>04 — サイドバーフィルター付き List 表示</strong></p>
<p>コンパクトなリストとカテゴリサイドバーを組み合わせます。書籍の行を選択すると左下のパネルに詳細が表示されます。ここから書籍を開く、Like/TBR に設定する、編集する、非表示にする操作ができます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/546a281a-d7a4-4254-a6c4-c716469838fd" alt="クイックフィルター：Again（再読）" width="340" /></p>
<p><strong>05 — クイックフィルター：Again（再読）</strong></p>
<p>Again タブには再読用にマークした書籍がまとめられます。スクリーンショットには進捗 100% の書籍が表示されています。書籍を選択して統計を確認し、再読するときは Open を使用します。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a24ba21b-4d3d-47a2-9384-f34f6cdf106e" alt="Reading Status フィルター" width="340" /></p>
<p><strong>06 — Reading Status フィルター</strong></p>
<p>ステータスポップアップでは All statuses、Currently Reading、Planned、Finished、Unread、To Be Read、Reading Again、Hidden によってライブラリを絞り込めます。状態を選択すると、手動で検索せずに読書状態で一覧を絞れます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/37042c33-97ff-4277-b2fa-9792f067648d" alt="Tags &amp; genres：最大 4 項目を固定" width="340" /></p>
<p><strong>07 — Tags & genres：最大 4 項目を固定</strong></p>
<p>タグ/ジャンルの一覧はページ分割されています。各項目の横にあるブックマークアイコンで固定/解除します。ポップアップの案内どおり、よく使うタグを最大 4 件まで固定してすばやくアクセスできます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/eb371e45-85ab-427c-812f-4c67aeef06e1" alt="My Collections：空のコレクション" width="340" /></p>
<p><strong>08 — My Collections：空のコレクション</strong></p>
<p>My Collections にはユーザーが作成したコレクションが表示されます。スクリーンショットは書籍がまだ入っていないコレクションです。ReadQuest は空の状態を表示し、書籍を追加するための + Add books ボタンを用意しています。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/17aeeea5-937d-4adc-97c5-59c4119cda4d" alt="Collection に複数の書籍を追加" width="340" /></p>
<p><strong>09 — Collection に複数の書籍を追加</strong></p>
<p>特定のコレクションに追加する書籍を選ぶ画面です。行またはチェックボックスをタップして複数の書籍を選択/解除できます。ページ移動に対応し、Done (n) には確定前に選択した書籍数が表示されます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/cc3eed33-c31a-4995-b352-a183dea75608" alt="Book Details：書籍の詳細" width="340" /></p>
<p><strong>10 — Book Details：書籍の詳細</strong></p>
<p>詳細ページには表紙、タイトル/著者、総ページ数、読書率、読書時間、開始日、完了日、最終読書日、ファイルサイズ、説明が表示されます。下部の操作は Open / Resume、Like、TBR、Read again、Collections、Hide、Delete file です。Hide と Delete file は異なる操作です。ファイルを削除すると端末のストレージから書籍が削除される場合があります。</p>
</td>
</tr>
</table>

### よく使う操作

- **書籍を探す：** `Search books...` に書名を入力し、並べ替えボタンで順序を変更します。
- **表示形式を切り替える：** 表紙を一覧するには Grid、書名・著者・進捗バーを確認するには List を選びます。
- **読書状態で絞り込む：** `Reading Status` を開き、確認したい状態を選択します。
- **タグ/ジャンルを固定する：** `Tags & genres` を開き、固定したい項目の横にあるブックマークアイコンをタップします。固定できるのは最大 4 項目です。
- **Collection を作成する：** `My Collections` を開き、Collection を作成または選択して `Add books` を押します。書籍を選択し、`Done` を押します。
- **書籍の情報を見る：** 書籍を選んで `Book Details` を開きます。`Hide` と `Delete file` は別の操作です。端末から書籍ファイルを本当に削除したい場合に限り `Delete file` を使用してください。

<a id="reading-and-notifications"></a>

## 読書中の表示と通知

KOReader で書籍を開くと、ReadQuest はリーダー内のコントロールパネルを表示し、読書アクティビティを記録して、ページ送り通知やセッションのまとめを表示できます。実績ポップアップは Screenshot ボタンで撮影できます。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/ed57817d-c8eb-4694-b59d-52949590a9ba" alt="ReadQuest Reader Drawer" width="340" /></p>
<p><strong>11 — ReadQuest Reader Drawer</strong></p>
<p>読書中に表示されるコントロールパネルです。上部には表紙、タイトル、著者、現在のページ/総ページ数、読書進捗バーが表示されます。Jump to page で指定位置に移動できます。アイコン列はリーダーのショートカットで、その下に Quick Controls と明るさスライダーがあります。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/8877b7da-993a-40d7-8538-983d83391963" alt="KOReader/端末の Quick Controls" width="340" /></p>
<p><strong>12 — KOReader/端末の Quick Controls</strong></p>
<p>これは ReadQuest 専用画面ではなく、端末/KOReader の Quick Controls パネルです。Wi-Fi、フロントライト、ナイトモード、画面回転、LocalSend、スリープ、明るさスライダーなどのシステムショートカットを表示します。前のスクリーンショットの Reader Drawer 内で開いた状態です。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/948cd79d-ec1f-4bca-8883-b32d0dcd9023" alt="Session Summary：読書セッションのまとめ" width="340" /></p>
<p><strong>13 — Session Summary：読書セッションのまとめ</strong></p>
<p>読書セッションの終了時に、このポップアップで書名、読書時間、読んだページ数、記録対象ページ数、次のマイルストーンまでの進捗を確認できます。Screenshot でまとめカードを撮影し、もう一度画面をタップすると閉じます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4859bb28-e4ab-47d4-98f3-685f7ff02503" alt="1 日の読書目標を達成" width="340" /></p>
<p><strong>14 — 1 日の読書目標を達成</strong></p>
<p>1 日の読書目標に達すると、ReadQuest はお祝いメッセージと目標ページ数、記録された読書時間を表示します。Screenshot で実績を保存するか、画面をタップして続行します。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/e6481e96-613f-4180-8ed4-b6d721cd9450" alt="Reader Milestone の解除通知" width="340" /></p>
<p><strong>15 — Reader Milestone の解除通知</strong></p>
<p>新しい読書マイルストーンを解除したことを知らせるポップアップです。マイルストーン名は選択中のインターフェース言語に合わせて表示されます（スクリーンショットのローカライズ名は「最初の 10 ページ」という意味です）。解除されたマイルストーン数と実績撮影ボタンも表示されます。</p>
</td>
<td width="50%"></td>
</tr>
</table>

<a id="reader-profile"></a>

## Reader — プロフィールと進捗

**Reader** セクションは、長期的な読書の記録に焦点を当てています。Reader ページからプロフィール、実績、ランクの進行ルート、読書レポート、カレンダー、週間目標、読書計画にアクセスできます。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/d256aec3-26bb-4698-8d89-08050a83ce78" alt="Reader Profile：読者プロフィール" width="340" /></p>
<p><strong>16 — Reader Profile：読者プロフィール</strong></p>
<p>現在のランク、次のマイルストーンまでの進捗、達成済みランク数、読了冊数、総読書時間をまとめて表示します。My Top 5 Read Books には代表的な書籍が表示され、Quick Stats にはページ数、活動日、最長連続読書、実績、著者、タグがまとめられます。Share Reader Profile からプロフィールを共有できます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/94589412-857d-447a-8dba-1b263e416eda" alt="Reader：ナビゲーションと進捗ダッシュボード" width="340" /></p>
<p><strong>17 — Reader：ナビゲーションと進捗ダッシュボード</strong></p>
<p>Reader セクションのメインナビゲーション画面です。上部に Rank と次のマイルストーンまでの進捗が表示され、その下に今日の読書目標、読了冊数、記録対象ページ数、最長連続読書が続きます。下部から Achievements & timeline、Milestone path、Reading summary、Reading calendar、Weekly reading goal、Reading plan、Advanced を開けます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/e7acb688-fb2e-4981-bab9-7ad21f29517a" alt="Achievements：概要" width="340" /></p>
<p><strong>18 — Achievements：概要</strong></p>
<p>Overview タブには読者ランク、読了冊数、追跡したページ数、著者、タグがまとめられています。Reading Highlights には 1 日の最多読書ページ数、最長連続読書、総読書時間、最長の書籍、代表的なタグなどの記録が表示されます。下部の操作は Share achievement card と Sync KOReader history です。上部には Achievements と Timeline タブもあり、この画像は Overview を表示しています。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/93699268-c6b7-43cd-a7ad-2bf3ac24377a" alt="Achievements：読了冊数のマイルストーン" width="340" /></p>
<p><strong>19 — Achievements：読了冊数のマイルストーン</strong></p>
<p>Achievements タブには読了冊数のマイルストーン（例：1、5、10、25、50、100、250、500 冊）が一覧表示されます。進捗バーとカウンターで現在の進み具合を確認でき、チェックマークは達成済みを示します。一覧はページ分割され、解除済み実績の合計数も表示されます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/021db863-3d3a-476a-97e2-edddd6893cfc" alt="Achievements：連続読書のマイルストーン" width="340" /></p>
<p><strong>20 — Achievements：連続読書のマイルストーン</strong></p>
<p>この実績ページは Reading streak のマイルストーンに焦点を当てています。連続 7、14、30、60、100、180、365、500 日が設定されています。進捗バーと現在の連続日数で、長期的な読書習慣を追跡できます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4aeadbb9-8710-49a4-93b8-c72761e4e502" alt="Reader Milestone Path：ランクの進行ルート" width="340" /></p>
<p><strong>21 — Reader Milestone Path：ランクの進行ルート</strong></p>
<p>読了冊数の合計、現在のランク、次のマイルストーンを表示します。次の各ランクには必要な読了冊数が設定されています。進捗バーで次の称号まであと何冊必要かを確認できます。一覧は複数ページにわたり、全体の進行ルートを閲覧できます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/61316e51-7ac6-42e5-a7b6-ba25af86ba25" alt="Reading Summary：月間統計" width="340" /></p>
<p><strong>22 — Reading Summary：月間統計</strong></p>
<p>Month タブを選ぶと、その月の読書ページ数、読書時間、活動日、読了冊数を確認できます。下の一覧は書籍ごとに分かれ、記録日、ページ数、時間、読書時間帯が表示されます。ページ送り、実績カードの書き出しボタン、Reading Calendar へのショートカットがあります。タブバーには Week 表示もありますが、提供されたスクリーンショットにはその内容は写っていません。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/f82f1865-5d40-4964-b6b4-aec918431dbf" alt="Reading Summary：年間統計" width="340" /></p>
<p><strong>23 — Reading Summary：年間統計</strong></p>
<p>Year タブは年間の合計ページ数、読書時間、活動日、読了冊数をまとめます。年間書籍リストは月間レポートと同様の形式です。矢印ボタンで集計期間を切り替え、ページ送りで一覧を閲覧できます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/1ab146e0-beae-4390-933d-58678035e972" alt="Reading Calendar：読書アクティビティカレンダー" width="340" /></p>
<p><strong>24 — Reading Calendar：読書アクティビティカレンダー</strong></p>
<p>ヒートマップカレンダーは濃淡で読書活動の少・中・多と目標達成日を表します。日付を選択すると、読書ページ数、読書時間、目標の達成状況、その日に読んだ書籍を確認できます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/77721ccd-9e45-45e4-ab07-669e7e1f4d85" alt="Reading Plans：計画と TBR リスト" width="340" /></p>
<p><strong>25 — Reading Plans：計画と TBR リスト</strong></p>
<p>この画面には Plans と To Be Read (TBR) の 2 つのタブがあります。上部の 3 つのカウンターは進行中の計画、期限超過の計画、読書リストに残っている書籍数を示します。現在開いている書籍を TBR に追加するか、ReadQuest が追跡済みの書籍を選んで読書計画を作成できます。</p>
</td>
</tr>
</table>

<a id="goals-and-challenges"></a>

## 目標とチャレンジ

ReadQuest には、目的の異なる 2 つの週間機能があります。

- **Weekly reading goal：** 1 日あたりのページ目標をもとに週間目標を計算し、進捗を追跡します。これは個人の進捗確認用であり、報酬付きのチャレンジではありません。
- **Weekly Challenge：** 独立した週間チャレンジです。ポップアップにその週の条件が表示され、**Accept** または **Skip** を選択できます。スクリーンショットの条件は、記録対象ページ 150 ページ、異なる 5 日に読書、3 冊以上の読書、少なくとも 2 日で日次目標を達成することです。ポップアップには Reader モードは読書進捗のみを追跡し、EXP、Boss、RPG アイテムは含まれないことも示されています。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/bb38b2b8-c0e4-4b57-b138-f09a8148412b" alt="Weekly Reading Goal：週間読書目標" width="340" /></p>
<p><strong>26 — Weekly Reading Goal：週間読書目標</strong></p>
<p>週間目標に対する合計ページ数、読書活動日、読了冊数、記録対象の読書時間を追跡します。週間目標は 1 日のページ目標から算出されます。これは個人の進捗管理機能であり、Weekly Challenge や報酬付きクエストではありません。</p>
</td>
<td width="50%"></td>
</tr>
</table>

### KOReader や他の UI プラグインで Weekly Challenge を使う

ReadQuest は、さまざまなインターフェース上に Weekly Challenge の招待を表示できます。ReadQuest 独自の画面ではなく、別の UI プラグインを使い続けたい場合は、**Reader → Advanced** を開いて **ReadQuest UX** スイッチをオフにしてください。これにより ReadQuest UX の画面が無効になり、ReadQuest は **Weekly Challenge 機能のみを残すモード**に切り替わります。チャレンジのポップアップは引き続き動作するため、**BookShelf、ZenOS、SimpleUI** など、任意の UI/プラグインをメイン画面として利用できます。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/43344d31-c42b-408e-af89-855dd07a7c74" alt="Weekly Challenge：Book Collection の招待" width="340" /></p>
<p><strong>27 — Weekly Challenge：Book Collection の招待</strong></p>
<p>新しい週間チャレンジを紹介し、開催期間と 4 つの条件を示すポップアップです。スクリーンショットの条件は、記録対象ページ 150 ページ、異なる 5 日に読書、3 冊以上を読む、少なくとも 2 日で日次ページ目標を達成することです。参加するには Accept challenge、スキップするには Skip this week を選びます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/83886d2d-61fe-4fe2-a433-5acb864d00e6" alt="Weekly Challenge：KOReader ファイルブラウザー" width="340" /></p>
<p><strong>28 — Weekly Challenge：KOReader ファイルブラウザー</strong></p>
<p>KOReader の標準ファイルブラウザーを使用しているときにも、同じ週間チャレンジのポップアップが表示されます。Book Collection に戻らず、この画面からチャレンジを承認またはスキップできます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a5ad59e3-34f1-476d-a6e8-980e4e7898ad" alt="BookShelf インターフェース上の Weekly Challenge" width="340" /></p>
<p><strong>29 — BookShelf インターフェース上の Weekly Challenge</strong></p>
<p>BookShelf インターフェースプラグインの使用中に Weekly Challenge が表示される例です。ReadQuest UX を無効にしても ReadQuest が BookShelf を置き換える必要はありません。チャレンジポップアップは現在のインターフェース上に表示され、Accept または Skip を選べます。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/ff392064-07f4-437a-882c-4ec9f2a0419d" alt="ZenOS インターフェース上の Weekly Challenge" width="340" /></p>
<p><strong>30 — ZenOS インターフェース上の Weekly Challenge</strong></p>
<p>ZenOS との連携例です。ReadQuest UX に切り替えなくても、Weekly Challenge は ZenOS のホーム画面に表示されます。ポップアップからそのままチャレンジを承認またはスキップできます。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/1b2f56b1-0cc6-4af3-b7a1-6419798fca91" alt="SimpleUI の Currently Reading に表示される Weekly Challenge" width="340" /></p>
<p><strong>31 — SimpleUI の Currently Reading に表示される Weekly Challenge</strong></p>
<p>SimpleUI の Currently Reading 領域に Weekly Challenge が表示される例です。同じチャレンジで条件も同じです。ReadQuest は現在使用中のインターフェース上に招待を表示します。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/beab8721-3f85-4f85-8163-5df08a066b3b" alt="Advanced Settings：ReadQuest UX をオフにして別の UI を使用" width="340" /></p>
<p><strong>32 — Advanced Settings：ReadQuest UX をオフにして別の UI を使用</strong></p>
<p>ReadQuest UX スイッチをオフにすると、ReadQuest 独自のインターフェースが無効になります。この状態では ReadQuest に **Weekly Challenge 機能のみが残ります**。チャレンジのポップアップは BookShelf、ZenOS、SimpleUI、または選択した別のインターフェースプラグイン上に引き続き表示されます。UX をオフにすると、ReadQuest 専用の Quick controls と Home & Navigation の設定は表示されなくなります。</p>
</td>
</tr>
</table>

<a id="settings-and-backups"></a>

## 設定とバックアップ

**Reader → Advanced** または Settings ボタンから設定画面を開きます。v3.5.66 で確認できる項目は次のとおりです。

- **Language：** インターフェースの言語を選択します。
- **ReadQuest UX：** ReadQuest 独自のインターフェースを有効/無効にします。オフにすると ReadQuest UX の画面が無効になり、ReadQuest には **Weekly Challenge** のみが残るため、BookShelf、ZenOS、SimpleUI などの UI プラグインを併用できます。オンにすると、ReadQuest の画面を設定する `Quick controls` と `Home & Navigation` が表示されます。
- **Show reading progress on status bar：** ステータスバーに読書進捗を表示します。
- **Notify when turning a page：** ページ送り通知を有効/無効にします。
- **End-of-session summary：** セッション終了時のまとめポップアップを有効/無効にします。
- **Hide book titles and authors：** 対応する場所で書名と著者名を非表示にします。
- **Notification display duration：** 通知の表示時間を調整します。
- **Minimum time per page：** 1 ページを読書実績として記録するための最短時間を設定します。
- **Daily reading goal：** 1 日の読書ページ目標を設定します。
- **Backup：** バックアップ画面を開きます。**Data from KOReader** と **Reset** は別の操作です。実行前に内容を確認してください。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/3ebf1545-ddf4-4628-952c-ee72868d00d9" alt="Advanced Settings：ReadQuest UX をオン" width="340" /></p>
<p><strong>33 — Advanced Settings：ReadQuest UX をオン</strong></p>
<p>Advanced Settings ページには言語セレクターと ReadQuest UX スイッチがあります。UX をオンにすると Quick controls と Home & Navigation の 2 つの追加設定が表示されます。そのほか、ステータスバーの進捗、ページめくり通知、セッション終了時のまとめ、書名/著者の非表示、通知の表示時間、ページごとの最短時間、1 日の読書目標を設定できます。下部のボタンは Update、Backup、Data from KOReader、Reset です。スクリーンショットのバージョンは 3.5.66 です。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4ec40bf0-38a7-47ab-b77c-9ff51493e743" alt="Backup &amp; Restore：オフラインバックアップ" width="340" /></p>
<p><strong>34 — Backup & Restore：オフラインバックアップ</strong></p>
<p>Create Backup Now を使って進捗、設定、読書カレンダー、セッション履歴をローカルにバックアップします。スクリーンショットに表示されている保存先は `./settings/readquest_backups` です。`.rqbackup` ファイルを別のパソコン/端末にコピーし、復元時に同じフォルダーへ戻せます。ReadQuest は最新 20 件のバックアップを保持します。</p>
</td>
</tr>
</table>

### バックアップと復元

1. **Advanced → Backup** を開きます。
2. **Create Backup Now** を選択してバックアップを作成します。
3. `./settings/readquest_backups` にある `.rqbackup` ファイルをパソコンや別の端末にコピーし、安全な場所に保管します。
4. 復元するときは、バックアップファイルを同じフォルダーに戻し、Backup & Restore 画面の復元機能を使用します。

ReadQuest はこのフォルダーに最新 20 件のバックアップを保持します。プラグインの更新、端末の移行、Reset の実行前にバックアップすることをおすすめします。

## 注意事項

- 統計値は、端末に保存されている ReadQuest/KOReader の読書履歴に依存します。旧バージョンや古いデータソースでは、一部の統計項目が記録されていない場合があります。
- BookShelf、ZenOS、SimpleUI などの UI プラグインを使い、Weekly Challenge のみを残したい場合は、Advanced Settings で `ReadQuest UX` をオフにしてください。
- Quick Controls のスクリーンショットは KOReader/端末のシステムコントロールパネルであり、ReadQuest 独自の管理画面ではありません。
- 不具合を報告する際は、[GitHub Issues](https://github.com/mrHizen/readquest.koplugin/issues) に KOReader のバージョン、ReadQuest のバージョン、端末モデル、関連ログを添えてください。

---

<a id="highlights"></a>

## 主な機能

- **Book Collection ホーム：** 表紙、Grid/List 表示、検索、並べ替え、フィルター、書籍詳細を使って KOReader のライブラリを閲覧できます。
- **Reader Passport：** 読者ランク、読書マイルストーン、実績、読了書籍のタイムライン、共有可能なプロフィールカード。
- **読書履歴と分析：** ページ数と時間、セッション履歴、活動日、読書カレンダー、読書ペース、週/月/年のまとめ。
- **読書計画と TBR：** 読みたい本のリストを管理し、書籍ごとに期限を設定して達成に必要な進捗を追跡します。
- **週間読書チャレンジ：** ページ数、読書した日数、書籍数、日次目標に基づく読者向けの目標。
- **KOReader Statistics の取り込み：** KOReader Statistics データベースの既存の読書履歴を読み込みます。データベースへの書き込みは行いません。
- **カスタマイズ可能な操作：** Quick Controls、ナビゲーションショートカット、ステータスバーの進捗、通知、読書設定。
- **ローカルバックアップと更新機能：** ReadQuest のバックアップを作成/復元し、GitHub リポジトリのリリースを確認できます。

<a id="migration"></a>

## 従来の v3.4.0 からの変更点

従来の v3.4.0 は、読書を RPG ゲームとして構成していました。EXP、レベル、日次目標ボーナスと連続読書ボーナス、書籍 Boss 戦、戦利品、インベントリ/トロフィー、RPG 実績が中心でした。ReadQuest 3.5.xx は、実際の読書履歴とライブラリ管理を中心とする方向へ変更されました。ホーム画面は Book Collection となり、Reader ランクは読了冊数に応じて進みます。報酬要素は Reader の実績、マイルストーン、週間読書チャレンジ、読書まとめに置き換わり、TBR、カスタムコレクション、タグ、シリーズ、読書計画で書籍を整理できます。

| 項目 | 従来の v3.4.0 | ReadQuest 3.5.xx |
|---|---|---|
| 主な目的 | 読書に RPG の成長要素を追加 | 実際の読書履歴とライブラリ管理 |
| 進行システム | EXP、レベル、連続読書ボーナス、Boss 報酬 | 読了冊数に応じた Reader ランクとページのマイルストーン |
| 書籍との関わり方 | 書籍を Boss 戦として扱う | 閲覧、検索、絞り込み、メタデータ編集、整理、追跡 |
| 報酬 | Boss 勝利、ランダム戦利品、インベントリ、トロフィー | Reader 実績、マイルストーン、週間チャレンジ、まとめ |
| 読書の整理 | ゲーム進行と実績が中心 | TBR、カスタムコレクション、タグ、シリーズ、読書計画 |
| 統計 | RPG 形式のまとめとセッション EXP | ページ数、時間、セッション、活動日、読書ペース、期間別の傾向 |

**3.5.xx は Reader 専用リリースです。** EXP、Boss 戦、戦利品、インベントリ、旧 Gamer/RPG の進行システムは、現在の Reader Passport には含まれません。新しい Reader ランクは累積 EXP ではなく、読了冊数に基づきます。週間チャレンジは読書目標であり、RPG の報酬システムではありません。

### 重要：アップグレード時の注意

旧 Gamer/RPG 版から 3.5.xx にアップグレードすると、互換性のある読書データが移行され、旧 Gamer/RPG の進行フィールドは **ReadQuest 自身の保存領域から**削除されます。新しい Reader データモデルと互換性がある場合、読書合計と履歴、セッション、読書計画、TBR データ、Book Collection のメタデータは保持されます。

**旧版の EXP、Boss、戦利品、インベントリ、RPG 実績の進行状況は Reader Passport の進捗には引き継がれません。** 旧インストールの状態を残したい場合は、アップグレード前に ReadQuest データをバックアップしてください。この移行処理は KOReader の Statistics データベース、書籍ごとの DocSettings、元の書籍ファイルを変更しません。

<a id="features"></a>

## 機能の詳細

### 1. Book Collection
Book Collection は ReadQuest のホーム画面で、KOReader で利用できる書籍を中心にライブラリを表示します。
- 書影を Grid または List レイアウトで閲覧できます。
- 書籍情報で検索し、利用可能な項目で並べ替えられます。
- 読書状態、お気に入り、TBR、再読状態、著者、ジャンル/タグ、シリーズ、カスタムコレクションで絞り込めます。
- 書籍の詳細を開き、利用可能なメタデータと読書進捗を確認できます。
- 元の書籍ファイル名を変更せずに、タイトル、著者、タグ、ジャンル、シリーズなど ReadQuest のメタデータを編集できます。
- お気に入り、TBR、再読対象としてマークする、非表示にする、1 つ以上のカスタムコレクションに追加する操作ができます。
- カスタムコレクションを作成、名前変更、削除できます。コレクションは整理用のラベルであり、書籍を移動/削除しません。
- ライブラリの変更を検出し、Book Collection のインデックスを更新します。

**コレクションを削除しても書籍は削除されません。** ReadQuest のコレクションと所属情報だけが削除されます。実際の書籍ファイルの削除は、書籍管理画面で別途明示的に行う操作です。旧版で生成されたスリープカード画像は Book Collection の表示対象から除外されますが、画像ファイルやユーザーファイル自体は削除されません。

### 2. Reader Passport
Reader Passport は RPG のキャラクターシートではなく、個人の読書記録として読書活動を整理します。Reader ランクは読了した書籍数に応じて進みます。ページのマイルストーンと読書実績は、読書の成果を記録します。読了書籍のタイムラインには ReadQuest が記録した書籍と完了日が表示され、対応するローカル書籍を特定できる場合は表紙も表示されます。概要では読了冊数、ページ数、時間、活動日などを確認でき、Reader Passport カードを画像として書き出して共有できます。

**ReadQuest 3.5.xx にはカスタムスリープ画面機能はなく、端末がスリープするときにプロフィール画像を自動生成することもありません。** 旧版のカスタムスリープ画面連携は廃止されています。アップグレード時の移行処理は、ユーザーが後から別の値に変更していない場合に限り、以前の KOReader 設定の復元を試みます。

### 3. 読書履歴と分析
ReadQuest は読書セッションを記録し、期間ごとの読書活動を集計します。利用可能な履歴に応じて、読書ページ数と時間、セッション履歴、活動日、日次目標の達成状況、連続読書日数、平均読書ペース、読書カレンダー、週/月/年のまとめ、書籍ごとのページ数と時間、期間比較や推移を確認できます。トレンドグラフは記録された読書活動を示すもので、読者の主観的な関心や満足度を測定するものではありません。

### 4. KOReader Statistics の履歴
ReadQuest は KOReader のローカル `statistics.sqlite3` データベースにある既存情報を利用して Reader Passport の履歴を構築できます。取り込み処理はデータベースを読み取るだけで、書き込みや変更は行いません。利用可能な履歴は、可能な範囲で ReadQuest のローカル書籍情報と照合されます。非対応または対象外の形式は読了冊数に含まれない場合があります。確実に照合できない書籍について、推測で一致させることはありません。

### 5. 読書計画と TBR
書籍を To Be Read (TBR) リストに追加し、書籍ごとに読書計画と目標完了日を設定できます。現在のページと計画の進捗を追跡し、十分な情報があれば期限に間に合わせるために必要な 1 日あたりのページ数を推定します。読書の優先順位が変わった場合は、計画を完了またはキャンセルできます。TBR と読書計画は ReadQuest のメタデータであり、実際の書籍ファイルを移動、名前変更、コピーするものではありません。

### 6. 週間読書チャレンジ
Reader 向けの週間チャレンジは、ReadQuest が記録した読書アクティビティを利用します。週内に指定ページ数を読む、指定日数に読書する、複数の書籍を読む、複数の日に日次目標を達成する、といった目標が含まれます。Reader 専用のチャレンジシステムには Boss 戦、戦利品、EXP 報酬はありません。

### 7. ReadQuest UX とカスタマイズ
電子ペーパーで読みやすいモノクロ UI、KOReader との連携、対応する端末操作の Quick Controls、ナビゲーションショートカット、任意のステータス領域への読書進捗表示、ページ送り通知、セッション終了時のまとめ、1 日のページ目標、ページを読書実績に含めるための時間しきい値を備えています。対応言語は英語、ベトナム語、フランス語、日本語、中国語、韓国語です。ハードウェア関連の Quick Controls（フロントライトや暖色ライトなど）の利用可否は、端末と KOReader のビルドによって異なります。

### 8. バックアップとアップデート
プラグイン内でローカルバックアップを作成し、以前のバックアップを復元できます。復元前にバックアップを検証し、現在の状態の安全用バックアップを先に作成します。内蔵アップデーターで GitHub リリースを確認するか、手動でインストールできます。アップデートの確認/ダウンロードにはネットワーク接続が必要です。通常の読書記録とプラグインの状態は KOReader のデータ/設定領域にローカル保存されます。

<a id="installation"></a>

## インストール

## インストール

1. `ReadQuest-3.5.xx.zip` リリースパッケージをダウンロードして解凍します。
2. `readquest.koplugin` フォルダー全体を KOReader の `plugins` ディレクトリにコピーします。フォルダー構成は次のようになります。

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

3. KOReader を再起動します。
4. KOReader のプラグイン/ツールメニューから ReadQuest を開きます。起動時に自動で開くように設定することもできます。

`plugins` ディレクトリの場所は KOReader のインストール方法と端末によって異なります。プラグインフォルダーを別の `readquest.koplugin` フォルダーの中に二重に配置しないでください。

## 以前のバージョンからの更新

1. プラグインのバックアップ機能で ReadQuest データをバックアップするか、KOReader の設定/データディレクトリをコピーします。
2. KOReader を終了します。
3. 古い `readquest.koplugin` ディレクトリを新しいリリースのものに置き換えます。KOReader の設定/データディレクトリは削除しないでください。
4. KOReader を起動し、移行が完了するまで待ちます。

旧 Gamer/RPG 版から更新する場合、旧 RPG の進行データは ReadQuest の保存領域から削除されますが、互換性のある読書記録とライブラリメタデータは保持されます。

<a id="data-storage-and-privacy"></a>


## データ保存とプライバシー

- ReadQuest の設定、読書記録、読書計画、TBR、Book Collection のメタデータ、バックアップは KOReader のデータ/設定領域にローカル保存されます。
- Book Collection はローカルの書籍ファイルをインデックスし、必要に応じてメタデータ/表紙を読み取ります。整理のために書籍を移動またはコピーすることはありません。
- KOReader Statistics の履歴はローカルの `statistics.sqlite3` から読み取ります。ReadQuest はこのデータベースに書き込みません。
- カスタムコレクションを削除しても、コレクションと所属情報だけが削除され、元の書籍は削除されません。
- 内蔵アップデーターは、更新確認またはダウンロード時に GitHub に接続します。
- 読書機能に ReadQuest アカウントや ReadQuest がホストするクラウドサービスは必要ありません。

<a id="troubleshooting"></a>

## トラブルシューティング

- **KOReader に ReadQuest が表示されない：** フォルダー名が `readquest.koplugin` であり、KOReader の `plugins` 直下にあり、`_meta.lua` と Lua ソースファイルが含まれていることを確認してから KOReader を再起動してください。
- **Book Collection に書籍が表示されない：** KOReader でそのファイルを開けること、現在のライブラリインデックス対象の場所にあることを確認し、Book Collection の更新を実行してください。
- **過去の統計が不完全：** KOReader が Statistics データベースに読書セッションを記録しているか確認してください。保存されていない履歴や確実に照合できない履歴は ReadQuest で再構築できません。
- **表紙またはメタデータが表示されない：** 一部の形式ではすべてのメタデータを取得できません。画面に編集機能がある場合は、ReadQuest 独自の書籍メタデータを編集できます。
- **アップデートに失敗する：** リリースを手動でインストールし、プラグインフォルダーが古いフォルダー内に入れ子にならず、完全に置き換えられていることを確認してください。

問題を報告する場合は、KOReader のバージョン、端末/ファームウェア、ReadQuest のバージョン、再現手順、関連する KOReader ログを添えてください。公開したくない書名やファイルパスが含まれている場合は、共有前にログから削除してください。

## プロジェクトファイルと謝辞

- [`LICENSE`](LICENSE) — プロジェクトライセンス。
- [`icon_pack_LICENSES.txt`](icon_pack_LICENSES.txt) — 同梱アイコン素材のライセンス表記。

ReadQuest は [KOReader](https://koreader.rocks/) 向けに開発されています。KOReader プロジェクトとオープンソースの貢献者に感謝します。

**ReadQuest 3.5.xx — ライブラリ、読書履歴、そして次に読む一冊に寄り添う読書パートナー。**

<a id="archived-edition-readquest-v340--rpg-game-rank"></a>

## v3.4.0 RPG 旧版ドキュメント（アーカイブ）

<p>v3.4.0 の RPG 機能説明は旧版の参考資料として英語版 README に保存されています。現在の 3.5.xx Reader 版の機能を示すものではありません。<a href="README.md#archived-edition-readquest-v340--rpg-game-rank">英語のアーカイブ文書を見る</a>。</p>

---

**ReadQuest for KOReader** · [GitHub Repository](https://github.com/mrHizen/readquest.koplugin) · Screenshots: **3.5.66**
