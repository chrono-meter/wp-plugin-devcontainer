#!/bin/bash
# set -o xtrace
set -o errexit
set -o nounset
set -o pipefail

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 <newdir>"
    exit 1
fi

DST_DIR=$(realpath "$1")

# Check setfacl command availability
if ! command -v setfacl >/dev/null 2>&1; then
    echo -e "\e[31mError: setfacl command not found.\e[0m"
    exit 1
fi

# Check zfs command availability
if ! command -v zfs >/dev/null 2>&1; then
    echo -e "\e[31mError: zfs command not found.\e[0m"
    exit 1
fi

# Check "$DST_DIR" is not existing
if [ -e "$DST_DIR" ]; then
    # Check ZFS mount point for existing directory
    DATASET=$(findmnt -n -o SOURCE --types zfs --target $DST_DIR)
    MOUNTPOINT=$(zfs get -H -o value mountpoint $DATASET)

    # Check if the existing directory is a ZFS mount point
    if [[ "$(realpath $DST_DIR)" == "$MOUNTPOINT" ]]; then
        echo -e "\e[33mWarning\e[0m: \e[4m$DST_DIR\e[0m is already a ZFS mount point for \e[4m$DATASET\e[0m. No action needed."
        exit 0
    fi

    # Check empty directory
    if [ -d "$DST_DIR" ] && [ -z "$(ls -A $DST_DIR)" ]; then
        echo -e "\e[33mWarning: $DST_DIR exists and is empty, continuing.\e[0m"
    else
        echo -e "\e[31mError: $DST_DIR already exists. Remove it, else move existing files to backup and restore later.\e[0m"
        exit 1
    fi
fi

# Check $DST_DIR is under ZFS mount point
DATASET=$(findmnt -n -o SOURCE --types zfs --target $(dirname $DST_DIR) || true)
if [ -z "$DATASET" ]; then
  echo -e "\e[31mError: $DST_DIR is not under a ZFS mount point. Unable to create ZFS dataset.\e[0m"
  exit 1
fi

PREFIX=$(basename $(dirname $DST_DIR))
FORK_DATASET="${DATASET}/${PREFIX}.$(basename $DST_DIR)"

echo -e "Creating ZFS dataset \e[4m$FORK_DATASET\e[0m with mountpoint \e[4m$DST_DIR\e[0m"
sudo zfs create -o mountpoint=$DST_DIR $FORK_DATASET

if ! findmnt -n -o SOURCE --types zfs --target $DST_DIR >/dev/null 2>&1; then
    echo -e "\e[31mError: Failed to create ZFS dataset $FORK_DATASET.\e[0m"
    exit 1
fi

sudo setfacl -R --modify u:$(whoami):rwx --modify default:u:$(whoami):rwx --modify mask::rwx $DST_DIR
