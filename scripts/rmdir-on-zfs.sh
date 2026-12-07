#!/bin/bash
# set -o xtrace
set -o errexit
set -o nounset
set -o pipefail

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <dir>"
    exit 1
fi

DST_DIR="$1"

# Check zfs command availability
if ! command -v zfs >/dev/null 2>&1; then
    echo -e "\e[31mError: zfs command not found.\e[0m"
    exit 1
fi

# Check "$DST_DIR" is existing
if [ ! -e "$DST_DIR" ]; then
    echo -e "\e[31mError: $DST_DIR does not exist.\e[0m"
    exit 0
fi

DATASET=$(findmnt -n -o SOURCE --types zfs --target $DST_DIR)
MOUNTPOINT=$(zfs get -H -o value mountpoint $DATASET)

# Check if the existing directory is a ZFS mount point
if [[ "$(realpath $DST_DIR)" != "$MOUNTPOINT" ]]; then
    echo -e "\e[31mError: $DST_DIR is not a ZFS mount point.\e[0m"
    exit 1
fi

# "--force" in command line arguments
ZFS_DESTROY_OPT=
for arg in "$@"; do
    if [ "$arg" == "--force" ]; then
        ZFS_DESTROY_OPT="-r"  # Recursively destroy all children.
    fi
done

if ! sudo zfs destroy $ZFS_DESTROY_OPT $DATASET ; then
    echo -e "\e[31mError: Failed to destroy ZFS dataset $DATASET. Try with \"--force\".\e[0m"
    exit 1
fi

if [ ! -d "$DST_DIR" ] || [ -n "$(ls -A $DST_DIR)" ]; then
    echo -e "\e[31mError: Failed to destroy $DST_DIR or it is not empty.\e[0m"
    exit 1
fi

if [ -d "$DST_DIR" ]; then
    rmdir "$DST_DIR"
fi
