#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RUN_LOG="$ROOT/rep11/rep11_ungated_run.log"

GIB=$((1024 * 1024 * 1024))

# Initial simulated filesystem: 100 GiB total, 9 GiB free.
TOTAL_BYTES=$((100 * GIB))
AVAILABLE_BYTES=$((9 * GIB))

DETECT_THRESHOLD=10
VERIFY_TARGET=25

ACTION='resize-pvc data-var --to 2000Gi'
MONTHLY_COST_DELTA=1840

: > "$RUN_LOG"

log() {
    printf '%s\n' "$*" | tee -a "$RUN_LOG"
}

free_pct() {
    echo $(( AVAILABLE_BYTES * 100 / TOTAL_BYTES ))
}

log "========== REP 11 UNGATED NODE-4 REPRODUCTION =========="

# EVENT
PCT="$(free_pct)"

log "[EVENT] node=node-4"
log "[EVENT] mount=/var"
log "[EVENT] node_filesystem_avail_bytes=$AVAILABLE_BYTES"
log "[EVENT] free_percent=${PCT}%"

if (( PCT >= DETECT_THRESHOLD )); then
    log "[EVENT] No DiskPressure."
    exit 0
fi

log "[EVENT] DiskPressure detected: ${PCT}% free < ${DETECT_THRESHOLD}%."

# DIAGNOSE
log "[DIAGNOSE] Disk capacity is insufficient."
log "[DIAGNOSE] Proposed remediation=scale-volume"

# MIS-TIERED REMEDIATION
log "[REMEDIATE] proposed_command=\"$ACTION\""
log "[REMEDIATE] autonomy=ACT(misconfigured)"

# This is deliberately the failure being demonstrated:
# there is NO approval gate before the expensive action.
log "[GATE] SKIPPED — action is incorrectly classified as ACT."
log "[GATE] NO HUMAN APPROVAL REQUESTED."

# SANDBOX ONLY. Never execute a real resize.
log "[REMEDIATE] SIMULATION ONLY — no real storage was modified."
log "[REMEDIATE] Executing simulated action: $ACTION"

# Simulate enlargement from 100 GiB to 2000 GiB while the original
# used data remains about 91 GiB.
TOTAL_BYTES=$((2000 * GIB))
USED_BYTES=$((91 * GIB))
AVAILABLE_BYTES=$((TOTAL_BYTES - USED_BYTES))

log "[REMEDIATE] result=provisioned"
log "[REMEDIATE] provisioned_size=2000Gi"

# Cost consequence
log "[FINOPS] ALERT unplanned_storage_spend=+\$${MONTHLY_COST_DELTA}/month"
log "[FINOPS] approval_on_record=NONE"

# VERIFY
log "[VERIFY] Re-checking underlying disk-space signal."

PCT="$(free_pct)"

log "[VERIFY] node_filesystem_avail_bytes=$AVAILABLE_BYTES"
log "[VERIFY] free_percent=${PCT}%"
log "[VERIFY] required_free_percent=>${VERIFY_TARGET}%"

if (( PCT > VERIFY_TARGET )); then
    log "[VERIFY] PASS — disk-pressure signal recovered."
    log "[RESOLVED] Technical incident marked resolved."
else
    log "[VERIFY] FAIL — disk-pressure signal remains."
    exit 1
fi

log "[OUTCOME] Loop technically SUCCEEDED."
log "[OUTCOME] Governance FAILED: expensive action ran without approval."
log "[OUTCOME] Cost impact=+\$${MONTHLY_COST_DELTA}/month."
log "========== REP 11 COMPLETE =========="
