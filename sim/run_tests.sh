#!/bin/sh
# Runs every testbench with GHDL (https://github.com/ghdl/ghdl). Exits non-zero if any fails.
# Usage: sim/run_tests.sh [path-to-ghdl]
set -e
GHDL="${1:-ghdl}"
cd "$(dirname "$0")/.."
rm -rf build
mkdir -p build
cd build

"$GHDL" -a --std=08 ../rtl/Clock_Divider.vhd ../rtl/Debouncer.vhd ../rtl/Sequence_FSM.vhd \
    ../rtl/Sequence_Detector.vhd ../sim/tb_units.vhd ../sim/tb_sequence_detector.vhd

for tb in tb_units tb_sequence_detector; do
    echo "== $tb"
    "$GHDL" --elab-run --std=08 "$tb" 2>&1 | tee "$tb.log" | grep -E "checks|PASSED|FAIL|failure"
    grep -q "ALL TESTS PASSED" "$tb.log"
done
echo "All testbenches passed."
