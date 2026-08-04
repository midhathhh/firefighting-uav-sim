# Firefighting UAV Simulation — Setup Guide

This document recreates the working simulation pipeline (PX4 SITL + Gazebo Classic +
hospital world + 3D LiDAR + FAST-LIO2 mapping) on a clean Ubuntu 22.04 machine.

Every command below was verified working on the original machine. Where a fix required
editing a file, the corrected file is included in `patches/` and applied in the steps below.

---

## 1. System prerequisites

```bash
sudo apt update
sudo apt install -y git cmake build-essential
```

### ROS 2 Humble
Follow the official install guide: https://docs.ros.org/en/humble/Installation/Ubuntu-Install-Debians.html

### Required ROS 2 packages
```bash
sudo apt install -y \
  python3-colcon-common-extensions \
  ros-humble-xacro \
  ros-humble-velodyne-description \
  ros-humble-velodyne-gazebo-plugins \
  ros-humble-velodyne-simulator \
  ros-humble-pcl-ros \
  ros-humble-pcl-conversions \
  mesa-utils
```

(Full verified list captured in `setup_notes/ros_packages.txt` and `setup_notes/other_packages.txt`
from the original machine — cross-check against these if anything is missing.)

### Gazebo Classic
Installed via ROS 2 Humble desktop-full dependencies. Confirm with:
```bash
gazebo --version   # expect 11.10.2 or later
```

---

## 2. Clone repositories at verified commits

```bash
mkdir -p ~/firefighting_uav_ws/src
cd ~

# PX4 Autopilot
git clone https://github.com/PX4/PX4-Autopilot.git
cd PX4-Autopilot
git checkout 1555f2bd2229544c43966ab5f94879c41d8e1e01
git submodule update --init --recursive
cd ..

# Hospital world (ROS 2 branch)
git clone https://github.com/aws-robotics/aws-robomaker-hospital-world.git
cd aws-robomaker-hospital-world
git checkout ros2
git checkout 7161eb8448f5cba6a469da7a79ae5d660b0b7f58
cd ..

# FAST-LIO2 (ROS 2 branch)
cd ~/firefighting_uav_ws/src
git clone https://github.com/hku-mars/FAST_LIO.git --recursive
cd FAST_LIO
git checkout ROS2
git checkout a4743b095409588842a5b30ddfa27e29d2f99164
cd ..

# Livox ROS Driver 2
git clone https://github.com/Livox-SDK/livox_ros_driver2.git
cd livox_ros_driver2
git checkout 13eb05e4e6dd7a765b934d0c5fd6236676a57b49
cd ..

# Livox SDK2 (native C++ SDK dependency)
git clone https://github.com/Livox-SDK/Livox-SDK2.git
cd Livox-SDK2
git checkout 68ae1e1dc77f61f03c95d7c2809831e198d0aedd
cd ..
```

---

## 3. Apply the custom fixes (from `patches/`)

These are fixes discovered through hands-on debugging — without them, the pipeline will
hit the same bugs (missing meshes, silent plugin failures, no ROS 2 sensor topics).

```bash
# 3.1 — Hospital world Fuel-hosted models (44 models, downloaded via setup.sh)
cd ~/aws-robomaker-hospital-world
chmod +x setup.sh
./setup.sh

# 3.2 — Custom Velodyne 3D LiDAR sensor (replaces PX4's default RPLiDAR 2D sensor,
#        publishes ROS 2 PointCloud2 natively instead of Gazebo-only transport)
cd ~/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic
git apply ~/firefighting_uav_ws/patches/sitl_gazebo-classic.patch

# 3.3 — ROS-native IMU sensor added to the iris airframe (PX4's own IMU plugin
#        does not publish to ROS 2; this adds a second plugin instance that does)
cp ~/firefighting_uav_ws/patches/iris_with_ros_imu.sdf \
   ~/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris/iris.sdf
cp ~/firefighting_uav_ws/patches/iris_with_ros_imu.sdf.jinja \
   ~/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris/iris.sdf.jinja
```

---

## 4. Build

```bash
# Livox SDK2 (native library, required before livox_ros_driver2 will compile)
cd ~/firefighting_uav_ws/src/Livox-SDK2
mkdir -p build && cd build
cmake ..
make -j$(nproc)
sudo make install
sudo ldconfig

# Livox ROS Driver 2
cd ~/firefighting_uav_ws/src/livox_ros_driver2
cp package_ROS2.xml package.xml
source /opt/ros/humble/setup.bash
./build.sh humble

# FAST-LIO2
cd ~/firefighting_uav_ws
source install/setup.bash
colcon build --packages-select fast_lio

# Hospital world ROS 2 package
cd ~/aws-robomaker-hospital-world
source /opt/ros/humble/setup.bash
colcon build

# PX4 SITL (builds the vehicle + Gazebo Classic plugins)
cd ~/PX4-Autopilot
make px4_sitl gazebo-classic_iris_rplidar
# (this first build also generates the required Gazebo plugin .so files —
#  let it fully complete once, even though the launch sequence below is
#  what's actually used day-to-day)
```

---

## 5. FAST-LIO2 config

```bash
cp ~/firefighting_uav_ws/patches/hospital_sim.yaml \
   ~/firefighting_uav_ws/src/FAST_LIO/config/hospital_sim.yaml
cd ~/firefighting_uav_ws
colcon build --packages-select fast_lio   # rebuild so the config is copied into install/
```

Key non-default values in this config (already applied):
- `lid_topic: "/velodyne/points"`
- `imu_topic: "/imu"`
- `scan_line: 16` (matches the VLP-16 sensor model used)

---

## 6. Environment variables (required every session)

Add to `~/.bashrc`, or source manually each session — see `patches/launch_hospital_sim.sh`
for the full automated version:

```bash
export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models
export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib
export PX4_SIM_MODEL=gazebo-classic_iris_rplidar
```

Also required in every terminal (or add to `.bashrc`):
```bash
source /opt/ros/humble/setup.bash
```

---

## 7. Launch sequence

### Terminal 1 — Gazebo world
```bash
export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models
export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib

cd ~/aws-robomaker-hospital-world
source /opt/ros/humble/setup.bash
source install/setup.bash
ros2 launch aws_robomaker_hospital_world hospital.launch.py gui:=false
```
`gui:=false` avoids a known Gazebo Classic GUI crash on integrated/low-power GPUs
(camera rendering assertion failure) — the simulation runs fully headless without issue.
If a dedicated GPU is available, try `gui:=true`.

### Terminal 2 — PX4 + spawn drone (wait ~45s after Terminal 1)
```bash
export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models
export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib
export PX4_SIM_MODEL=gazebo-classic_iris_rplidar

cd ~/PX4-Autopilot/build/px4_sitl_default/bin
./px4 -d ../etc > /tmp/px4_launch.log 2>&1 &
sleep 5

cd ~/PX4-Autopilot
gz model --spawn-file=Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris_rplidar/iris_rplidar.sdf \
  --model-name=iris_rplidar -x 1.01 -y 0.98 -z 0.83
```

### Terminal 3 — FAST-LIO2 mapping
```bash
source /opt/ros/humble/setup.bash
source ~/firefighting_uav_ws/install/setup.bash
ros2 launch fast_lio mapping.launch.py config_file:=hospital_sim.yaml use_sim_time:=true
```
`use_sim_time:=true` is required — without it, FAST-LIO2's state estimate diverges
(mismatched wall-clock vs simulation-clock timing).

### QGroundControl
Launch separately, connects automatically via MAVLink UDP.

---

## 8. Verification checklist

```bash
gz stats                              # simulation real-time factor; expect ~0.7-0.9
ros2 topic list | grep -i scan        # 2D LiDAR (legacy, still present)
ros2 topic list | grep -i point       # /velodyne/points — 3D point cloud
ros2 topic list | grep -i imu         # /imu — ROS-native IMU
ros2 topic hz /velodyne/points        # confirm live publishing
ros2 topic echo /Odometry --once      # FAST-LIO2 position estimate (should be near-zero at start)
```

---

## 9. Known issues / hardware-dependent behavior

- **GPU ray sensors (`gpu_ray`) deadlock Gazebo Classic's request/response service**
  on integrated Intel graphics. This build uses CPU-based `ray` sensors instead.
  Worth re-testing `gpu_ray` on a machine with a dedicated GPU.
- **LiDAR resolution reduced from 1875→450 horizontal samples** to bring real-time
  factor from ~0.05 to ~0.8 on integrated graphics. Full resolution (1875) may be
  usable on stronger hardware — see `patches/sitl_gazebo-classic.patch`.
- **Running flight + FAST-LIO2 + RViz2 simultaneously** may cause PX4's EKF2 to report
  "missing data" under CPU contention (observed on a 4-core laptop under combined load).
  Not yet confirmed whether a dedicated GPU alone resolves this, or whether more CPU
  headroom is also needed.
- **`gzclient` (Gazebo GUI)** crashes on this hospital world due to a rendering
  assertion failure (`Camera` pointer null) — appears tied to Collada material loading
  on this GPU/driver combination. Simulation and all ROS 2 topics work correctly
  without it; use RViz2 for visualization instead.
