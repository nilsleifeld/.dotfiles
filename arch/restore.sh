#!/bin/bash
# Restore a Timeshift snapshot from the Arch USB stick.
# init.sh keeps a copy on the unencrypted boot partition, so after booting the stick:
#   1. lsblk -f        find the disk: boot = small "vfat" partition, system = "crypto_LUKS"
#   2. mount /dev/nvme0n1p1 /mnt        (the vfat partition from step 1)
#   3. bash /mnt/restore.sh             or, if lsblk shows other names:
#      bash /mnt/restore.sh /dev/<crypto_LUKS partition> /dev/<vfat partition>
# The script unlocks and mounts the system itself, lists the snapshots, restores one and resets the kernel.

luks=${1:-/dev/nvme0n1p2}
boot=${2:-/dev/nvme0n1p1}
root=/run/restore-root

die() { echo "Error: $*" >&2; exit 1; }

list_snapshots() {
    local dir=$1 i=0 s name info comment
    for s in "$dir"/*/; do
        [[ -d "$s/localhost/etc" ]] || continue
        name=$(basename "$s")
        comment=""
        info="$s/info.json"
        [[ -f "$info" ]] && comment=$(sed -n 's/.*"comments" *: *"\(.*\)".*/\1/p' "$info")
        i=$((i + 1))
        # names look like 2026-12-19_14-30-01
        printf '%3d)  %s  %s   %s\n' "$i" "${name%%_*}" "$(tr - : <<<"${name#*_}")" "$comment"
        snapshots+=("$name")
    done
}

main() {
    [[ $EUID -eq 0 ]] || die "run as root (the USB stick already is)"

    if [[ ! -e /dev/mapper/root ]]; then
        cryptsetup open "$luks" root || die "could not unlock $luks"
    fi
    mkdir -p "$root"
    mountpoint -q "$root" || mount /dev/mapper/root "$root" || die "could not mount the system"

    snapshots=()
    echo "Snapshots (oldest first):"
    list_snapshots "$root/timeshift/snapshots"
    ((${#snapshots[@]})) || die "no snapshots in $root/timeshift/snapshots"

    read -rp "Number to restore: " n
    [[ "$n" =~ ^[0-9]+$ ]] && ((n >= 1 && n <= ${#snapshots[@]})) || die "invalid number"
    name=${snapshots[n - 1]}

    read -rp "Restore $name? Everything except /home and /boot is reset. Type yes: " ok
    [[ "$ok" == yes ]] || die "cancelled"

    # excluded paths are also protected from --delete
    rsync -aAXH --delete --info=progress2 \
        --exclude=/home/ --exclude=/timeshift/ --exclude=/boot/ \
        "$root/timeshift/snapshots/$name/localhost/" "$root/" || die "rsync failed"

    # /boot is not in the snapshot, so its kernel must match the restored modules
    mountpoint -q "$root/boot" || mount "$boot" "$root/boot" || die "could not mount $boot"
    if ! arch-chroot "$root" pacman -S --noconfirm linux linux-lts; then
        echo "Kernel reset failed (old version not in cache?). Fallback: arch-chroot $root pacman -Syu" >&2
        exit 1
    fi

    echo "Done. Type: reboot"
}

[[ "${BASH_SOURCE[0]}" == "$0" ]] && main "$@"
