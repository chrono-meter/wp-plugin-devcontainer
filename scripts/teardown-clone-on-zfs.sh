#!/bin/bash
# set -o xtrace
set -o errexit
set -o nounset
set -o pipefail

DST_DIR=""

while [[ "$#" -gt 0 ]]; do
    case $1 in
        -h|--help)
            echo "Usage: $0 --target <dst-dir>"
            exit 0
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

if [ -z "$DST_DIR" ]; then
    echo "Error: Target directory is not specified."
    exit 1
fi

# Check if wp-content is a symlink and target is not existing
if [ -L "$DST_DIR" ]; then
    TARGET=$(readlink $DST_DIR)

    if [ -e "$TARGET" ]; then
        DATASET=$(findmnt -n -o SOURCE --types zfs --target $TARGET)

        # # Check busy, `grep --quiet $DATASET /proc/*/mountinfo 2>/dev/null`
        # if grep --quiet $DATASET /proc/*/mountinfo 2>/dev/null; then
        #     echo "Error: ZFS dataset $DATASET is busy."
        #     exit 1
        # fi

        # Check $DATASET is not empty
        if [ -n "$DATASET" ]; then
            SNAPSHOT=$(zfs get -H -o value origin $DATASET)

            # # Rename the cloned dataset
            # sudo zfs rename $DATASET ${DATASET}.pending-to-destroy

            # DATASET=${DATASET}.pending-to-destroy

            # # Set the cloned dataset to not auto-mount for failing destroy
            # sudo zfs set canmount=noauto $DATASET

            # sudo zfs unmount $DATASET -f

            MOUNTDIR=$(zfs get -H -o value mountpoint $DATASET)

            # Remove cloned dataset
            if ! sudo zfs destroy $DATASET -v -r -f ; then
                echo -e "\e[31mError: Failed to destroy ZFS dataset $DATASET.\e[0m"
                echo -e "\e[33mHint: Removing devcontainer image might solve the issue if the dataset is busy.\e[0m"
                exit 1
            fi

            # Remove mountpoint
            sudo rmdir $MOUNTDIR

            # Remove snapshot
            sudo zfs destroy $SNAPSHOT -v

        else
            echo -e "\e[31mError: Could not find ZFS dataset for $TARGET.\e[0m"
        fi
    fi

    if [ -e "$(readlink $DST_DIR)" ]; then
        echo -e "\e[33mWarning: Target of $DST_DIR exists. Not unlinking.\e[0m"
        exit 1

    else
        unlink "$DST_DIR"
    fi

else
    echo -e "\e[31mError: $DST_DIR is not a symlink.\e[0m"
    exit 1
fi
