#!/bin/bash
# stage-card.sh: put the RP4 Pro SD install files into /rp4pro/ on the microSD
# (research/sd-install.md).  DRY RUN unless --apply.  Never formats, never
# repartitions, never touches anything outside <card>/rp4pro/, never overwrites
# an existing file whose content differs (names are versioned), never touches
# the rootfs / persist.img the handheld is running from.
#
# Target (one of):
#   --card /Volumes/NAME      card mounted on this Mac (exFAT)
#   --ssh root@HOST           handheld running Debian with the card at /mnt/sd
#                             (key ~/.ssh/rp4pro_ed25519; remounts /mnt/sd rw only
#                             for the copy, then read-only again)
# Commands:
#   init  --rootfs FILE --mods FILE [--persist-size MiB] [--name NAME]
#         first install: rootfs as ROOTFS, modules tarball, persist.img (ext4,
#         label STORAGE, default 4096 MiB), bootstate.bin, boot.conf, .nomedia
#   try   --rootfs FILE [--name NAME]   copy a new rootfs, set TRY= (A/B trial)
#   mods  --mods FILE                   copy a modules tarball (BEFORE flashing
#                                       the boot image of that kernel release)
#   promote                             TRY -> ROOTFS once bootstate shows it ok
#   status                              boot.conf, bootstate, files, free space
#   disable | enable                    create / remove rp4pro/nosdboot
#   state-reset                         rewrite bootstate.bin (RP4BS1 + zeros) through
#                                       the filesystem: clears all counters; also the fix
#                                       when the handheld says "does not start with RP4BS1"
# FILE needs FILE.sha256 next to it (sha256sum format); it is re-checked here.
# NAME defaults to rootfs-<parent dir>.squashfs (.../rootfs/v11/rootfs.squashfs ->
# rootfs-v11.squashfs).
# The modules tarball and persist.img hold VENDOR FIRMWARE / private data:
# they go to the card only, never to git or any public place.
set -u
APPLY=0; CARD=""; SSHT=""; CMD=""; ROOTFS=""; MODS=""; NAME=""; PSIZE=4096
KEY=${RP4_SSH_KEY:-$HOME/.ssh/rp4pro_ed25519}
STAGE_TMP=${STAGE_TMP:-/Volumes/rp4build/sdstage-tmp}

die() { echo "stage-card: ERROR: $*" >&2; exit 1; }
say() { echo "stage-card: $*"; }
usage() { awk 'NR > 1 && !/^#/ {exit} NR > 1 {sub(/^# ?/, ""); print}' "$0"; exit 2; }

while [ $# -gt 0 ]; do
	case "$1" in
	--apply) APPLY=1 ;;
	--card) CARD=${2%/}; shift ;;
	--ssh) SSHT=$2; shift ;;
	--rootfs) ROOTFS=$2; shift ;;
	--mods) MODS=$2; shift ;;
	--name) NAME=$2; shift ;;
	--persist-size) PSIZE=$2; shift ;;
	init|try|mods|promote|status|disable|enable|state-reset) CMD=$1 ;;
	-h|--help) usage ;;
	*) die "unknown argument $1 (--help)" ;;
	esac
	shift
done
[ -n "$CMD" ] || usage
[ -n "$CARD" ] && [ -n "$SSHT" ] && die "--card or --ssh, not both"
[ -n "$CARD$SSHT" ] || die "need --card /Volumes/NAME or --ssh root@HOST"
case "$PSIZE" in ''|*[!0-9]*) die "--persist-size is MiB, digits only" ;; esac
[ "$PSIZE" -ge 512 ] || die "--persist-size below 512 MiB makes little sense"
[ $APPLY = 1 ] && say "APPLY: changes will be made" || say "DRY RUN (nothing is written; add --apply)"

# --- target primitives -------------------------------------------------
if [ -n "$SSHT" ]; then
	SD=/mnt/sd
	rsh() { ssh -i "$KEY" -o BatchMode=yes -o ConnectTimeout=10 "$SSHT" "$@"; }
else
	SD=$CARD
fi
D=$SD/rp4pro

t_exists() { if [ -n "$SSHT" ]; then rsh "test -e '$1'"; else test -e "$1"; fi; }
t_cat() { if [ -n "$SSHT" ]; then rsh "cat '$1'" 2>/dev/null; else cat "$1" 2>/dev/null; fi; }
t_sha() {	# sha256 of a file on the target
	if [ -n "$SSHT" ]; then rsh "sha256sum '$1'" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi
}
t_free_mib() {
	if [ -n "$SSHT" ]; then rsh "df -Pm $SD" | awk 'NR==2 {print $4}'; else df -Pm "$SD" | awk 'NR==2 {print $4}'; fi
}
# raw first 4 KiB of bootstate.bin (bypasses the exFAT page cache on the handheld)
t_bootstate() {
	if [ -n "$SSHT" ]; then
		rsh "if [ -x /usr/local/bin/rp4-sdmap ]; then /usr/local/bin/rp4-sdmap pread $D/bootstate.bin; else dd if=$D/bootstate.bin bs=4096 count=1 iflag=direct 2>/dev/null; fi" | tr -d '\000'
	else
		tr -d '\000' < "$D/bootstate.bin"
	fi
}
act() {	# act DESCRIPTION -- command...   (runs only with --apply)
	desc=$1; shift; [ "$1" = -- ] && shift
	if [ $APPLY = 1 ]; then say "do: $desc"; "$@" || die "failed: $desc"; else say "would: $desc"; fi
}

RW=0
rw_on() {
	[ -n "$SSHT" ] || return 0
	[ $APPLY = 1 ] || { say "would: remount $SD read-write for the copy"; return 0; }
	rsh "mount -o remount,rw $SD" || die "remount rw failed"
	RW=1; trap rw_off EXIT; say "$SD remounted read-write"
}
rw_off() {
	[ $RW = 1 ] || return 0
	rsh "sync; mount -o remount,ro $SD" && say "$SD back to read-only" || say "WARNING: remount ro failed: run 'sync; mount -o remount,ro $SD' on the handheld"
	RW=0
}

# copy a local file to the target (to NAME.part, then rename), then compare sha256
put() {	# put LOCALFILE TARGETPATH EXPECTED_SHA
	if [ -n "$SSHT" ]; then
		act "copy $1 -> $SSHT:$2" -- sh -c "ssh -i '$KEY' -o BatchMode=yes '$SSHT' \"cat > '$2.part'\" < '$1' && ssh -i '$KEY' -o BatchMode=yes '$SSHT' \"sync; mv '$2.part' '$2'\""
	else
		act "copy $1 -> $2" -- sh -c "cp -X '$1' '$2.part' && sync && mv '$2.part' '$2'"
	fi
	if [ $APPLY = 1 ]; then
		got=$(t_sha "$2"); [ "$got" = "$3" ] || die "sha256 of the copy $2 is $got, expected $3"
		say "copy verified: $2"
	fi
}
put_text() {	# put_text TARGETPATH (content on stdin)
	tmp=$(mktemp); cat > "$tmp"
	if [ $APPLY = 1 ]; then
		if [ -n "$SSHT" ]; then rsh "cat > '$1.part' && sync && mv '$1.part' '$1'" < "$tmp" || die "write $1"
		else cp -X "$tmp" "$1.part" && sync && mv "$1.part" "$1" || die "write $1"; fi
		say "wrote $1"
	else
		say "would write $1:"; sed 's/^/    | /' "$tmp"
	fi
	rm -f "$tmp"
}

local_sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
checked_sha() {	# checked_sha FILE: its sha256, after comparing with FILE.sha256
	[ -f "$1" ] || die "no such file $1"
	[ -s "$1.sha256" ] || die "$1.sha256 missing (sha256sum format)"
	want=$(head -n 1 "$1.sha256" | cut -d' ' -f1)
	say "sha256 $1 ..." >&2
	got=$(local_sha "$1")
	[ "$got" = "$want" ] || die "$1: sha256 $got does not match $1.sha256 ($want)"
	echo "$got"
}

# stage FILE as NAME (+ NAME.sha256); identical existing copy = skip, different = refuse
stage_file() {	# stage_file LOCAL NAME
	sha=$(checked_sha "$1") || exit 1
	if t_exists "$D/$2"; then
		if [ "$(t_cat "$D/$2.sha256" | cut -d' ' -f1)" = "$sha" ] && [ "$(t_sha "$D/$2")" = "$sha" ]; then
			say "$2 already on the card, identical: skip"; return 0
		fi
		die "$D/$2 exists with different content: pick another --name (names are versioned, never overwritten)"
	fi
	put "$1" "$D/$2" "$sha"
	echo "$sha  $2" | put_text "$D/$2.sha256"
}

conf_get() { t_cat "$D/boot.conf" | sed -n "s/^$1=//p" | tail -n 1 | tr -d '\r'; }
conf_set() {	# conf_set KEY VALUE ...  (empty VALUE removes the key); writes boot.conf
	cur=$(t_cat "$D/boot.conf")
	[ -n "$cur" ] || cur="# rp4pro SD boot config: read by rp4-sdboot (never sourced), written by tools/sd-install/stage-card.sh
# keys: ROOTFS TRY PREV PERSIST DELAY VERIFY(first|always|never) TRY_MAX MAX_FAIL PERSIST_DIRS (research/sd-install.md)"
	while [ $# -ge 2 ]; do
		k=$1; v=$2; shift 2
		cur=$(printf '%s\n' "$cur" | awk -v k="$k" -v v="$v" '
			BEGIN {done=0} index($0, k "=") == 1 {if (!done && v != "") print k "=" v; done=1; next} {print}
			END {if (!done && v != "") print k "=" v}')
	done
	printf '%s\n' "$cur" | put_text "$D/boot.conf"
}

active_name() {	# rootfs + persist the handheld runs from (ssh mode, SD-booted)
	[ -n "$SSHT" ] && rsh "cat /etc/rp4pro-sdboot/env 2>/dev/null" | sed -n "s/^$1=//p"
}

# --- sanity of the target ----------------------------------------------
if [ -n "$SSHT" ]; then
	rsh true || die "ssh $SSHT failed (key $KEY)"
	fs=$(rsh "awk '\$2==\"$SD\" {print \$3}' /proc/mounts")
	[ "$fs" = exfat ] || die "$SD on $SSHT is '$fs', expected exfat"
	say "target: $SSHT:$SD (exfat, $(rsh "awk '\$2==\"$SD\" {print \$1}' /proc/mounts"); kernel $(rsh uname -r))"
	ACT=$(active_name NAME); [ -n "$ACT" ] && say "handheld is running from the card: $ACT"
else
	[ -d "$CARD" ] || die "$CARD is not a directory"
	mp=$(df -P "$CARD" | awk 'NR==2 {print $6}')
	[ "$mp" = "$CARD" ] || die "$CARD is not a mount point (df says $mp)"
	case "$CARD" in /Volumes/*) ;; *) die "--card must be /Volumes/<name>" ;; esac
	if command -v diskutil > /dev/null; then
		info=$(diskutil info "$CARD")
		echo "$info" | grep -qi 'File System Personality: *ExFAT' || die "$CARD is not exFAT (diskutil info)"
		say "target: $CARD ($(echo "$info" | sed -n 's/^ *Device Node: *//p'), $(echo "$info" | sed -n 's/^ *Disk Size: *\([^(]*\).*/\1/p' | head -n 1)exFAT)"
	fi
	ACT=""
fi
say "free on the card: $(t_free_mib) MiB"

case "$CMD" in
status)
	echo "--- $D/boot.conf"; t_cat "$D/boot.conf" || echo "(none)"
	echo "--- bootstate.bin (name tries ok verified)"; t_exists "$D/bootstate.bin" && t_bootstate || echo "(none)"
	echo "--- $D"
	if [ -n "$SSHT" ]; then rsh "ls -l $D"; else ls -l "$D"; fi
	exit 0
	;;
state-reset)
	t_exists "$D/boot.conf" || die "card not initialised"
	[ -n "$ACT" ] && die "the handheld is running from the card: use 'rp4-sdboot reset' there, or boot netroot first"
	rw_on
	bs=$(mktemp); { printf 'RP4BS1\n'; head -c 4089 /dev/zero; } > "$bs"
	if t_exists "$D/bootstate.bin"; then
		# same size, rewritten in place: the file keeps its single cluster
		if [ -n "$SSHT" ]; then act "rewrite $D/bootstate.bin in place" -- sh -c "ssh -i '$KEY' -o BatchMode=yes '$SSHT' \"dd of=$D/bootstate.bin bs=4096 count=1 conv=notrunc,fsync status=none\" < '$bs'"
		else act "rewrite $D/bootstate.bin in place" -- dd if="$bs" of="$D/bootstate.bin" bs=4096 count=1 conv=notrunc; fi
	else
		put "$bs" "$D/bootstate.bin" "$(local_sha "$bs")"
	fi
	rm -f "$bs"; rw_off; exit 0
	;;
disable) rw_on; echo "SD boot disabled by stage-card.sh $(date -u +%FT%TZ)" | put_text "$D/nosdboot"; exit 0 ;;
enable)
	rw_on
	if [ -n "$SSHT" ]; then act "remove $D/nosdboot" -- rsh "rm -f $D/nosdboot"; else act "remove $D/nosdboot" -- rm -f "$D/nosdboot"; fi
	exit 0
	;;
esac

need_mib=0
[ -n "$ROOTFS" ] && need_mib=$(( $(wc -c < "$ROOTFS") / 1048576 + 1 ))
[ -n "$MODS" ] && need_mib=$(( need_mib + $(wc -c < "$MODS") / 1048576 + 1 ))
[ "$CMD" = init ] && ! t_exists "$D/persist.img" && need_mib=$(( need_mib + PSIZE ))
free=$(t_free_mib)
[ $need_mib -lt $(( free - 1024 )) ] || die "needs $need_mib MiB + 1 GiB margin, card has $free MiB free"
say "needs $need_mib MiB"

if [ -n "$ROOTFS" ] && [ -z "$NAME" ]; then
	NAME="rootfs-$(basename "$(dirname "$ROOTFS")").squashfs"
fi
case "$NAME" in ''|rootfs-*.squashfs) ;; *) die "--name must look like rootfs-<tag>.squashfs" ;; esac
case "$NAME" in *[!A-Za-z0-9._-]*) die "--name: only A-Z a-z 0-9 . _ -" ;; esac
if [ -n "$MODS" ]; then
	case "$(basename "$MODS")" in rp4pro-mods-*.tar.gz) ;; *) die "--mods must be rp4pro-mods-<uname -r>.tar.gz" ;; esac
fi
[ -n "$ACT" ] && [ "$NAME" = "$ACT" ] && die "$NAME is the rootfs the handheld is running from"

case "$CMD" in
init)
	[ -n "$ROOTFS" ] && [ -n "$MODS" ] || die "init needs --rootfs and --mods"
	t_exists "$D/boot.conf" && die "$D/boot.conf exists: card already initialised (use try / mods / status)"
	rw_on
	if ! t_exists "$D"; then
		if [ -n "$SSHT" ]; then act "mkdir $D" -- rsh "mkdir -p $D"; else act "mkdir $D" -- mkdir -p "$D"; fi
	fi
	printf '' | put_text "$D/.nomedia"
	stage_file "$ROOTFS" "$NAME"
	stage_file "$MODS" "$(basename "$MODS")"
	# bootstate.bin: 4 KiB, magic line + zeros (one exFAT cluster: always contiguous)
	if t_exists "$D/bootstate.bin"; then
		say "bootstate.bin exists: kept"
	else
		bs=$(mktemp); { printf 'RP4BS1\n'; head -c 4089 /dev/zero; } > "$bs"
		put "$bs" "$D/bootstate.bin" "$(local_sha "$bs")"; rm -f "$bs"
	fi
	# persist.img: ext4 label STORAGE, written in full (no sparse regions) so the
	# exFAT valid data length = size; rp4-sdmap checks contiguity at every boot
	if t_exists "$D/persist.img"; then
		say "persist.img exists: kept (never recreated by this script)"
	elif [ -n "$SSHT" ]; then
		act "create $D/persist.img ($PSIZE MiB zeros, then mkfs.ext4 -L STORAGE) on the handheld" -- \
			rsh "dd if=/dev/zero of=$D/persist.img.part bs=1M count=$PSIZE conv=fsync status=none && mkfs.ext4 -F -q -L STORAGE -m 0 -E lazy_itable_init=0,lazy_journal_init=0,nodiscard $D/persist.img.part && sync && mv $D/persist.img.part $D/persist.img"
		[ $APPLY = 1 ] && { rsh "test -x /usr/local/bin/rp4-sdmap && /usr/local/bin/rp4-sdmap map $D/persist.img" \
			&& say "persist.img is contiguous" || say "WARNING: persist.img not verified contiguous here (no rp4-sdmap, or fragmented: see the message); the handheld checks it at boot"; }
	else
		if command -v mkfs.ext4 > /dev/null; then MKFS="mkfs.ext4"
		elif [ -x /opt/homebrew/opt/e2fsprogs/sbin/mkfs.ext4 ]; then MKFS=/opt/homebrew/opt/e2fsprogs/sbin/mkfs.ext4
		elif command -v orb > /dev/null; then MKFS="orb -m debian /sbin/mkfs.ext4"
		else die "no mkfs.ext4 (brew install e2fsprogs, or OrbStack VM 'debian')"; fi
		img=$STAGE_TMP/persist.img
		act "build $img ($PSIZE MiB, ext4 STORAGE) with $MKFS" -- sh -c \
			"mkdir -p '$STAGE_TMP' && rm -f '$img' && dd if=/dev/zero of='$img' bs=1048576 count=0 seek=$PSIZE 2>/dev/null && $MKFS -F -q -L STORAGE -m 0 -E lazy_itable_init=0,lazy_journal_init=0,nodiscard '$img'"
		# dd writes every block, zeros included (cp may skip holes)
		act "write $img -> $D/persist.img (full $PSIZE MiB)" -- sh -c \
			"dd if='$img' of='$D/persist.img.part' bs=4m && sync && mv '$D/persist.img.part' '$D/persist.img'"
		[ $APPLY = 1 ] && { [ "$(local_sha "$img")" = "$(local_sha "$D/persist.img")" ] || die "persist.img copy differs"; rm -f "$img"; say "persist.img written and compared"; }
	fi
	conf_set ROOTFS "$NAME" PERSIST persist.img DELAY 15 VERIFY first < /dev/null
	say "next: eject the card (diskutil eject), put it in the handheld, flash a v7 boot image (22s) whose kernel release matches $(basename "$MODS")"
	;;
try)
	[ -n "$ROOTFS" ] || die "try needs --rootfs"
	t_exists "$D/boot.conf" || die "card not initialised (init first)"
	[ "$NAME" = "$(conf_get ROOTFS)" ] && die "$NAME is already ROOTFS"
	rw_on
	stage_file "$ROOTFS" "$NAME"
	conf_set TRY "$NAME"
	say "next boot tries $NAME (up to TRY_MAX=2 unconfirmed boots), then falls back to $(conf_get ROOTFS)"
	;;
mods)
	[ -n "$MODS" ] || die "mods needs --mods"
	rw_on
	stage_file "$MODS" "$(basename "$MODS")"
	;;
promote)
	T=$(conf_get TRY); [ -n "$T" ] || die "no TRY= in boot.conf"
	line=$(t_bootstate | awk -v n="$T" '$1==n')
	echo "$line" | awk '{exit !($3==1)}' || die "bootstate for $T is '$line': not confirmed (ok=1) yet"
	rw_on
	conf_set ROOTFS "$T" TRY "" PREV "$(conf_get ROOTFS)"
	say "$T promoted; the old ROOTFS stays on the card as PREV (delete by hand when no longer wanted)"
	;;
esac
# macOS leaves ._* AppleDouble files on exFAT (provenance xattrs): harmless, removed
if [ -z "$SSHT" ] && [ $APPLY = 1 ] && command -v dot_clean > /dev/null; then
	dot_clean -m "$D" && say "removed macOS ._ files in $D"
fi
rw_off
exit 0
