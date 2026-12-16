#!/bin/sh
input=$(cat)
rl=$(echo "$input" | jq -c '.rate_limits // empty')
if [ -n "$rl" ]; then
  mkdir -p "$HOME/.cache"
  merged=$(jq -c --argjson n "$rl" '
    def pick(o; n): if o == null then n elif n == null then o
      elif (n.resets_at // 0) > (o.resets_at // 0) then n
      elif (n.resets_at // 0) < (o.resets_at // 0) then o
      elif (n.used_percentage // 0) >= (o.used_percentage // 0) then n else o end;
    {five_hour: pick(.five_hour; $n.five_hour), seven_day: pick(.seven_day; $n.seven_day)}
  ' "$HOME/.cache/claude-usage.json" 2>/dev/null)
  [ -n "$merged" ] && rl=$merged
  printf '%s\n' "$rl" >"$HOME/.cache/claude-usage.json.tmp$$" && mv "$HOME/.cache/claude-usage.json.tmp$$" "$HOME/.cache/claude-usage.json"
fi

cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // ""')
# Shorten path to last 2 directory components
short_cwd=$(echo "$cwd" | sed "s|$HOME|~|" | awk -F'/' '{if(NF>2) print $(NF-1)"/"$NF; else print $0}')
model=$(echo "$input" | jq -r '.model.display_name // ""')
used_pct=$(echo "$input" | jq -r '.context_window.used_percentage // empty')

# Get git branch (skip optional locks)
branch=""
if [ -d "$cwd/.git" ] || git -C "$cwd" rev-parse --git-dir > /dev/null 2>&1; then
  branch=$(git -C "$cwd" -c core.hooksPath=/dev/null symbolic-ref --short HEAD 2>/dev/null)
fi

# Build cost string
cost=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
cost_str=$(printf "\033[33m\$%.2f\033[0m" "$cost")

# Build context usage string
ctx=""
if [ -n "$used_pct" ]; then
  ctx=$(printf " [ctx: %.0f%%]" "$used_pct")
fi

# Build git string
git_str=""
if [ -n "$branch" ]; then
  git_str=$(printf "\033[35m $branch\033[0m")
fi

# Build model string
model_str=""
if [ -n "$model" ]; then
  model_str=$(printf "\033[36m%s\033[0m" "$model")
fi

printf "\033[34m%s\033[0m%s - %s %s%s" "$short_cwd" "$git_str" "$model_str" "$cost_str" "$ctx"
