
#!/usr/bin/env bash
set -eo pipefail

WS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

set +u
source /opt/ros/humble/setup.bash
source "$WS/install/setup.bash"
set -u
ros2 launch fast_lio mapping.launch.py config_file:=hospital_sim.yaml use_sim_time:=true

