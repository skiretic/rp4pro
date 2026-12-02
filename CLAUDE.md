# rp4pro - instructions for Claude sessions

## Files (lane split, no duplication)
- STATUS.md: CURRENT STATE ONLY, short, overwritten each update, never a diary.
- FINDINGS.md: findings ledger. Each finding has ID, tag (OBS/DER/INF/UNK/EXT)
  and source. Edit in place; strike superseded ones with the reason.
  Never present INF as OBS.
- LOG.md: append-only action ledger, dated. Every action that changes device
  state or project files (flash, unlock, wipe, mode reboot, dumps, pulls).
- Commit to the local git repo after each meaningful step, files staged by name.
- All bookkeeping is verified before it is written: re-read the source, never
  infer state from memory of the session.

## Device safety
- Before any command that writes to the device (flash, erase, unlock/lock,
  set_active, mtkclient write), state it and get the owner's go-ahead.
- Device serial: JY202403040104241.

## Git
- This repo has NO remote. Do not add one or push without the owner naming the
  target in that message (global rule).
- Images, APKs, .so, dumps stay out of git (.gitignore).

## Talking to the user
- Terse. 6 lines per message max unless asked for detail. Answer first.
- One topic per message. No section headers or mini-essays in chat.
- No emojis. ASCII only (`->` not arrows).
