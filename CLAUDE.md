# rp4pro - instructions for Claude sessions

## Files (lane split, no duplication)
- STATUS.md: CURRENT STATE ONLY, short, overwritten each update, never a diary.
- FINDINGS.md: findings ledger. Each finding has ID, tag (OBS/DER/INF/UNK/EXT)
  and source. Edit in place; strike superseded ones with the reason.
  Never present INF as OBS.
- LOG.md: append-only action ledger, dated. Every action that changes device
  state or project files (flash, unlock, wipe, mode reboot, dumps, pulls).
- PLAN.md: the ordered plan for the remaining work (what comes next and why). Update it when
  the order or a decision changes; results go to FINDINGS/LOG, not here.
- TESTING.md: how we test (methods, not results). Update it when a new test method or tool
  is introduced.
- RESUME.md: the prompt for a new thread; rewritten at the end of a session.
- Commit to the local git repo after each meaningful step, files staged by name.
- All bookkeeping is verified before it is written: re-read the source, never
  infer state from memory of the session.

## Device safety
- Before any command that writes to the device (flash, erase, unlock/lock,
  set_active, mtkclient write), state it and get the owner's go-ahead.
- Device serial: JY202403040104241.

## Git
- What goes where, and nothing else:
  - this repo -> `git -C /Volumes/external2/rp4pro push origin main`,
    origin = https://github.com/skiretic/rp4pro.git (PUBLIC since 2026-12-03, made public by the owner;
    owner: "you can just push going forward, there is nothing secret here" = standing OK for this pair
    only. Still check the remote and scan the diff for credentials, Wi-Fi passphrases, vendor firmware,
    images or WADs before each push).
  - memory -> `git -C ~/.claude/projects/-Volumes-external2-rp4pro/memory push`,
    origin = https://github.com/skiretic/rp4pro-memory.git (PRIVATE).
    Stage memory files by name; never `add -A` there.
  - Kernel tree /Volumes/rp4build/mt6891-linux: origin = MT6891-Mainline/linux (PUBLIC,
    not ours). NEVER push it. Our work is on local branch `rp4pro`; copies of our files go
    in this repo under kernel/. A private kernel repo needs the owner to name it first.
  - Before any push: check remote URL + `gh repo view --json visibility`.
    PUBLIC = STOP, except the rp4pro main -> origin pair above. A pair not listed here = STOP and ask.
- Memory sync hooks: owner runs
  `~/.claude/projects/-Volumes-external2-rp4pro/memory/hooks/install-claude-hooks.sh /Volumes/external2/rp4pro`
  (Claude can't edit settings.local.json). Say "wrap up" to save + push memory.
- Images, APKs, .so, dumps stay out of git (.gitignore).

## Talking to the user
- Terse. 6 lines per message max unless asked for detail. Answer first.
- One topic per message. No section headers or mini-essays in chat.
- No emojis. ASCII only (`->` not arrows).
