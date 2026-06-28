#!/bin/bash
# Git42 Installer - with clean remove and original spinner

GREEN='\033[0;32m'
RED='\033[0;31m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

INSTALL_DIR="$HOME/.git42"
REPO_URL="https://github.com/ababdelo/Git42.git"
ALIAS_CMD='alias git42="$HOME/.git42/git42.sh"'
PROFILE_FILES=("$HOME/.bashrc" "$HOME/.zshrc" "$HOME/.profile")

# ---------------------------
# Clean removal function
# ---------------------------
clean_remove() {
    echo -e "${YELLOW}Preparing to remove Git42 completely...${NC}"

    for file in "${PROFILE_FILES[@]}"; do
        if [[ -f "$file" ]]; then
            sed -i.bak "/^[[:space:]]*alias git42=/d" "$file"
            echo -e "  Removed alias from ${BLUE}$file${NC}"
        fi
    done

    if [[ -d "$INSTALL_DIR" ]]; then
        rm -rf "$INSTALL_DIR"
        echo -e "  Removed installation directory ${BLUE}$INSTALL_DIR${NC}"
    else
        echo -e "  Installation directory not found."
    fi

    local config_file="$INSTALL_DIR/.git42.conf"
    if [[ -f "$config_file" ]]; then
        source "$config_file"
        if [[ -n "$USER_DB" && -f "$USER_DB" ]]; then
            read -p "Do you want to remove the user database at $USER_DB? (y/N): " answer
            if [[ "$answer" =~ ^[Yy]$ ]]; then
                rm -f "$USER_DB"
                echo -e "  Removed user database."
            else
                echo -e "  Keeping user database at $USER_DB"
            fi
        fi
    fi

    echo -e "${GREEN}✅ Git42 has been completely removed.${NC}"
    exit 0
}

# ---------------------------
# Progress bar with original spinner
# ---------------------------
get_terminal_width() {
    command -v tput &> /dev/null && tput cols 2>/dev/null || echo 80
}

progress_bar_updater() {
    local tmpfile="$1"
    local term_width=$(get_terminal_width)

    # Spinner characters (the exact ones you wanted)
    local spinner=(" ⠋ " " ⠙ " " ⠹ " " ⠸ " " ⠼ " " ⠴ " " ⠦ " " ⠧ " " ⠇ " " ⠏ ")
    local spin_idx=0

    # Reserve space: spinner (3 chars with spaces), message (22), percentage (4), time (6), separators (~5)
    local reserved=$((3 + 22 + 4 + 6 + 5))
    local bar_width=$(( term_width - reserved ))
    (( bar_width < 10 )) && bar_width=10

    local last_line=""

    while true; do
        # Rotate spinner
        spin_idx=$(( (spin_idx + 1) % ${#spinner[@]} ))
        local spin_char="${spinner[$spin_idx]}"

        # Read progress
        if [ -f "$tmpfile" ] && [ -s "$tmpfile" ]; then
            IFS="|" read -r progress message < "$tmpfile"
            progress=${progress:-0}
            message=${message:-" Initializing..."}
        else
            progress=0
            message=" Initializing..."
        fi

        # Build bar
        local filled=$(( progress * bar_width / 100 ))
        local empty=$(( bar_width - filled ))
        local bar=""
        for ((i=0; i<filled; i++)); do bar+="#"; done
        for ((i=0; i<empty; i++)); do bar+=" "; done

        # Time
        local elapsed=$(( $(date +%s) - start_time ))
        local minutes=$(( elapsed / 60 ))
        local seconds=$(( elapsed % 60 ))
        local time_str=$(printf "%02d:%02d" $minutes $seconds)

        # Format message
        printf -v msg_padded "%-22s" "${message:0:22}"

        # Assemble line: spinner + message + bar + percentage + time
        local line=$(printf "%s %s [%s] ${YELLOW}%3d%%${NC}  %s" \
                     "$spin_char" "$msg_padded" "$bar" "$progress" "$time_str")

        if [ "$line" != "$last_line" ]; then
            printf "\r\033[K%s" "$line"
            last_line="$line"
        fi

        sleep 0.1
    done
}

smooth_update_progress() {
    local target="$1"; local message="$2"
    local current=$(awk -F'|' '{print $1}' "$TMPFILE" 2>/dev/null)
    [ -z "$current" ] && current=0
    while [ "$current" -lt "$target" ]; do
        current=$(( current + 1 ))
        echo "${current}|${message}" > "$TMPFILE"
        sleep 0.05
    done
}

# ---------------------------
# Main installer logic
# ---------------------------
start_time=$(date +%s)

if [ -d "$INSTALL_DIR" ]; then
    echo -e "${YELLOW}Git42 is already installed.${NC}"
    read -p "Do you want to (U)pdate, (R)emove & reinstall, (C)lean remove, or (S)kip? [U/r/c/s]: " choice
    case "$choice" in
        [Uu]* )
            echo -e "${BLUE}Updating Git42...${NC}"
            cd "$INSTALL_DIR" && git pull origin main > /dev/null 2>&1
            echo -e "${GREEN}Update complete!${NC}"
            exit 0
            ;;
        [Cc]* )
            clean_remove
            ;;
        [Rr]* )
            echo -e "${RED}Removing old installation...${NC}"
            rm -rf "$INSTALL_DIR"
            echo -e "${GREEN}Old installation removed!${NC}"
            ;;
        [Ss]* | "" )
            echo -e "${YELLOW}Skipping installation.${NC}"
            exit 0
            ;;
        * )
            echo -e "${RED}Invalid option. Aborting.${NC}"
            exit 1
            ;;
    esac
fi

# Fresh install
TMPFILE=$(mktemp /tmp/progress.XXXXXX)
cleanup() { rm -f "$TMPFILE"; }
trap cleanup EXIT

progress_bar_updater "$TMPFILE" &
PROGRESS_PID=$!

smooth_update_progress 10 " Checking for updates..."
smooth_update_progress 20 " Cloning repository..."
git clone --depth=1 "$REPO_URL" "$INSTALL_DIR" > /dev/null 2>&1 &
CLONE_PID=$!

current=20
while kill -0 $CLONE_PID 2>/dev/null; do
    if [ "$current" -lt 25 ]; then
        current=$(( current + 1 ))
        echo "${current}| Cloning repository..." > "$TMPFILE"
    fi
    sleep 0.05
done

wait $CLONE_PID || {
    echo "0|${RED} Failed to clone repository!${NC}" > "$TMPFILE"
    kill "$PROGRESS_PID" 2>/dev/null
    printf "\r\033[K"
    echo -e "${RED} Installation aborted!${NC}"
    exit 1
}

if [[ ! -f "$INSTALL_DIR/git42.sh" ]]; then
    echo "0|${RED}git42.sh not found!${NC}" > "$TMPFILE"
    kill "$PROGRESS_PID" 2>/dev/null
    printf "\r\033[K"
    echo -e "${RED}Installation aborted: Missing git42.sh!${NC}"
    exit 1
fi

smooth_update_progress 50 " Setting up Git42..."
chmod +x "$INSTALL_DIR/git42.sh"

smooth_update_progress 75 "Configuring alias..."
for file in "${PROFILE_FILES[@]}"; do
    if [[ -f "$file" ]] && ! grep -Fxq "$ALIAS_CMD" "$file"; then
        echo "$ALIAS_CMD" >> "$file"
    fi
done

for file in "${PROFILE_FILES[@]}"; do
    [[ -f "$file" ]] && source "$file" > /dev/null 2>&1
done

smooth_update_progress 100 " Finalizing installation..."

kill "$PROGRESS_PID" 2>/dev/null
printf "\r\033[K"

end_time=$(date +%s)
time_taken=$((end_time - start_time))
echo -e "${GREEN}🎉 Installation complete! Use 'git42' to run the script.${NC}"
echo -e "${YELLOW}🚀 Done in ${time_taken}s.${NC}"