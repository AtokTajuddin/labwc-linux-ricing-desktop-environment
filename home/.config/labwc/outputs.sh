#!/bin/sh
# Per-machine display settings, run at login. Outputs that don't exist are skipped.
# List outputs and modes with: wlr-randr
# The values below are for a 2560x1600@165 laptop panel at 137.5% scale.
wlr-randr --output eDP-2 --scale 1.375 2>/dev/null
