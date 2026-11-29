import Foundation
@testable import StickyLearn

let vnZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!

var vnCalendar: Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = vnZone
    return c
}

func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
    vnCalendar.date(from: DateComponents(timeZone: vnZone, year: y, month: m, day: d, hour: h, minute: min))!
}

func makeItem(_ front: String, hint: String? = nil, phase: SRSState.Phase = .new, rung: Int = 0,
              due: Date = date(2026, 11, 29, 9), created: Date = date(2026, 11, 20, 9)) -> StudyItem {
    var it = StudyItem(front: front, hint: hint, examples: [], noteID: UUID(), now: created)
    it.srs.phase = phase
    it.srs.rung = rung
    it.srs.due = due
    if phase != .new { it.srs.reps = 1 }
    return it
}

/// Nội dung sticky trong ảnh người dùng gửi (cách ghi thật: số thứ tự, khoảng trắng dài, nghĩa tiếng Việt bên phải).
let userSticky = [
    "1. take my kids to school",
    "2. take my family to the supermarket",
    "4. on the weekend / this weekend        vào cuối tuần",
    "5. five years of experience        năm năm kinh nghiệm",
    "6. go to work / go to the supermarket        đi làm / đi siêu thị",
    "7. have my coffee        uống cà phê (hành động)",
    "   How do you take your coffee?        bạn uống cà phê kiểu gì (đen hay có sữa)",
    "8. I get stressed when ...        tôi bị căng thẳng khi ...",
    "9. It depends.        Tuỳ (bài 43)",
    "10. My wife prepares breakfast.        thêm -s với he, she",
    "    She drinks coffee with milk.",
    "    She brings coffee to the office.",
    "In a while: là lâu rồi - 1 thời gian rồi",
    "You're - jờ rờ",
    "In a - in nờ",
    "Bustling",
].joined(separator: "\n")
