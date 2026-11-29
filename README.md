# StickyLearn

Thay thế Stickies của macOS cho việc học tiếng Anh, chỉ dùng trên máy này. Giữ nguyên cách ghi quen thuộc (mỗi dòng một cụm, nghĩa ghi bên cạnh), thêm:

- **Nhắc học** khi bạn đang ngồi máy: hiện thẻ nhỏ ở góc màn hình. Cụm mới hiện thẻ để học; cụm đã học thì hỏi ngược: app hiện nghĩa tiếng Việt (kèm câu ví dụ có chỗ trống), bạn gõ cụm tiếng Anh, app tự chấm.
- **Thẻ do AI soạn** qua proxy OpenCodex (model `anthropic/claude-sonnet-5-5`): nghĩa, mẫu câu, cách dùng, ví dụ sát đời bạn (xe máy, con đi học, vợ, cà phê), lỗi hay sai, và cách nghe khi nói nhanh.
- **Đặt câu và được chấm**: bấm "✍️ Đặt câu" trên thẻ, viết một câu dùng cụm đó, AI sửa và chỉ đúng loại lỗi bạn hay mắc (`-s` ngôi ba, mạo từ, giới từ, thì). Số lần mỗi loại lỗi được app ghi lại để các thẻ sau nhắm đúng chỗ yếu.
- **Lịch ôn lặp lại**: nhớ thì cụm quay lại sau 1, 3, 7, 14, 30 ngày; quên thì quay lại sau 10 phút.
- **Gõ tiếng Việt rồi hỏi cách nói tiếng Anh** (⌘L): AI đưa 2–3 cách nói, bấm để thêm vào ghi chú.
- **Huấn luyện viên AI** (Học > Danh sách cụm): đọc số liệu học thật của 7 ngày và gợi ý việc nên làm; ít dữ liệu thì nói thẳng là chưa đủ để kết luận.

Mọi dữ liệu nằm trên máy này. AI chỉ nhận cụm đang xử lý và hồ sơ học (sửa được trong Cài đặt), không nhận cả ghi chú.

## Cài đặt và chạy

```sh
sh scripts/build-app.sh               # build thành dist/StickyLearn.app
INSTALL=1 sh scripts/build-app.sh     # build, thoát bản đang chạy, cài vào ~/Applications
```

Cần macOS 14 trở lên, bộ công cụ dòng lệnh Swift (không cần Xcode), và OpenCodex đang chạy (mặc định `http://127.0.0.1:10100/v1`). Mở app lần đầu bằng chuột phải > Mở nếu macOS cảnh báo (app ký ad-hoc, không có chứng nhận nhà phát triển).

## Cách dùng

| Việc | Cách làm |
|---|---|
| Ghi chú mới | ⌘N (ghi chú thường) hoặc ⇧⌘N (ghi chú học, đã bật nhắc) |
| Bật nhắc học cho một ghi chú | Nút 🎓 ở góc trên, hoặc ⌥⌘L |
| Ghi một cụm | Một dòng: `cụm tiếng Anh<nhiều khoảng trắng>nghĩa tiếng Việt`. Dấu `-`, `:`, `->` và số thứ tự đầu dòng cũng được. Dòng thụt vào không có nghĩa riêng là ví dụ của dòng trên. |
| Giải thích một dòng | Đặt con trỏ ở dòng (hoặc bôi đen), bấm ⌘L hoặc "Giải thích dòng". Thẻ hiện cạnh ghi chú, chỉ có nghĩa, mẫu câu và một ví dụ; "Xem thêm" mở cách dùng, ví dụ khác, lỗi hay sai, cách nghe. Esc để đóng |
| Hỏi cách nói tiếng Anh | Gõ ý bằng tiếng Việt, bấm ⌘L |
| Học ngay | ⌥⌘S hoặc nút "Học ngay" ở chân ghi chú: 5 thẻ đến hạn (hoặc cụm mới) |
| Chấm thẻ | Cụm đã học: gõ cụm tiếng Anh rồi Enter (ô trống hoặc nút "Không nhớ" = không nhớ). App tự chấm: đúng hết → Nhớ, chỉ sai chữ nhỏ (thiếu `-s`, mạo từ, giới từ, gõ nhầm một chữ cái) → Khó, còn lại → Quên; Enter lần nữa để nhận, hoặc phím 1 Quên, 2 Khó, 3 Nhớ, 4 Dễ để chấm khác. Cụm mới: tự chấm bằng phím 1–4. Mỗi nút ghi sẵn sau bao lâu thẻ quay lại |
| Xem cụm nào được nhắc lúc nào | Bấm dòng "… cụm · … đến hạn" ở chân ghi chú, hoặc Học > Lịch nhắc… (⌥⌘R), hoặc biểu tượng ở thanh menu. Màn hình cho biết lần nhắc tới, vì sao chưa nhắc ngay, và thứ tự các cụm sắp nhắc |
| Tạm dừng nhắc | Biểu tượng ở thanh menu > Tạm dừng nhắc (1 giờ, 3 giờ, hết hôm nay) |
| Nhập từ Stickies | Ghi chú > Nhập từ Stickies…, hoặc dán clipboard thành ghi chú mới |

Nhắc học mặc định: tối đa 8 lần mỗi ngày, cách nhau ít nhất 45 phút, từ 06:00 đến 22:45, không nhắc khi bạn vắng máy hơn 5 phút, vừa quay lại dưới 2 phút, đang gõ, hoặc màn hình khoá. Thời gian dưới nút chấm (ví dụ "Quên · 10 phút") là lúc cụm đến hạn; thẻ chỉ hiện ở lần nhắc kế tiếp sau đó, nên có thể muộn hơn. Cài đặt có ba mức nhắc sẵn (Ít, Vừa, Nhiều), giờ nhắc, số cụm mới mỗi ngày; phần còn lại nằm trong "Nâng cao".

### Nhập từ Stickies

macOS chặn app khác đọc dữ liệu của Stickies. Nếu "Nhập từ Stickies…" báo bị chặn, làm một trong ba cách: chọn thư mục `~/Library/Containers/com.apple.Stickies/Data/Library/Stickies` khi app hỏi; hoặc bật StickyLearn trong System Settings > Privacy & Security > Full Disk Access; hoặc trong Stickies bấm ⌘A, ⌘C rồi dùng "Dán clipboard thành ghi chú mới". App chỉ đọc, không sửa hay xoá gì trong Stickies.

## Dữ liệu

`~/Library/Application Support/StickyLearn/`: `data.json` (ghi chú, thẻ, lịch ôn, thống kê, cài đặt), thư mục `backups/` (mỗi ngày một bản, giữ 14 bản), `ai-key` (chỉ khi bạn nhập khoá API; proxy trên máy này hiện không đòi). File hỏng thì được giữ lại thành `data.corrupt-*.json` và app khôi phục từ bản sao lưu gần nhất. Đặt `STICKYLEARN_DATA_DIR` để chạy thử trên dữ liệu riêng.

## Phát triển

```sh
sh scripts/test.sh   # 83 test
```

Bộ công cụ dòng lệnh trên máy này nạp plugin macro `TestingMacros` chập chờn: đo ngày 29/11/2026, biên dịch lại test thất bại khoảng một nửa số lần (4/8 ở chế độ mặc định, 4/8 với `-j 1`), không liên quan tới mã. `scripts/test.sh` tự thử lại biên dịch tối đa 10 lần (chỉ khi lỗi duy nhất là plugin), rồi chạy test bằng `--skip-build`. Cũng vì bộ công cụ này thiếu plugin `SwiftUIMacros`, mã dùng `@Local` (xem `UI/Local.swift`) thay cho `@State`.

Cấu trúc: `Core/` là phần không phụ thuộc giao diện và có test (đọc ghi chú thành cụm, lịch ôn, chính sách nhắc, đoán trước lịch nhắc, tự chấm câu trả lời ở thẻ Việt → Anh, lưu trữ, gọi AI qua proxy, prompt); `UI/` là AppKit và SwiftUI.

## Giới hạn đã biết

- Giọng đọc dùng giọng hệ thống (ưu tiên en-GB), chưa phải giọng người thật.
- AI có thể sai chi tiết ngôn ngữ (cách đọc, vùng miền). Thẻ có ô lưu ý khi AI không chắc; hãy coi phần "khi nghe" là gợi ý, không phải chuẩn.
- Chưa có đồng bộ với iPhone hay Stickies gốc: đây là app thay thế, dùng trên một máy.
- Thẻ nhắc chưa chạy thử khi màn hình khoá hoặc sau khi máy ngủ lâu (phần quyết định đã có test, phần theo dõi khoá màn hình chưa quan sát thật).
