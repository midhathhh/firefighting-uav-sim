#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# Firefighting UAV Sim — Setup + Build
# WS = your cloned repo (contains patches/, setup_notes/, src/)
# ============================================================

WS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export DEBIAN_FRONTEND=noninteractive
export TZ=Asia/Karachi
# ------------------------------------------------------------
# Preseed tzdata so it NEVER prompts under sudo (env-passthrough
# from export is not reliable once sudo is involved, since sudo
# strips env vars by default unless env_reset is off)
# ------------------------------------------------------------
sudo ln -fs /usr/share/zoneinfo/Asia/Karachi /etc/localtime
echo "tzdata tzdata/Areas select Asia" | sudo debconf-set-selections
echo "tzdata tzdata/Zones/Asia select Karachi" | sudo debconf-set-selections
sudo DEBIAN_FRONTEND=noninteractive apt install -y tzdata
# ------------------------------------------------------------
# Add OSRF Gazebo apt repository + key (missing on a fresh machine)
# ------------------------------------------------------------
sudo DEBIAN_FRONTEND=noninteractive apt install -y wget
sudo wget https://packages.osrfoundation.org/gazebo.gpg -O /usr/share/keyrings/pkgs-osrf-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/pkgs-osrf-archive-keyring.gpg] http://packages.osrfoundation.org/gazebo/ubuntu-stable $(lsb_release -cs 2>/dev/null || echo jammy) main" | sudo tee /etc/apt/sources.list.d/gazebo-stable.list > /dev/null
# ------------------------------------------------------------
# Add ROS 2 apt repository + key (missing on a fresh machine)
# ------------------------------------------------------------
sudo DEBIAN_FRONTEND=noninteractive apt install -y curl gnupg lsb-release
sudo curl -sSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key -o /usr/share/keyrings/ros-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros2/ubuntu $(. /etc/os-release && echo $UBUNTU_CODENAME) main" | sudo tee /etc/apt/sources.list.d/ros2.list > /dev/null
sudo apt update
# ------------------------------------------------------------
# Install ROS 2 base + Gazebo Classic (never installed by this script previously)
# ------------------------------------------------------------
sudo DEBIAN_FRONTEND=noninteractive apt install -y ros-humble-ros-base gazebo libgazebo-dev

# ------------------------------------------------------------
# 1. System prerequisites
# ------------------------------------------------------------
sudo apt update
sudo apt install -y git cmake build-essential python3-pip
sudo pip3 install kconfiglib jinja2 jsonschema pyros-genmsg packaging toml empy==3.3.4 future

sudo apt install -y \
  python3-colcon-common-extensions \
  ros-humble-xacro \
  ros-humble-velodyne-description \
  ros-humble-velodyne-gazebo-plugins \
  ros-humble-velodyne-simulator \
  ros-humble-pcl-ros \
  ros-humble-pcl-conversions \
  mesa-utils \
  libopencv-dev \
    ros-humble-rviz2 \
  libgstreamer1.0-dev \
  libgstreamer-plugins-base1.0-dev \
  libgstreamer-plugins-good1.0-dev \
  gstreamer1.0-plugins-base \
  gstreamer1.0-plugins-good \
  gstreamer1.0-plugins-bad \
  gstreamer1.0-libav

gazebo --version || true   # expect 11.10.2 or later (exits non-zero even on success)

# ------------------------------------------------------------
# 2. Clone repositories at verified commits
# ------------------------------------------------------------
mkdir -p "$WS/src"
cd ~

# PX4 Autopilot
[ -d ~/PX4-Autopilot/.git ] || git clone https://github.com/PX4/PX4-Autopilot.git
cd ~/PX4-Autopilot
git checkout 1555f2bd2229544c43966ab5f94879c41d8e1e01
git submodule update --init --recursive
cd ~

# Hospital world (ROS 2 branch)
[ -d ~/aws-robomaker-hospital-world/.git ] || git clone https://github.com/aws-robotics/aws-robomaker-hospital-world.git
cd ~/aws-robomaker-hospital-world
git checkout ros2
git checkout 7161eb8448f5cba6a469da7a79ae5d660b0b7f58
cd ~

# FAST-LIO2 (ROS 2 branch)
cd "$WS/src"
[ -d FAST_LIO/.git ] || git clone https://github.com/hku-mars/FAST_LIO.git --recursive FAST_LIO
cd FAST_LIO
git checkout ROS2
git checkout a4743b095409588842a5b30ddfa27e29d2f99164
cd "$WS/src"

# Livox ROS Driver 2
[ -d livox_ros_driver2/.git ] || git clone https://github.com/Livox-SDK/livox_ros_driver2.git
cd livox_ros_driver2
git checkout 13eb05e4e6dd7a765b934d0c5fd6236676a57b49
cd "$WS/src"

# Livox SDK2 (native C++ SDK dependency)
[ -d Livox-SDK2/.git ] || git clone https://github.com/Livox-SDK/Livox-SDK2.git
cd Livox-SDK2
git checkout 68ae1e1dc77f61f03c95d7c2809831e198d0aedd
cd "$WS/src"

# ------------------------------------------------------------
# 3. Apply the custom fixes (from patches/)
# ------------------------------------------------------------

# 3.1 — Hospital world Fuel-hosted models (44 models, downloaded via setup.sh)
cd ~/aws-robomaker-hospital-world
chmod +x setup.sh
./setup.sh

# 3.2 — Custom Velodyne 3D LiDAR sensor
cd ~/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic
git checkout -- . && git clean -fd   # reset any leftover state from prior partial runs
git apply --check "$WS/patches/sitl_gazebo-classic.patch" 2>/dev/null && git apply "$WS/patches/sitl_gazebo-classic.patch" || echo "Patch already applied, skipping"
rm -f ~/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris/iris.sdf.last_generated

# 3.3 — ROS-native IMU sensor added to the iris airframe
cp "$WS/patches/iris_with_ros_imu.sdf" \
   ~/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris/iris.sdf
cp "$WS/patches/iris_with_ros_imu.sdf.jinja" \
   ~/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models/iris/iris.sdf.jinja

# ------------------------------------------------------------
# 4. Build
# ------------------------------------------------------------

# Livox SDK2 (native library, required before livox_ros_driver2 will compile)
cd "$WS/src/Livox-SDK2"
mkdir -p build && cd build
cmake ..
make -j"$(nproc)"
sudo make install
sudo ldconfig

# Livox ROS Driver 2
cd "$WS/src/livox_ros_driver2"
cp package_ROS2.xml package.xml
set +u
source /opt/ros/humble/setup.bash
set -u
./build.sh humble

# FAST-LIO2
cd "$WS"
set +u
source install/setup.bash
set -u
colcon build --packages-select fast_lio

# Hospital world ROS 2 package
cd ~/aws-robomaker-hospital-world
set +u
source /opt/ros/humble/setup.bash
set -u
colcon build

# PX4 SITL (builds the vehicle + Gazebo Classic plugins)
cd ~/PX4-Autopilot
make px4_sitl gazebo-classic_iris_rplidar

# ------------------------------------------------------------
# 5. FAST-LIO2 config
# ------------------------------------------------------------
cp "$WS/patches/hospital_sim.yaml" \
   "$WS/src/FAST_LIO/config/hospital_sim.yaml"
cd "$WS"
colcon build --packages-select fast_lio

# ------------------------------------------------------------
# 6. Environment variables — append to ~/.bashrc (safe to re-run)
# ------------------------------------------------------------
BASHRC=~/.bashrc
grep -qxF 'export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models' "$BASHRC" || \
  echo 'export GAZEBO_MODEL_PATH=$HOME/aws-robomaker-hospital-world/models:$HOME/aws-robomaker-hospital-world/fuel_models:$HOME/PX4-Autopilot/Tools/simulation/gazebo-classic/sitl_gazebo-classic/models' >> "$BASHRC"

grep -qxF 'export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib' "$BASHRC" || \
  echo 'export GAZEBO_PLUGIN_PATH=$HOME/PX4-Autopilot/build/px4_sitl_default/build_gazebo-classic:/opt/ros/humble/lib' >> "$BASHRC"

grep -qxF 'export PX4_SIM_MODEL=gazebo-classic_iris_rplidar' "$BASHRC" || \
  echo 'export PX4_SIM_MODEL=gazebo-classic_iris_rplidar' >> "$BASHRC"

grep -qxF 'source /opt/ros/humble/setup.bash' "$BASHRC" || \
  echo 'source /opt/ros/humble/setup.bash' >> "$BASHRC"

source "$BASHRC"

echo "Setup + build complete. Open 3 terminals and run the launch_terminalN scripts in order."
