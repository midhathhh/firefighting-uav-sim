#!/usr/bin/env bash
set -euo pipefail

export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models
export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib
export PX4_SIM_MODEL=gazebo-classic_iris_rplidar

cd ~/PX4-Autopilot/build/px4_sitl_default/bin
./px4 -d ../etc > /tmp/px4_launch.log 2>&1 &
sleep 5

cd ~/PX4-Autopilot
gz model --spawn-file=Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris_rplidar/iris_rplidar.sdf \
  --model-name=iris_rplidar -x 1.01 -y 0.98 -z 0.83

echo "PX4 launched (log: /tmp/px4_launch.log). Drone spawn requested."
