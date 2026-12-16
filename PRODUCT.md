# Product

<!-- impeccable:product-schema 1 -->

## Platform

macos

Native macOS app (Swift package, AppKit windows hosting SwiftUI views), macOS 14+, ad-hoc signed, used on one machine. Not in the impeccable platform list; follow macOS Human Interface Guidelines.

## Users

One learner (the owner), Vietnamese, adult, working at a Mac most of the day. English: reads fairly well, listening and speaking weak; goals are everyday conversation, job interviews, later IELTS. Studies in the evening with AI agents (Gemini, Codex) following `study/self/english/HOC.md`; those sessions happen outside this app.

## Product Purpose

Replace Apple Stickies for English phrases and **remind the learner to recall them** so they stick. After a study session the learner types new phrases (English phrase, wide gap, Vietnamese meaning) into a sticky note; through the day the app pops a small reminder card while they are at the Mac; spaced repetition decides when each phrase comes back. Success: phrases move from new to "thuộc" (recalled by typing on 3 different days) with little friction, and the learner wants to open the app.

## Positioning

A sticky note that knows which of its lines you already remember. Notes stay free text the learner writes by hand; the app reads them into phrases, quizzes Vietnamese → English by typing, and checks answers itself.

## Operating Context

- Sticky note windows float on the desktop beside work; one note holds ~20 phrase lines, some with meaning, some without, plus occasional rule or tip lines in Vietnamese.
- Reminder cards appear in a screen corner up to ~32 times a day, at least 30 minutes apart, 08:10–23:45 (learner's own settings), only when the learner is active and not typing.
- Card flow today: Vietnamese meaning + example with a blank → type the English phrase → app grades (Nhớ / Khó / Quên) → optional AI card details, "Đặt câu" (write a sentence, AI marks it), grade buttons with next interval.
- Supporting windows: Lịch nhắc (upcoming reminders, why not now), Danh sách cụm (all phrases, status), Cài đặt (four tabs).
- New phrases come from the learner typing them after a session with an AI agent.

## Capabilities and Constraints

- Spaced repetition 1, 3, 7, 14, 30 days; forget → 10 minutes. At most N phrases "đang học" at once (learner's setting 20), new ones wait.
- AI (local OpenCodex proxy) writes card content: meaning, pattern, example, common mistakes, listening note; grades written sentences.
- Phrases matching an error still pending in the Sổ lỗi of `NHAT-KY.md` are hidden from reminders (read-only).
- No audio/TTS (removed: machine voices sound unnatural). No study-session runner (removed 04/12/2026: sessions belong to the AI agents).
- UI copy is Vietnamese; phrases are English.

## Evidence on Hand

- Real note: 18 phrases ("It depends.", "in a while", "cut down on", "get on well with", "deal with a complaint", …), a tip line about "There is / There are".
- Screenshots of current card states in the session scratchpad (question, wrong answer, sentence check).

## Product Principles

1. Writing a phrase stays as fast as typing a line in Stickies.
2. A reminder costs seconds and then gets out of the way of work.
3. The note shows what the learner knows, not just what they wrote.
4. The app reminds; teaching and judging sessions belong to the AI agents.
