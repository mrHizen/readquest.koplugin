<p align="center">
<a href="README.md">🇬🇧 ENGLISH</a> &nbsp;|&nbsp; <a href="README.vi.md">🇻🇳 TIẾNG VIỆT</a> &nbsp;|&nbsp; <a href="README.zh-CN.md"><strong>🇨🇳 简体中文</strong></a> &nbsp;|&nbsp; <a href="README.ko.md">🇰🇷 한국어</a> &nbsp;|&nbsp; <a href="README.ja.md">🇯🇵 日本語</a>
</p>

# ReadQuest UX — KOReader 书库管理、阅读追踪与 Reader Passport

ReadQuest 3.5.xx 对经典版 ReadQuest 进行了重大重新设计。新版本不再以原有 RPG 游戏循环为核心，而是将真实书库与阅读历史放在首位：浏览和整理书籍、记录阅读会话、建立 To Be Read (TBR) 待读清单、制定阅读计划、参加每周阅读挑战，并回顾长期阅读进度。

<p align="center">
  <img width="1200" height="896" alt="ReadQuest UX" src="https://github.com/user-attachments/assets/7e63a154-6b7c-43a7-a5bb-5c3f45202525" />
</p>

[![Support via PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://www.paypal.com/paypalme/sinhsoi)
[![Latest Release](https://img.shields.io/github/v/release/mrHizen/readquest.koplugin?display_name=tag)](https://github.com/mrHizen/readquest.koplugin/releases)


> **平台：** KOReader  
> **界面：** ReadQuest UX，并可配置与 KOReader 的集成  
> **许可证：** GNU GPL v3.0 — 请参阅 [`LICENSE`](LICENSE)

**Repository:** https://github.com/mrHizen/readquest.koplugin

---

## 目录

- [功能亮点](#highlights)
- [v3.5.66 截图与使用指南](#screenshots-and-user-guide--v3566)
- [快速开始](#getting-started)
- [Book Collection 书库管理](#book-collection)
- [阅读与通知](#reading-and-notifications)
- [Reader 个人资料与进度](#reader-profile)
- [目标与挑战](#goals-and-challenges)
- [设置与备份](#settings-and-backups)
- [功能详情](#features)
- [安装与升级](#installation)
- [数据与隐私](#data-storage-and-privacy)
- [故障排除](#troubleshooting)
- [v3.4.0 RPG 历史文档](README.md#archived-edition-readquest-v340--rpg-game-rank)

---

<a id="screenshots-and-user-guide--v3566"></a>
## v3.6.5 新变化（对比 v3.5.73）

ReadQuest **v3.6.5** 进一步打磨了 ReadQuest UX 体验：新增 Coverflow 书库视图，增强了“快捷控制”、“主页与导航”以及统计文件格式的自定义能力，在“读者档案”中加入 30 天阅读热情仪表盘，并提供更清晰的“每周阅读目标”面板。

| 项目 | v3.5.73 | v3.6.5 |
|---|---|---|
| **书库视图模式** | 网格视图（Grid）与列表视图（List） | 新增 **Coverflow / 轮播视图**，附带底部缩略图条与快捷打开按钮 |
| **顶部状态栏** | 基础标题栏 | 显示实时时间、日期、电量、**快捷控制**入口以及可点击的**等级徽章** |
| **书库侧边栏** | 标签、作者、系列、状态、书单 | 新增 **Home folder...** 入口，可直接按主目录浏览 |
| **读者档案** | 等级、Top 5 书籍、快捷统计 | 新增 **近 30 天阅读热情** 仪表盘（0–100 分刻度） |
| **书籍详情** | 书籍信息与基础操作 | 新增直接切换 **KOReader 阅读状态**（*正在阅读、暂缓、已读完、重置*），并保留*喜欢、想读、重读、书单、隐藏、删除文件* |
| **每周阅读目标** | 简单的每周页数统计 | 扩展为 4 张周目标卡片（*坚持页数、稳步学者、书库探索者、每日自律*） |
| **统计数据源** | 固定/自动过滤格式 | 支持在 **55 种 KOReader 支持的文件格式**中精细勾选（*电子书*；*PDF、固定版式与漫画*等） |
| **快捷控制与导航** | 固定系统开关与基础快捷项 | 快捷控制支持 **+ 插件**，主页与导航支持 **+ 添加 KOReader 插件快捷方式**，并可改名/换图标/切换标签显示 |

---

## 截图与使用指南 — v3.6.5

> **截图说明：** 以下界面截图均在 KOReader 上的 ReadQuest **v3.6.5** 中截取。后续版本可能会调整布局或菜单名称。

### 书库、读者档案与书籍详情

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143005" src="https://github.com/user-attachments/assets/5d9a5ab9-3c4e-42a1-a304-d330b9794f54" /></p>
  <p><strong>01 — Coverflow 视图、侧边栏与当前选中书籍面板</strong></p>
  <p>除网格与列表视图外，<strong>书库</strong>新增了 <strong>Coverflow / 轮播</strong> 模式。顶部栏显示时间、日期、电量、<strong>快捷控制</strong>按钮及可点击的<strong>等级徽章</strong>（<code>LV 2 · Apprentice reader</code>）。左侧边栏新增 <strong>Home folder</strong>，左下角面板显示当前选中书籍及<strong>打开、喜欢、TBR、编辑、隐藏</strong>操作。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143011" src="https://github.com/user-attachments/assets/18d5d33b-6e3b-4578-8505-3735def0d4ea" /></p>
  <p><strong>02 — 全宽 Coverflow 视图</strong></p>
  <p>收起侧边栏即可将 Coverflow 展示区扩展至全屏宽度。可通过左右箭头或底部缩略图条浏览封面、查看阅读进度标签与序号（<code>1/111</code>），并使用 <strong>OPEN</strong> 按钮直接打开书籍。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143020" src="https://github.com/user-attachments/assets/4c4507ff-a1a2-43fb-98bf-4da2d0d16eee" /></p>
  <p><strong>03 — 读者档案与阅读热情仪表盘</strong></p>
  <p>打开<strong>读者档案</strong>查看当前段位与升级进度（<code>Rank 2 · Apprentice reader</code>，<code>9 / 15 books</code>）、已过等级、已完成书籍、阅读时长、<strong>我读过的前 5 本书</strong>与<strong>快捷统计</strong>。v3.6.5 新增 <strong>近 30 天阅读热情</strong> 仪表盘（<code>0–100</code>）和<strong>分享读者档案</strong>按钮。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143044" src="https://github.com/user-attachments/assets/d9e1b948-2c7d-4c56-9df4-b4d28c70be7d" /></p>
  <p><strong>04 — Coverflow 模式下的 Home folder 筛选</strong></p>
  <p>在左侧边栏选择 <strong>Home folder...</strong> 可将书库范围限定在已配置的主目录内，同时保留搜索、排序、视图切换及左下角操作栏。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143049" src="https://github.com/user-attachments/assets/05bc9eec-32b0-4132-879f-66770ffb16dd" /></p>
  <p><strong>05 — 书籍详情与 KOReader 阅读状态</strong></p>
  <p><strong>书籍详情</strong>页面展示封面、书名、作者、阅读信息（页数、已读百分比、时长、开始/完成/最后阅读日期、文件大小）及简介。底部按钮支持设置 <strong>KOReader 阅读状态</strong>（<em>正在阅读、暂缓、已读完、重置</em>）或管理<strong>喜欢、TBR、重读、书单、隐藏</strong>与<strong>删除文件</strong>。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143100" src="https://github.com/user-attachments/assets/1a9978bc-d537-4151-ab08-f4e304beee4c" /></p>
  <p><strong>06 — 自定义快捷控制</strong></p>
  <p>配置阅读面板按钮，通过 <strong>+ Plugin</strong> 添加当前启用 KOReader 插件的一级功能，切换<strong>显示快捷控制标签</strong>以获得更大图标，开关<strong>亮度滑块</strong>或<strong>暖光滑块</strong>，并调整顺序、编辑或移除快捷项。</p>
</td>
</tr>
</table>

### 导航、每周阅读目标、统计数据源与阅读侧抽屉

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143107" src="https://github.com/user-attachments/assets/7bc649f8-9f90-4ca7-a315-5730776656be" /></p>
  <p><strong>07 — 主页与导航快捷方式</strong></p>
  <p>可切换<strong>启动时打开 ReadQuest</strong>与<strong>显示导航标签</strong>，并通过 <strong>+ 添加 KOReader 插件快捷方式</strong>将外部插件（如 <em>News</em> 或 <em>Z-library</em>）固定到底部导航栏，支持自定义图标、标签与移除。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143122" src="https://github.com/user-attachments/assets/12ab5fac-91fe-456c-b5b7-3e2c4ec69c6c" /></p>
  <p><strong>08 — 每周阅读目标与周目标卡片</strong></p>
  <p>切换周次查看<strong>本周页数</strong>、<strong>阅读天数</strong>与<strong>记录时长</strong>，并查看四张<strong>每周阅读目标</strong>卡片：<em>Pages of Perseverance</em>、<em>Steady Scholar</em>、<em>Library Explorer</em> 与 <em>Daily Discipline</em>。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143131" src="https://github.com/user-attachments/assets/4d4c674a-6c6d-4d0e-aa23-8ecad4c2c723" /></p>
  <p><strong>09 — 统计数据源：电子书格式</strong></p>
  <p>选择哪些文件类型计入读者等级、奖励与阅读时间线，或一键选择<strong>所有 KOReader 支持的格式</strong>（图示为 <code>36 of 55 formats selected</code>）。第 1/7 页包含电子书格式：<code>.AZW</code>、<code>.EPUB</code>、<code>.EPUB3</code>、<code>.FB2</code>、<code>.MOBI</code>、<code>.PDB</code>、<code>.PRC</code>。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143133" src="https://github.com/user-attachments/assets/10738620-bd8e-4237-bb60-2686674f1bda" /></p>
  <p><strong>10 — 统计数据源：PDF、固定版式与漫画</strong></p>
  <p>第 2/7 页涵盖 <strong>PDF、固定版式与漫画</strong> 格式（如 <code>.CBR</code>、<code>.CBT</code>、<code>.CBZ</code>、<code>.DJV</code>、<code>.DJVU</code>、<code>.PDF</code>、<code>.XPS</code>），方便将漫画或固定版式文档纳入或排除出阅读统计。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_Reader_Drawer_Binh pháp Tôn Tử và hơn 200 trận đánh nổi tiếng trong lịch sử Trung Quốc - Ngô Như Tung EPUB_p276_2026-12-02_143216" src="https://github.com/user-attachments/assets/babca7ef-ab82-445d-80da-c9b9811a1568" /></p>
  <p><strong>11 — 阅读时 ReadQuest 控制抽屉</strong></p>
  <p>在 KOReader 阅读界面中呼出控制抽屉，可查看封面、书名、作者、当前页/总页数与进度条，跳转指定页码或快速触发已配置的快捷控制。</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143233" src="https://github.com/user-attachments/assets/b9be1ccd-bd14-4c20-b343-50ea5a1b2521" /></p>
  <p><strong>12 — 阅读会话控制界面（v3.6.5）</strong></p>
  <p>KOReader 阅读过程中的补充截图（<code>143233</code>），展示阅读时的快捷操作界面。</p>
</td>
</tr>
</table>
## v3.5.66 截图与使用指南

ReadQuest 直接在 KOReader 中提供书库管理与阅读追踪工作区。除了浏览、整理书籍和建立阅读清单外，插件还提供读者资料、按完成书籍数量晋级的等级、成就、活动日历、阅读报告、阅读目标和每周挑战。

> **截图说明：** 以下界面截图来自 KOReader 上的 ReadQuest **v3.5.66**。后续版本的布局或菜单名称可能会有所变化。

<a id="getting-started"></a>

## 快速开始

1. 将插件安装到 `koreader/plugins/` 目录，然后重新启动 KOReader。
2. 打开 **Tools → ReadQuest**。根据 KOReader 的界面布局，该选项可能位于文件浏览器或阅读器的 Tools 菜单中。
3. ReadQuest 默认打开 **Book Collection**。使用底部导航栏选择 **Reader** 查看阅读进度，或选择 **Settings** 配置插件。
4. 选择一本书即可打开或查看详情，也可以将其标记为 Like/TBR/Again，或添加到 Collection。

<a id="book-collection"></a>

## Book Collection — 书库管理

Book Collection 用于浏览和整理书库中的书籍。你可以搜索、排序、切换 Grid 和 List 布局，并按阅读状态、作者、系列、标签/类型及收藏集进行筛选。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/546d1985-b95e-4263-ab09-4d9f25e1a5a2" alt="Book Collection：主书库" width="340" /></p>
<p><strong>01 — Book Collection：主书库</strong></p>
<p>主书库浏览页面。顶部提供 All、Like、TBR、Again 和 Series 快速筛选；工具栏包含搜索、排序和视图切换。左侧栏按类型/标签、作者、系列、阅读状态和收藏集整理书籍。选中一本书后，Selected book 面板会显示封面、作者、阅读百分比、页数、阅读时长，以及 Open、Like、TBR、Edit 和 Hide 操作。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/b7149a3e-85bb-4821-8641-43086ff467ab" alt="扩展 Grid 视图" width="340" /></p>
<p><strong>02 — 扩展 Grid 视图</strong></p>
<p>收起左侧栏，为书籍封面腾出更多空间。每行可以显示更多封面，封面上的百分比标签可快速查看阅读进度。使用工具栏上的视图切换按钮将书库显示为网格。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/108a960d-e844-49f4-8556-2195ba8596b3" alt="List 视图：逐行查看进度" width="340" /></p>
<p><strong>03 — List 视图：逐行查看进度</strong></p>
<p>切换到 List 视图，以书名、作者和进度条为重点，而不是大幅封面。每行都有 Open 按钮，阅读百分比显示在进度条旁边，便于一次检查多本书。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a2c55b92-c040-4ce6-b0c4-580a0f0c61d0" alt="带侧栏筛选的 List 视图" width="340" /></p>
<p><strong>04 — 带侧栏筛选的 List 视图</strong></p>
<p>将紧凑列表与分类侧栏结合使用。选择某一行书籍后，左下方面板会显示该书详情；可直接在此打开书籍、标记 Like/TBR、编辑或隐藏。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/546a281a-d7a4-4254-a6c4-c716469838fd" alt="快速筛选：Again（重读）" width="340" /></p>
<p><strong>05 — 快速筛选：Again（重读）</strong></p>
<p>Again 标签页汇总标记为重读的书籍。截图中的书籍进度均为 100%。选择一本书可查看统计信息，想再次阅读时点击 Open。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a24ba21b-4d3d-47a2-9384-f34f6cdf106e" alt="Reading Status 阅读状态筛选" width="340" /></p>
<p><strong>06 — Reading Status 阅读状态筛选</strong></p>
<p>状态弹窗可按 All statuses、Currently Reading、Planned、Finished、Unread、To Be Read、Reading Again 或 Hidden 筛选书库。选择状态即可按阅读情况缩小范围，无需手动查找。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/37042c33-97ff-4277-b2fa-9792f067648d" alt="Tags &amp; genres：最多固定 4 项" width="340" /></p>
<p><strong>07 — Tags & genres：最多固定 4 项</strong></p>
<p>标签/类型列表支持分页。点击项目旁的书签图标即可固定或取消固定。弹窗说明最多可固定 4 个常用标签，以便快速访问。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/eb371e45-85ab-427c-812f-4c67aeef06e1" alt="My Collections：空收藏集页面" width="340" /></p>
<p><strong>08 — My Collections：空收藏集页面</strong></p>
<p>My Collections 显示用户自行创建的收藏集。截图展示了一个尚无书籍的收藏集；ReadQuest 会显示空状态提示，并提供 + Add books 按钮以开始添加书籍。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/17aeeea5-937d-4adc-97c5-59c4119cda4d" alt="向 Collection 添加多本书" width="340" /></p>
<p><strong>09 — 向 Collection 添加多本书</strong></p>
<p>此页面用于为指定收藏集选择书籍。点击列表行或复选框可多选/取消选择。页面支持分页，Done (n) 会显示确认前已选中的书籍数量。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/cc3eed33-c31a-4995-b352-a183dea75608" alt="Book Details：书籍详情" width="340" /></p>
<p><strong>10 — Book Details：书籍详情</strong></p>
<p>详情页显示封面、书名/作者、总页数、阅读百分比、阅读时长、开始日期、完成日期、最近阅读日期、文件大小和简介。底部操作包括 Open / Resume、Like、TBR、Read again、Collections、Hide 和 Delete file。请注意 Hide 与 Delete file 不同；删除文件可能会将书籍从设备存储中移除。</p>
</td>
</tr>
</table>

### 常用操作

- **查找书籍：** 在 `Search books...` 中输入书名；使用排序按钮更改显示顺序。
- **切换布局：** 选择 Grid 浏览封面，或选择 List 查看书名、作者和阅读进度条。
- **按状态筛选：** 打开 `Reading Status`，选择要查看的阅读状态。
- **固定标签/类型：** 打开 `Tags & genres`，点击目标项目旁的书签图标。最多可固定四个项目。
- **创建 Collection：** 打开 `My Collections`，新建或选择一个收藏集，点击 `Add books`，选择书籍后点击 `Done`。
- **查看书籍信息：** 选择书籍并打开 `Book Details`。`Hide` 与 `Delete file` 是不同操作。只有确实要从设备中删除书籍文件时才使用 `Delete file`。

<a id="reading-and-notifications"></a>

## 阅读与通知

在 KOReader 中打开书籍时，ReadQuest 可以显示阅读器内控制面板、记录阅读活动、显示翻页通知，并提供阅读会话总结。成就弹窗可使用 Screenshot 按钮截取保存。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/ed57817d-c8eb-4694-b59d-52949590a9ba" alt="ReadQuest Reader Drawer" width="340" /></p>
<p><strong>11 — ReadQuest Reader Drawer</strong></p>
<p>阅读时显示的控制面板。顶部区域显示封面、书名、作者、当前页/总页数和阅读进度条。Jump to page 可跳转到指定位置。图标行提供阅读器快捷操作，下方还有 Quick Controls 和亮度滑块。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/8877b7da-993a-40d7-8538-983d83391963" alt="KOReader/设备 Quick Controls" width="340" /></p>
<p><strong>12 — KOReader/设备 Quick Controls</strong></p>
<p>这是设备/KOReader 的 Quick Controls 面板，并非 ReadQuest 专属页面。它显示 Wi-Fi、前光、夜间模式、屏幕旋转、LocalSend、休眠和亮度滑块等系统快捷操作。此面板是在上一张截图的 Reader Drawer 场景中打开的。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/948cd79d-ec1f-4bca-8883-b32d0dcd9023" alt="Session Summary：阅读会话总结" width="340" /></p>
<p><strong>13 — Session Summary：阅读会话总结</strong></p>
<p>阅读会话结束时，此弹窗会总结书名、阅读时长、阅读页数、计入统计的页数，以及距离下一里程碑的进度。点击 Screenshot 可截取总结卡片，再次点击屏幕可关闭弹窗。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4859bb28-e4ab-47d4-98f3-685f7ff02503" alt="完成每日阅读目标" width="340" /></p>
<p><strong>14 — 完成每日阅读目标</strong></p>
<p>达到每日阅读目标后，ReadQuest 会显示祝贺信息，以及目标页数和计入统计的阅读时长。点击 Screenshot 保存成就，或点击屏幕继续。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/e6481e96-613f-4180-8ed4-b6d721cd9450" alt="解锁 Reader Milestone 通知" width="340" /></p>
<p><strong>15 — 解锁 Reader Milestone 通知</strong></p>
<p>此弹窗通知你刚刚解锁了新的阅读里程碑。里程碑名称会根据所选界面语言显示（截图中的名称意为“最初的十页”）。弹窗还会显示新解锁的里程碑数量，并提供成就截图按钮。</p>
</td>
<td width="50%"></td>
</tr>
</table>

<a id="reader-profile"></a>

## Reader — 读者资料与进度

**Reader** 区域专注于长期阅读历程。在 Reader 页面中，你可以进入个人资料、成就、等级进度、阅读报告、日历、每周目标和阅读计划。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/d256aec3-26bb-4698-8d89-08050a83ce78" alt="Reader Profile：读者资料" width="340" /></p>
<p><strong>16 — Reader Profile：读者资料</strong></p>
<p>个人资料汇总当前等级、距离下一里程碑的进度、已完成的等级、已读完书籍数量和总阅读小时数。My Top 5 Read Books 展示代表性书籍；Quick Stats 汇总页数、活跃天数、最长连续阅读、成就、作者和标签。点击 Share Reader Profile 可分享个人资料。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/94589412-857d-447a-8dba-1b263e416eda" alt="Reader：导航与进度仪表板" width="340" /></p>
<p><strong>17 — Reader：导航与进度仪表板</strong></p>
<p>这是 Reader 区域的主导航页面。顶部显示 Rank 和到下一里程碑的进度，接着显示今日阅读目标、已完成书籍、计入统计的页数和最佳连续阅读记录。下方入口可打开 Achievements & timeline、Milestone path、Reading summary、Reading calendar、Weekly reading goal、Reading plan 和 Advanced。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/e7acb688-fb2e-4981-bab9-7ad21f29517a" alt="Achievements：总览" width="340" /></p>
<p><strong>18 — Achievements：总览</strong></p>
<p>Overview 标签汇总读者等级、已完成书籍、累计追踪页数、作者和标签。Reading Highlights 展示单日最多阅读页数、最长连续阅读、总阅读时长、最长书籍和最突出的标签等记录。底部操作为 Share achievement card 和 Sync KOReader history。顶部还包含 Achievements 和 Timeline 标签；本图显示的是 Overview。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/93699268-c6b7-43cd-a7ad-2bf3ac24377a" alt="Achievements：完成书籍数量里程碑" width="340" /></p>
<p><strong>19 — Achievements：完成书籍数量里程碑</strong></p>
<p>Achievements 标签列出已完成书籍数量的里程碑（例如 1、5、10、25、50、100、250 和 500 本）。进度条和计数器显示当前进度，勾选标记代表已达成的里程碑。列表支持分页，并显示已解锁成就总数。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/021db863-3d3a-476a-97e2-edddd6893cfc" alt="Achievements：连续阅读里程碑" width="340" /></p>
<p><strong>20 — Achievements：连续阅读里程碑</strong></p>
<p>此成就页面聚焦 Reading streak 连续阅读里程碑：连续 7、14、30、60、100、180、365 和 500 天。进度条和当前连续天数可帮助你追踪长期阅读习惯。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4aeadbb9-8710-49a4-93b8-c72761e4e502" alt="Reader Milestone Path：等级进阶路线" width="340" /></p>
<p><strong>21 — Reader Milestone Path：等级进阶路线</strong></p>
<p>路线页面显示已完成书籍总数、当前等级和下一个里程碑。每个后续等级都对应所需的完读书籍数量。进度条显示距离下一称号还差多少本书。列表包含多个页面，可浏览完整的等级路线。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/61316e51-7ac6-42e5-a7b6-ba25af86ba25" alt="Reading Summary：月度统计" width="340" /></p>
<p><strong>22 — Reading Summary：月度统计</strong></p>
<p>选择 Month 标签可查看本月阅读页数、阅读时长、活跃天数和完成书籍数量。下方按书籍列出记录日期、页数、时长和阅读时间段。页面支持分页，提供成就卡片导出按钮，并可快捷进入 Reading Calendar。标签栏还有 Week 视图，但所提供的截图未展示该标签内容。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/f82f1865-5d40-4964-b6b4-aec918431dbf" alt="Reading Summary：年度统计" width="340" /></p>
<p><strong>23 — Reading Summary：年度统计</strong></p>
<p>Year 标签汇总全年数据：总页数、阅读时长、活跃天数和已完成书籍。年度书籍列表的呈现方式与月度报告类似。使用箭头按钮切换统计周期，并通过分页浏览列表。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/1ab146e0-beae-4390-933d-58678035e972" alt="Reading Calendar：阅读活动日历" width="340" /></p>
<p><strong>24 — Reading Calendar：阅读活动日历</strong></p>
<p>热力图日历通过不同深浅的颜色表示低、中、高阅读活动量，以及达成目标的日期。选择某一天可查看阅读页数、阅读时长、目标状态和当天阅读的书籍。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/77721ccd-9e45-45e4-ab07-669e7e1f4d85" alt="Reading Plans：计划与 TBR 清单" width="340" /></p>
<p><strong>25 — Reading Plans：计划与 TBR 清单</strong></p>
<p>此页面包含 Plans 和 To Be Read (TBR) 两个标签。顶部三个计数器分别显示进行中的计划、逾期计划和待读清单剩余书籍数。你可以将当前打开的书加入 TBR，也可以选择 ReadQuest 已追踪的书籍来创建阅读计划。</p>
</td>
</tr>
</table>

<a id="goals-and-challenges"></a>

## 目标与挑战

ReadQuest 提供两个用途不同的每周功能：

- **Weekly reading goal** 根据每日页数目标计算每周目标并追踪进度。这是个人进度追踪工具，并非带有奖励的挑战任务。
- **Weekly Challenge** 是独立的每周挑战。弹窗会列出本周要求，并允许你选择 **Accept** 或 **Skip**。截图中的要求为：记录 150 页阅读量、在 5 个不同日期阅读、至少阅读 3 本书，并至少有 2 天达成每日目标。弹窗也说明 Reader 模式只追踪阅读进度，不包含 EXP、Boss 战或 RPG 道具。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/bb38b2b8-c0e4-4b57-b138-f09a8148412b" alt="Weekly Reading Goal：每周阅读目标" width="340" /></p>
<p><strong>26 — Weekly Reading Goal：每周阅读目标</strong></p>
<p>此页面追踪总阅读页数与每周目标的对比、活跃阅读天数、已完成书籍和计入统计的阅读时长。每周目标根据每日页数目标计算。这是个人进度追踪工具，不是 Weekly Challenge，也不是带奖励的任务。</p>
</td>
<td width="50%"></td>
</tr>
</table>

### 在 KOReader 或其他界面插件中使用 Weekly Challenge

ReadQuest 可以在不同界面上显示 Weekly Challenge 邀请。若要继续使用其他插件的界面，而不使用 ReadQuest 自带的 ReadQuest UX，请打开 **Reader → Advanced** 并关闭 **ReadQuest UX** 开关。这样会停用 ReadQuest UX 界面，ReadQuest 将切换为**仅保留 Weekly Challenge 功能**的模式。挑战弹窗仍会正常显示，因此你可以继续使用 **BookShelf、ZenOS、SimpleUI** 或其他界面/插件作为主要界面。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/43344d31-c42b-408e-af89-855dd07a7c74" alt="Weekly Challenge：Book Collection 中的邀请" width="340" /></p>
<p><strong>27 — Weekly Challenge：Book Collection 中的邀请</strong></p>
<p>此弹窗介绍新的每周挑战，显示挑战有效期，并列出截图中的四项要求：记录 150 页阅读量、在 5 个不同日期阅读、至少阅读 3 本书、至少 2 天达成每日页数目标。选择 Accept challenge 参加，或选择 Skip this week 跳过。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/83886d2d-61fe-4fe2-a433-5acb864d00e6" alt="Weekly Challenge：KOReader 文件浏览器" width="340" /></p>
<p><strong>28 — Weekly Challenge：KOReader 文件浏览器</strong></p>
<p>使用 KOReader 默认文件浏览器时也会显示相同的每周挑战弹窗。你可以直接在此接受或跳过挑战，无需返回 Book Collection。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/a5ad59e3-34f1-476d-a6e8-980e4e7898ad" alt="BookShelf 界面上的 Weekly Challenge" width="340" /></p>
<p><strong>29 — BookShelf 界面上的 Weekly Challenge</strong></p>
<p>此图展示了使用 BookShelf 界面插件时出现的 Weekly Challenge。关闭 ReadQuest UX 后，ReadQuest 不需要替换 BookShelf；挑战弹窗仍可叠加显示在当前界面上，供你 Accept 或 Skip。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/ff392064-07f4-437a-882c-4ec9f2a0419d" alt="ZenOS 界面上的 Weekly Challenge" width="340" /></p>
<p><strong>30 — ZenOS 界面上的 Weekly Challenge</strong></p>
<p>此示例展示与 ZenOS 的集成。无需切换到 ReadQuest UX，Weekly Challenge 就会显示在 ZenOS 主屏幕上。你仍可直接通过弹窗接受或跳过挑战。</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/1b2f56b1-0cc6-4af3-b7a1-6419798fca91" alt="SimpleUI Currently Reading 中的 Weekly Challenge" width="340" /></p>
<p><strong>31 — SimpleUI Currently Reading 中的 Weekly Challenge</strong></p>
<p>此图展示 Weekly Challenge 出现在 SimpleUI 的 Currently Reading 区域。它仍是同一个挑战，条件也完全相同；ReadQuest 只是将邀请显示在你当前使用的界面上。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/beab8721-3f85-4f85-8163-5df08a066b3b" alt="Advanced Settings：关闭 ReadQuest UX 以使用其他界面" width="340" /></p>
<p><strong>32 — Advanced Settings：关闭 ReadQuest UX 以使用其他界面</strong></p>
<p>关闭 ReadQuest UX 开关即可停用 ReadQuest 的自定义界面。此时 ReadQuest **仅保留 Weekly Challenge 功能**。挑战弹窗仍可显示在 BookShelf、ZenOS、SimpleUI 或你选择的其他界面插件上。关闭 UX 后，ReadQuest 专属的 Quick controls 和 Home & Navigation 两项界面设置将不再显示。</p>
</td>
</tr>
</table>

<a id="settings-and-backups"></a>

## 设置与备份

打开 **Reader → Advanced** 或 Settings 按钮进入设置页面。v3.5.66 中可见的选项包括：

- **Language：** 选择界面语言。
- **ReadQuest UX：** 启用或停用 ReadQuest 自定义界面。关闭后 ReadQuest UX 将停用，ReadQuest 仅保留 **Weekly Challenge**，你便可以使用 BookShelf、ZenOS、SimpleUI 或其他界面插件。开启后会显示 `Quick controls` 和 `Home & Navigation`，用于配置 ReadQuest 界面。
- **Show reading progress on status bar：** 在状态栏显示阅读进度。
- **Notify when turning a page：** 启用或停用翻页通知。
- **End-of-session summary：** 启用或停用阅读会话结束时的总结弹窗。
- **Hide book titles and authors：** 在支持的区域隐藏书名和作者。
- **Notification display duration：** 调整通知的显示时长。
- **Minimum time per page：** 设置一页被计入阅读量所需的最短阅读时间。
- **Daily reading goal：** 设置每日阅读页数目标。
- **Backup：** 打开备份页面。**Data from KOReader** 与 **Reset** 是不同的操作，使用前请仔细确认。

<table>
<tr>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/3ebf1545-ddf4-4628-952c-ee72868d00d9" alt="Advanced Settings：启用 ReadQuest UX" width="340" /></p>
<p><strong>33 — Advanced Settings：启用 ReadQuest UX</strong></p>
<p>Advanced Settings 页面显示语言选择器和 ReadQuest UX 开关。启用 UX 后会出现 Quick controls 和 Home & Navigation 两项附加设置。其他选项包括状态栏进度、翻页通知、会话结束总结、隐藏书名/作者、通知时长、每页最低计入时间和每日阅读目标。底部按钮包括 Update、Backup、Data from KOReader 和 Reset。截图版本为 3.5.66。</p>
</td>
<td width="50%" valign="top">
<p align="center"><img src="https://github.com/user-attachments/assets/4ec40bf0-38a7-47ab-b77c-9ff51493e743" alt="Backup &amp; Restore：离线备份" width="340" /></p>
<p><strong>34 — Backup & Restore：离线备份</strong></p>
<p>使用 Create Backup Now 可在本地备份进度、设置、阅读日历和会话历史。截图显示备份目录为 `./settings/readquest_backups`。你可以将 `.rqbackup` 文件复制到其他电脑/设备，并在恢复时放回同一目录。ReadQuest 保留最近 20 份备份。</p>
</td>
</tr>
</table>

### 备份与恢复

1. 打开 **Advanced → Backup**。
2. 选择 **Create Backup Now** 创建备份。
3. 将 `./settings/readquest_backups` 中的 `.rqbackup` 文件复制到电脑或其他设备妥善保存。
4. 需要恢复时，将备份文件放回该目录，然后在 Backup & Restore 页面使用恢复功能。

ReadQuest 在此目录中最多保留最新的 20 份备份。更新插件、更换设备或执行 Reset 之前，建议先备份数据。

## 注意事项

- 统计数据取决于 ReadQuest/KOReader 当前保存的历史记录。旧版本或其他数据来源可能没有所有统计字段。
- 若要在使用 BookShelf、ZenOS、SimpleUI 或其他界面插件时仅保留 Weekly Challenge，请在 Advanced Settings 中关闭 `ReadQuest UX`。
- Quick Controls 截图展示的是 KOReader/设备系统控制面板，并非 ReadQuest 独立的管理页面。
- 报告问题时，请在 [GitHub Issues](https://github.com/mrHizen/readquest.koplugin/issues) 中附上 KOReader 版本、ReadQuest 版本、设备型号和相关日志。

---

<a id="highlights"></a>

## 功能亮点

- **Book Collection 首页：** 通过封面、网格或列表布局浏览 KOReader 书库，并使用搜索、排序、筛选和书籍详情功能。
- **Reader Passport：** 读者等级、阅读里程碑、成就、已完成书籍时间线，以及可分享的个人资料卡。
- **阅读历史与分析：** 阅读页数和时长、会话历史、活跃日期、阅读日历、阅读速度，以及周/月/年汇总。
- **阅读计划与 TBR：** 维护待读队列，为书籍设定完成期限，并追踪达成期限所需的阅读进度。
- **每周阅读挑战：** 根据阅读页数、活跃阅读天数、书籍数量和每日目标设定以读者为中心的挑战。
- **导入 KOReader Statistics：** 读取 KOReader Statistics 数据库中已有的阅读历史，不会向该数据库写入数据。
- **可自定义控制：** Quick Controls、导航快捷方式、状态栏进度、通知和阅读偏好设置。
- **本地备份与更新器：** 创建或恢复 ReadQuest 备份，并检查项目 GitHub 仓库中的新版本。

<a id="migration"></a>

## 从经典 v3.4.0 升级到 3.5.xx 有哪些变化？

ReadQuest 经典 v3.4.0 将阅读设计为 RPG 游戏：EXP、等级、每日目标奖励和连续阅读加成、书籍 Boss 战、战利品、库存/奖杯以及 RPG 成就。ReadQuest 3.5.xx 转向真实阅读记录与书库管理：主页为 Book Collection；等级依据已完成书籍数量提升；奖励改为 Reader 成就、里程碑、每周阅读挑战和阅读总结；组织工具包括 TBR、收藏集、标签、系列和阅读计划。

| 项目 | 经典 v3.4.0 | ReadQuest 3.5.xx |
|---|---|---|
| 核心重点 | 在阅读上叠加 RPG 进度 | 真实阅读历史与书库管理 |
| 进度系统 | EXP、等级、连续阅读加成、Boss 奖励 | 根据完读书籍提升 Reader 等级，并记录页数里程碑 |
| 互动方式 | 书籍作为 Boss 战 | 浏览、搜索、筛选、编辑元数据、整理和追踪书籍 |
| 奖励 | Boss 胜利、随机战利品、库存、奖杯 | Reader 成就、里程碑、每周挑战和总结 |
| 阅读组织 | 以游戏进度和成就为主 | TBR、自定义收藏集、标签、系列和阅读计划 |
| 统计 | RPG 风格总结和会话 EXP | 页数、时间、会话、活跃天数、阅读速度和周期趋势 |

**3.5.xx 是 Reader-only 版本。** 当前 Reader Passport 不再包含 EXP、Boss 战、战利品、库存或旧版 Gamer/RPG 进度。新读者等级依据已完成书籍数量，而不是累计 EXP。每周挑战是阅读目标，不是 RPG 奖励循环。

### 重要升级说明

从旧版 Gamer/RPG 安装升级到 3.5.xx 时，ReadQuest 会迁移兼容的阅读数据，并从 **ReadQuest 自身的存储**中移除旧版 Gamer/RPG 进度字段。若符合新的 Reader 数据模型，阅读总量与历史、会话、阅读计划、TBR 数据和 Book Collection 元数据会予以保留。

**旧版 EXP、Boss、战利品、库存和 RPG 成就进度不会转换为 Reader Passport 进度。** 如果想保留旧安装状态的副本，请在升级前备份 ReadQuest 数据。迁移不会修改 KOReader 的 Statistics 数据库、每本书的 DocSettings 或原始书籍文件。

<a id="features"></a>

## 功能详情

### 1. Book Collection
Book Collection 是 ReadQuest 的首页，以 KOReader 可用的书籍为基础提供书库视图。
- 使用网格或列表布局浏览书籍封面。
- 根据书籍信息搜索，并使用可用字段排序。
- 按阅读状态、收藏、TBR、重读状态、作者、类型/标签、系列和自定义收藏集筛选。
- 打开书籍详情，查看可用元数据和阅读进度。
- 编辑 ReadQuest 的书名、作者、标签、类型和系列等元数据，而无需重命名原始文件。
- 将书籍标记为收藏、加入 TBR、标记为重读、隐藏，或添加到一个或多个自定义收藏集。
- 创建、重命名和删除收藏集。收藏集只是整理标签，不会移动或删除其中的书籍。
- 检测书库变化并刷新 Book Collection 索引。

**删除收藏集不会删除书籍。** 这只会移除收藏集及其成员关系。删除实际书籍文件是书籍管理界面中的另一项独立操作。ReadQuest 也会在 Book Collection 视图中排除旧版生成的睡眠卡图片，但不会删除这些图片或用户文件。

### 2. Reader Passport
Reader Passport 将阅读活动整理为个人阅读档案，而不是 RPG 角色面板。等级根据已完成书籍数量提升；页数里程碑和阅读奖项记录阅读成果。已完成书籍时间线显示 ReadQuest 记录的书籍及完成日期；若能匹配到本地书籍则显示封面。概览汇总完读书籍、页数、时长、活跃天数等指标，并可将 Reader Passport 卡片导出为图片分享。

**ReadQuest 3.5.xx 不提供自定义睡眠屏幕功能，也不会在设备进入睡眠时自动生成个人资料图片。** 旧版自定义睡眠屏幕集成已停用；升级迁移会尝试恢复之前的 KOReader 睡眠屏幕设置，但不会覆盖用户之后自行选择的其他值。

### 3. 阅读历史与数据分析
ReadQuest 记录阅读会话并汇总阅读活动。根据可用历史，统计可能包括阅读页数和时长、会话历史、活跃阅读日、每日目标完成情况、连续阅读天数、平均阅读速度、阅读日历、周/月/年汇总、每本书的页数和阅读时间，以及周期比较和趋势。趋势图描述已记录的阅读活动，不衡量读者主观上的兴趣或乐趣。

### 4. KOReader Statistics 历史
ReadQuest 可以读取 KOReader 本地 `statistics.sqlite3` 数据库中的现有信息，以建立 Reader Passport 历史记录。导入过程只读取数据库，不会写入或修改数据库。可用历史会尽可能与 ReadQuest 本地书籍信息匹配；不受支持或被排除的格式可能不会计入完读书籍数量。无法可靠匹配的书籍不会被猜测关联。

### 5. 阅读计划与 TBR
将书籍加入 To Be Read (TBR) 队列；为书籍创建计划并设置目标完成日期；追踪当前页和计划进度；信息足够时估算按期完成所需的每日页数；也可以根据阅读优先级完成或取消计划。TBR 和计划属于 ReadQuest 元数据，不会移动、重命名或复制实际书籍文件。

### 6. 每周阅读挑战
每周挑战使用 ReadQuest 已记录的阅读活动，目标可包括一周内阅读指定页数、在指定数量的日期阅读、阅读多本书，以及在多个日期达成每日目标。Reader 挑战系统不使用 Boss 战、战利品或 EXP 奖励。

### 7. ReadQuest UX 与自定义设置
提供适合电子墨水屏的单色界面、KOReader 集成、支持设备操作的 Quick Controls、导航快捷方式、可选状态栏阅读进度、翻页通知、会话结束总结、每日页数目标、页面计入阅读量的时间阈值，以及界面语言选择/自动检测。硬件相关 Quick Controls 的可用性取决于设备和 KOReader 构建版本。

### 8. 备份与更新
可在插件内创建本地备份并恢复旧备份。恢复前会验证备份，并先为当前状态创建安全备份。可使用内置更新器检查 GitHub 发布版本，也可以手动安装。检查或下载更新需要网络连接；常规阅读记录和插件状态保存在 KOReader 本地数据/设置目录中。

<a id="installation"></a>

## 安装

## 安装

1. 下载 `ReadQuest-3.5.xx.zip` 发布包并解压。
2. 将完整的 `readquest.koplugin` 文件夹复制到 KOReader 的 `plugins` 目录。结构应如下：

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

3. 重新启动 KOReader。
4. 从 KOReader 插件/工具菜单打开 ReadQuest，也可以将其设置为启动时打开。

`plugins` 目录的位置取决于 KOReader 的安装方式和设备。请勿将插件文件夹嵌套在另一个 `readquest.koplugin` 文件夹中。

## 从旧版本升级

1. 使用插件备份工具备份 ReadQuest 数据，或复制 KOReader 设置/数据目录。
2. 关闭 KOReader。
3. 使用新版本的 `readquest.koplugin` 文件夹替换旧文件夹；不要删除 KOReader 设置/数据目录。
4. 启动 KOReader 并等待迁移完成。

从旧版 Gamer/RPG 体验升级时，请先阅读重要升级说明：旧版 RPG 成长数据会从 ReadQuest 存储中移除，兼容的阅读记录和书库元数据会保留。

<a id="data-storage-and-privacy"></a>


## 数据存储与隐私

- ReadQuest 将配置、阅读记录、计划、TBR 条目、Book Collection 元数据和备份保存在 KOReader 本地数据/设置目录。
- Book Collection 为本地书库文件建立索引，并按需读取书籍元数据/封面；不会为了整理而移动或复制书籍。
- KOReader Statistics 历史从本地 `statistics.sqlite3` 读取；ReadQuest 不会向该数据库写入数据。
- 删除自定义收藏集只会移除收藏集和成员记录，不会删除原始书籍。
- 检查或下载更新时，内置更新器会连接 GitHub。
- 阅读功能不需要 ReadQuest 账户或 ReadQuest 托管的云服务。

<a id="troubleshooting"></a>

## 故障排除

- **KOReader 中未显示 ReadQuest：** 检查文件夹是否名为 `readquest.koplugin`、是否直接位于 `plugins` 目录内，以及是否包含 `_meta.lua` 和 Lua 源文件。安装后重新启动 KOReader。
- **Book Collection 中缺少书籍：** 确认 KOReader 能打开该文件，且文件位于当前书库索引范围内，然后刷新 Book Collection。
- **历史统计不完整：** 确认 KOReader 已将会话写入 Statistics 数据库。ReadQuest 无法恢复 KOReader 未保存或无法可靠匹配的历史。
- **封面或元数据缺失：** 某些格式不会提供完整元数据；如界面提供选项，可编辑 ReadQuest 自身的书籍元数据。
- **更新失败：** 手动安装发布包，并确认插件文件夹已完整替换，而非嵌套在旧文件夹中。

报告问题时，请提供 KOReader 版本、设备/固件、ReadQuest 版本、复现步骤及相关日志。如不希望公开私人书名或文件路径，请先从日志中删除这些信息。

## 项目文件与致谢

- [`LICENSE`](LICENSE) — 项目许可证。
- [`icon_pack_LICENSES.txt`](icon_pack_LICENSES.txt) — 随附图标资源的许可声明。

ReadQuest 为 [KOReader](https://koreader.rocks/) 开发。感谢 KOReader 项目和所有开源贡献者。

**ReadQuest 3.5.xx — 专注于你的书库、阅读历史和下一本待读书籍的阅读伙伴。**

<a id="archived-edition-readquest-v340--rpg-game-rank"></a>

## v3.4.0 RPG 旧版文档（存档）

<p>v3.4.0 的 RPG 玩法说明已作为历史资料保留在英文主文档中。它不代表当前 3.5.xx Reader 版本的功能。<a href="README.md#archived-edition-readquest-v340--rpg-game-rank">查看英文存档文档</a>。</p>

---

**ReadQuest for KOReader** · [GitHub Repository](https://github.com/mrHizen/readquest.koplugin) · Screenshots: **3.5.66**
