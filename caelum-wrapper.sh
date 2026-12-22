#!/bin/sh
export PYTHONPATH=/app/lib/caelum
export CAELUM_HOST_FLATPAK=1
if [ "$#" -eq 0 ]; then
    exec python3 -m gui.app
fi
exec python3 -m cli "$@"
