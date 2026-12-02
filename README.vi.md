<p align="center">
<a href="README.md">🇬🇧 ENGLISH</a> &nbsp;|&nbsp; <a href="README.vi.md"><strong>🇻🇳 TIẾNG VIỆT</strong></a> &nbsp;|&nbsp; <a href="README.zh-CN.md">🇨🇳 简体中文</a> &nbsp;|&nbsp; <a href="README.ko.md">🇰🇷 한국어</a> &nbsp;|&nbsp; <a href="README.ja.md">🇯🇵 日本語</a>
</p>

# ReadQuest UX — Quản lý thư viện, theo dõi đọc sách và Reader Passport cho KOReader

ReadQuest 3.5.xx là phiên bản thiết kế lại lớn của ReadQuest cổ điển. Plugin chuyển trọng tâm khỏi lối chơi RPG ban đầu để tập trung vào thư viện và lịch sử đọc thực tế: duyệt và tổ chức sách, ghi nhận phiên đọc, tạo danh sách To Be Read (TBR), lập kế hoạch đọc, tham gia thử thách đọc hằng tuần và xem lại tiến trình dài hạn.

<p align="center">
  <img width="1200" height="896" alt="ReadQuest UX" src="https://github.com/user-attachments/assets/7e63a154-6b7c-43a7-a5bb-5c3f45202525" />
</p>

[![Ủng hộ qua PayPal](https://img.shields.io/badge/Donate-PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](https://www.paypal.com/paypalme/sinhsoi)
[![Bản phát hành mới nhất](https://img.shields.io/github/v/release/mrHizen/readquest.koplugin?display_name=tag)](https://github.com/mrHizen/readquest.koplugin/releases)

> **Nền tảng:** KOReader  
> **Giao diện:** ReadQuest UX, có tích hợp KOReader tùy chỉnh  
> **Giấy phép:** GNU GPL v3.0 — xem [`LICENSE`](LICENSE)

**Repository:** https://github.com/mrHizen/readquest.koplugin

---

## Mục lục

- [Hướng dẫn ảnh giao diện v3.5.66](#readquest-v3566--hướng-dẫn-sử-dụng)
- [Bắt đầu](#bắt-đầu)
- [Book Collection — Quản lý thư viện](#book-collection--quản-lý-thư-viện)
- [Đọc sách và thông báo](#đọc-sách-và-thông-báo)
- [Reader — Hồ sơ và tiến trình](#reader--hồ-sơ-và-tiến-trình)
- [Mục tiêu và thử thách](#mục-tiêu-và-thử-thách)
- [Cài đặt và sao lưu](#cài-đặt-và-sao-lưu)
- [Điểm nổi bật](#điểm-nổi-bật)
- [So sánh với v3.4.0](#readquest-35xx-thay-đổi-gì-so-với-bản-cổ-điển-v340)
- [Các tính năng](#các-tính-năng)
- [Cài đặt và cập nhật](#cài-đặt)
- [Lưu trữ dữ liệu và quyền riêng tư](#lưu-trữ-dữ-liệu-và-quyền-riêng-tư)
- [Khắc phục sự cố](#khắc-phục-sự-cố)
- [Tài liệu lưu trữ v3.4.0](#tài-liệu-lưu-trữ-readquest-v340--phiên-bản-trò-chơi-rpg)

---
## Điểm mới trong v3.6.5 (So với v3.5.73)

ReadQuest **v3.6.5** tinh chỉnh trải nghiệm ReadQuest UX với chế độ duyệt thư viện Coverflow mới, tùy biến sâu hơn cho Điều khiển nhanh, Trang chủ & Điều hướng và nguồn định dạng tệp thống kê, nâng cấp Hồ sơ độc giả với đồng hồ đo mức độ nhiệt huyết 30 ngày, cùng bảng theo dõi Mục tiêu đọc sách tuần trực quan hơn.

| Hạng mục | v3.5.73 | v3.6.5 |
|---|---|---|
| **Chế độ xem thư viện** | Chế độ Lưới (Grid) và Danh sách (List) | Thêm chế độ **Coverflow / Băng chuyền** kèm thanh ảnh thu nhỏ bên dưới và nút mở nhanh |
| **Thanh trạng thái trên cùng** | Thanh tiêu đề cơ bản | Hiển thị đồng hồ thời gian thực, ngày tháng, mức pin, nút **Điều khiển nhanh** và **Huy hiệu Cấp bậc** chạm để mở hồ sơ |
| **Thanh bên thư viện** | Thẻ, Tác giả, Bộ sách, Trạng thái, Bộ sưu tập | Thêm lối tắt **Thư mục Home...** để duyệt trực tiếp thư mục gốc |
| **Hồ sơ độc giả** | Cấp bậc, Top 5 sách, Thống kê nhanh | Thêm đồng hồ **Nhiệt huyết đọc sách (30 ngày gần nhất)** thang 0–100 (từ *Tụt hứng* đến *Say mê*) |
| **Chi tiết sách** | Thông tin sách và thao tác cơ bản | Thêm nút chỉnh trực tiếp **Trạng thái đọc KOReader** (*Đang đọc, Tạm dừng, Đã hoàn thành, Đặt lại*) cùng *Thích, TBR, Đọc lại, Bộ sưu tập, Ẩn, Xóa tệp* |
| **Mục tiêu đọc sách tuần** | Bộ đếm số trang theo tuần đơn giản | Mở rộng với 4 thẻ mục tiêu tuần (*Thư pháp tích lũy, Đèn sách bền bỉ, Người khám phá thư viện, Kỷ luật mỗi ngày*) |
| **Nguồn dữ liệu thống kê** | Lọc định dạng cố định/tự động | Tùy chọn từng định dạng trong **55 định dạng tệp KOReader hỗ trợ** (*Sách điện tử*; *PDF, tài liệu cố định & truyện tranh*, v.v.) |
| **Điều khiển nhanh & Điều hướng** | Nút hệ thống cố định và lối tắt cơ bản | Thêm **+ Plugin** trong Điều khiển nhanh, **+ Thêm lối tắt plugin KOReader** trong Trang chủ & Điều hướng, đổi tên/đổi biểu tượng và bật/tắt nhãn chữ |

---

## Ảnh chụp màn hình và hướng dẫn sử dụng — v3.6.5

> **Lưu ý ảnh chụp màn hình:** Các ảnh giao diện dưới đây được chụp trên ReadQuest **v3.6.5** chạy trên KOReader. Bố cục và nhãn menu có thể thay đổi ở các phiên bản sau.

### Thư viện sách, Hồ sơ độc giả & Chi tiết sách

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143005" src="https://github.com/user-attachments/assets/5d9a5ab9-3c4e-42a1-a304-d330b9794f54" /></p>
  <p><strong>01 — Chế độ Coverflow kèm thanh bên & khung Sách đang chọn</strong></p>
  <p>Bên cạnh chế độ Lưới và Danh sách, <strong>Thư viện sách</strong> bổ sung chế độ <strong>Coverflow / Băng chuyền</strong>. Thanh trên hiển thị giờ, ngày, pin, nút <strong>Điều khiển nhanh</strong> và <strong>Huy hiệu Cấp bậc</strong> (<code>LV 2 · Apprentice reader</code>). Thanh bên có thêm lối tắt <strong>Home folder</strong>, còn khung dưới bên trái hiển thị sách đang chọn và các nút <strong>Mở, Thích, TBR, Sửa, Ẩn</strong>.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143011" src="https://github.com/user-attachments/assets/18d5d33b-6e3b-4578-8505-3735def0d4ea" /></p>
  <p><strong>02 — Chế độ Coverflow toàn chiều rộng</strong></p>
  <p>Thu gọn thanh bên để mở rộng vùng trưng bày Coverflow ra toàn màn hình. Lướt bìa sách lớn bằng mũi tên hai bên hoặc thanh ảnh thu nhỏ phía dưới, xem nhãn tiến độ và bộ đếm vị trí (<code>1/111</code>), và mở sách nhanh bằng nút <strong>MỞ</strong>.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143020" src="https://github.com/user-attachments/assets/4c4507ff-a1a2-43fb-98bf-4da2d0d16eee" /></p>
  <p><strong>03 — Hồ sơ độc giả & Đồng hồ Nhiệt huyết đọc sách</strong></p>
  <p>Mở <strong>Hồ sơ độc giả</strong> để xem cấp bậc hiện tại và tiến độ lên bậc tiếp theo (<code>Rank 2 · Apprentice reader</code>, <code>9 / 15 books</code>), số cấp đã qua, sách hoàn thành, giờ đọc, <strong>Top 5 sách đã đọc</strong> và <strong>Thống kê nhanh</strong>. Bản 3.6.5 bổ sung đồng hồ <strong>Nhiệt huyết đọc sách (30 ngày gần nhất)</strong> thang <code>0–100</code> (từ <em>Tụt hứng</em> đến <em>Say mê</em>) cùng nút <strong>Chia sẻ hồ sơ độc giả</strong>.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143044" src="https://github.com/user-attachments/assets/d9e1b948-2c7d-4c56-9df4-b4d28c70be7d" /></p>
  <p><strong>04 — Lọc theo thư mục Home trong chế độ Coverflow</strong></p>
  <p>Chọn <strong>Home folder...</strong> ở thanh bên để giới hạn danh sách sách theo thư mục gốc đã thiết lập, đồng thời vẫn giữ sẵn ô tìm kiếm, sắp xếp, đổi kiểu hiển thị và thanh thao tác <strong>Sách đang chọn</strong>.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143049" src="https://github.com/user-attachments/assets/05bc9eec-32b0-4132-879f-66770ffb16dd" /></p>
  <p><strong>05 — Chi tiết sách & Trạng thái đọc KOReader</strong></p>
  <p>Màn hình <strong>Chi tiết sách</strong> hiển thị bìa, tên sách, tác giả, thông tin đọc (số trang, % đã đọc, thời gian, ngày bắt đầu/hoàn thành/lần đọc cuối, dung lượng tệp) và mô tả. Các nút thao tác cho phép đặt <strong>Trạng thái đọc KOReader</strong> (<em>Đang đọc, Tạm dừng, Đã hoàn thành, Đặt lại</em>) hoặc quản lý <strong>Thích, TBR, Đọc lại, Bộ sưu tập, Ẩn</strong> và <strong>Xóa tệp</strong>.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143100" src="https://github.com/user-attachments/assets/1a9978bc-d537-4151-ab08-f4e304beee4c" /></p>
  <p><strong>06 — Tùy chỉnh Điều khiển nhanh</strong></p>
  <p>Chọn các nút hiển thị trên bảng điều khiển khi đọc, thêm thao tác cấp cao nhất từ các plugin KOReader đang hoạt động qua <strong>+ Plugin</strong>, bật/tắt <strong>Hiển thị nhãn điều khiển nhanh</strong> để dùng biểu tượng lớn hơn, bật/tắt <strong>Thanh độ sáng</strong> hoặc <strong>Thanh ánh sáng vàng</strong>, và sắp xếp, sửa hoặc xóa lối tắt.</p>
</td>
</tr>
</table>

### Điều hướng, Mục tiêu đọc sách tuần, Nguồn dữ liệu thống kê & Ngăn kéo đọc

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143107" src="https://github.com/user-attachments/assets/7bc649f8-9f90-4ca7-a315-5730776656be" /></p>
  <p><strong>07 — Trang chủ & Điều hướng</strong></p>
  <p>Bật/tắt <strong>Mở ReadQuest khi khởi động</strong> và <strong>Hiển thị nhãn điều hướng</strong>, đồng thời dùng <strong>+ Thêm lối tắt plugin KOReader</strong> để ghim các plugin ngoài (như <em>News</em> hoặc <em>Z-library</em>) lên thanh điều hướng dưới cùng cùng nút đổi biểu tượng, nhãn và xóa.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143122" src="https://github.com/user-attachments/assets/12ab5fac-91fe-456c-b5b7-3e2c4ec69c6c" /></p>
  <p><strong>08 — Mục tiêu đọc sách tuần & Các mục tiêu tuần</strong></p>
  <p>Chuyển qua lại giữa các tuần để xem <strong>Số trang trong tuần</strong>, <strong>Ngày có đọc</strong> và <strong>Thời gian ghi nhận</strong>, đi kèm 4 thẻ mục tiêu: <strong>Trang kiên trì</strong>, <strong>Độc giả bền bỉ</strong>, <strong>Nhà thám hiểm thư viện</strong> và <strong>Kỷ luật mỗi ngày</strong>.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143131" src="https://github.com/user-attachments/assets/4d4c674a-6c6d-4d0e-aa23-8ecad4c2c723" /></p>
  <p><strong>09 — Nguồn dữ liệu thống kê: Sách điện tử</strong></p>
  <p>Chọn loại tệp được tính vào cấp độ Độc giả, danh hiệu và dòng thời gian đọc—hoặc chọn <strong>Tất cả định dạng KOReader hỗ trợ</strong> (ảnh hiển thị <code>36 of 55 formats selected</code>). Trang 1/7 liệt kê các định dạng sách điện tử gồm <code>.AZW</code>, <code>.EPUB</code>, <code>.EPUB3</code>, <code>.FB2</code>, <code>.MOBI</code>, <code>.PDB</code> và <code>.PRC</code>.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143133" src="https://github.com/user-attachments/assets/10738620-bd8e-4237-bb60-2686674f1bda" /></p>
  <p><strong>10 — Nguồn dữ liệu thống kê: PDF, tài liệu cố định & truyện tranh</strong></p>
  <p>Trang 2/7 hiển thị nhóm <strong>PDF, tài liệu cố định & truyện tranh</strong> như <code>.CBR</code>, <code>.CBT</code>, <code>.CBZ</code>, <code>.DJV</code>, <code>.DJVU</code>, <code>.PDF</code> và <code>.XPS</code>, giúp bạn đưa vào hoặc loại trừ manga, truyện tranh và tệp trang cố định khỏi thống kê đọc.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_Reader_Drawer_Binh pháp Tôn Tử và hơn 200 trận đánh nổi tiếng trong lịch sử Trung Quốc - Ngô Như Tung EPUB_p276_2026-12-02_143216" src="https://github.com/user-attachments/assets/babca7ef-ab82-445d-80da-c9b9811a1568" /></p>
  <p><strong>11 — Ngăn kéo điều khiển ReadQuest khi đọc</strong></p>
  <p>Mở bảng điều khiển ngay khi đang đọc trong KOReader để xem bìa, tên sách, tác giả, trang hiện tại/tổng số trang và thanh tiến độ, nhảy tới trang bất kỳ hoặc kích hoạt nhanh các lối tắt và điều khiển đã cấu hình.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img width="1072" height="1448" alt="ReadQuest_2026-12-02_143233" src="https://github.com/user-attachments/assets/b9be1ccd-bd14-4c20-b343-50ea5a1b2521" /></p>
  <p><strong>12 — Giao diện điều khiển trong phiên đọc (v3.6.5)</strong></p>
  <p>Ảnh chụp bổ sung trong phiên đọc trên KOReader (<code>143233</code>) minh họa các thao tác điều khiển nhanh khi đọc sách.</p>
</td>
</tr>
</table>
## ReadQuest v3.5.66 — Hướng dẫn sử dụng

ReadQuest bổ sung một không gian quản lý thư viện và theo dõi hành trình đọc sách ngay trong KOReader. Bên cạnh việc duyệt sách, phân loại và tạo danh sách đọc, plugin còn có hồ sơ người đọc, cấp bậc theo mốc đọc, thành tựu, lịch hoạt động, báo cáo thống kê, mục tiêu và thử thách tuần.

> **Tài liệu hình ảnh:** các ảnh giao diện dưới đây được chụp từ ReadQuest **v3.5.66** trên KOReader. Bố cục hoặc tên mục có thể thay đổi ở các phiên bản sau.

## Bắt đầu

1. Cài plugin vào thư mục `koreader/plugins/` và khởi động lại KOReader.
2. Mở **Tools → ReadQuest** (tùy bố cục KOReader, mục này có thể nằm trong menu công cụ của trình duyệt tệp hoặc trình đọc).
3. ReadQuest mở vào **Book Collection**. Từ thanh điều hướng phía dưới, chọn **Reader** để xem tiến trình đọc hoặc **Settings** để cấu hình plugin.
4. Chọn một cuốn sách để mở, xem thông tin, đánh dấu Like/TBR/Again hoặc đưa sách vào Collection.

## Book Collection — Quản lý thư viện

Book Collection là nơi duyệt và tổ chức các sách đang hiển thị trong thư viện. Bạn có thể tìm kiếm, sắp xếp, chuyển giữa Grid/List, lọc theo trạng thái, tác giả, series, tag/thể loại và bộ sưu tập.

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/546d1985-b95e-4263-ab09-4d9f25e1a5a2" alt="Book Collection với sidebar và lưới bìa sách" width="340" /></p>
  <p><strong>01 — Book Collection: thư viện chính</strong></p>
  <p>Màn hình tổng quan để duyệt thư viện. Phía trên có các lối lọc nhanh <strong>All, Like, TBR, Again, Series</strong>; thanh công cụ hỗ trợ tìm kiếm, sắp xếp và đổi kiểu hiển thị. Sidebar bên trái gom sách theo thể loại/tag, tác giả, series, trạng thái đọc và bộ sưu tập. Khi chọn một cuốn, khung <strong>Selected book</strong> hiển thị bìa, tác giả, phần trăm đã đọc, số trang, thời gian và các nút Open, Like, TBR, Edit, Hide.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/b7149a3e-85bb-4821-8641-43086ff467ab" alt="Book Collection dạng lưới mở rộng" width="340" /></p>
  <p><strong>02 — Grid view mở rộng</strong></p>
  <p>Ẩn/collapse sidebar để dành thêm diện tích cho bìa sách. Màn hình hiển thị nhiều bìa hơn trên mỗi hàng; nhãn phần trăm ở góc bìa giúp nhận biết nhanh tiến độ. Dùng nút chuyển chế độ hiển thị trên thanh công cụ để xem thư viện dạng lưới.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/108a960d-e844-49f4-8556-2195ba8596b3" alt="Book Collection dạng danh sách" width="340" /></p>
  <p><strong>03 — List view: tiến độ dạng hàng</strong></p>
  <p>Chuyển sang chế độ danh sách để ưu tiên tên sách, tác giả và thanh tiến độ thay vì bìa lớn. Mỗi hàng có nút <strong>Open</strong> để mở sách; phần trăm đọc nằm cạnh thanh tiến độ, thuận tiện rà soát nhiều đầu sách.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/a2c55b92-c040-4ce6-b0c4-580a0f0c61d0" alt="Book Collection có sidebar và list view" width="340" /></p>
  <p><strong>04 — List view kèm bộ lọc bên trái</strong></p>
  <p>Kết hợp danh sách gọn với sidebar phân loại. Chọn một dòng sách để xem thông tin sách đã chọn ở khung dưới bên trái; có thể mở, đánh dấu Like/TBR hoặc chỉnh sửa/ẩn sách ngay tại khu vực này.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/546a281a-d7a4-4254-a6c4-c716469838fd" alt="Tab Again hiển thị sách đọc lại" width="340" /></p>
  <p><strong>05 — Lọc nhanh Again (đọc lại)</strong></p>
  <p>Tab <strong>Again</strong> giúp tập hợp các sách được đánh dấu muốn đọc lại. Ảnh minh họa các sách đã đạt 100% tiến độ; chọn một sách để xem thống kê và dùng nút Open khi muốn mở lại.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/a24ba21b-4d3d-47a2-9384-f34f6cdf106e" alt="Popup Reading Status" width="340" /></p>
  <p><strong>06 — Bộ lọc Reading Status</strong></p>
  <p>Popup trạng thái cho phép lọc theo <strong>All statuses, Currently Reading, Planned, Finished, Unread, To Be Read, Reading Again</strong> và <strong>Hidden</strong>. Chọn một trạng thái để thu hẹp thư viện theo tình trạng đọc thay vì phải tìm thủ công.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/37042c33-97ff-4277-b2fa-9792f067648d" alt="Popup Tags and genres pin up to 4" width="340" /></p>
  <p><strong>07 — Tags & genres: ghim tối đa 4 mục</strong></p>
  <p>Danh sách tag/thể loại có phân trang. Biểu tượng dấu trang ở cạnh mỗi mục dùng để ghim/bỏ ghim; tiêu đề popup cho biết có thể ghim tối đa <strong>4</strong> mục để đưa các tag thường dùng lên khu vực truy cập nhanh.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/eb371e45-85ab-427c-812f-4c67aeef06e1" alt="Màn hình bộ sưu tập trống" width="340" /></p>
  <p><strong>08 — My Collections: trang bộ sưu tập trống</strong></p>
  <p>Khu vực <strong>My Collections</strong> hiển thị bộ sưu tập người dùng tự tạo. Ảnh minh họa một collection chưa có sách; ReadQuest báo trạng thái trống và cung cấp nút <strong>+ Add books</strong> để bắt đầu thêm sách.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/17aeeea5-937d-4adc-97c5-59c4119cda4d" alt="Popup Add books to collection" width="340" /></p>
  <p><strong>09 — Thêm nhiều sách vào Collection</strong></p>
  <p>Màn hình chọn sách cho một collection cụ thể. Chạm vào từng dòng hoặc ô chọn để thêm/bỏ chọn nhiều sách; có phân trang và nút <strong>Done (n)</strong> cho biết số sách đã chọn trước khi xác nhận.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/cc3eed33-c31a-4995-b352-a183dea75608" alt="Trang Book Details" width="340" /></p>
  <p><strong>10 — Book Details: thông tin chi tiết sách</strong></p>
  <p>Trang chi tiết hiển thị bìa, tên/tác giả, tổng số trang, phần trăm đọc, thời gian đọc, ngày bắt đầu, ngày hoàn thành, lần đọc gần nhất, dung lượng tệp và mô tả. Nhóm thao tác phía dưới gồm <strong>Open / Resume, Like, TBR, Read again, Collections, Hide</strong> và <strong>Delete file</strong>. Hãy phân biệt <strong>Hide</strong> với <strong>Delete file</strong>: thao tác xóa tệp có thể xóa sách khỏi bộ nhớ thiết bị.</p>
  
</td>
</tr>
</table>


### Quy trình thao tác thường dùng

- **Tìm sách:** nhập tên sách vào `Search books...`; dùng nút sắp xếp để thay đổi thứ tự.
- **Đổi cách hiển thị:** chọn biểu tượng Grid để xem bìa hoặc List để xem tên, tác giả và thanh tiến độ.
- **Lọc trạng thái:** mở `Reading Status` và chọn trạng thái cần xem.
- **Ghim tag/thể loại:** mở `Tags & genres`, chạm biểu tượng dấu trang ở các mục muốn ghim; tối đa 4 mục được ghim.
- **Tạo Collection:** mở `My Collections`, tạo/chọn collection, nhấn `Add books`, đánh dấu các sách rồi nhấn `Done`.
- **Xem thông tin sách:** chọn sách rồi mở `Book Details`. `Hide` và `Delete file` là hai thao tác khác nhau; chỉ dùng `Delete file` khi thực sự muốn xóa tệp sách khỏi thiết bị.

## Đọc sách và thông báo

Khi mở sách bằng KOReader, ReadQuest có thể hiển thị bảng điều khiển trong trình đọc, ghi nhận hoạt động đọc, hiện thông báo theo trang và tổng kết phiên. Các popup thành tích có thể được chụp lại bằng nút Screenshot.

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/ed57817d-c8eb-4694-b59d-52949590a9ba" alt="ReadQuest drawer trong trình đọc" width="340" /></p>
  <p><strong>11 — ReadQuest Reader Drawer</strong></p>
  <p>Bảng điều khiển xuất hiện ngay trong lúc đọc. Phần đầu hiển thị bìa, tên sách, tác giả, trang hiện tại/tổng trang và thanh tiến độ; thanh <strong>Jump to page</strong> cho phép di chuyển tới vị trí mong muốn. Hàng biểu tượng là các phím tắt thao tác trong trình đọc; phía dưới còn có Quick controls và thanh chỉnh độ sáng.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/8877b7da-993a-40d7-8538-983d83391963" alt="Bảng Quick Controls của thiết bị" width="340" /></p>
  <p><strong>12 — Quick Controls của KOReader/thiết bị</strong></p>
  <p>Ảnh này là bảng điều khiển nhanh của thiết bị/KOReader chứ không phải trang chức năng riêng của ReadQuest. Nó minh họa các tiện ích hệ thống như Wi-Fi, frontlight, night mode, xoay màn hình, LocalSend, sleep và thanh độ sáng. Bảng này xuất hiện trong ngữ cảnh Reader Drawer ở ảnh trước.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/948cd79d-ec1f-4bca-8883-b32d0dcd9023" alt="Popup Session Summary" width="340" /></p>
  <p><strong>13 — Session Summary: tổng kết phiên đọc</strong></p>
  <p>Khi kết thúc phiên đọc, popup tóm tắt tên sách, thời gian đọc, số trang đã đọc, số trang được ghi nhận và tiến độ tới mốc tiếp theo. Nút <strong>Screenshot</strong> cho phép lưu/chụp lại thẻ tổng kết; chạm tiếp để đóng popup.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/4859bb28-e4ab-47d4-98f3-685f7ff02503" alt="Popup Daily reading goal completed" width="340" /></p>
  <p><strong>14 — Thông báo hoàn thành mục tiêu ngày</strong></p>
  <p>Khi đạt mục tiêu đọc trong ngày, ReadQuest hiển thị lời chúc mừng cùng số trang mục tiêu và thời gian đọc được ghi nhận. Có nút <strong>Screenshot</strong> để lưu lại thành tích; chạm màn hình để tiếp tục.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/e6481e96-613f-4180-8ed4-b6d721cd9450" alt="Popup Reader milestone unlocked" width="340" /></p>
  <p><strong>15 — Thông báo mở khóa Reader Milestone</strong></p>
  <p>Popup thông báo một mốc đọc vừa được mở khóa. Tên mốc hiển thị theo ngôn ngữ đã chọn (ảnh minh họa: <strong>Mười trang đầu tiên</strong>); bên dưới là thông báo số mốc mới mở khóa và nút chụp ảnh thành tích.</p>
  
</td>
<td width="50%"></td>
</tr>
</table>


## Reader — Hồ sơ và tiến trình

Khu vực **Reader** tập trung vào hành trình đọc dài hạn. Từ trang Reader, bạn có thể đi đến hồ sơ cá nhân, thành tựu, lộ trình cấp bậc, báo cáo đọc, lịch, mục tiêu tuần và kế hoạch đọc.

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/d256aec3-26bb-4698-8d89-08050a83ce78" alt="Reader Profile modal" width="340" /></p>
  <p><strong>16 — Reader Profile: hồ sơ người đọc</strong></p>
  <p>Hồ sơ tổng hợp cấp bậc hiện tại, tiến độ tới mốc tiếp theo, số cấp đã vượt qua, số sách hoàn thành và tổng giờ đọc. Khu vực <strong>My Top 5 Read Books</strong> giới thiệu những sách nổi bật; <strong>Quick Stats</strong> tóm tắt số trang, ngày hoạt động, chuỗi đọc dài nhất, thành tựu, tác giả và tag. Có nút <strong>Share Reader Profile</strong> để chia sẻ hồ sơ.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/94589412-857d-447a-8dba-1b263e416eda" alt="Reader menu dashboard" width="340" /></p>
  <p><strong>17 — Reader: bảng điều hướng và tiến độ</strong></p>
  <p>Đây là trang điều hướng chính của khu vực Reader. Phần đầu hiển thị Rank và thanh tiến độ tới mốc kế tiếp; tiếp theo là mục tiêu đọc hôm nay cùng số sách hoàn thành, trang đã ghi nhận và chuỗi đọc tốt nhất. Các mục bên dưới mở <strong>Achievements & timeline, Milestone path, Reading summary, Reading calendar, Weekly reading goal, Reading plan</strong> và <strong>Advanced</strong>.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/e7acb688-fb2e-4981-bab9-7ad21f29517a" alt="Reading achievements Overview" width="340" /></p>
  <p><strong>18 — Achievements: tổng quan thành tích</strong></p>
  <p>Tab <strong>Overview</strong> gom cấp bậc người đọc, số sách hoàn thành, trang đã theo dõi, số tác giả và tag. Phần <strong>Reading Highlights</strong> nêu các kỷ lục như số trang trong một ngày, chuỗi đọc dài nhất, tổng thời gian, sách dài nhất và tag nổi bật. Hai thao tác ở cuối là <strong>Share achievement card</strong> và <strong>Sync KOReader history</strong>. Thanh tab phía trên còn có <strong>Achievements</strong> và <strong>Timeline</strong>; ảnh này đang mở Overview.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/93699268-c6b7-43cd-a7ad-2bf3ac24377a" alt="Reading achievements Books milestones" width="340" /></p>
  <p><strong>19 — Achievements: mốc theo số sách</strong></p>
  <p>Tab <strong>Achievements</strong> liệt kê các cột mốc số sách đã hoàn thành (ví dụ 1, 5, 10, 25, 50, 100, 250, 500). Thanh tiến độ và số đếm cho biết tiến trình hiện tại; dấu kiểm cho biết mốc đã đạt. Danh sách có phân trang và tổng số thành tựu đã mở khóa.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/021db863-3d3a-476a-97e2-edddd6893cfc" alt="Reading achievements Reading streak milestones" width="340" /></p>
  <p><strong>20 — Achievements: chuỗi ngày đọc liên tiếp</strong></p>
  <p>Trang thành tựu này tập trung vào <strong>Reading streak</strong>: các mốc 7, 14, 30, 60, 100, 180, 365 và 500 ngày liên tiếp. Thanh tiến độ cùng số ngày hiện có giúp theo dõi mục tiêu duy trì thói quen đọc lâu dài.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/4aeadbb9-8710-49a4-93b8-c72761e4e502" alt="Reader milestone path" width="340" /></p>
  <p><strong>21 — Reader Milestone Path: lộ trình cấp bậc</strong></p>
  <p>Lộ trình cho biết tổng số sách đã hoàn thành, cấp bậc hiện tại và mốc kế tiếp. Các cấp tiếp theo được gắn với số sách cần hoàn tất; thanh tiến độ giúp biết còn bao nhiêu cuốn để đạt danh hiệu kế tiếp. Danh sách có nhiều trang để xem toàn bộ lộ trình.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/61316e51-7ac6-42e5-a7b6-ba25af86ba25" alt="Reading summary monthly" width="340" /></p>
  <p><strong>22 — Reading Summary: thống kê theo tháng</strong></p>
  <p>Chọn tab <strong>Month</strong> để xem số trang, thời gian đọc, số ngày hoạt động và số sách hoàn thành trong tháng. Danh sách phía dưới chia theo từng cuốn, kèm ngày ghi nhận, số trang, thời lượng và khung giờ đọc; có phân trang, nút xuất thẻ thành tích và lối tắt sang Reading Calendar. Thanh tab cũng có chế độ <strong>Week</strong>, nhưng bộ ảnh không có ảnh chụp phần nội dung của tab này.</p>
  
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/f82f1865-5d40-4964-b6b4-aec918431dbf" alt="Reading summary yearly" width="340" /></p>
  <p><strong>23 — Reading Summary: thống kê theo năm</strong></p>
  <p>Tab <strong>Year</strong> tổng hợp dữ liệu trong cả năm: tổng trang, thời gian đọc, ngày hoạt động và số sách hoàn thành. Danh sách sách của năm có cách trình bày tương tự báo cáo tháng; dùng nút mũi tên để chuyển kỳ và phân trang danh sách.</p>
  
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/1ab146e0-beae-4390-933d-58678035e972" alt="Reading Calendar heatmap" width="340" /></p>
  <p><strong>24 — Reading Calendar: lịch hoạt động đọc</strong></p>
  <p>Lịch dạng heatmap dùng các sắc độ để biểu thị ngày đọc ít, vừa, nhiều và ngày hoàn thành mục tiêu. Chọn một ngày để xem chi tiết số trang, thời gian đọc, trạng thái đạt mục tiêu và danh sách sách đã đọc trong ngày đó.</p>
  
</td>
<td width="50%" valign="top">
    <p align="center"><img src="https://github.com/user-attachments/assets/77721ccd-9e45-45e4-ab07-669e7e1f4d85" alt="Reading Plans and TBR" width="340"/></p>
  <p><strong>25 — Reading Plans: kế hoạch và danh sách TBR</strong></p>
  <p>Màn hình có hai tab <strong>Plans</strong> và <strong>To Be Read (TBR)</strong>. Ba chỉ số trên đầu cho biết số kế hoạch đang hoạt động, số kế hoạch quá hạn và số sách còn trong danh sách đọc. Có thể thêm sách đang mở vào TBR hoặc chọn một sách đã được ReadQuest theo dõi để bắt đầu lập kế hoạch.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/bb38b2b8-c0e4-4b57-b138-f09a8148412b" alt="Weekly reading goal" width="340" /></p>
  <p><strong>26 — Weekly Reading Goal: mục tiêu đọc tuần</strong></p>
  <p>Màn hình theo dõi tổng số trang so với mục tiêu tuần, số ngày đọc tích cực, số sách hoàn thành và thời gian được ghi nhận. Mục tiêu tuần được tính dựa trên mục tiêu trang/ngày. Đây là <strong>hướng dẫn theo dõi cá nhân</strong>, không phải Weekly Challenge và không phải một nhiệm vụ nhận thưởng.</p>
  
</td>
<td width="50%"></td>
</tr>
</table>


## Mục tiêu và thử thách

ReadQuest có hai chức năng theo tuần với mục đích khác nhau:

- **Weekly reading goal** là bảng theo dõi mục tiêu tuần được tính từ mục tiêu trang/ngày. Đây là công cụ tự theo dõi, không phải thử thách nhận thưởng.
- **Weekly Challenge** là thử thách riêng. Popup đưa ra một nhóm điều kiện trong tuần và cho phép chọn **Accept** hoặc **Skip**. Trong ảnh minh họa, điều kiện gồm 150 trang được ghi nhận, 5 ngày đọc khác nhau, ít nhất 3 sách và đạt mục tiêu ngày ít nhất 2 ngày. Popup cũng ghi rõ Reader mode chỉ theo dõi tiến độ đọc, không có EXP, Bosses hoặc RPG items.

### Dùng Weekly Challenge cùng giao diện KOReader hoặc plugin giao diện khác

ReadQuest có thể hiển thị lời mời Weekly Challenge trên nhiều giao diện khác nhau. Nếu bạn muốn tiếp tục dùng giao diện của plugin khác thay vì giao diện tùy chỉnh ReadQuest UX, hãy vào **Reader → Advanced** và tắt công tắc **ReadQuest UX**. Khi tắt, giao diện ReadQuest UX được vô hiệu hóa và ReadQuest chuyển sang chế độ **chỉ giữ lại tính năng Weekly Challenge**. Popup thử thách vẫn hoạt động, cho phép bạn dùng **BookShelf, ZenOS, SimpleUI** hoặc giao diện/plugin khác làm giao diện chính.

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/43344d31-c42b-408e-af89-855dd07a7c74" alt="Weekly challenge popup in ReadQuest library" width="340" /></p>
  <p><strong>27 — Weekly Challenge: lời mời trong Book Collection</strong></p>
  <p>Popup giới thiệu thử thách tuần mới, hiển thị thời gian áp dụng và bốn điều kiện trong ảnh: đọc 150 trang được ghi nhận, đọc trong 5 ngày khác nhau, đọc ít nhất 3 cuốn sách và đạt mục tiêu trang/ngày ít nhất 2 ngày. Chọn <strong>Accept challenge</strong> để tham gia hoặc <strong>Skip this week</strong> để bỏ qua.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/83886d2d-61fe-4fe2-a433-5acb864d00e6" alt="Weekly challenge popup over KOReader file browser" width="340" /></p>
  <p><strong>28 — Weekly Challenge trên màn hình duyệt tệp KOReader</strong></p>
  <p>Cùng popup thử thách tuần được hiển thị khi đang ở trình duyệt tệp mặc định của KOReader. Bạn có thể chấp nhận hoặc bỏ qua ngay tại đây mà không cần quay lại Book Collection.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/a5ad59e3-34f1-476d-a6e8-980e4e7898ad" alt="Weekly Challenge displayed with BookShelf plugin" width="340" /></p>
  <p><strong>29 — Weekly Challenge trên giao diện BookShelf</strong></p>
  <p>Ví dụ Weekly Challenge xuất hiện khi đang sử dụng plugin giao diện <strong>BookShelf</strong>. Khi ReadQuest UX đã tắt, ReadQuest không cần thay thế giao diện BookShelf; popup thử thách vẫn có thể hiển thị phía trên giao diện hiện tại để bạn Accept hoặc Skip.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/ff392064-07f4-437a-882c-4ec9f2a0419d" alt="Weekly Challenge displayed with ZenOS" width="340" /></p>
  <p><strong>30 — Weekly Challenge trên giao diện ZenOS</strong></p>
  <p>Ví dụ tích hợp với <strong>ZenOS</strong>. Weekly Challenge được hiển thị trên trang chủ ZenOS mà không cần chuyển sang giao diện ReadQuest UX. Người dùng vẫn có thể tham gia hoặc bỏ qua thử thách ngay trong popup.</p>
</td>
</tr>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/1b2f56b1-0cc6-4af3-b7a1-6419798fca91" alt="Weekly Challenge displayed in SimpleUI Currently Reading" width="340" /></p>
  <p><strong>31 — Weekly Challenge trên mục Currently Reading của SimpleUI</strong></p>
  <p>Ví dụ Weekly Challenge xuất hiện trong khu vực <strong>Currently Reading</strong> của <strong>SimpleUI</strong>. Đây vẫn là cùng một thử thách và cùng nhóm điều kiện; ReadQuest chỉ hiển thị lời mời trên giao diện bạn đang sử dụng.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/beab8721-3f85-4f85-8163-5df08a066b3b" alt="Advanced settings with ReadQuest UX disabled" width="340" /></p>
  <p><strong>32 — Advanced Settings: tắt ReadQuest UX để dùng giao diện khác</strong></p>
  <p>Tắt công tắc <strong>ReadQuest UX</strong> để vô hiệu hóa giao diện tùy chỉnh của ReadQuest. ReadQuest chuyển sang chế độ <strong>chỉ giữ lại tính năng Weekly Challenge</strong>; popup thử thách vẫn hoạt động trên nền giao diện của <strong>BookShelf, ZenOS, SimpleUI</strong> hoặc plugin giao diện khác mà bạn chọn. Khi UX tắt, hai mục cấu hình riêng của giao diện ReadQuest là <strong>Quick controls</strong> và <strong>Home & Navigation</strong> sẽ không còn hiển thị.</p>
</td>
</tr>
</table>

## Cài đặt và sao lưu

Mở **Reader → Advanced** hoặc nút Settings để vào trang cấu hình. Các tùy chọn nhìn thấy trong bản 3.5.66 gồm:

- **Language:** chọn ngôn ngữ giao diện.
- **ReadQuest UX:** bật/tắt giao diện tùy chỉnh của ReadQuest. Khi tắt, giao diện ReadQuest UX được vô hiệu hóa và ReadQuest chỉ giữ lại tính năng **Weekly Challenge**, để dùng cùng BookShelf, ZenOS, SimpleUI hoặc plugin giao diện khác. Khi bật, hai mục `Quick controls` và `Home & Navigation` xuất hiện để cấu hình giao diện ReadQuest.
- **Show reading progress on status bar:** hiển thị tiến độ đọc trên thanh trạng thái.
- **Notify when turning a page:** bật/tắt thông báo khi lật trang.
- **End-of-session summary:** bật/tắt popup tổng kết khi kết thúc phiên.
- **Hide book titles and authors:** ẩn tên sách và tác giả trong các khu vực có hỗ trợ.
- **Notification display duration:** điều chỉnh thời gian hiển thị thông báo.
- **Minimum time per page:** đặt thời gian tối thiểu cho một trang được ghi nhận.
- **Daily reading goal:** đặt mục tiêu số trang đọc mỗi ngày.
- **Backup:** mở màn hình sao lưu; **Data from KOReader** và **Reset** là các thao tác riêng, hãy kiểm tra kỹ trước khi sử dụng.

<table>
<tr>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/3ebf1545-ddf4-4628-952c-ee72868d00d9" alt="Advanced settings with ReadQuest UX enabled" width="340" /></p>
  <p><strong>33 — Advanced Settings: ReadQuest UX bật</strong></p>
  <p>Trang cài đặt nâng cao hiển thị lựa chọn ngôn ngữ và công tắc <strong>ReadQuest UX</strong>. Khi UX bật, có thêm hai mục <strong>Quick controls</strong> và <strong>Home & Navigation</strong> để cấu hình. Các tùy chọn khác gồm hiển thị tiến độ trên status bar, thông báo khi lật trang, tổng kết cuối phiên, ẩn tên sách/tác giả, thời lượng thông báo, thời gian tối thiểu mỗi trang và mục tiêu đọc hằng ngày. Các nút cuối trang gồm Update, Backup, Data from KOReader và Reset. Ảnh ghi nhận phiên bản <strong>3.5.66</strong>.</p>
</td>
<td width="50%" valign="top">
  <p align="center"><img src="https://github.com/user-attachments/assets/4ec40bf0-38a7-47ab-b77c-9ff51493e743" alt="Backup and Restore screen" width="340" /></p>
  <p><strong>34 — Backup & Restore: sao lưu ngoại tuyến</strong></p>
  <p>Tạo bản sao lưu cục bộ của tiến độ, cài đặt, lịch đọc và lịch sử phiên đọc bằng nút <strong>Create Backup Now</strong>. Ảnh cho biết thư mục lưu là <code>./settings/readquest_backups</code>; có thể sao chép các tệp <code>.rqbackup</code> sang máy tính/thiết bị khác và đặt lại vào đúng thư mục để khôi phục. ReadQuest giữ lại 20 bản sao lưu mới nhất.</p>
</td>
</tr>
</table>


### Sao lưu và khôi phục

1. Mở **Advanced → Backup**.
2. Chọn **Create Backup Now** để tạo bản sao lưu.
3. Sao chép tệp `.rqbackup` trong `./settings/readquest_backups` ra máy tính hoặc thiết bị khác để lưu trữ an toàn.
4. Khi cần khôi phục, đặt tệp sao lưu trở lại thư mục trên rồi sử dụng chức năng khôi phục trong màn hình Backup & Restore.

ReadQuest giữ tối đa 20 bản sao lưu mới nhất trong thư mục này. Nên sao lưu trước khi cập nhật plugin, chuyển thiết bị hoặc thực hiện thao tác Reset.

## Ghi chú

- Số liệu thống kê phụ thuộc vào lịch sử ReadQuest/KOReader mà thiết bị đang lưu. Những phiên bản hoặc nguồn dữ liệu cũ có thể không có đầy đủ mọi trường thống kê.
- Khi muốn chỉ dùng tính năng Weekly Challenge cùng giao diện BookShelf, ZenOS, SimpleUI hoặc plugin giao diện khác, hãy tắt `ReadQuest UX` trong Advanced Settings.
- Ảnh Quick Controls là giao diện điều khiển hệ thống của KOReader/thiết bị, không phải màn hình quản lý độc lập của ReadQuest.
- Nếu gặp lỗi, vui lòng gửi kèm phiên bản KOReader, phiên bản ReadQuest, model thiết bị và log liên quan tại [GitHub Issues](https://github.com/mrHizen/readquest.koplugin/issues).

---

**ReadQuest for KOReader** · [GitHub Repository](https://github.com/mrHizen/readquest.koplugin) · Version giao diện trong ảnh: **3.5.66**

---

## Điểm nổi bật

- **Book Collection — Thư viện sách:** duyệt thư viện KOReader bằng bìa sách, bố cục lưới hoặc danh sách, tìm kiếm, sắp xếp, bộ lọc và trang chi tiết sách.
- **Reader Passport — Hồ sơ hành trình đọc:** cấp bậc người đọc, cột mốc đọc, thành tựu, dòng thời gian sách đã hoàn thành và thẻ hồ sơ có thể chia sẻ.
- **Lịch sử và phân tích hoạt động đọc:** tổng số trang và thời gian đọc, lịch sử phiên đọc, ngày hoạt động, lịch đọc, tốc độ đọc và báo cáo theo tuần/tháng/năm.
- **Kế hoạch đọc và TBR:** duy trì danh sách sách muốn đọc, đặt hạn hoàn thành cho từng cuốn và theo dõi tiến độ cần đạt.
- **Thử thách đọc hằng tuần:** mục tiêu dành cho người đọc, dựa trên số trang, số ngày đọc tích cực, số sách và mục tiêu hằng ngày.
- **Nhập lịch sử KOReader Statistics:** sử dụng lịch sử đọc sẵn có trong cơ sở dữ liệu Statistics của KOReader mà không ghi hoặc sửa cơ sở dữ liệu đó.
- **Điều khiển có thể tùy chỉnh:** Quick Controls, phím tắt điều hướng, tiến độ trên thanh trạng thái, thông báo và tùy chọn đọc.
- **Sao lưu cục bộ và cập nhật:** tạo/khôi phục bản sao lưu ReadQuest và kiểm tra bản phát hành từ repository GitHub của dự án.

## ReadQuest 3.5.xx thay đổi gì so với bản cổ điển v3.4.0?

Bản v3.4.0 cổ điển giới thiệu ReadQuest như một trò chơi RPG dành cho việc đọc sách. Vòng lặp chính xoay quanh EXP, cấp độ, EXP thưởng khi hoàn thành mục tiêu ngày và hệ số nhân chuỗi ngày đọc, chiến đấu với Boss đại diện cho từng cuốn sách, vật phẩm rơi ngẫu nhiên, kho đồ/cúp và thành tựu RPG.

ReadQuest 3.5.xx chuyển sang một hướng phát triển khác:

| Hạng mục | Trải nghiệm cổ điển v3.4.0 | ReadQuest 3.5.xx |
|---|---|---|
| Trọng tâm | Tiến trình RPG được phủ lên hoạt động đọc | Lịch sử đọc thực tế và quản lý thư viện |
| Trang chủ | Bảng điều khiển nhân vật và màn hình trò chơi | Book Collection |
| Tiến trình | EXP, cấp độ, hệ số chuỗi ngày đọc, phần thưởng Boss | Cấp bậc người đọc dựa trên số sách hoàn thành và các mốc số trang |
| Tương tác với sách | Xem mỗi cuốn sách như một trận Boss | Duyệt, tìm kiếm, lọc, sửa metadata, tổ chức và theo dõi sách |
| Phần thưởng | Chiến thắng Boss, vật phẩm ngẫu nhiên, kho đồ, cúp | Thành tựu người đọc, cột mốc, thử thách đọc tuần và báo cáo tổng kết |
| Tổ chức việc đọc | Chủ yếu dựa trên tiến trình trò chơi và thành tựu | Danh sách TBR, bộ sưu tập tùy chỉnh, tag, series và kế hoạch đọc |
| Thống kê | Tổng kết kiểu RPG và EXP theo phiên | Trang đã đọc, thời gian, phiên đọc, ngày hoạt động, tốc độ và xu hướng theo kỳ |
| Dữ liệu KOReader | Trạng thái đọc/trò chơi riêng của ReadQuest | Có thể đọc lịch sử Statistics có sẵn của KOReader để xây dựng Reader Passport |

Đây là bản phát hành **chỉ dành cho Reader**. EXP, trận Boss, vật phẩm, kho đồ và hệ thống tiến trình Gamer/RPG cũ không còn thuộc trải nghiệm Reader Passport hiện tại. Cấp bậc người đọc mới dựa trên số sách đã hoàn thành thay vì EXP tích lũy. Thử thách tuần là mục tiêu đọc sách, không phải vòng lặp phần thưởng RPG.

### Lưu ý quan trọng khi nâng cấp

Khi nâng cấp bản Gamer/RPG cũ lên 3.5.xx, ReadQuest di chuyển dữ liệu đọc tương thích và loại bỏ các trường tiến trình Gamer/RPG cũ khỏi **kho dữ liệu riêng của ReadQuest**. Tổng số liệu và lịch sử đọc, phiên đọc, kế hoạch đọc, dữ liệu TBR và metadata Book Collection sẽ được giữ lại nếu tương thích với mô hình dữ liệu Reader.

**EXP, Boss, vật phẩm, kho đồ và tiến trình thành tựu RPG cũ sẽ không được chuyển thành tiến trình Reader Passport.** Hãy sao lưu dữ liệu ReadQuest trước khi nâng cấp nếu bạn muốn giữ một bản sao trạng thái của bản cài đặt cũ.

Quá trình di chuyển dữ liệu không sửa cơ sở dữ liệu Statistics của KOReader, DocSettings riêng của từng sách hoặc các tệp sách gốc.

---

## Các tính năng

### 1. Book Collection — Quản lý thư viện

Book Collection là màn hình chính của ReadQuest, cung cấp giao diện thư viện dựa trên các sách mà KOReader có thể truy cập.

- Duyệt bìa sách theo bố cục **lưới** hoặc **danh sách**.
- Tìm kiếm theo thông tin sách và sắp xếp thư viện bằng các trường dữ liệu hiện có.
- Lọc theo trạng thái đọc, sách yêu thích, TBR, sách muốn đọc lại, tác giả, thể loại/tag, series và bộ sưu tập tùy chỉnh.
- Mở trang chi tiết để xem metadata và tiến độ đọc hiện có của sách.
- Chỉnh sửa metadata riêng trong ReadQuest như tên sách, tác giả, tag, thể loại và series mà không đổi tên tệp sách gốc.
- Đánh dấu sách yêu thích, thêm vào TBR, đánh dấu để đọc lại, ẩn khỏi chế độ xem thông thường hoặc thêm vào một hay nhiều bộ sưu tập tùy chỉnh.
- Tạo, đổi tên và xóa bộ sưu tập tùy chỉnh. Bộ sưu tập chỉ là nhãn dùng để tổ chức; nó không di chuyển hoặc xóa các sách bên trong.
- Phát hiện thay đổi trong thư viện và làm mới chỉ mục Book Collection.

**Xóa một bộ sưu tập không xóa sách.** Thao tác này chỉ xóa bộ sưu tập và các liên kết thành viên của nó trong ReadQuest. Xóa tệp sách thật là thao tác riêng, phải được thực hiện rõ ràng trong giao diện quản lý sách.

ReadQuest cũng loại trừ các ảnh thẻ ngủ được tạo bởi phiên bản cũ khỏi chế độ xem Book Collection. Các tệp ảnh cũ đó vẫn được giữ nguyên; quá trình dọn dẹp này không xóa tệp của người dùng.

### 2. Reader Passport — Hồ sơ hành trình đọc

Reader Passport biến hoạt động đọc thành hồ sơ đọc cá nhân thay vì bảng thông tin nhân vật RPG.

- Cấp bậc người đọc tăng theo số sách đã hoàn thành.
- Các cột mốc trang ghi nhận những mốc đọc tích lũy.
- Thành tựu đọc lưu lại các thành tích và cột mốc được chọn.
- Dòng thời gian sách đã hoàn thành hiển thị các cuốn sách và ngày hoàn thành được ReadQuest ghi nhận. Bìa sách được hiển thị khi tìm thấy sách tương ứng trên thiết bị.
- Tổng quan hồ sơ tập hợp số sách hoàn thành, số trang, thời gian, ngày hoạt động và các chỉ số đọc khác.
- Xuất thẻ Reader Passport dưới dạng ảnh để chia sẻ hồ sơ đọc khi cần.

Thẻ hồ sơ xuất ra là tính năng chia sẻ thủ công. **ReadQuest 3.5.xx không cung cấp tính năng màn hình chờ tùy chỉnh và không tự tạo ảnh hồ sơ khi thiết bị chuyển sang chế độ ngủ.**

Trong 3.5.xx, phần tích hợp màn hình chờ tùy chỉnh đã ngừng hoạt động. Nếu phiên bản ReadQuest cũ từng thay đổi cài đặt màn hình chờ của KOReader, quá trình nâng cấp sẽ cố gắng khôi phục cài đặt KOReader trước đó mà không ghi đè một giá trị khác mà bạn đã tự chọn sau này.

### 3. Lịch sử đọc và phân tích thống kê

ReadQuest ghi nhận các phiên đọc và tổng hợp hoạt động đọc theo thời gian.

Tùy thuộc vào lịch sử hiện có, phần phân tích có thể bao gồm:

- Số trang đã đọc và thời gian đọc.
- Lịch sử phiên đọc và chi tiết từng phiên.
- Ngày đọc tích cực, trạng thái hoàn thành mục tiêu ngày và chuỗi ngày đọc liên tiếp.
- Tốc độ đọc trung bình và mức độ duy trì thói quen đọc.
- Lịch đọc dựa trên hoạt động hằng ngày.
- Báo cáo theo tuần, tháng và năm.
- Thống kê theo từng cuốn sách như số trang và thời gian đọc, cùng khung giờ đọc thường xuyên nhất khi dữ liệu phiên đọc có đủ thông tin.
- So sánh giữa các kỳ và xu hướng hoạt động đọc theo số trang.

Biểu đồ xu hướng mô tả hoạt động đọc đã được ghi nhận (ví dụ số trang đọc theo thời gian). Chúng không đo lường mức độ yêu thích hay cảm nhận chủ quan của người đọc.

### 4. Lịch sử KOReader Statistics

ReadQuest có thể sử dụng dữ liệu sẵn có từ cơ sở dữ liệu cục bộ `statistics.sqlite3` của KOReader để xây dựng lịch sử Reader Passport. Tính năng này hữu ích khi bạn đã đọc sách trước khi cài đặt hoặc nâng cấp ReadQuest.

- Quá trình nhập đọc cơ sở dữ liệu Statistics hiện có; không ghi hoặc sửa cơ sở dữ liệu đó.
- Lịch sử có sẵn được đối chiếu với thông tin sách cục bộ của ReadQuest khi có thể.
- Các định dạng không được hỗ trợ hoặc bị loại trừ có thể không được tính vào số sách hoàn thành trong Reader Passport.
- Nếu không thể ghép một bản ghi với sách một cách đáng tin cậy, ReadQuest sẽ không tự suy đoán kết quả ghép.

Lượng dữ liệu lịch sử có thể sử dụng phụ thuộc vào những gì KOReader đã ghi lại và việc có thể xác định đúng cuốn sách liên quan hay không.

### 5. Kế hoạch đọc và TBR

- Thêm sách vào danh sách **To Be Read (TBR)**.
- Tạo kế hoạch đọc cho một cuốn sách và đặt ngày dự kiến hoàn thành.
- Theo dõi trang hiện tại và tiến độ kế hoạch.
- Ước tính số trang cần đọc mỗi ngày để kịp hạn khi có đủ thông tin.
- Hoàn thành hoặc hủy kế hoạch khi ưu tiên đọc của bạn thay đổi.

Mục TBR và kế hoạch đọc là metadata của ReadQuest. Chúng không di chuyển, đổi tên hoặc sao chép các tệp sách thực tế.

### 6. Thử thách đọc hằng tuần

Các thử thách hằng tuần dành cho người đọc sử dụng hoạt động đọc đã được ReadQuest ghi nhận. Các mục tiêu chính gồm:

- Đọc một số trang mục tiêu trong tuần.
- Đọc trong một số ngày mục tiêu.
- Đọc nhiều cuốn sách trong tuần.
- Hoàn thành mục tiêu đọc hằng ngày trong nhiều ngày.

Màn hình tiến độ và tổng kết tuần giúp bạn xem lại hoạt động đọc trong tuần. Hệ thống thử thách Reader-only không sử dụng trận Boss, vật phẩm hoặc phần thưởng EXP.

### 7. ReadQuest UX và tùy chỉnh giao diện

- Giao diện đơn sắc tùy chỉnh, được thiết kế để dễ đọc trên màn hình e-ink.
- Tích hợp ReadQuest UX với KOReader theo cấu hình.
- Quick Controls cho các thao tác KOReader/thiết bị được hỗ trợ.
- Phím tắt điều hướng có thể tùy chỉnh tới các công cụ và plugin KOReader khả dụng.
- Tùy chọn hiển thị tiến độ đọc trong khu vực trạng thái của KOReader.
- Cấu hình thông báo khi lật trang và popup tổng kết cuối phiên.
- Tùy chọn đọc như mục tiêu số trang mỗi ngày và ngưỡng thời gian để ghi nhận trang đọc.
- Chọn ngôn ngữ giao diện hoặc tự động phát hiện ngôn ngữ.

Các ngôn ngữ giao diện được tích hợp: **English, Vietnamese, French, Japanese, Chinese và Korean**.

Khả năng sử dụng Quick Controls liên quan đến phần cứng (ví dụ đèn nền hoặc ánh sáng vàng) phụ thuộc vào thiết bị và bản dựng KOReader.

### 8. Sao lưu và cập nhật

- Tạo bản sao lưu ReadQuest cục bộ và khôi phục bản sao lưu trước đó ngay trong plugin.
- Chức năng khôi phục kiểm tra tính hợp lệ của bản sao lưu trước khi áp dụng, đồng thời tạo một bản sao lưu an toàn của trạng thái hiện tại.
- Dùng trình cập nhật tích hợp để kiểm tra các bản phát hành trên GitHub của dự án hoặc cài đặt bản phát hành thủ công.

Trình cập nhật cần kết nối mạng khi kiểm tra hoặc tải bản phát hành. Các bản ghi đọc thông thường và trạng thái plugin được lưu cục bộ trong khu vực dữ liệu/cài đặt của KOReader.

---

## Cài đặt

1. Tải gói phát hành `ReadQuest-3.5.xx.zip`.
2. Giải nén tệp lưu trữ.
3. Sao chép toàn bộ thư mục `readquest.koplugin` vào thư mục `plugins` của KOReader. Cấu trúc sau khi sao chép sẽ như sau:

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

4. Khởi động lại KOReader.
5. Mở ReadQuest từ menu plugin/công cụ của KOReader. Bạn cũng có thể cấu hình để ReadQuest tự mở khi khởi động.

Vị trí thư mục `plugins` phụ thuộc vào cách cài KOReader và thiết bị. Không đặt thư mục plugin bên trong một thư mục `readquest.koplugin` lồng nhau khác.

## Cập nhật từ phiên bản cũ

1. Sao lưu dữ liệu ReadQuest bằng công cụ sao lưu trong plugin hoặc tạo bản sao thư mục dữ liệu/cài đặt của KOReader.
2. Đóng KOReader.
3. Thay thế toàn bộ thư mục `readquest.koplugin` cũ bằng thư mục từ bản phát hành mới. Không xóa thư mục dữ liệu/cài đặt của KOReader.
4. Khởi động KOReader và để quá trình di chuyển dữ liệu hoàn tất.

Khi nâng cấp từ trải nghiệm Gamer/RPG cũ, hãy đọc mục **Lưu ý quan trọng khi nâng cấp** ở trên: tiến trình RPG cũ được chủ động loại bỏ khỏi kho dữ liệu ReadQuest, trong khi các bản ghi đọc và metadata thư viện tương thích được giữ lại.

## Lưu trữ dữ liệu và quyền riêng tư

- ReadQuest lưu cấu hình, bản ghi đọc, kế hoạch, mục TBR, metadata Book Collection và bản sao lưu riêng tại khu vực dữ liệu/cài đặt của KOReader.
- Book Collection lập chỉ mục các tệp thư viện cục bộ và đọc metadata/bìa sách khi cần. Plugin không di chuyển hoặc sao chép sách chỉ để tổ chức thư viện.
- Lịch sử KOReader Statistics được đọc từ cơ sở dữ liệu cục bộ `statistics.sqlite3`; ReadQuest không ghi vào cơ sở dữ liệu này.
- Xóa bộ sưu tập tùy chỉnh chỉ xóa bộ sưu tập và các bản ghi liên kết thành viên. Thao tác này không xóa các sách bên trong.
- Trình cập nhật tích hợp kết nối tới GitHub khi bạn kiểm tra hoặc tải bản cập nhật.
- Các tính năng đọc của ReadQuest không yêu cầu tài khoản ReadQuest hoặc dịch vụ đám mây do ReadQuest vận hành.

## Khắc phục sự cố

- **ReadQuest không xuất hiện trong KOReader:** kiểm tra tên thư mục là `readquest.koplugin`, thư mục nằm trực tiếp trong `plugins` của KOReader và có `_meta.lua` cùng các tệp mã nguồn Lua. Khởi động lại KOReader sau khi cài đặt.
- **Không tìm thấy sách trong Book Collection:** xác nhận KOReader có thể mở tệp và tệp nằm tại vị trí được thư viện KOReader hiện tại lập chỉ mục. Sau đó dùng thao tác làm mới Book Collection.
- **Thống kê lịch sử không đầy đủ:** kiểm tra KOReader có ghi các phiên đọc vào cơ sở dữ liệu Statistics hay không. ReadQuest không thể khôi phục lịch sử mà KOReader chưa lưu hoặc không thể ghép nối đáng tin cậy.
- **Thiếu bìa hoặc trường metadata:** một số định dạng/tệp không cung cấp đầy đủ metadata. Bạn có thể chỉnh sửa metadata riêng của ReadQuest khi giao diện có hỗ trợ thao tác đó.
- **Cập nhật không thành công:** cài bản phát hành thủ công và kiểm tra thư mục plugin đã được thay thế hoàn toàn, không bị đặt lồng bên trong thư mục cũ.

Khi báo lỗi, hãy cung cấp phiên bản KOReader, thiết bị/firmware, phiên bản ReadQuest, các bước tái hiện và log KOReader liên quan. Hãy xóa tên sách hoặc đường dẫn tệp mang tính cá nhân khỏi log trước khi chia sẻ công khai nếu bạn không muốn tiết lộ chúng.

## Tệp dự án

- [`LICENSE`](LICENSE) — giấy phép của dự án.
- [`icon_pack_LICENSES.txt`](icon_pack_LICENSES.txt) — thông báo giấy phép cho các tài nguyên biểu tượng đi kèm.

## Ghi công

ReadQuest được xây dựng cho [KOReader](https://koreader.rocks/). Xin cảm ơn dự án KOReader và các cộng tác viên mã nguồn mở đã tạo nên nền tảng cho plugin này.

---

**ReadQuest 3.5.xx — người bạn đồng hành đọc sách, tập trung vào thư viện, lịch sử đọc và cuốn sách tiếp theo của bạn.**


---

<details>
<summary><strong>Tài liệu lưu trữ — ReadQuest v3.4.0 (phiên bản RPG cổ điển)</strong></summary>

## Tài liệu lưu trữ: ReadQuest v3.4.0 — phiên bản trò chơi RPG

[Phát hành lưu trữ v3.4.0](https://github.com/mrHizen/readquest.koplugin/releases#release-v3.4.0)

<p align="center">
  <img width="1264" height="848" alt="ReadQuest classic RPG edition" src="https://github.com/user-attachments/assets/a8e73474-c5a1-44ae-88cd-6ed590041ca3" />
</p>

> **Lưu ý:** Đây là tài liệu của phiên bản ReadQuest v3.4.0 cũ, sử dụng cơ chế RPG. EXP, Boss, vật phẩm, kho đồ và tiến trình RPG trong phần này không còn thuộc trải nghiệm Reader của ReadQuest 3.5.xx hiện tại.

### Ảnh chụp màn hình v3.4.0

<table>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/278b3b9c-8552-40d6-8425-4ca452757428" alt="ReadQuest Popup" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/21ec5261-2816-465e-ada1-85fc00c08876" alt="ReadQuest Popup" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/6c55cff7-9d59-425f-b1c3-8f1d698a48cf" alt="KOReader Reader" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/55909bd5-564d-4c3a-8a62-7408e14f07ba" alt="ReadQuest Popup" width="240" /></td>
  </tr>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/fd924c55-dce0-491f-934e-e223bac59b28" alt="ReadQuest Dashboard" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/458c48b2-8646-4184-9ae0-195d7c68b930" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/d5b61f4e-9e0d-48c6-af99-1b3af93bf4fd" alt="ReadQuest Screen" width="240" /></td>
  </tr>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/364f6066-612f-43b9-be39-9b397c3b4167" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/23f865a6-214a-43e1-9ac1-573e6be3b368" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/ba0c8176-fddb-4b5c-8da5-c342dcfdf9d2" alt="ReadQuest Screen" width="240" /></td>
  </tr>
  <tr>
    <td align="center"><img src="https://github.com/user-attachments/assets/7b453bf3-cde9-460e-84db-6fd933960f70" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/7e072533-5db0-4f72-8ff2-92a450acef3f" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/73e61075-9424-4b23-92ac-3b66646841eb" alt="ReadQuest Screen" width="240" /></td>
    <td align="center"><img src="https://github.com/user-attachments/assets/fd4d7845-eef4-4033-9794-318c15b1fe06" alt="ReadQuest Screen" width="240" /></td>
  </tr>
</table>

### Các tính năng của phiên bản RPG

#### EXP, cấp độ và danh hiệu được bản địa hóa

- Nhận **10 EXP cơ bản cho mỗi trang được ghi nhận**.
- ReadQuest sử dụng kiểm tra thời gian lật trang nhằm hạn chế việc đọc lướt hoặc cố tình farm EXP. Một trang chỉ được ghi nhận khi đã đạt thời gian đọc tối thiểu được cấu hình và có bước tiến nhỏ về phía trước; lật trang quá nhanh, nhảy qua nhiều trang hoặc để thiết bị không hoạt động trong thời gian dài sẽ không được tính.
- Tích lũy EXP để lên cấp. Lượng EXP cần thiết tăng theo từng cấp.
- Mở khóa tám danh hiệu ở các cấp **1, 5, 10, 15, 25, 35, 45 và 55**.
- Tên danh hiệu được bản địa hóa theo ngôn ngữ và bối cảnh văn hóa đã chọn. Ví dụ, tiếng Anh sử dụng *Novice → Apprentice → Scholar → Scribe → Master → Sage → Archmage → Grandmaster*, còn tiếng Việt sử dụng các danh hiệu lấy cảm hứng từ hệ thống khoa cử Nho học truyền thống.

#### Nhiệm vụ ngày, mục tiêu và chuỗi ngày đọc

- Đặt mục tiêu đọc mỗi ngày. Mặc định là **20 trang được ghi nhận/ngày**; có thể điều chỉnh từ 5 đến 300 trang.
- Hoàn thành mục tiêu để nhận EXP thưởng và kéo dài chuỗi ngày đọc liên tiếp.
- Nhận thêm **5% EXP trang cho mỗi ngày trong chuỗi**, tối đa **50%**.
- Theo dõi tiến độ hôm nay, số trang còn thiếu và chuỗi đọc hiện tại từ bảng điều khiển nhân vật chính.

#### Boss sách và tiến độ đọc

- Mỗi cuốn sách trở thành một Boss riêng; số trang còn lại được biểu diễn bằng HP còn lại của Boss.
- Màn hình Boss hiển thị sách hiện tại, HP còn lại, số trang đã được ghi nhận và số trang hợp lệ tối thiểu cần có để chiến thắng.
- Đánh bại Boss khi đạt ít nhất **97%** tiến độ sách hoặc đánh dấu sách là đã hoàn thành, với điều kiện bạn đã đọc đủ số trang tối thiểu được ghi nhận. Chỉ nhảy thẳng tới cuối sách là không đủ.
- Chiến thắng nhận **200 EXP cộng 5 EXP cho mỗi trang được ghi nhận** trong cuốn sách đó, cùng một vật phẩm rơi ngẫu nhiên.
- Mỗi Boss có trạng thái trận đấu riêng, vì vậy bạn có thể chuyển sang sách khác rồi quay lại trận Boss đó sau.

#### Vật phẩm, kho đồ và cúp

- Thu thập vật phẩm được tạo ngẫu nhiên với bốn cấp độ hiếm: **Common, Rare, Epic và Legendary**.
- Đọc được nhiều trang hơn trước khi đánh bại Boss sẽ tăng cơ hội nhận vật phẩm có độ hiếm cao hơn.
- Duyệt bộ sưu tập vật phẩm theo ba mục:
  - **Loot:** vật phẩm đã thu thập, độ hiếm và cuốn sách mà vật phẩm đến từ đó.
  - **Defeated:** các sách đã đánh bại Boss, kèm ngày chiến thắng và số trang được ghi nhận.
  - **In Progress:** các sách đang có trận Boss diễn ra.
- Tên vật phẩm và nhãn độ hiếm được bản địa hóa.

#### 15 thành tựu

Mở khóa thành tựu cho các cột mốc đọc và tiến trình RPG, bao gồm:

- Trang đầu tiên được ghi nhận và các mốc tổng số trang **100, 1.000 và 5.000**.
- Đánh bại **1, 5 và 20** Boss sách.
- Duy trì chuỗi hoàn thành mục tiêu đọc **3, 7 và 30 ngày**.
- Đạt **Level 10** và **Level 25**.
- Đọc 30 trang được ghi nhận trong khung giờ đêm **00:00–05:00** hoặc sáng sớm **05:00–07:00**.
- Tìm được một vật phẩm **Legendary**.

Tiến độ và ngày mở khóa thành tựu hiển thị trong màn hình Achievements. Việc lên cấp, mở thành tựu, hoàn thành nhiệm vụ ngày và chiến thắng Boss có thể kích hoạt popup chúc mừng trong ứng dụng.

#### Tổng kết đọc theo tháng và năm

Xem lại hoạt động đọc thông qua hai chế độ riêng: **This Month** và **This Year**.

Mỗi bản tổng kết gồm:

- Tổng số trang được ghi nhận, tổng thời gian đọc và EXP kiếm được trong kỳ đã chọn.
- Giờ đọc hoạt động nhiều nhất, hiển thị dưới dạng một khoảng thời gian dài một giờ.
- Số Boss đã đánh bại và số thành tựu đã mở khóa trong kỳ.
- Danh sách nhiều cuốn sách được sắp xếp theo số trang được ghi nhận; mỗi sách có tên, số trang, thời gian đọc, EXP kiếm được, giờ đọc hoạt động nhiều nhất và trạng thái Boss.
- Phân trang danh sách sách để màn hình vẫn dễ sử dụng trên các thiết bị e-ink nhỏ.

Dùng **Capture Recap Card** để chụp ảnh bản tổng kết. Dữ liệu lưu từ phiên bản cũ không có thống kê theo từng sách trong một kỳ sẽ được xử lý mà không tự tạo thông tin thời gian đọc hoặc khung giờ đọc bị thiếu.

#### Tổng kết phiên đọc và thông báo

- Hiển thị **session summary** khi bạn đóng sách sau khi có hoạt động đọc được ghi nhận. Bản tổng kết báo thời gian đọc, số trang được ghi nhận, EXP nhận được và tiến độ cấp độ hiện tại.
- Bản tổng kết phiên cũng có thể xuất hiện khi KOReader hoạt động trở lại sau một khoảng thời gian ngủ dài, nếu phiên trước đó có hoạt động đọc được ghi nhận.
- Thông báo **+EXP** dạng gọn có thể xuất hiện ở góc dưới bên phải sau các lần lật trang hợp lệ.
- Có thể cấu hình thời gian hiển thị thông báo từ **1 đến 5 giây** để giảm hiện tượng lưu ảnh/ghosting trên màn hình e-ink.
- Popup thành tựu, Daily Quest, lên cấp và chiến thắng Boss có nút chụp ảnh màn hình.

#### Thanh trạng thái KOReader và cử chỉ

- Có thể thêm cấp độ ReadQuest, danh hiệu hiện tại và tiến độ EXP vào ReaderFooter/thanh trạng thái KOReader nếu giao diện đang cài đặt hỗ trợ tích hợp.
- ReadQuest cũng phát dữ liệu biểu tượng danh hiệu/thành tựu mới nhất và cung cấp các hàm trạng thái cho giao diện tương thích; việc hiển thị biểu tượng thực tế phụ thuộc vào giao diện đó.
- ReadQuest đăng ký các dispatcher action để mở bảng nhân vật và Boss của cuốn sách hiện tại. Bạn có thể gán các thao tác này cho cử chỉ tại **Settings → Gestures**.
- Trong các màn hình ReadQuest, thao tác vuốt hai ngón, pan hai ngón, chạm hai ngón và vuốt nhiều hướng được chuyển tới bộ xử lý chụp ảnh màn hình của KOReader. Khả năng sử dụng cử chỉ phụ thuộc vào thiết bị và cấu hình nhập liệu KOReader.

#### Giao diện thân thiện với e-ink và tùy chỉnh

- Giao diện đơn sắc, gọn cùng các biểu tượng tự vẽ, được thiết kế để dễ đọc trên màn hình e-ink.
- Bảng điều khiển chính hiển thị cấp nhân vật, danh hiệu, tiến độ EXP, nhiệm vụ ngày, chuỗi ngày đọc, thống kê đọc toàn thời gian và lối tắt tới các màn hình plugin.
- Có thể điều chỉnh ngôn ngữ, mục tiêu ngày, thời gian đọc tối thiểu mỗi trang, hiển thị thanh trạng thái, thông báo EXP và tổng kết phiên đọc.
- Settings có tùy chọn Reset. Thao tác này đặt lại tiến trình nhân vật nhưng giữ nguyên các tùy chọn cấu hình.

#### Trình cập nhật GitHub tích hợp

- Kiểm tra phiên bản ReadQuest mới ngay trong **Settings → Check for Updates**.
- Trình cập nhật kiểm tra GitHub Release mới nhất đã xuất bản và so sánh phiên bản đó với plugin đang cài.
- Hỗ trợ tag phiên bản như `v2.5.3` và có thể giải quyết một số tag cũ không theo định dạng phiên bản từ metadata mã nguồn plugin.
- Tải ZIP phát hành, kiểm tra các tệp plugin bắt buộc, xác thực cú pháp Lua và xác minh gói tải về thực sự mới hơn trước khi cài.
- Chuẩn bị bản cập nhật trước khi thay thế plugin đang cài và giữ bản sao lưu để rollback nếu thay thư mục thất bại.
- Yêu cầu khởi động lại KOReader sau khi cập nhật thành công.

Để trình cập nhật hoạt động ổn định trong các lần phát hành sau, hãy xuất bản mỗi phiên bản mới dưới dạng GitHub Release với tag phiên bản (`vX.Y.Z`) và đính kèm ZIP sẵn sàng cài đặt có tên tương tự `readquest.koplugin-vX.Y.Z.zip`. Xem mục **Phát hành phiên bản mới** bên dưới.

### Cài đặt thủ công

1. Tải ZIP sẵn sàng cài đặt mới nhất từ [GitHub Releases](https://github.com/mrHizen/readquest.koplugin/releases).
2. Giải nén. Bên trong phải có thư mục tên `readquest.koplugin`.
3. Sao chép thư mục đó vào thư mục `plugins/` của KOReader:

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
           └── readquest_updater.lua
   ```

4. Khởi động lại KOReader.
5. Mở **Tools → ReadQuest** từ menu chính. Tùy bố cục KOReader, plugin có thể nằm trong mục Tools của trình đọc hoặc menu trình duyệt tệp.

Khi cập nhật thủ công, hãy thay thế toàn bộ thư mục `readquest.koplugin` cũ. Tiến trình ReadQuest được lưu riêng trong thư mục cài đặt của KOReader, nhưng vẫn nên sao lưu cài đặt KOReader trước khi cập nhật.

### Mở ReadQuest bằng cử chỉ

ReadQuest đăng ký các thao tác KOReader sau:

- **ReadQuest: Open Character Sheet** — mở bảng điều khiển chính.
- **ReadQuest: Current Book Boss** — mở màn hình Boss của cuốn sách hiện tại.

Gán một trong hai thao tác này cho cử chỉ trong **KOReader Settings → Gestures**.

### Cách chơi

1. Mở sách và đọc bình thường. Giữ ở một trang ít nhất bằng thời gian tối thiểu đã cấu hình trước khi lật trang.
2. ReadQuest ghi nhận các lần chuyển trang hợp lệ về phía trước và cộng EXP. Lật trang liên tục, nhảy qua nhiều trang hoặc để thiết bị không hoạt động trong thời gian dài sẽ không được tính.
3. Hoàn thành mục tiêu trang mỗi ngày để nhận EXP thưởng và duy trì chuỗi đọc.
4. Mở màn hình **Boss** để theo dõi HP còn lại của cuốn sách và tiến trình trận đấu.
5. Đọc tới cuối sách sau khi đã ghi nhận đủ số trang hợp lệ để đánh bại Boss và nhận EXP cùng vật phẩm.
6. Kiểm tra **Achievements**, **Inventory & Trophies**, **Ranks** và **Monthly & Yearly Recap** để theo dõi tiến trình.

#### Quy tắc đọc và Boss

- Thời gian tối thiểu mặc định cho mỗi trang: **10 giây**.
- Có thể điều chỉnh thời gian tối thiểu từ **3 đến 60 giây** trong Settings.
- Giới hạn không hoạt động nội bộ là **10 phút**; thời gian vượt quá giới hạn này không được tính là thời gian đọc.
- Một lần chuyển trang hợp lệ phải tiến thêm 1–2 trang; ReadQuest ghi nhận một trang cho sự kiện đó.
- Boss thường đủ điều kiện bị đánh bại khi tiến độ sách đạt **97%**. Bạn cũng phải đáp ứng số trang được ghi nhận tối thiểu dựa trên độ dài sách (từ 3 đến 15 trang).
- Đánh dấu sách đã hoàn thành có thể kích hoạt kiểm tra chiến thắng Boss, nhưng vẫn phải đáp ứng số trang được ghi nhận tối thiểu.

### Cài đặt

| Cài đặt | Mặc định | Tùy chọn |
|---|---:|---|
| Language | Auto | Auto, Vietnamese, English, French, Japanese, Chinese hoặc Korean |
| Show on Status Bar | On | On / Off |
| +EXP Toast | On | On / Off |
| Session Summary | On | On / Off |
| Toast Duration | 2 giây | 1–5 giây |
| Minimum Seconds per Page | 10 giây | 3–60 giây |
| Daily Page Goal | 20 trang | 5–300 trang, tăng theo bước 5 trang |

Tùy chọn Reset xóa tiến trình nhân vật ReadQuest, bao gồm EXP, cấp độ, thành tựu, hồ sơ Boss và kho đồ. Tùy chọn này không đặt lại các cài đặt nêu trên.

### Ngôn ngữ

ReadQuest có bản địa hóa nội dung giao diện, tên danh hiệu, mô tả thành tựu, tên Boss, tên vật phẩm và nhãn độ hiếm cho các ngôn ngữ:

- Tiếng Việt
- Tiếng Anh
- Tiếng Pháp
- Tiếng Nhật
- Tiếng Trung
- Tiếng Hàn

Có thể đặt ngôn ngữ thành **Auto** để sử dụng ngôn ngữ được cấu hình trong KOReader hoặc chọn thủ công trong ReadQuest Settings.

### Phát hành phiên bản mới

Để trình cập nhật trong ứng dụng luôn tương thích, hãy thực hiện quy trình sau mỗi lần phát hành:

1. Cập nhật phiên bản trong cả `readquest_core.lua` và `_meta.lua`. Hai giá trị phải trùng nhau.

   ```lua
   -- readquest_core.lua
   Core.VERSION = "2.5.3"
   ```

   ```lua
   -- _meta.lua
   version = "2.5.3",
   ```

2. Tạo GitHub Release với tag phiên bản trùng khớp, ví dụ `v2.5.3`.
3. Đặt tiêu đề phát hành, ví dụ `ReadQuest v2.5.3`.
4. Đính kèm ZIP sẵn sàng cài đặt tên `readquest.koplugin-v2.5.3.zip`. ZIP phải chứa thư mục `readquest.koplugin/` ở thư mục gốc cùng đủ bảy tệp plugin bắt buộc.
5. Xuất bản dưới dạng stable release thông thường (không phải draft hoặc pre-release).

Sử dụng semantic versioning nhất quán:

- `v2.5.3` — bản vá/sửa lỗi.
- `v2.6.0` — bản minor/tính năng mới.
- `v3.0.0` — bản major/thay đổi lớn.

Không sử dụng lại hoặc ghi đè tag phiên bản đã xuất bản. Hãy phát hành phiên bản mới mỗi khi mã nguồn thay đổi để thiết bị có thể nhận biết bản cập nhật chính xác.

### Dữ liệu và khả năng tương thích

- ReadQuest lưu tiến trình cục bộ trong thư mục cài đặt của KOReader. Không cần tài khoản ReadQuest hoặc dịch vụ đám mây.
- Trình cập nhật cần kết nối tới GitHub và một Stable Release đã xuất bản. Nếu thiết bị ngoại tuyến, hãy kết nối Wi-Fi rồi thử lại.
- Trình cập nhật xác thực gói trước khi cài đặt, nhưng bạn vẫn nên sao lưu cài đặt KOReader trước một bản cập nhật lớn.
- Chi tiết khung giờ đọc theo từng sách trong báo cáo tháng/năm chỉ có đối với hoạt động được ghi bởi các phiên bản có lưu dữ liệu đó. Các bản lưu cũ vẫn đọc được, nhưng ReadQuest không tự tạo dữ liệu lịch sử bị thiếu.
- Tích hợp thanh trạng thái và hành vi cử chỉ có thể khác nhau tùy phiên bản KOReader, firmware thiết bị và các tùy chỉnh UI/front-end.

### Hỗ trợ và báo lỗi

- **Báo lỗi / đề xuất tính năng:** [GitHub Issues](https://github.com/mrHizen/readquest.koplugin/issues)
- **Các bản phát hành:** [GitHub Releases](https://github.com/mrHizen/readquest.koplugin/releases)
- **Ủng hộ dự án:** [PayPal](https://www.paypal.com/paypalme/sinhsoi)

ReadQuest là plugin cộng đồng dành cho KOReader. Khi báo lỗi, vui lòng cung cấp phiên bản KOReader, model thiết bị và log lỗi liên quan.


</details>
