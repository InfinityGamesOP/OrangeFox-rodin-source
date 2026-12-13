#!/usr/bin/env bash
set -euo pipefail

SWAPFILE=/swapfile
SWAPSIZE="${SWAPSIZE:-12G}"

TARGET_GB=12
if [[ "$SWAPSIZE" =~ ^([0-9]+)G$ ]]; then
  TARGET_GB="${BASH_REMATCH[1]}"
fi

ACTIVE_SWAP_KB="$(free -k | awk '/^Swap:/ { print $2 }')"
TARGET_KB=$((TARGET_GB * 1024 * 1024))

# A runner swapfile can be pre-created at a smaller size. Recreate it when
# the requested build capacity is not already available.
if sudo swapon --show=NAME | awk '{print $1}' | grep -qx "$SWAPFILE" &&
   [ "$ACTIVE_SWAP_KB" -ge "$TARGET_KB" ]; then
  echo "Swap already active at $SWAPFILE with at least ${SWAPSIZE} — skipping creation."
  exit 0
fi

# If file exists but not active, try to remove it safely
if [ -f "$SWAPFILE" ]; then
  echo "$SWAPFILE exists but not active — attempting to recreate."
  sudo swapoff "$SWAPFILE" || true
  sudo rm -f "$SWAPFILE"
fi

echo "Creating swapfile $SWAPFILE size $SWAPSIZE"

# Try fallocate first, fall back to dd on failure
if ! sudo fallocate -l "$SWAPSIZE" "$SWAPFILE" 2>/dev/null; then
  echo "fallocate failed — falling back to dd (slower)..."
  if [[ "$SWAPSIZE" =~ ^([0-9]+)G$ ]]; then
    MB=$(( ${BASH_REMATCH[1]} * 1024 ))
    sudo dd if=/dev/zero of="$SWAPFILE" bs=1M count="$MB" status=progress
  else
    echo "Unsupported SWAPSIZE format: $SWAPSIZE"
    exit 1
  fi
fi

sudo chmod 600 "$SWAPFILE"
sudo mkswap "$SWAPFILE"
sudo swapon "$SWAPFILE"
echo "Swap enabled:"
sudo swapon --show
free -h
