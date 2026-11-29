import Foundation

/// Giữ danh sách thẻ khớp với chữ trong các sticky đang bật chế độ học.
/// Thẻ nhận diện bằng khoá của cụm tiếng Anh, nên sửa nghĩa hay đổi thứ tự dòng không làm mất lịch ôn.
enum ItemSync {
    static func reconcile(items: [StudyItem], notes: [Note], now: Date) -> [StudyItem] {
        var result = items
        var indexByKey: [String: Int] = [:]
        for (i, it) in result.enumerated() {
            result[i].sourceNoteIDs = []
            indexByKey[it.key] = i
        }
        var seen = Set<String>()

        for note in notes where note.studyEnabled {
            for entry in NoteParser.parse(note.text) {
                let key = entry.key
                if key.isEmpty { continue }
                seen.insert(key)
                if let idx = indexByKey[key] {
                    var it = result[idx]
                    it.front = entry.front
                    if let h = entry.hint { it.hint = h }
                    for ex in entry.examples where !it.examples.contains(ex) { it.examples.append(ex) }
                    if !it.sourceNoteIDs.contains(note.id) { it.sourceNoteIDs.append(note.id) }
                    it.active = true
                    result[idx] = it
                } else {
                    let it = StudyItem(front: entry.front, hint: entry.hint, examples: entry.examples, noteID: note.id, now: now)
                    indexByKey[key] = result.count
                    result.append(it)
                }
            }
        }

        for i in result.indices where !seen.contains(result[i].key) {
            result[i].active = false
        }
        // Thẻ chưa từng học và chưa có thẻ AI mà dòng đã biến mất (gõ dở, sửa lỗi chính tả) thì bỏ hẳn.
        result.removeAll { !$0.active && $0.srs.reps == 0 && $0.card == nil }
        return result
    }
}
