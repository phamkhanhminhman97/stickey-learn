# StickyLearn

Thay thế Stickies của macOS cho việc học tiếng Anh, chỉ dùng trên máy này. Giữ nguyên cách ghi quen thuộc (mỗi dòng một cụm, nghĩa ghi bên cạnh), thêm:

- **Nhắc học** khi bạn đang ngồi máy: hiện thẻ nhỏ ở góc màn hình. Cụm mới hiện cụm và nghĩa để bạn gõ lại một lần; cụm đã học thì hỏi ngược: app chỉ hiện nghĩa tiếng Việt, bạn gõ cụm tiếng Anh, app tự chấm, báo đúng hay sai rồi tự đóng.
- **Ghi chú như trang vở**: chữ mực tím trên dòng kẻ, lề trái có dấu bút đỏ cho từng dòng cụm: tích = đang nhớ, hai tích = đã thuộc, tích ngắn = còn chập chờn, khoanh đỏ = đến hạn (cụm gạch chân đỏ, cuối dòng ghi "đến hạn"), "mới" = chưa ôn, "chờ" = đang che vì trùng Sổ lỗi. Nghĩa và dòng mẹo tiếng Việt viết mực nhạt. Chữ lưu vẫn là chữ trơn bạn gõ.
- **Thẻ do AI soạn** qua proxy OpenCodex (model `anthropic/claude-sonnet-5-5`): nghĩa, mẫu câu, cách dùng, ví dụ sát đời bạn (xe máy, con đi học, vợ, cà phê), lỗi hay sai, và cách nghe khi nói nhanh.
- **Đặt câu và được chấm**: bấm "✍️ Đặt câu" trên thẻ Giải thích dòng, viết một câu dùng cụm đó. Dòng đầu luôn là **ĐÚNG** hoặc **CHƯA ĐÚNG**. Chưa đúng thì app chỉ chỗ sai (tối đa 2 chỗ, kèm lý do ngắn) nhưng chưa lộ đáp án: bạn tự sửa trong ô thử lại, bấm "Sửa"; thử không ra mới bấm "Xem câu đúng". Sau khi xem, nếu câu có một cụm đáng nhớ (giữ giới từ, ví dụ "spend time on"), nút "＋ Lưu … thành thẻ" thêm nó vào ghi chú. Số lần mỗi loại lỗi được app ghi lại để các thẻ sau nhắm đúng chỗ yếu.
- **Lịch ôn lặp lại**: nhớ thì cụm quay lại sau 1, 3, 7, 14, 30 ngày; quên thì quay lại sau 10 phút.
- **Học ít cụm một lúc**: tối đa 8 cụm đang học (đã bắt đầu, chưa thuộc). Thuộc = tự gõ ra cụm, hoặc tự đặt câu đúng ngay lần đầu, ở 3 ngày khác nhau; lúc đó cụm nhường chỗ, cụm mới mới được vào. Cụm đã thuộc vẫn được ôn thưa dần. Lần gõ lại đầu tiên của cụm mới và tự nhận "Nhớ" không tính vào "thuộc".
- **Nhịp học theo tuần, không đếm chuỗi ngày**: Lịch nhắc và màn kết thúc phiên hiện "Tuần này: số ngày có học · lượt ôn · tỉ lệ gõ đúng · số câu tự đặt đúng", kèm tuần trước để so. Đây chỉ là nhịp (mục tiêu ≥ 3 buổi mỗi tuần), không phải thước đo trình độ; trình độ thật phải đo bằng bài kiểm tra không nhìn đáp án và có giờ.
- **Gõ tiếng Việt rồi hỏi cách nói tiếng Anh** (⌘L): AI đưa 2–3 cách nói, bấm để thêm vào ghi chú.
- **Huấn luyện viên AI** (Học > Danh sách cụm): đọc số liệu học thật của 7 ngày và gợi ý việc nên làm; ít dữ liệu thì nói thẳng là chưa đủ để kết luận.
- **Không ôn trước lỗi sắp kiểm**: app đọc bảng *Sổ lỗi* trong `NHAT-KY.md` của thư mục `study/self/english` (chỉ đọc, không sửa). Lỗi còn chờ kiểm (ô kiểm ghi `~dd/MM` hoặc trống) thì thẻ trùng dạng đúng của nó, ví dụ `there` khi sổ có `there is/are`, tạm không được nhắc và không vào "Học ngay"; AI ghi "qua" vào sổ thì thẻ trở lại. Lịch nhắc ghi số thẻ đang che. Bật, tắt hoặc đổi thư mục ở Cài đặt > Chung; macOS sẽ hỏi quyền đọc thư mục Documents (app ký ad-hoc nên có thể hỏi lại sau mỗi lần cài).

Mọi dữ liệu nằm trên máy này. AI chỉ nhận cụm đang xử lý và hồ sơ học (sửa được trong Cài đặt), không nhận cả ghi chú. Hồ sơ học mặc định được rút gọn từ hồ sơ người học (đọc khá, nghe nói yếu, mục tiêu IELTS 5.5–6.0 và phỏng vấn, các lỗi hay gặp, thích cụm đóng gói hơn học quy tắc rời rạc). Bản mặc định cũ tự đổi sang bản mới; bản bạn đã sửa tay thì giữ nguyên.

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
| Học ngay | ⌥⌘S hoặc nút "Ôn ngay" ở chân ghi chú: 5 thẻ đến hạn (hoặc cụm mới) |
| Chấm thẻ | Gõ cụm tiếng Anh rồi Enter ("Không nhớ" = không nhớ). App tự chấm và ghi luôn: đúng hết → Nhớ, chỉ sai chữ nhỏ (thiếu `-s`, mạo từ, giới từ, gõ nhầm một chữ cái) → Khó, còn lại → Quên. Thẻ chỉ báo ĐÚNG (tích đỏ), GẦN ĐÚNG hoặc CHƯA ĐÚNG (bút đỏ viết cụm đúng ngay trên chữ bạn gõ và gạch chữ sai) kèm "Lần tới: …", rồi tự đóng sau 1,5 giây (đúng) hoặc 3 giây; Enter hoặc Esc để đóng ngay. Cụm mới: xem cụm và nghĩa, gõ lại một lần. Cụm chưa có nghĩa để hỏi ngược: "Hiện nghĩa" rồi chọn "Nhớ" hoặc "Chưa nhớ" |
| Xem cụm nào được nhắc lúc nào | Bấm dòng "… cụm · … đến hạn" ở chân ghi chú, hoặc Học > Lịch nhắc… (⌥⌘R), hoặc biểu tượng ở thanh menu. Màn hình cho biết lần nhắc tới, vì sao chưa nhắc ngay, rồi xếp theo ngày như sổ đầu bài: lượt đã ôn hôm nay có dấu bút đỏ, sau đó giờ nhắc từng cụm hôm nay, mai và các ngày sau |
| Đặt câu | Bấm "✍️ Đặt câu" trên thẻ Giải thích dòng, gõ câu, Enter. ĐÚNG thì xong (câu đúng ngay lần đầu tính vào "thuộc"). CHƯA ĐÚNG thì sửa lại trong ô thử lại, Enter hoặc "Sửa"; "Xem câu đúng" khi bí; "Lưu … thành thẻ" để giữ cụm đáng nhớ |
| Hẹn giờ nhắc từng cụm | Trong Lịch nhắc hoặc Danh sách cụm, bấm ⏰ cuối dòng (hoặc chuột phải): học cụm đó ngay, nhắc sau 30 phút / 1 giờ / 3 giờ / sáng mai, chọn giờ cụ thể, bỏ giờ hẹn, tạm dừng nhắc cụm đó. Tới giờ hẹn, app nhắc ngay khi bạn đang ngồi máy (không chờ khoảng cách, số lần mỗi ngày hay giờ nhắc); trước giờ đó cụm không bị nhắc |
| Tạm dừng nhắc | Biểu tượng ở thanh menu > Tạm dừng nhắc (1 giờ, 3 giờ, hết hôm nay) |
| Nhập từ Stickies | Ghi chú > Nhập từ Stickies…, hoặc dán clipboard thành ghi chú mới |

Nhắc học mặc định: tối đa 8 lần mỗi ngày, cách nhau ít nhất 45 phút, từ 06:00 đến 22:45, không nhắc khi bạn vắng máy hơn 5 phút, vừa quay lại dưới 2 phút, đang gõ, hoặc màn hình khoá. Dòng "Lần tới: …" dưới kết quả là lúc cụm đến hạn; thẻ chỉ hiện ở lần nhắc kế tiếp sau đó, nên có thể muộn hơn. Cài đặt chia bốn tab: **Nhắc học** (giờ nhắc, khoảng cách tối thiểu 5–240 phút, tối đa 1–60 lần mỗi ngày, số cụm học cùng lúc, cụm mới mỗi ngày; màn hình tự báo giờ nhắc và khoảng cách đủ chỗ cho khoảng bao nhiêu lần mỗi ngày), **Thẻ AI**, **Hồ sơ học**, **Chung**. Phần ít đụng tới nằm trong "Tinh chỉnh thêm" hoặc "Kết nối nâng cao".

### Nhập từ Stickies

macOS chặn app khác đọc dữ liệu của Stickies. Nếu "Nhập từ Stickies…" báo bị chặn, làm một trong ba cách: chọn thư mục `~/Library/Containers/com.apple.Stickies/Data/Library/Stickies` khi app hỏi; hoặc bật StickyLearn trong System Settings > Privacy & Security > Full Disk Access; hoặc trong Stickies bấm ⌘A, ⌘C rồi dùng "Dán clipboard thành ghi chú mới". App chỉ đọc, không sửa hay xoá gì trong Stickies.

## Dữ liệu

`~/Library/Application Support/StickyLearn/`: `data.json` (ghi chú, thẻ, lịch ôn, thống kê, cài đặt), thư mục `backups/` (mỗi ngày một bản, giữ 14 bản), `ai-key` (chỉ khi bạn nhập khoá API; proxy trên máy này hiện không đòi). File hỏng thì được giữ lại thành `data.corrupt-*.json` và app khôi phục từ bản sao lưu gần nhất. Đặt `STICKYLEARN_DATA_DIR` để chạy thử trên dữ liệu riêng, `STICKYLEARN_STUDY_DIR` để đọc Sổ lỗi từ bản chép của thư mục english.

## Phát triển

```sh
sh scripts/test.sh   # 111 test
```

Bộ công cụ dòng lệnh trên máy này nạp plugin macro `TestingMacros` chập chờn: đo ngày 29/11/2026, biên dịch lại test thất bại khoảng một nửa số lần (4/8 ở chế độ mặc định, 4/8 với `-j 1`), không liên quan tới mã. `scripts/test.sh` tự thử lại biên dịch tối đa 10 lần (chỉ khi lỗi duy nhất là plugin), rồi chạy test bằng `--skip-build`. Cũng vì bộ công cụ này thiếu plugin `SwiftUIMacros`, mã dùng `@Local` (xem `UI/Local.swift`) thay cho `@State`.

Cấu trúc: `Core/` là phần không phụ thuộc giao diện và có test (đọc ghi chú thành cụm, lịch ôn, chính sách nhắc, đoán trước lịch nhắc, chọn kiểu thẻ và quy tắc thuộc, tự chấm câu trả lời ở thẻ Việt → Anh, lưu trữ, gọi AI qua proxy, prompt); `UI/` là AppKit và SwiftUI.

## Giới hạn đã biết

- Không có đọc to: giọng máy của macOS không giống người thật, nghe khó nên đã bỏ hẳn tính năng nghe (đã thử cả giọng Siri qua lệnh `say`). Phần "cách nghe khi nói nhanh" trên thẻ là chữ do AI viết, không có tiếng.
- AI có thể sai chi tiết ngôn ngữ (cách đọc, vùng miền). Thẻ có ô lưu ý khi AI không chắc; hãy coi phần "khi nghe" là gợi ý, không phải chuẩn.
- Chưa có đồng bộ với iPhone hay Stickies gốc: đây là app thay thế, dùng trên một máy.
- Thẻ nhắc chưa chạy thử khi màn hình khoá hoặc sau khi máy ngủ lâu (phần quyết định đã có test, phần theo dõi khoá màn hình chưa quan sát thật).
