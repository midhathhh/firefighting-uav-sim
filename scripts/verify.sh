#!/usr/bin/env bash
source /opt/ros/humble/setup.bash

echo "--- Real-time factor (expect ~0.7-0.9) ---"
gz stats

echo "--- Topic checks ---"
ros2 topic list | grep -i scan
ros2 topic list | grep -i point
ros2 topic list | grep -i imu

echo "--- Live publish rate ---"
ros2 topic hz /velodyne/points

echo "--- FAST-LIO2 position estimate (should be near-zero at start) ---"
ros2 topic echo /Odometry --once
