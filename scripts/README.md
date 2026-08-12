# Deployment scripts

Run once, in order, on a fresh Ubuntu 22.04 + ROS 2 Humble machine:

1. `./01_setup_and_build.sh` — installs deps, clones pinned commits, applies
   patches, builds everything. Safe to re-run if it fails partway.
2. `./launch_all.sh` — brings up the full sim (Gazebo world → PX4 → FAST-LIO2)
   in a single tmux session with the correct startup delays baked in.
   Launch QGroundControl separately — it's not part of this session.
3. `./verify.sh` — checks RTF and confirms sensor topics are publishing.

See the top-level SETUP.md for the full manual walkthrough and known issues
if something in here needs debugging.
