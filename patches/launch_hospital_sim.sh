#!/bin/bash
set -e

echo "=== Cleaning up any previous instance ==="
pkill -9 -f gzserver 2>/dev/null || true
pkill -9 -f gzclient 2>/dev/null || true
pkill -9 -f "gz model" 2>/dev/null || true
pkill -9 -f "\./px4" 2>/dev/null || true
pkill -9 -f "px4-simulator_mavlink" 2>/dev/null || true
rm -f /tmp/px4_lock-0
sleep 3

echo "=== Verifying cleanup ==="
REMAINING=$(ps -ef | grep -iE "gzserver|gzclient|px4" | grep -v grep | grep -v launch_hospital_sim || true)
if [ -n "$REMAINING" ]; then
    echo "WARNING: Some processes are still running after cleanup:"
    echo "$REMAINING"
    echo "Consider killing these manually before continuing."
else
    echo "Cleanup confirmed clean."
fi

echo "=== Setting environment ==="
export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models
export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib
export PX4_SITL_WORLD=$HOME/aws-robomaker-hospital-world/worlds/hospital.world
export PX4_SIM_MODEL=gazebo-classic_iris_rplidar

echo "=== Starting Gazebo server ==="
cd $HOME/aws-robomaker-hospital-world
gzserver -s libgazebo_ros_init.so -s libgazebo_ros_factory.so worlds/hospital.world > /tmp/gzserver_launch.log 2>&1 &

echo "=== Waiting for world to initialize ==="
for i in $(seq 1 60); do
    if grep -q "Init world" /tmp/gzserver_launch.log 2>/dev/null; then
        echo "World initialized after ${i}s"
        break
    fi
    sleep 1
done
sleep 15  # extra settle time, confirmed necessary

echo "=== Starting PX4 BEFORE spawn (avoids TCP handshake race) ==="
cd $HOME/PX4-Autopilot/build/px4_sitl_default/bin
./px4 -d ../etc > /tmp/px4_launch.log 2>&1 &
sleep 5

echo "=== Spawning iris_rplidar ==="
cd $HOME/PX4-Autopilot
gz model --spawn-file=Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris_rplidar/iris_rplidar.sdf \
  --model-name=iris_rplidar -x 1.01 -y 0.98 -z 0.83

echo "=== Starting gzclient (GUI) ==="
gzclient &

echo ""
echo "=== Launch sequence complete ==="
echo "Verify with:"
echo "  ps -ef | grep -i px4 | grep -v grep     (should show exactly ONE ./px4 instance)"
echo "  sudo ss -tlpn | grep 4560                (should show gzserver listening)"
echo "  sudo ss -tulpn | grep 14550              (should show QGroundControl AND px4)"
echo ""
echo "PX4 console log: /tmp/px4_launch.log"
echo "Gazebo server log: /tmp/gzserver_launch.log"
