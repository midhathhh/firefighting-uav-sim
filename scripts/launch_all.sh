#!/usr/bin/env bash
set -euo pipefail

SESSION=uav_sim
WS=~/firefighting-uav-sim

tmux kill-session -t "$SESSION" 2>/dev/null || true
tmux new-session -d -s "$SESSION" -n world
tmux send-keys -t "$SESSION:world" "$WS/scripts/launch_terminal1_world.sh" C-m

echo "Gazebo world starting — waiting 45s before PX4..."
sleep 45

tmux new-window -t "$SESSION" -n px4
tmux send-keys -t "$SESSION:px4" "$WS/scripts/launch_terminal2_px4.sh" C-m

echo "PX4 starting — waiting 10s before FAST-LIO2..."
sleep 10

tmux new-window -t "$SESSION" -n fastlio
tmux send-keys -t "$SESSION:fastlio" "$WS/scripts/launch_terminal3_fastlio.sh" C-m

echo ""
echo "All 3 stages launched in tmux session '$SESSION'."
echo "Attach with:      tmux attach -t $SESSION"
echo "Switch windows:    Ctrl+b then 0 / 1 / 2"
echo "Detach (leave running): Ctrl+b then d"
echo "Launch QGroundControl separately in its own window — not tmux-managed."
