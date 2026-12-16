# StickyLearn theo cách học bản khoá 04/12

Trạng thái: **đã bỏ** (04/12/2026). Người học tự học các buổi với AI agent; StickyLearn chỉ lo **nhắc để ghi nhớ**. Đợt 1 đã làm, cài rồi gỡ cùng ngày; chỉ giữ việc không nhắc thẻ trùng lỗi đang chờ kiểm trong Sổ lỗi (README, mục đầu). Mã đợt 1 cất ở `dist/dot1-phien-hoc-src.tgz` (không theo git). Phần dưới là đề xuất cũ, chỉ để tham khảo.

Nguồn lúc đề xuất: `study/self/english` (`HOC.md` bản khoá 04/12, `HO-SO.md`, `NHAT-KY.md`, `AGENTS.md`) và dữ liệu thật của app.

## Ý chính

- **App đo và nhắc, AI chấm và ghi.** App làm phần máy làm chắc: hôm nay học gì, đồng hồ, giờ tắt máy, tên và độ dài file ghi âm, số lượt nghe, % từ đúng. Gemini/Codex vẫn chấm nói và vẫn là bên duy nhất sửa file `.md`.
- **Không thêm kiểu luyện nào** ngoài `HOC.md` (đã khoá tới 31/01).
- Màn hình chính là **tờ Hôm nay**: một sticky mỗi ngày, tự dựng, ghi chú ngay trên đó.

## Chỗ app đang lệch cách học

| Hiện tại | Quy định trong `HOC.md` / `HO-SO.md` |
|---|---|
| Thẻ gõ cụm bật 30 phút một lần, tới 23:45 | L3: giờ tối không gõ câu; L6: tắt máy 23:00 (T4 23:30) |
| Học cùng lúc 20 cụm, 20 cụm mới mỗi ngày, 32 lần nhắc | ≤ 8 cụm đang học; mỗi Tối 2 thêm 1–2 thẻ; câu phản hồi, hỏi lại ≤ 2 cụm mỗi tuần |
| Thẻ `there`, `There's lots of` vẫn được nhắc | Lỗi `there is/are` sắp kiểm: **không ôn trước** |
| Ghi chú là một danh sách trộn cụm, lỗi, mẹo | Cuối buổi cần phiếu buổi, cụm bị lừa, sổ lỗi, câu hỏi để dành |
| Có "Huấn luyện viên AI" | Đã có Gemini/Codex làm việc đó trên số liệu thật; đề xuất bỏ |

## Tờ Hôm nay

1. **Đầu tờ:** thứ ngày, loại buổi (Tối 1 / 2 / 3 / nhẹ / Gemini Live), tuần mấy trên 8, đủ hay nhẹ, tình huống (a)–(d), giờ tắt máy và còn bao lâu.
2. **Buổi sau:** dòng lấy từ `NHAT-KY.md`, che các dạng đúng của lỗi chưa kiểm.
3. **Các bước** của loại buổi, có ★, số phút, đồng hồ. Tự co theo luật L5: sau 22:00 chỉ còn bước ★; sau 22:30 còn bản 10 phút; nghỉ ≥ 3 ngày thì chuyển tối nhẹ.
4. **Ghi nhanh:** mỗi dòng một ý, ký hiệu đầu dòng chọn loại.

| Gõ | Thành |
|---|---|
| `+ cụm  nghĩa` | thẻ học (báo khi đang học quá 8 cụm) |
| `~ câu thật → mình nghe` | cụm bị lừa (tối đa 3 mỗi buổi) |
| `! sai → đúng` | lỗi, chờ AI xét vào sổ lỗi |
| `? câu hỏi` | câu hỏi để dành tới rà tuần |
| dòng thường | đại ý, ghi chú |

Ghi chú thường (thay Stickies) giữ nguyên.

## Trong buổi

- Bấm "Bắt đầu buổi" thì **thẻ nhắc im** tới khi kết thúc; sau giờ tắt máy cũng im.
- **22:45** nhắc còn 15 phút, **23:00** (T4 23:30) thẻ "Tắt máy". Đêm trước đã quá 23:00 thì báo rõ đêm nay không được quá.
- **Ghi âm:** bạn thu bằng iPhone (Voice Memos), nên app không tự thu. Kéo file `.m4a` vào bước; app chép sang `audio/ghi-am/do-moc/` (chỉ `t1`) hoặc `luyen-tap/`, đặt tên đúng quy ước, đọc độ dài, tách "tự nói" và "đọc/nhại".
- **`t1`:** đề giấu tới lúc bấm; 15 giây đọc, 90 giây đếm ngược.
- **Chép câu (Tối 1):** phát `ngan/*.mp3` (giọng thật BBC), đếm lượt nghe, tối đa 3, ô gõ có `?`. Chấm % từ đúng lượt đầu nếu có `ngan/cau.txt` (AI soạn lúc rà tuần); không có thì chỉ giữ bản gõ cho AI chấm.
- **Gemini Live (T6):** chép sẵn câu dặn đúng vai của tuần, hai nút đếm "không hiểu" và "không trả lời được".

## Sau buổi và hằng ngày

- **Phiếu buổi:** app tính **Q** (đủ bước ★, có ghi âm) và **K** của Tối 1; **S** và K còn lại bạn bấm theo AI chấm; ĐẠT khi ≥ 4/6 và S ≥ 1.
- **Chép cho AI:** một khối chữ gồm giờ, bước đã làm, phút, file ghi âm, số liệu, các dòng ghi nhanh. Dán vào Gemini để AI điền `NHAT-KY.md`.
- **Giờ ngủ:** sáng mở máy bấm giờ tắt đèn và giờ dậy; app báo hạ mức theo mục 4.7.
- **Tuần này:** buổi ĐẠT / kế hoạch, ngủ trung bình, phút nói và nghe, số ngày tới cổng 31/01.

## Giữ phép đo sạch

- Trước ngày kiểm sổ lỗi: không hiện dạng đúng, tạm ẩn thẻ trùng lỗi.
- Đề `t1` và bài dictation đo không bao giờ xem trước được trong app.

## Đọc và ghi

| App đọc (không sửa) | App ghi |
|---|---|
| `NHAT-KY.md`: Buổi sau, Sổ lỗi, Đề `t1`; `HOC.md`: ngày bản khoá | File ghi âm vào `audio/ghi-am/`; dữ liệu riêng trong thư mục của app |

Lịch 8 tuần và các bước ghi cứng theo bản 04/12; nếu `HOC.md` đổi ngày bản thì app cảnh báo. macOS sẽ hỏi quyền đọc thư mục Documents (app ký ad-hoc nên có thể hỏi lại sau mỗi lần cài).

## Không làm

Chấm phát âm hay bài nói; đo từ/phút (whisper lúc rà tuần); đo chỗ khựng hay % im lặng (đã bác vì đổi theo ngưỡng); thay bộ sáng 08:45; sửa file `.md`.

## Thứ tự làm

| Đợt | Gồm | Kịp |
|---|---|---|
| 1 | Tờ Hôm nay, bắt đầu/kết thúc buổi, im thẻ nhắc, giờ tắt máy, ghi nhanh, kéo ghi âm, chép câu, `t1` giấu đề, che sổ lỗi, Chép cho AI | trước tối T2 07/12 |
| 2 | Gemini Live, giờ ngủ, Tuần này và hạ mức, bỏ Huấn luyện viên | trước tối T6 11/12 |

Đợt 1 cần thêm 2 dòng vào `study/self/english/AGENTS.md`: nhờ AI soạn `ngan/cau.txt` khi cắt câu, và nhận khối "Chép cho AI" làm số liệu phiếu buổi.

Cài đặt số cụm và số lần nhắc là của bạn: app chỉ hiện nút "Theo HOC" (8 cụm đang học, 2 cụm mới mỗi ngày), không tự đổi.
