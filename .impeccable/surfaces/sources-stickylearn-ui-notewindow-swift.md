---
version: 1
slug: "sources-stickylearn-ui-notewindow-swift"
primary_target: "Sources/StickyLearn/UI/NoteWindow.swift"
related_targets: ["Sources/StickyLearn/UI/CardViews.swift","Sources/StickyLearn/UI/ScheduleView.swift","Sources/StickyLearn/UI/ItemsView.swift"]
---

# Surface brief: ghi chú cụm, thẻ nhắc, Lịch nhắc, Danh sách cụm

Scope: cửa sổ ghi chú sticky (NoteWindow), thẻ nhắc nổi (CardViews/CardController), Lịch nhắc (ScheduleView), Danh sách cụm (ItemsView). Mode: Operate. Cài đặt không thuộc phạm vi.

Người dùng: một người Việt tự học tiếng Anh với AI agent, sau buổi học tự gõ cụm vào sticky; app chỉ nhắc ghi nhớ. Việc chính: liếc ghi chú biết dòng nào đã nhớ; trả lời thẻ nhắc trong vài giây bằng cách gõ lại cụm tiếng Anh từ nghĩa tiếng Việt.

Ràng buộc người dùng chốt (04/12/2026): giữ sticky nổi đổi màu theo ghi chú; ôn bằng gõ lại cụm; sau khi trả lời thẻ chỉ báo đúng/sai rồi tự đóng; tránh kiểu game (huy hiệu, chuỗi ngày, điểm, ăn mừng), tránh biến ghi chú thành bảng biểu, tránh vẻ nhạt giống app hệ thống.

## Direction contract

THESIS: Ghi chú là trang vở viết mực tím; app chấm bút đỏ bên lề dòng nào đã nhớ. Từ chối kiểu mặc định của app thẻ ghi nhớ: bảng thống kê, chip màu, nút chấm bốn mức.

OWN-WORLD: Mực tím #4b2a8c cho chữ người học trên mọi màu giấy ghi chú, mực nhạt #6c5a95 cho nghĩa và mẹo; bút đỏ #d0312d chỉ cho dấu chấm bên lề, "đến hạn" và chỗ sai; giấy trắng ngà #fbfaf5 cho thẻ và các cửa sổ danh sách; đường kẻ dòng xanh nhạt và một đường lề đỏ mảnh. Chữ cụm bằng serif hệ thống (New York), giao diện bằng chữ hệ thống. Nút, ô nhập, menu là điều khiển macOS chuẩn.

STORY: Liếc ghi chú thấy ngay dòng nào đã tích, dòng nào khoanh đỏ đến hạn, dòng nào mới. Thẻ nhắc hiện nghĩa tiếng Việt, gõ cụm, Enter: đúng thì tích đỏ rồi đóng; sai thì bút đỏ sửa ngay trên chữ vừa gõ rồi đóng. Lịch nhắc đọc như sổ đầu bài theo ngày.

FIRST VIEWPORT: Ghi chú tím: lề trái 44pt có dấu bút đỏ (tích, tích ngắn, khoanh, "mới") canh giữa từng dòng, đường lề đỏ 1px, dòng kẻ dưới mỗi hàng; chân ghi chú "18 cụm · 1 đến hạn" và nút "Ôn ngay" mực tím. Thẻ 420pt: dòng giờ và lần ôn, nghĩa serif 26pt, ô gõ, "Không nhớ" / "Để sau 30 phút". Chuyển động đặc trưng: nét sửa đỏ hiện trên chữ gõ sai trước khi thẻ tự đóng.

FORM: Vở ô li mực tím, ứng viên số 1 trong danh sách tự xếp (thẻ IMPECCABLE'S PICK), người dùng chọn trong chat. seed:7d7d039ffa1f92d9

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance
