#!/bin/bash
# Git42 Uninstaller – spinner with minimum display time

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

INSTALL_DIR="$HOME/.git42"
ALIAS_CMD='alias git42="$HOME/.git42/git42.sh"'
PROFILE_FILES=("$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile")

# ---------------------------
# Spinner function – spins at least 0.5 seconds
# ---------------------------
run_with_spinner() {
    local message="$1"
    local command="$2"

    local spinner=(" ⠋ " " ⠙ " " ⠹ " " ⠸ " " ⠼ " " ⠴ " " ⠦ " " ⠧ " " ⠇ " " ⠏ ")
    local spin_idx=0
    local min_iterations=5   # 5 * 0.1s = 0.5s minimum spin time
    local count=0

    # Run the command in the background
    eval "$command" &
    local cmd_pid=$!

    # Keep spinning while command runs OR until we've done at least min_iterations
    while kill -0 "$cmd_pid" 2>/dev/null || [ $count -lt $min_iterations ]; do
        printf "\r\033[K%s %s ..." "${spinner[$spin_idx]}" "$message"
        spin_idx=$(( (spin_idx + 1) % ${#spinner[@]} ))
        sleep 0.1
        count=$((count + 1))
    done

    # Ensure the command has finished and get its exit code
    wait "$cmd_pid" 2>/dev/null
    local exit_code=$?

    if [ $exit_code -eq 0 ]; then
        printf "\r\033[K✅ %s\n" "$message"
    else
        printf "\r\033[K❌ %s (failed)\n" "$message"
        exit 1
    fi
    return $exit_code
}

# ---------------------------
# Main uninstaller
# ---------------------------
echo -e "${YELLOW}This will completely remove Git42 from your system.${NC}"
read -p "Are you sure? (y/N): " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Aborted.${NC}"
    exit 0
fi

# Step 1: Remove alias from profile files
for file in "${PROFILE_FILES[@]}"; do
    if [[ -f "$file" ]]; then
        run_with_spinner "Removing alias from $file" \
            "sed -i.bak '/^[[:space:]]*alias git42=/d' \"$file\""
    fi
done

# Step 2: Remove installation directory
if [[ -d "$INSTALL_DIR" ]]; then
    run_with_spinner "Removing installation directory $INSTALL_DIR" \
        "rm -rf \"$INSTALL_DIR\""
else
    echo -e "ℹ️  Installation directory not found."
fi

# Step 3: Ask about leftover user database
read -p "Remove any leftover user database file(s) in your home directory? (y/N): " ans
if [[ "$ans" =~ ^[Yy]$ ]]; then
    run_with_spinner "Removing leftover user databases" \
        "find \"$HOME\" -maxdepth 2 -name '.git42_users.db' -exec rm -f {} \\; 2>/dev/null"
fi

echo -e "${GREEN}✅ Git42 has been completely removed.${NC}"