# Session Corruption Bug - Terminated Tool Calls

**Date discovered:** 2026-01-28  
**Clawdbot version:** v2026.1.24-3

## Summary

Clawdbot's session repair logic creates invalid sessions when LLM requests are terminated mid-flight with pending tool calls.

## Root Cause

1. Assistant message with `tool_use` is sent
2. LLM request is terminated (stopReason: "error", errorMessage: "terminated")
3. Clawdbot inserts synthetic `tool_result` to repair transcript:
   ```json
   {
     "type": "message",
     "role": "toolResult",
     "toolCallId": "toolu_xxx",
     "content": "[clawdbot] missing tool result in session history; inserted synthetic error result for transcript repair."
   }
   ```
4. Anthropic API rejects subsequent requests:
   ```
   messages.518.content.1: unexpected `tool_use_id` found in `tool_result` blocks: toolu_xxx. 
   Each `tool_result` block must have a corresponding `tool_use` block in the previous message.
   ```

## Why It Happens

Anthropic's API doesn't accept `tool_result` blocks when the corresponding `tool_use` is in a terminated message. The repair logic should detect `stopReason: "error"` and skip synthetic result insertion.

## Impact

- Session becomes permanently broken
- All subsequent messages fail with 400 error
- User sees "no output" in TUI
- WhatsApp/other channels get API rejection errors

## Manual Fix

```bash
# 1. Find the synthetic tool_result line
grep -n 'missing tool result in session history' session.jsonl

# 2. Backup session
cp session.jsonl session.jsonl.backup

# 3. Remove the synthetic tool_result line
sed 'NUMd' session.jsonl > session_fixed.jsonl

# 4. Fix parent chain (next message's parentId must skip deleted line)
# Edit manually or use sed to update parentId references

# 5. Replace session file
mv session_fixed.jsonl session.jsonl
```

## Suggested Fix (for Clawdbot team)

**Location:** Session repair logic (likely in message/session handler)

**Detection:**
```javascript
if (lastAssistantMessage.stopReason === 'error' && 
    lastAssistantMessage.errorMessage?.includes('terminated') &&
    lastAssistantMessage.content.some(c => c.type === 'toolCall')) {
    // Don't insert synthetic tool_result
    // Just mark the tool call as abandoned
}
```

**Alternative:** Strip tool_use from terminated messages before sending to API

## Prevention (Current Workaround)

Detection script: `/root/clawd/scripts/detect-corrupted-sessions.sh`

```bash
# Run manually
bash /root/clawd/scripts/detect-corrupted-sessions.sh

# Or add to daily cron
0 0 * * * /root/clawd/scripts/detect-corrupted-sessions.sh
```

## Example Corruption

**Session:** `778cdd9f-7a02-4b62-931d-9e821855ff39.jsonl`  
**Line 555:** Terminated assistant message with `toolu_01DfR5xTFqPM33SX6nvNi71y`  
**Line 556:** Synthetic tool_result (REMOVED to fix)

## Related

- GitHub: https://github.com/clawdbot/clawdbot (report issue here)
- Discord: https://discord.com/invite/clawd
