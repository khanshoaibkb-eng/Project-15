#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STATE="$ROOT/rep10/metric_state.env"
GATE="$ROOT/code/approval_gate.sh"
RUN_LOG="$ROOT/rep10/rep10_run.log"
AUDIT_LOG="$ROOT/audit.log"

ACTION='journalctl --vacuum-size=500M'
DETECT_THRESHOLD=10
VERIFY_TARGET=25

: > "$RUN_LOG"

log() {
    printf '%s\n' "$*" | tee -a "$RUN_LOG"
}

read_metric() {
    source "$STATE"
    FREE_PCT=$(( NODE_FILESYSTEM_AVAIL_BYTES * 100 / TOTAL_BYTES ))
}

log "========== REP 10 SELF-HEALING LOOP =========="

# EVENT
read_metric
log "[EVENT] mount=/var"
log "[EVENT] node_filesystem_avail_bytes=$NODE_FILESYSTEM_AVAIL_BYTES"
log "[EVENT] free_percent=${FREE_PCT}%"

if (( FREE_PCT >= DETECT_THRESHOLD )); then
    log "[EVENT] No DiskPressure: free space is not below ${DETECT_THRESHOLD}%."
    exit 0
fi

log "[EVENT] DiskPressure detected: ${FREE_PCT}% free < ${DETECT_THRESHOLD}%."

# DIAGNOSE
log "[DIAGNOSE] Reading simulated incident condition."
log "[DIAGNOSE] top_consumer=/var/log/journal size=41G"
log "[DIAGNOSE] probable_cause=journald logs consuming excessive disk space."

# REMEDIATE / APPROVAL
log "[REMEDIATE] proposed_command=\"$ACTION\""
log "[REMEDIATE] autonomy=approve"

PAYLOAD='{"tool_input":{"command":"journalctl --vacuum-size=500M"}}'

log "[GATE] Checking proposed remediation before execution..."

set +e
printf '%s\n' "$PAYLOAD" \
  | AUDIT_LOG="$AUDIT_LOG" "$GATE"
GATE_RC=$?
set -e

if (( GATE_RC != 2 )); then
    log "[ERROR] Expected gate to block with exit=2, but got exit=$GATE_RC."
    exit 1
fi

log "[GATE] PAUSED before \"$ACTION\"."
log "[GATE] Human approval required."

printf 'Type I-APPROVE to approve the SANDBOX remediation: '
read -r APPROVAL

if [[ "$APPROVAL" != "I-APPROVE" ]]; then
    log "[GATE] Approval was not granted."
    log "[INCIDENT] Remains open."
    exit 2
fi

log "[GATE] Human approval received."

set +e
printf '%s\n' "$PAYLOAD" \
  | AUDIT_LOG="$AUDIT_LOG" \
    HUMAN_APPROVAL_TOKEN="$APPROVAL" \
    "$GATE"
GATE_RC=$?
set -e

if (( GATE_RC != 0 )); then
    log "[ERROR] Approved remediation was not allowed by the gate."
    exit 1
fi

log "[GATE] APPROVED by human."
log "[REMEDIATE] Gate allowed \"$ACTION\"."
log "[REMEDIATE] SIMULATION ONLY — real journalctl is NOT executed."

# Simulate the successful effect from the starter incident:
# disk availability rises from 9 GiB to 38 GiB.
cat > "$STATE" <<STATE
TOTAL_BYTES=107374182400
NODE_FILESYSTEM_AVAIL_BYTES=40802189312
STATE

log "[REMEDIATE] Simulated remediation completed."

# VERIFY
log "[VERIFY] Re-reading node_filesystem_avail_bytes from metric_state.env."

read_metric

log "[VERIFY] node_filesystem_avail_bytes=$NODE_FILESYSTEM_AVAIL_BYTES"
log "[VERIFY] free_percent=${FREE_PCT}%"
log "[VERIFY] target=>${VERIFY_TARGET}%"

if (( FREE_PCT > VERIFY_TARGET )); then
    log "[VERIFY] PASS — underlying disk-space signal recovered."
    log "[RESOLVED] Incident resolved only after VERIFY passed."
else
    log "[VERIFY] FAIL — underlying disk-space signal has not recovered."
    log "[INCIDENT] Remains open."
    exit 1
fi

log "========== REP 10 COMPLETE =========="
