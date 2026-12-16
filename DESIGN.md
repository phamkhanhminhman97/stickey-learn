---
name: StickyLearn
description: "Vở ô li mực tím: a sticky note in purple ink whose margin a red pen marks with what you already remember."
colors:
  ink: "#4B2A8C"
  ink-soft: "#5C4B88"
  red-pen: "#D0312D"
  red-margin: "#D0312D73"
  paper: "#FBFAF5"
  meta: "#6A6283"
  rule: "#6E8CC83D"
  field: "#FFFFFF"
  note-yellow: "#FFF38B"
  note-blue: "#B7E1FF"
  note-green: "#C8F5A8"
  note-pink: "#FFC8DD"
  note-purple: "#E1CCFF"
  note-gray: "#E0E0E0"
typography:
  display:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "26px"
    fontWeight: 500
  headline:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "24px"
    fontWeight: 600
  correction:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "22px"
    fontWeight: 400
  title:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "18px"
    fontWeight: 600
  field:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "16px"
    fontWeight: 400
  note-body:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "14px"
    fontWeight: 400
    lineHeight: "29px"
  phrase-row:
    fontFamily: "New York, ui-serif, Georgia, serif"
    fontSize: "14px"
    fontWeight: 600
  body:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "13px"
    fontWeight: 400
  label:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "12px"
    fontWeight: 400
  button:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "12px"
    fontWeight: 600
  verdict-label:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "12.5px"
    fontWeight: 600
  caption:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "11px"
    fontWeight: 400
  mark-label:
    fontFamily: "SF Pro, -apple-system, system-ui, sans-serif"
    fontSize: "10.5px"
    fontWeight: 600
  mono:
    fontFamily: "SF Mono, ui-monospace, Menlo, monospace"
    fontSize: "12px"
    fontWeight: 400
rounded:
  button: "6px"
  field: "8px"
  card: "12px"
spacing:
  hair: "2px"
  xs: "4px"
  sm: "8px"
  stack: "10px"
  md: "12px"
  lg: "16px"
  inset: "22px"
  gutter: "44px"
components:
  button-ink:
    backgroundColor: "{colors.ink}"
    textColor: "{colors.paper}"
    typography: "{typography.button}"
    rounded: "{rounded.button}"
    padding: "0 12px"
    height: "24px"
  button-ink-pressed:
    backgroundColor: "#4B2A8CCC"
    textColor: "{colors.paper}"
  input-ink:
    backgroundColor: "{colors.field}"
    textColor: "{colors.ink}"
    typography: "{typography.field}"
    rounded: "{rounded.field}"
    padding: "0 12px"
    height: "40px"
  note-page:
    backgroundColor: "{colors.note-yellow}"
    textColor: "{colors.ink}"
    typography: "{typography.note-body}"
    padding: "6px 8px"
    width: "340px"
    height: "320px"
  note-footer:
    textColor: "{colors.ink}"
    typography: "{typography.label}"
    padding: "0 10px 0 14px"
    height: "36px"
  reminder-card:
    backgroundColor: "{colors.paper}"
    textColor: "{colors.ink}"
    rounded: "{rounded.card}"
    padding: "16px 22px 18px"
    width: "420px"
  pen-mark:
    textColor: "{colors.red-pen}"
    width: "26px"
    height: "18px"
  schedule-window:
    backgroundColor: "{colors.paper}"
    width: "540px"
    height: "620px"
  schedule-row:
    textColor: "{colors.ink}"
    typography: "{typography.phrase-row}"
    padding: "0 22px"
    height: "30px"
  list-row:
    textColor: "{colors.ink}"
    typography: "{typography.phrase-row}"
    padding: "2px 0"
---

# Design System: StickyLearn

## Overview

**Creative North Star: "Vở ô li mực tím"**

Every surface is a page of a Vietnamese school notebook. The learner writes in purple ink; the app is the teacher holding a red pen. The note window is the exercise book: ruled blue lines, a thin red margin, and a red mark beside each phrase saying how well it is remembered. The reminder card is a single correction slip on ivory paper: a Vietnamese cue, a line to write on, and then a red tick or a red correction written over the mistake before the slip leaves on its own. The schedule reads like a class register (sổ đầu bài): one entry per day, a pen mark per review.

Density is low and quiet. A note is free text on ruled rows; a card holds one question; lists are one line per phrase with a mark in the margin. Status lives in marks and plain text counts ("18 cụm · 1 đến hạn"), never in badges, charts or colored chips. The red pen is scarce on purpose, so a red circle in the margin is impossible to miss.

The world is always light. Every window and card forces the light (Aqua) appearance, because purple ink is designed for paper.

**Key Characteristics:**
- Purple ink for everything the learner wrote, on every paper color.
- Red pen only for marks, "đến hạn", and what is wrong.
- System serif (New York) for what is studied; system sans for what the app says.
- Ruled rows whose height is derived from the font size; a 44pt margin owned by the pen.
- One ink-filled button per surface; every other control is a native macOS control.
- Verdicts report right or wrong, then close themselves in seconds.

## Colors

Three inks (purple, faded purple, red) on ivory or sticky-note paper, with a blue notebook rule.

### Primary
- **Purple Ink** (ink): every phrase the learner typed, in the note and on cards; the recall cue; headings in Lịch nhắc; the fill of the ink button; the word "Đúng" on a verdict line. It also serves as the "correct" color: a right answer stays purple and gets a red tick.

### Secondary
- **Faded Ink** (ink-soft): the Vietnamese meaning after the wide gap on a note line, whole tip lines, meanings under phrases in lists and cards, "N đã tích" and "Giải thích dòng" in the note footer, card close glyph, secondary explanations ("Bạn ghi: …", "Chưa nhắc ngay vì …").

### Tertiary
- **Red Pen** (red-pen): margin marks (tick, double tick, short tick, circle, cross, "mới"), the thick underline and the "đến hạn" label on a due line, "N đến hạn" counts, due times and statuses in Lịch nhắc, the corrected phrase and strikethroughs in a verdict, the words "Gần đúng" / "Chưa đúng" / "Chưa nhớ" on a verdict line, error text, the "Chưa nhớ" self-grade, and a pinned reminder time (filled alarm symbol).
- **Margin Red** (red-margin): the 1px vertical margin line of the note page only. It is red-pen at 45% so it reads as printed, not written.

### Neutral
- **Ivory Paper** (paper): background of reminder cards, Lịch nhắc, Danh sách cụm, and the paper-colored text on the ink button.
- **Pencil Violet** (meta): app-voice text that is not content: card header ("12:10 · lần 3"), placeholders in the answer field, "Để sau 30 phút", times and statuses in Lịch nhắc, "· lần tới …" after a verdict word, list status text, "quên N lần". Never on a note paper.
- **Notebook Rule** (rule): 1px ruled lines in the note page and the divider under the Lịch nhắc status block. It is a translucent blue (24% alpha) so it tints toward each paper color.
- **Field White** (field): fill of the card answer field, the only pure white surface.

### Note Papers
The six sticky colors are the note window background and the footer base. The learner picks one per note from a native menu labelled "Vàng", "Xanh dương", "Xanh lá", "Hồng", "Tím", "Xám" (note-yellow is the default). The note footer lays black at 4.5% over the paper color; nothing else changes per paper.

### Named Rules
**The Red Pen Rule.** Red marks memory and mistakes: pen marks, due, wrong, forgot, errors. It is never decoration, never a heading, never a button fill, never a count other than due or forgotten.

**The Teacher's Tick Rule.** Correct is purple ink plus a red tick. There is no green and no yellow for right or close; "Gần đúng" is written in red like any correction.

**The Same Ink Rule.** Ink and ink-soft are identical on all six papers and on ivory. Never retint text per note color.

**The Always-Paper Rule.** Every surface forces the light appearance. There is no dark variant.

## Typography

**Display Font:** New York (the macOS system serif, via the system font's serif design; falls back to the system font)
**Body Font:** SF Pro (the macOS system font)
**Label/Mono Font:** SF Mono, only for sentence patterns and IPA in AI card detail

**Character:** A bookish serif with full Vietnamese diacritics carries the learner's handwriting; the plain system sans is the app's quiet voice around it.

### Hierarchy
- **Display** (serif, 500, 26pt, +2pt line spacing): the Vietnamese cue on a recall card.
- **Headline** (serif, 600, 24pt): the phrase on a card (ask and copy stages), the phrase in a correct or forgot verdict, the phrase heading in the Danh sách cụm detail pane. Italic when the red pen writes the forgotten answer.
- **Correction** (serif, 22pt): wrong or close verdict. The right phrase in red italic above, the typed phrase in purple regular below.
- **Title** (serif, 600, 18pt): the next phrase in the Lịch nhắc status block. The session-end line ("Xong N thẻ.") uses 20pt semibold.
- **Field** (serif, 400, 16pt): text typed into the card answer field.
- **Note body** (serif, 400, the note's font size; default 14pt, user range 9–40pt): all note text, phrases and Vietnamese alike. Line height is fixed to the ruled row (29pt at 14pt).
- **Phrase row** (serif, 600, 14pt): the phrase in Lịch nhắc and Danh sách cụm rows. An example sentence on a copy card uses the same 14pt serif, regular italic, in ink-soft.
- **Body** (sans, 400, 13pt): card text buttons ("Không nhớ" at 600), AI card detail, empty-state copy. A meaning on a copy card is 14pt ink-soft; a revealed meaning is 16pt semibold ink; the detail-pane meaning is 15pt medium.
- **Label** (sans, 12pt): note footer, card header, list meanings, day-heading notes. Day headings in Lịch nhắc are 13pt semibold ink. Schedule times are 12.5pt with monospaced digits.
- **Button** (sans, 600, 12pt): the ink button.
- **Verdict line** (sans, 12.5pt): the verdict word at 600 ("Đúng", "Gần đúng", "Chưa đúng", "Chưa nhớ"), then " · lần tới …" at 400 in meta. Sentence case, no tracking, no eyebrow label above the answer.
- **Caption** (sans, 11pt): list status, "quên N lần". The Lịch nhắc footer uses 11.5pt, single line, tail-truncated.
- **Mark label** (sans, 600, 10.5pt): the written marks "mới", "chờ", "đến hạn".

### Named Rules
**The Two Hands Rule.** Serif is what is being studied: phrases, the recall cue, everything typed into a note. Sans is what the app says: times, counts, statuses, buttons. The only sans inside a note page is the pen's own words ("mới", "chờ", "đến hạn").

**The Plain Text Rule.** A note stays plain text in one font and one size. Meaning and tip coloring, due underlines and margin marks are drawn as temporary layout attributes; the saved text never changes.

## Layout

**Note page.** Default window 340×320pt, minimum 230×130pt; new windows cascade 28pt from 70pt in from the top-left of the screen. The text inset is 8×6pt. Row height = round(font size × 2.05), set as both minimum and maximum line height (29pt at the default 14pt). A 1px rule sits at the bottom of every line fragment and continues every row height below the last line to the bottom of the window, so an empty page is still ruled. Tab stops every 36pt.

When study is on (graduation-cap toggle), a 44pt gutter opens on the left: text is excluded from it, a 1px margin-red line is drawn at x=43, and each phrase line gets a mark centred at x=22, vertically at baseline − 0.55 × x-height. A due line also gets "đến hạn" 10pt after its last character. The 36pt footer appears only in study mode and the text scroll inset grows to match.

**Reminder card.** 420pt wide, height follows content (a revealed card's scroll area caps at 420pt). Insets 22pt horizontal, 16pt top, 18pt bottom; 10pt between header and body. Placed 12pt to the right of the note it came from, else to the left, else in the top-right of the screen 18pt from the edges. It floats on all Spaces. An automatic reminder appears without taking focus; cards the learner opens ("Ôn ngay", explain) take focus.

**Lịch nhắc.** Fixed 540×620pt. 22pt horizontal inset everywhere. Status block 16pt vertical padding, then a 1px rule. Day headings have 16pt above, 4pt below. Rows are 30pt tall: 80pt time column, 26×18pt mark slot plus 8pt, phrase and meaning 10pt apart on a shared baseline, status and alarm menu at the trailing edge. Refreshes every 15 s.

**Danh sách cụm.** Native split view: list pane minimum 320pt (ideal 360pt), detail minimum 360pt, window minimum 780×520pt. The filter and search header has 10pt padding and 8pt between rows. Detail pane 16pt padding, 12pt between blocks.

### Named Rules
**The Ruled Row Rule.** Note rows are always round(font size × 2.05) tall and every row sits on a 1px rule. Change the font size and the rules follow; never set a fixed row height.

**The Margin Belongs to the Pen Rule.** The 44pt gutter holds marks and nothing else, and it exists only when the note is being studied. Marks never enter the text column.

## Elevation & Depth

Flat paper. Surfaces have no custom shadows. Depth comes from the native macOS window shadow on note windows and on the card panel, and from tonal layers: black at 4.5% over the paper color for the note footer, ink at 4% over ivory for the Lịch nhắc footer, white at 55% for the sentence-check feedback box inside a card.

### Shadow Vocabulary
- **Window shadow** (the system shadow; `hasShadow = true`): note windows and the floating card panel. Nothing else.
- **Card hairline** (0.5pt stroke, black at 12%): the edge of the card shell, so ivory reads against a white desktop.

### Named Rules
**The Flat Sheet Rule.** If something needs to stand out, it gets a pen mark or ink weight, not a shadow, glow or raised tile.

## Shapes

Continuous (squircle) corners, three steps: 12pt for the card shell, 8pt for the answer field and the feedback box, 6pt for the ink button. Note windows keep native titled-window corners with only the close button visible (minimize and zoom are hidden; the title bar is transparent and untitled).

Pen strokes are round-capped and round-joined: 1.9pt for margin and list marks (1.8pt for the list circle), 2.6pt for the verdict tick. Rules and the margin line are exactly 1px. The tick is a check with a short down-stroke and a long up-stroke (break at 36% of the width, 55% of the height).

## Components

### Buttons
Tactile ink on paper, used sparingly.
- **Ink button (primary):** ink fill, paper text, 12pt semibold, 24pt tall, 12pt side padding, 6pt continuous corners; pressed lowers the fill to 80% opacity. One per surface: "Ôn ngay" (note footer, Lịch nhắc), "Hiện nghĩa" (ask card), "Nhớ" (self-grade). It is the default (Return) action where it appears.
- **Text buttons (plain):** no chrome. "Không nhớ" (13pt semibold ink), "Để sau 30 phút" (13pt meta, Esc), "Chưa nhớ" (13pt semibold red-pen; it records a forget), "Giải thích dòng" (12pt ink-soft), "N cụm" in the note footer (opens Lịch nhắc).
- **Everything else:** native bordered buttons, link buttons and menus ("Nhắc thử ngay", "Đổi cách nhắc…", "Thử lại", "Đóng", "Xem thêm").

### Inputs / Fields
- **Ink field (card answer):** plain text field, 40pt tall, 12pt side padding, white fill, 1pt ink-soft stroke at 45%, 8pt continuous corners, 16pt serif in ink. It focuses itself when the card appears. Placeholders: "Gõ cụm tiếng Anh rồi Enter" (recall), "Gõ lại cụm một lần rồi Enter" (copy).
- **Everything else:** native rounded-border text fields ("Tìm cụm hoặc nghĩa", "Viết một câu tiếng Anh…", "Sửa lại câu rồi Enter…") and the native segmented picker ("Tất cả", "Đến hạn", "Mới", "Hay quên", "Tạm dừng").

### Navigation (note chrome)
A trailing title-bar accessory with four SF Symbols at 24×24pt, 2pt apart, ink at 72%: plus (new note, ⌘N), paint palette (native color menu), pin / pin.fill (float above other windows), graduationcap / graduationcap.fill (study this note). Fill means on.

### Note Page (signature)
The notebook page. Note-paper background, serif note body in ink, meanings after the wide gap and whole tip lines in ink-soft, ruled rows per the Ruled Row Rule. In study mode: the 44pt gutter with pen marks, the margin line, a thick red underline under the phrase part of a due line plus "đến hạn" after it, and the footer: "N cụm" · "N đến hạn" (semibold red, only when > 0) · "N đã tích" (ink-soft, only when > 0) · spacer · "Giải thích dòng" · "Ôn ngay". Marks refresh every 60 s and on every edit. The scroller draws no track; its knob is a 6pt rounded bar of ink at 25%. Selection is ink at 18%.

### Pen Marks (signature)
One vocabulary shared by the note gutter, Lịch nhắc and Danh sách cụm (the same mark function feeds all three). In lists the mark sits in a fixed 26×18pt slot, even when empty, so phrases stay aligned.

| Mark | Meaning | Drawn as | Where |
|---|---|---|---|
| Tick | remembered (known) | red tick (gutter ~15×11pt, list 13×10pt) | everywhere |
| Double tick | mastered: typed right on 3 different days | two ticks offset ±3pt (list: overlapping by 4pt) | everywhere |
| Short tick | shaky: last grade Khó or Quên, or still learning or relearning | stunted tick (list 9×6pt) | everywhere |
| Red circle | due now | 14pt circle (list 13pt, 1.8pt stroke) | everywhere; in the note also a red underline plus "đến hạn" |
| "mới" | new, never reviewed | 10.5pt semibold red-pen text | everywhere |
| "chờ" | held back: matches an error still pending in the Sổ lỗi | 10.5pt semibold ink text, not red | everywhere |
| Cross | forgot in this review (grade Quên) | 10×10pt red X (list 9×9pt) | Lịch nhắc only |

Precedence when several apply: chờ, then mới, then due, then mastered, then shaky, then tick.

### Reminder Card
A correction slip. Ivory shell (reminder-card tokens, 0.5pt hairline, window shadow, light appearance), draggable by its background. The header row is "HH:mm · lần N" / "HH:mm · cụm mới" / "HH:mm · giờ bạn hẹn" (12pt meta, one line), then a 10pt bold xmark in an 18×18pt hit area.
- **Recall** (phrase already learned): display cue in ink (top 4pt) → ink field (top 18pt) → row "Không nhớ" … "Để sau 30 phút" (top 14pt). No example, no usage, no grade buttons.
- **Copy** (new phrase): headline phrase → meaning 14pt ink-soft (top 4pt) → first example 14pt serif italic ink-soft (top 8pt) → ink field (top 16pt) → "Để sau 30 phút" right-aligned (top 12pt).
- **Ask** (phrase with no meaning to quiz from): headline phrase → "Hiện nghĩa" ink button … "Để sau 30 phút". Revealing shows the meaning (16pt semibold), "Bạn ghi: …", the sentence pattern (12pt mono ink), one example, "Xem thêm" / "Thu gọn" for the rest, and the self-grade row "Chưa nhớ" (red) … "Nhớ" (ink button). Never four grade levels.
- **Verdict:** see below. Enter or Esc closes it at once; otherwise it closes itself.

### Verdict
Right or wrong, nothing else.
- **Correct:** a 22×17pt red tick drawn stroke by stroke beside the phrase in headline type, ink.
- **Forgot (nothing typed):** the answer in headline italic, red-pen, fading in.
- **Wrong or close:** the right phrase in 22pt serif italic red-pen with the differing words underlined in red, fading in and rising 4pt; below it the typed phrase in 22pt serif regular ink, the whole line struck through in red as the correction inks in (a missing word leaves nothing to strike word by word).
- **Verdict line:** 14pt below the answer: the verdict word (ink for "Đúng", red-pen otherwise) · "lần tới …" in meta. Nothing sits above the answer.
- **Motion:** ink-in is ease-out 0.35 s after a 0.12 s delay. The card closes (or moves to the next card in an "Ôn ngay" run) after **1.5 s** when correct and **3.2 s** otherwise. After a self-grade the card shows "Đã ghi: …" and closes after 0.9 s.

### Schedule Rows (Lịch nhắc)
Status block first: the next phrase (20pt serif semibold ink), "được nhắc khoảng HH:mm" (13pt ink-soft), "Chưa nhắc ngay vì …" (12pt ink-soft) when something holds it back, then "Ôn ngay" · "Nhắc thử ngay" … "Đổi cách nhắc…". Day headings: "Hôm nay, Thứ Sáu 4/12" / "Mai, …" / "Sau đó" / "Đang tạm dừng nhắc" (13pt semibold ink) with a note ("đã ôn 9 lần", "7 cụm") in 12pt meta. Each row: time, pen mark, phrase plus meaning, status, alarm menu. Due rows show "bây giờ" and "đến hạn" in semibold red-pen; the red circle follows memory state, so a due phrase keeps it even when its reminder slot is later; done rows show the grade in lowercase ("nhớ", "khó", "quên", "dễ") with its mark; upcoming rows show "lần N", "cụm mới" or "giờ bạn hẹn". The alarm button shows only on row hover or when a time is pinned (filled red-pen, status reads "hẹn HH:mm"); hovered rows tint ink at 5%. Right-click opens the same menu. The footer has two meta lines of counts in plain text.

### List Rows (Danh sách cụm)
A native inset list on ivory. Pen mark, then phrase (phrase-row type, ink, one line) over meaning (12pt ink-soft, or "chưa có nghĩa"), 8pt apart horizontally and 2pt vertically. The trailing column has the status in caption type (meta, red-pen when due: "mới", "học lại", "đến hạn", "ôn sau N ngày", "đã thuộc · ôn sau N ngày", "tạm dừng") and "quên N lần" in meta when the phrase has lapsed. Suspended or removed phrases drop to 55% opacity. The summary line above the list is "N cụm" (semibold ink) · "N đến hạn" (semibold red) · "N mới" · "N đang nhớ" (meta).

## Do's and Don'ts

### Do:
- **Do** write every learner phrase in ink (#4B2A8C) and every meaning or tip in ink-soft (#5C4B88), whatever the paper color.
- **Do** derive note row height as round(font size × 2.05) and draw a 1px rule under every row, continuing to the bottom of the window.
- **Do** show memory state only through the pen-mark vocabulary, in the 44pt gutter or the 26×18pt list slot.
- **Do** keep exactly one ink button per surface, as the default action.
- **Do** write counts as plain text ("18 cụm · 1 đến hạn"), with only the due count in semibold red.
- **Do** let a verdict close itself: 1.5 s when correct, 3.2 s otherwise, Enter or Esc closes it now.
- **Do** force the light appearance on every new window or panel.

### Don't:
- **Don't** add game-like devices: badges, streaks, points, levels, progress rings, confetti, sounds or celebration animations. The only verdict motion is the ink-in.
- **Don't** turn the note into a table, grid, columns or form fields. It stays free text on ruled rows; marks are drawn beside it, never inserted into it.
- **Don't** use emoji as icons or status. Chrome uses SF Symbols; status uses pen marks.
- **Don't** build custom controls beyond the ink button and the ink field. Buttons, fields, menus, segmented pickers, lists and sheets are native macOS controls.
- **Don't** use red for decoration, headings, links, button fills or neutral counts, and don't use green or yellow to mean right or close.
- **Don't** add four-level grade buttons or statistics dashboards. Grading comes from what the learner typed; the only self-grade is "Chưa nhớ" / "Nhớ".
- **Don't** put meta text on a note paper; note chrome and the "chờ" mark use ink and ink-soft.
- **Don't** add custom shadows, glows or raised tiles; depth is the system window shadow and the card hairline.
