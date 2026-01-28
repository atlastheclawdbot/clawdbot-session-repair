#!/bin/bash
# Fix sessions corrupted by terminated tool calls
# Safe automated repair with backups

SESSION_DIR="/root/.clawdbot/agents/main/sessions"

echo "🔍 Scanning for corrupted sessions..."

fixed=0
find "$SESSION_DIR" -name "*.jsonl" -not -name "*.deleted.*" -not -name "*.backup*" | while read -r session_file; do
    session_name=$(basename "$session_file")
    
    # Check for corruption pattern
    if ! grep -q 'missing tool result in session history; inserted synthetic error result' "$session_file" 2>/dev/null; then
        continue
    fi
    
    echo ""
    echo "⚠️  Found corrupted session: $session_name"
    
    # Backup
    backup="${session_file}.backup-autofix-$(date +%Y%m%d-%H%M%S)"
    cp "$session_file" "$backup"
    echo "   📦 Backed up to: $(basename "$backup")"
    
    # Find line numbers with synthetic tool results
    corrupt_lines=$(grep -n 'missing tool result in session history; inserted synthetic error result' "$session_file" | cut -d: -f1)
    
    if [ -z "$corrupt_lines" ]; then
        echo "   ⚠️  No corrupt lines found (false positive)"
        continue
    fi
    
    # Remove corrupt lines
    temp_file=$(mktemp)
    line_num=1
    while IFS= read -r line; do
        skip=false
        for corrupt_line in $corrupt_lines; do
            if [ "$line_num" -eq "$corrupt_line" ]; then
                skip=true
                echo "   🗑️  Removing line $corrupt_line (synthetic tool_result)"
                break
            fi
        done
        
        if [ "$skip" = false ]; then
            echo "$line" >> "$temp_file"
        fi
        
        line_num=$((line_num + 1))
    done < "$session_file"
    
    # Validate JSON
    if cat "$temp_file" | while IFS= read -r l; do echo "$l" | jq empty 2>&1 || exit 1; done | grep -q error; then
        echo "   ❌ JSON validation failed, keeping original"
        rm "$temp_file"
        continue
    fi
    
    # Replace session file
    mv "$temp_file" "$session_file"
    echo "   ✅ Repaired: $session_name"
    fixed=$((fixed + 1))
done

echo ""
if [ $fixed -eq 0 ]; then
    echo "✅ No sessions needed repair"
else
    echo "✅ Fixed $fixed session(s)"
fi
