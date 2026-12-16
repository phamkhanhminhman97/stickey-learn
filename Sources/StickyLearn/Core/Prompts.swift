import Foundation

/// Lời nhắc gửi cho AI. Giải thích bằng tiếng Việt, ví dụ bằng tiếng Anh, ngắn gọn, bám hồ sơ người học.
enum Prompts {
    static func slipsLine(_ slips: [(String, Int)]) -> String? {
        let top = slips.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.prefix(4)
        guard !top.isEmpty else { return nil }
        return "RECURRING SLIPS in the learner's own sentences: " + top.map { "\($0.0) x\($0.1)" }.joined(separator: ", ") + "."
    }

    static func system(profile: String, slips: [(String, Int)]) -> String {
        var lines = [
            "You are the English tutor inside a personal sticky-note app. You help ONE learner.",
            "",
            "LEARNER PROFILE",
            profile.trimmingCharacters(in: .whitespacesAndNewlines),
        ]
        if let s = slipsLine(slips) { lines += ["", s] }
        lines += [
            "",
            "STYLE RULES",
            "- Write explanations in Vietnamese. Write English examples in English.",
            "- Be concise: the learner dislikes long text and rote lists. Every bullet must be short and useful today. Respect every word limit below; when in doubt, leave it out.",
            "- Examples must be natural, correct, everyday sentences about the learner's real life (see profile), with simple A2-B1 vocabulary, and should model the grammar the learner often gets wrong.",
            "- Teach reusable chunks that keep their preposition (spend time on, focus on, before going to bed) and slot frames like \"allows [person] to [verb]\". Never explain tenses with exam-style rules. When a rule helps, give it as two short switches (to + action, for + noun) or a one-line programmer analogy.",
            "- Never invent facts about the language. If a usage depends on region (British or American) or you are unsure, say so briefly in the caveat field.",
            "- Reply with ONE JSON object only. No markdown, no code fences, no text outside the JSON.",
        ]
        return lines.joined(separator: "\n")
    }

    static func card(front: String, hint: String?, examples: [String]) -> String {
        let h = hint ?? ""
        var lines = [
            "Create a study card for one line from the learner's sticky note.",
            "",
            #"English line: "\#(front)""#,
            #"Learner's own note beside it (may be a Vietnamese meaning, a Vietnamese-spelled guess of the sound, or empty): "\#(h)""#,
        ]
        if !examples.isEmpty {
            lines.append("Related lines from the same note: " + examples.map { #""\#($0)""# }.joined(separator: "; "))
        }
        lines += [
            "",
            "Return JSON with exactly these keys:",
            #"{"#,
            #"  "phrase": the English phrase, cleaned (fix obvious typos, keep the learner's wording otherwise),"#,
            #"  "meaning_vi": short Vietnamese meaning (max 8 words). If the learner's own note gives a meaning that is correct for how the phrase is used in their context, lead with THAT meaning in the learner's own words and add other senses only after it; if the note is wrong or incomplete, correct it politely in "usage","#,
            #"  "kind": e.g. "cụm động từ", "thành ngữ", "mẫu câu", "từ vựng", "dạng nói rút gọn","#,
            #"  "pattern": the reusable structure with placeholders, e.g. "take + someone + to + place" (or null),"#,
            #"  "usage": array of 1-2 Vietnamese bullets, max 15 words each: only what the learner needs to use it correctly (when to use it, what it is often confused with),"#,
            #"  "examples": array of exactly 2 objects {"en": "...", "vi": "..."}; put the most typical everyday example first because the small card shows only that one,"#,
            #"  "mistakes": array of 0-1 objects {"wrong": "...", "right": "...", "why_vi": "..."} (typical errors of a Vietnamese speaker),"#,
            #"  "sound": null, or {"ipa": "...", "heard_as": "how it sounds in fast speech, spelled the way a Vietnamese speaker would hear it", "tip_vi": "one tip, max 12 words", "code": "1" for weak form | "2" for linking | "3" for sound change or dropped sound}. Include sound only when the phrase has weak forms, contractions, linking or another listening trap,"#,
            #"  "quick": {"prompt_vi": "one Vietnamese instruction (max 12 words) asking the learner to write or say ONE sentence about their own life using the phrase", "answer_hint": "optional hint"},"#,
            #"  "caveat": null unless really needed, else one Vietnamese note of max 12 words"#,
            #"}"#,
        ]
        return lines.joined(separator: "\n")
    }

    static func sentence(phrase: String, meaning: String?, task: String?, sentence: String) -> String {
        var lines = [
            #"The learner is practising this phrase: "\#(phrase)"\#(meaning.map { " (meaning: \($0))" } ?? "")."#,
        ]
        if let t = task, !t.isEmpty { lines.append(#"Task shown to the learner: "\#(t)""#) }
        lines += [
            #"Learner's sentence: "\#(sentence)""#,
            "",
            "Check the sentence as a strict but friendly tutor. Return JSON with exactly these keys:",
            "{",
            #"  "verdict": "good" (fully correct: no missing -s, article, preposition or be) | "ok" (understandable, minor errors) | "fix" (major errors or the phrase is misused),"#,
            #"  "corrected": the minimal correction of the learner's sentence (same meaning, same level),"#,
            #"  "natural": a more natural way a native speaker might say it, or null if the corrected sentence is already natural,"#,
            #"  "used_phrase_ok": true or false (was the target phrase used correctly?),"#,
            #"  "issues": array of up to 2 objects, the most important first (the learner can only fix one or two knots per session): {"type": one of third_person_s, plural_s, article, preposition, verb_tense, verb_form, word_choice, word_order, missing_word, spelling, other, "wrong": the exact wrong words from the learner's sentence, "right": the fix, "why_vi": "max 12 words, as a short rule or analogy"},"#,
            #"  "keep_phrase": one natural, reusable chunk (a collocation or a sentence frame, 2-6 words) that the learner could say again in another sentence and that fixes their most important mistake. It must keep its preposition and make sense on its own (good: "spend time on", "get on well with", "One thing I dislike is that"; bad: "the noise on", "is very"). Use null when the verdict is good or no such chunk exists,"#,
            #"  "keep_vi": Vietnamese meaning of keep_phrase, max 6 words, or null"#,
            "}",
            "Do not change the learner's meaning and keep their vocabulary level.",
        ]
        return lines.joined(separator: "\n")
    }

    static func translate(vi: String, context: String) -> String {
        var lines = [
            #"The learner wrote this in Vietnamese and wants to say it in English: "\#(vi)""#,
        ]
        if !context.isEmpty { lines.append(#"Context (nearby text from the sticky note): "\#(context)""#) }
        lines += [
            "",
            "Return JSON with exactly these keys:",
            "{",
            #"  "options": array of 2-3 objects {"en": "natural English", "register": "casual" | "neutral" | "formal", "note_vi": "Vietnamese note of max 10 words on when to use it or how it differs"},"#,
            #"  "key_phrase": the single most reusable phrase inside the best option (a phrase worth saving),"#,
            #"  "tip_vi": null unless there is a real grammar or word-choice trap, else one Vietnamese tip of max 15 words"#,
            "}",
            "Prefer common spoken English. Keep every option short and simple enough for an A2-B1 learner to say.",
        ]
        return lines.joined(separator: "\n")
    }

    static func coach(summary: String) -> String {
        let lines = [
            "Here are the learner's real study numbers from the app:",
            summary,
            "",
            "Act as a coach. Return JSON with exactly these keys:",
            "The app's four grade buttons are labelled in Vietnamese: Quên (forgot), Khó (hard), Nhớ (remembered), Dễ (easy). Use these Vietnamese labels, never Good/Hard/Again/Easy.",
            "{",
            #"  "summary_vi": 2-3 short Vietnamese sentences on what the numbers say (be honest, do not flatter, say when data is too thin to conclude),"#,
            #"  "focus": array of exactly 3 objects {"title_vi": "...", "why_vi": "one sentence tied to the numbers", "action_vi": "one concrete 5-minute action"},"#,
            #"  "dialogue": array of 6 objects {"speaker": "A" or "B", "text": "..."}: a short natural everyday dialogue that reuses the learner's hardest phrases so they can read it aloud"#,
            "}",
        ]
        return lines.joined(separator: "\n")
    }
}
