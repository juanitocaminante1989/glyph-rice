---
name: glyph-note
description: Glyph quick notes (note/Note.qml, NoteReminders.qml, notes.py) - markdown files in Documents/Notes, search, history, autosave, reminders, trash. Use when editing the notes panel or its python helper.
---

# Note (`config/quickshell/glyph/note/`)

`Super+T` (`vars.kbQuickNote`, `shell:note`). Notes are plain markdown files in `~/Documents/Notes` (`ensureDir()`); search, history drawer, autosave, per-note reminders, delete to trash via `gio trash` or `trash-put`.
- `notes.py` is the helper process (`helper(action,args)`, `start`, `request(action, note)`; actions like `read`, `fresh`, `trash`, list). It reserves names exclusively (even on filesystems without hard links), tolerates unreadable/removed files, and emits ASCII JSON so odd filenames/newlines survive QML process output.
- Note.qml state machine: switching notes waits for the pending write to finish (`advance`); on error the editor keeps the original buffer; `setEditor(name, revision, text)` guards against stale responses by revision; `leaveHistory`, `saveCopy`, `copyNote`, `refresh/finishList`, time bucketing `bucket(ts)`/`when(ts)`.
- `NoteReminders.qml`: deadlines in `Theme.state.noteReminders` (file name -> unix ms); `schedule(name, minutes)`, `cancel`, `remaining`, `pending`, `tick()` with adaptive `nextInterval`. Reminders fire notifications. The reminder menu is `toggleReminderMenu/setReminder`.
- Test the helper changes by running `notes.py` manually with temp dir; there is no automated test for it.
