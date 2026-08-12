#!/usr/bin/env bash
set -euo pipefail

export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models
export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib

cd ~/aws-robomaker-hospital-world
source /opt/ros/humble/setup.bash
source install/setup.bash
ros2 launch aws_robomaker_hospital_world hospital.launch.py gui:=false
