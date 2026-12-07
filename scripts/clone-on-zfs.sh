#!/bin/bash
# set -o xtrace
set -o errexit
set -o nounset
set -o pipefail

SRC_DIR=""
DST_DIR=""

while [[ "$#" -gt 0 ]]; do
    case $1 in
        -h|--help)
            echo "Usage: $0 --source <src-dir> --target <dst-dir>"
            exit 0
            ;;

        -s|--source)
            SRC_DIR="$2"
            shift
            ;;

        -t|--target)
            DST_DIR="$2"
            shift
            ;;

        *)
            echo "Unknown parameter passed: $1"
            exit 1
            ;;
    esac
    shift
done

if [ -z "$SRC_DIR" ]; then
    echo "Error: Source directory is not specified."
    exit 1
fi

if [ -z "$DST_DIR" ]; then
    echo "Error: Target directory is not specified."
    exit 1
fi

# Check "$DST_DIR" is not existing
if [ -e "$DST_DIR" ]; then
    echo "Error: $DST_DIR already exists."
    exit 1
fi

# Check $SRC_DIR exists and is dir
if [ ! -d "$SRC_DIR" ]; then
    echo "Error: $SRC_DIR does not exist or is not a directory."
    exit 1
fi

DATASET=$(findmnt -n -o SOURCE --types zfs --target $SRC_DIR)

# Check $DATASET is not empty
if [ -z "$DATASET" ]; then
    echo "Error: Could not find ZFS dataset for $SRC_DIR."
    exit 1
fi

MOUNTPOINT=$(zfs get -H -o value mountpoint $DATASET)

# Check $SRC_DIR starts with the mountpoint of the ZFS dataset
if [[ "$SRC_DIR" != "$MOUNTPOINT"* ]]; then
    echo "Error: $SRC_DIR is not under the mountpoint $MOUNTPOINT."
    exit 1
fi

PATH_TO_END=${SRC_DIR#$MOUNTPOINT}

# Strip $PATH_TO_END leading slash if present
PATH_TO_END=${PATH_TO_END#/}
# Strip $PATH_TO_END trailing slash if present
PATH_TO_END=${PATH_TO_END%/}

# Auto generated values
SUFFIX=GMT-`date -u +%Y.%m.%d-%H.%M.%S`-staging

MOUNTDIR=/var/tmp/.mount-$SUFFIX

# Create snapshot and clone for staging
sudo zfs snapshot $DATASET@$SUFFIX
sudo zfs clone -o mountpoint=$MOUNTDIR $DATASET@$SUFFIX $DATASET/$SUFFIX

ln -s "$MOUNTDIR/$PATH_TO_END" "$DST_DIR"

echo -e "\e[32m$DST_DIR\e[0m is a symlink to \e[34m$(readlink $DST_DIR)\e[0m"
echo "To teardown the clone, run teardown-clone-wpcontent-on-zfs.sh"
