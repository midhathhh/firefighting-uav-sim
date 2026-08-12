#!/usr/bin/env bash
set -euo pipefail

WS=~/firefighting-uav-sim

source /opt/ros/humble/setup.bash
source "$WS/install/setup.bash"
ros2 launch fast_lio mapping.launch.py config_file:=hospital_sim.yaml use_sim_time:=true
