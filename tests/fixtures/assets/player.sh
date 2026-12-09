#!/usr/bin/env sh
set -eu
[ "$#" -eq 1 ]
cp "$1" "$PLAYER_CART.next"
mv "$PLAYER_CART.next" "$PLAYER_CART"
if [ "${STAY_OPEN:-0}" = 1 ]; then exec sleep 120; fi
