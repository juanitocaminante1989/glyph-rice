# Glyph: project instructions

Read the `glyph-core` skill before touching QML, plus the skill of the module you are editing.

## Keep the skills in step with the code

Every time a feature is added, modified or removed, update the project skills in `.claude/skills/`
as part of the same task and the same commit, without waiting to be asked.

- **The feature belongs to an existing module:** update that module's `glyph-<module>/SKILL.md`.
- **It is a new module or panel with no skill that fits:** create `glyph-<name>/SKILL.md`.
- **It is shared** (Theme, Sys, Rules, `services/`, `components/`, global shortcuts, install):
  update `glyph-core`, and also any module skill whose behaviour changes.
- **It is removed or renamed:** remove or fix what the skills say about it; delete the skill if its
  module is gone.

Skip it only when nothing a skill describes, or should describe, has changed: a typo, formatting, or
a fix or refactor that leaves behaviour, files and conventions as they were.

How to write them:

- Same format as the existing ones: frontmatter with `name` (same as the folder) and `description`
  (what it covers, main files, "Use when ..."), then a short body in English.
- Correct the outdated sentence instead of appending a changelog. Describe how it works now.
- Keep what is not obvious from the code: which files, state keys, signals, shortcuts, how to extend
  it, gotchas. Check every name against the code before writing it.
- If the files or scope of a skill change, update its `description` too.

In the final report, say which skills were updated or created, or why none needed it.
