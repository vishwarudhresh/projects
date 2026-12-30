#!/bin/bash
# =============================================================
# regress.sh — regression script
# Run from i2cmb/sim directory: ./regress.sh
# Uses 'make run_test' for each test — avoids qrun quoting
# issues that occur when -do strings are passed from bash.
# =============================================================

set -e

TESTPLAN_XML="i2cmb_test_plan.xml"
TESTPLAN_UCDB="test_plan.ucdb"
MERGED_UCDB="merged_tests.ucdb"
REGRESSION_UCDB="regression.ucdb"

# =============================================================
# STEP 0 — Clean
# =============================================================
echo "=== Cleaning previous artifacts ==="
rm -rf qrun.out *.ucdb *.wlf run*.log

# =============================================================
# STEP 1 — Read testlist, run each test via make run_test
# testlist format:  <test_name>  <seed>
# =============================================================
echo "=== Running tests ==="
UCDB_LIST=""

while IFS= read -r line || [ -n "$line" ]; do
    [[ -z "$line" || "$line" =~ ^# ]] && continue

    TEST_NAME=$(echo "$line" | awk '{print $1}')
    SEED=$(echo "$line"      | awk '{print $2}')
    OUT_UCDB="${TEST_NAME}.ucdb"

    echo ""
    echo "--- Test: $TEST_NAME  seed=$SEED ---"

    make run_test TNAME=$TEST_NAME TSEED=$SEED TUCDB=$OUT_UCDB

    UCDB_LIST="$UCDB_LIST $OUT_UCDB"

done < testlist

echo ""
echo "=== All tests complete. UCDBs:$UCDB_LIST ==="

# =============================================================
# STEP 2 — Merge all simulation UCDBs → merged_tests.ucdb
# =============================================================
echo ""
echo "=== Merging simulation UCDBs → $MERGED_UCDB ==="
vcover merge -stats=none -strip 0 -totals $MERGED_UCDB $UCDB_LIST

# =============================================================
# STEP 3 — Convert test plan XML → test_plan.ucdb
# =============================================================
echo ""
echo "=== Converting test plan XML → $TESTPLAN_UCDB ==="
xml2ucdb -format Excel $TESTPLAN_XML $TESTPLAN_UCDB

# =============================================================
# STEP 4 — Merge test plan + simulation → regression.ucdb
# =============================================================
echo ""
echo "=== Merging test plan + simulation → $REGRESSION_UCDB ==="
vcover merge -stats=none -strip 0 -totals $REGRESSION_UCDB $MERGED_UCDB $TESTPLAN_UCDB

# =============================================================
# STEP 5 — Coverage summary
# =============================================================
echo ""
echo "=== Coverage Summary ==="
vcover report -details $MERGED_UCDB | grep "TOTAL COVERGROUP"

# =============================================================
# STEP 6 — Open GUI
# =============================================================
echo ""
echo "=== Opening Questa GUI: $REGRESSION_UCDB ==="
vsim -viewcov $REGRESSION_UCDB
