# Plan: `add`-command with Obsidian/Operon as datasource

Collected ideas and findings for a later planning session. Nothing here is
implemented yet.

## 1. Current state

- **Decision:** `add` is removed. It crashed with both backends — `Command::Add`
  called `backend.add(entry)`, which neither `Ptimelog::Operon` nor
  `Ptimelog::Timelog` implemented — so no working behaviour was lost. The
  command, its spec and the commented-out write-methods in `Timelog` are gone
  since 0.13.0.
- **The timelog.txt side is a separate, much smaller job.** See section 9.
- **Already built and kept:** `Operon#previous_entry`
  (`lib/ptimelog/operon.rb:51`). It returns the running timer's start, else the
  end of the day's last session, else `operon_start_time` (default `08:00`).
  The entry is hidden (`start **`) and has specs. `Timelog.previous_entry` is
  kept as well. Both are the hook a reimplementation starts from.

## 2. Hard limits from the Operon docs

1. **`trackers`, `duration` and `activeTracker` belong to Operon.** They can be
   read, but should not be edited by hand (`DOCS-012:92-117`). `add` cannot
   write tracked time.
2. **`datetimeStart` and `datetimeEnd` are user-settable fields**
   (`DOCS-012:70-71`). They describe a *planned* block — the only safe thing
   `add` could write.
3. **ptimelog only reads tracked time** (deliberate decision). A planned block
   written by `add` does not show up in `ptimelog show` until **Log as
   tracked** is pressed in Operon. The flow is always two steps.
4. **`{{operonId}}` resolves on its own.** A probe showed Operon replaces a
   literal `{{operonId:: {{operonId}}}}` shortly after the line appears,
   without a restart. ptimelog never has to mint ids. Should it ever be needed:
   ids are 7 characters of `[a-z0-9]` (`DOCS-015`), e.g.
   `SecureRandom.random_number(36**7).to_s(36).rjust(7, '0')`.
5. **Other template variables are unproven** on a line ptimelog writes
   (`{{date}}`, `{{status}}`, `{{priority}}`, see `DOCS-061`). Write literal
   values for those.

## 3. Shape of a written line

```markdown
- [ ] <description> {{operonId:: {{operonId}}}} {{ticket:: …}} {{ptimelog:: …}} {{datetimeStart:: YYYY-MM-DDTHH:MM:00}} {{datetimeEnd:: …}} {{dateScheduled:: YYYY-MM-DD}}
```

- **Start:** `previous_entry.finish_time`. **End:** the parsed time or offset;
  `parse_task` in `add.rb` already handles `-5`, `+5` and `HH:MM`.
- **`dateScheduled`:** matches the Operon setting
  `inlineTaskDailyNoteAddScheduledDate: true` and makes the task show under
  `## Heute geplant`.
- **Appending:** add the line as plain text so nothing else in the note moves.
  Do not rewrite the note through a markdown parser; the old dayplanner adapter
  had escaping trouble with `[`, `]`, `#`, `_` and `-`.

## 4. Where the line goes

Operon's Task Router (`DOCS-136:26-38`) offers five destinations: Daily Notes,
Weekly Notes, Specific File, Active File, Ask Every Time. A CLI can only serve
**Daily Notes** and **Specific File**. Operon has no "inbox" concept; Specific
File *is* the inbox.

Current local setup:

- **Operon** (`.obsidian/plugins/operon/data.json → ui.taskCreationProfile`,
  version 3): `specific-file`, pointing at `Operon/Tasks/Operon Inbox.md`, with
  heading keyword `Heute neu`.
- **Obsidian Core daily notes** (`.obsidian/daily-notes.json`): folder `daily`,
  format `YYYY-MM-DD`, template `intern/Templates/Daily Note.md`. The template
  has no tokens, so creating a missing note is a plain copy.

Placement depends on the destination:

| Destination   | Line lands                                                                 |
|---------------|----------------------------------------------------------------------------|
| Daily Notes   | under the first heading containing `Heute neu`; `##` created if missing    |
| Specific File | under a date heading like `## [[2026-10-08]]`; the Inbox already uses them |

Missing daily notes (`DOCS-137:56-64`): Operon creates them from the template;
with `createDailyNotesAsOperonTask` on, the note becomes the task's parent. That
setting is currently off.

## 5. Design options

Proposed config: `operon_task_add_location` with the values `"daily"`, an
absolute path, or `false` (default, disables `add`).

Three ways to determine the destination:

- **A. Read Operon's own settings** (`data.json` plus `daily-notes.json`)
  - Pro: never drifts from what Operon's Task Creator does.
  - Con: depends on Operon's private plugin data. It is versioned, its mode
    values are undocumented, and it is not a published contract
    (`DOCS-044`, `DOCS-046`).
- **B. Own ptimelog key**, reading only Core's `daily-notes.json` for the daily
  folder and format (earlier recommendation)
  - Pro: small, explicit, owned by ptimelog.
  - Con: repeats a setting Operon already has, so the two can disagree.
- **C. Delegate to `operon-cli`** (`operon task create`, `DOCS-127`)
  - Pro: the supported route, with preview, verified writes and parent linking.
  - Con: not installed here, needs Obsidian running plus the official Obsidian
    CLI, native Linux is "public beta", and the local Obsidian is a flatpak.
    A dead end for now.

## 6. Open questions

1. **Is `add` worth it at all,** given its output is invisible to `show` until
   tracked in Operon? The alternative is capturing directly in Operon.
2. **Destination:** A, B or C. Should `"daily"` follow Core's
   `daily-notes.json` or a ptimelog-owned folder?
3. **Missing note:** create it (from the template for daily notes, empty for a
   specific file) or refuse with a hint?
4. **Dry run:** add `add --dry-run` that prints the line without writing
   (about 3 lines; `confirm` already has `-n`)?
5. **Concurrent writes:** if Obsidian has the note open, its next save can
   overwrite ptimelog's line. Accept the risk, or document "close Obsidian
   first"?

## 7. Verification procedure

1. **Specs first:** exactly one line appended; the rest of the note stays
   byte-identical; the line reads back with the same fields; start equals
   `previous_entry`; `show` does **not** list it.
2. **Dry run:** prints the exact line and writes nothing.
3. **Real write with Obsidian closed:** back up the note, run `add`. `show`
   must be unchanged. In Obsidian the task gets a real id and appears on the
   Calendar. After **Log as tracked**, `show` has exactly one new entry with
   matching times. Restore the note.
4. **Regression check:** the session-parity check against
   `~/Obsidian/Things/export-operon-time` still matches (37/37 sessions over
   11 days at the time of writing).

## 8. Possible small step before the full design

Today "disabled" means `ptimelog add` is an unknown command. Once `add` comes
back for timelog.txt (section 9), Obsidian needs an explicit refusal: a
one-method `Operon#add` raising a `Ptimelog::Error` ("adding entries is not
supported for the Obsidian datasource") — same pattern as
`Operon::VaultNotFound`, with one spec.

## 9. Rebuilding `add` for the timelog.txt backend

The Obsidian/Operon side above is the hard problem. The timelog.txt side is
not: it is one appended line. `Command::Add` and
`spec/ptimelog/command/add_spec.rb` were deleted in 0.13.0, together with the
commented-out write-methods in `lib/ptimelog/timelog.rb`. What follows is what
a patch has to restore.

### The old code

The last version that actually wrote to timelog.txt:

    git show fe45a2a^:lib/ptimelog/command/add.rb

`fe45a2a` ("Switch to cmdparse for CLI and add Obsidian as datasource") turned
that into the `Entry`-based `Command::Add`, which never worked because no
backend implemented `add`. `9adbc86` ("Store the copied parts from the
add-command for later") copied the five write-methods into `Timelog` as
comments; the deletion commit removed them. Both are still readable in git.

### The CLI contract to restore

    $ ptimelog add 'ticket 1337: Implement requirements -- client coding'
    $ ptimelog add '-5 meeting: Discuss requirements -- client planning'
    $ ptimelog add '10:30 meeting: Discuss requirements -- client planning'

The whole entry is one quoted argument, in gTimelog's own format. A signed
prefix shifts by minutes, `HH:MM` or `H:MM` sets the time outright. Prefixing
an offset *before* a time does not work and never did (`-3 9:42 foo` parses
`9:42 foo` as the description) — the old spec pinned that as expected
behaviour.

The resulting line, appended to `timelog_txt`:

    YYYY-MM-DD HH:MM: ticket: description -- tags

timelog.txt records when a task *ended*, so only the finish time is written.
The start is implicit from the preceding line.

### Still in place

- `Timelog.timelog_txt` — the configured path, expanded
- `Timelog.previous_entry` — last non-empty, non-`**` line as an `Entry`
- `Timelog#tokenize` / `#parse` — the read side, unchanged
- `Operon#previous_entry` — the Operon equivalent, spec'd
- `DataSource#backend` — picks `Timelog.instance` or `Operon`

### What has to be built

1. **`Timelog#add`** — append the line, preceded by an empty line when the day
   changed. Five short methods in the old code; `timelog_txt.open('a')` is the
   whole write.
2. **A refusal for Operon.** `Command::Add` resolved its backend through
   `DataSource`, and with `obsidian: true` that is an `Operon` instance. Either
   guard on `DataSource#type == :timelog` or give `Operon#add` a raising stub
   (section 8). Without one of the two, `add` fails with `NoMethodError`
   again — which is how it died.
3. **Re-registration** — `autoload :Add` in `lib/ptimelog.rb` and
   `parser.add_command` in `exe/ptimelog`.

### Traps

1. **Do not route the write through `Entry`.** `Entry#finish_time=` rounds via
   `round_time` and `rounding` defaults to 15 (`lib/ptimelog/entry.rb`). An
   `add` at 10:37 would be written as `10:30` — permanent loss in the raw file,
   which is the one file that should stay exact. The old code passed a string
   for this reason. There is no `Entry#to_timelog`, only `from_timelog`; if you
   add one, keep it off the rounding writers.
2. **The empty-line check is narrow.** The old condition was
   `previous_entry.date == NamedDate.new.named_date('yesterday')`. After a week
   off, the previous entry is not from yesterday and the day separator is
   skipped. Compare against "not today" instead.
3. **`previous_entry` is day-only.** Since `show october`, `NamedDate` can
   return a range of days, and `DataSource` hands it straight to
   `Operon.new`. `Operon#previous_entry` has no caller in `lib/` today, so it
   never sees one; `add` would be the first. Guard it there (or in
   `Operon#previous_entry` itself) — unguarded, it writes the whole range into
   `entry.date` and the appended line is garbage.
4. **`previous_entry` skips `**`-lines,** so the start it reports after a lunch
   break is the pre-lunch finish. Harmless for timelog.txt, where no start is
   written; it matters for anything that displays or uploads the entry.
5. **A missing or empty timelog.txt** raises `Errno::ENOENT` or trips
   `tokenize(nil)` in `previous_entry`. The old spec had a "does not need
   existing entries" case; it was never implemented.
6. **`timelog` defaults to `true`** (`lib/ptimelog/configuration.rb`), and
   `DataSource#type` checks it before `obsidian`. A vault user who never set
   `timelog: false` gets the timelog backend.

### Acceptance

The old spec file listed these as pending; they are a good checklist:

1. appends exactly one line, the rest of the file byte-identical
2. appends an empty line when the day changed
3. `-5`, `+5`, `HH:MM`, `H:MM`, and `H:MM -3` combined, all under Timecop
4. offset-before-time parses as description, not as a time
5. the written time survives a read-back through `tokenize`

Roughly 15 lines of implementation plus specs, half an hour, for the
timelog.txt backend alone. Operon stays out — see sections 1 through 8.
