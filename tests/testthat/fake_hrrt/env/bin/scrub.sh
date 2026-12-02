#!/usr/bin/env bash
# A stand-in for HRRT's scrub.sh: only its test.
[ -e "$CONDA_PREFIX"/share/sra-human-scrubber-2.2.1/data/human_filter.db ] || exit 1
echo "test succeeded"
