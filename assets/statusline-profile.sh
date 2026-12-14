#!/bin/sh
# Usage: sh statusline-profile.sh <profile>
# profile: any claude-switch profile name
PROFILE="$1"
# Sessions started in $HOME read ~/.claude/settings.json as project settings, so $1 says
# "default" there. The config folder Claude runs with is the real profile.
case "$CLAUDE_CONFIG_DIR" in
  "$HOME"/.claude-*) PROFILE="${CLAUDE_CONFIG_DIR#"$HOME"/.claude-}"; PROFILE="${PROFILE%/}" ;;
esac

input=$(cat)

cwd=$(echo "$input" | jq -r '.cwd')
basename=$(basename "$cwd")

git_branch=""
git_dirty=""
if git_branch_raw=$(git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null); then
  git_branch="$git_branch_raw"
  if [ -n "$(git -C "$cwd" status --porcelain 2>/dev/null)" ]; then
    git_dirty="✗"
  fi
fi

model=$(echo "$input" | jq -r '.model.display_name')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')

# Colors — use printf to produce actual ESC bytes
esc=$(printf '\033')
green="${esc}[1;32m"
cyan="${esc}[0;36m"
blue="${esc}[1;34m"
red="${esc}[0;31m"
yellow="${esc}[0;33m"
magenta="${esc}[1;35m"
reset="${esc}[0m"

# Profile badge
case "$PROFILE" in
  work)     profile_badge="${blue}[work]${reset} " ;;
  personal) profile_badge="${magenta}[personal]${reset} " ;;
  *)        profile_badge="${yellow}[$PROFILE]${reset} " ;;
esac

if [ -n "$git_branch" ]; then
  if [ -n "$git_dirty" ]; then
    git_part=" ${blue}git:(${red}${git_branch}${blue}) ${yellow}${git_dirty}${reset}"
  else
    git_part=" ${blue}git:(${red}${git_branch}${blue})${reset}"
  fi
else
  git_part=""
fi

context_part=""
# Claude Code sends the running account's usage; claude-switch (claude.ai cookies, which
# expire) is only the fallback.
session_info=""
pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty | round')
resets_at=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty | floor')
if [ -n "$pct" ] && [ -n "$resets_at" ]; then
  reset_label=$(LC_ALL=C date -r "$resets_at" '+%I:%M%p' | tr 'APM' 'apm' | sed 's/^0//; s/:00//')
  session_info="session: ${pct}% resets ${reset_label}"
else
  session_info=$(claude-switch usage "$PROFILE" 2>/dev/null)
fi
if [ -n "$session_info" ]; then
  session_info=$(printf '%s' "$session_info" | sed "s/session:/${yellow}session:${cyan}/; s/resets/${yellow}resets${cyan}/")
  context_part=" ${cyan}${session_info}${reset}"
fi

printf "%s%s%s%s%s%s  %s\n" \
  "${green}➜${reset}  " \
  "$profile_badge" \
  "${cyan}${basename}${reset}" \
  "$git_part" \
  "$context_part" \
  "" \
  "${blue}${model}${reset}"
