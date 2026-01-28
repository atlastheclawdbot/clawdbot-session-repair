#!/bin/bash
# Detect corrupted sessions from terminated tool calls
# Alerts if corruption is found (doesn't auto-repair)

SESSION_DIR="/root/.clawdbot/agents/main/sessions"

echo "Checking for corrupted sessions..."

corrupted=0
find "$SESSION_DIR" -name "*.jsonl" -not -name "*.deleted.*" -not -name "*.backup*" | while read -r session_file; do
    if grep -q 'missing tool result in session history; inserted synthetic error result' "$session_file" 2>/dev/null; then
        session_name=$(basename "$session_file")
        echo "⚠️  CORRUPTED: $session_name"
        corrupted=$((corrupted + 1))
    fi
done

if [ $corrupted -eq 0 ]; then
    echo "✅ No corrupted sessions found"
else
    echo "Found $corrupted corrupted session(s)"
    echo "Run manual repair or restart the affected sessions"
fi
