#!/usr/bin/env python3
import rclpy
from rclpy.node import Node
from rclpy.qos import QoSProfile, ReliabilityPolicy, DurabilityPolicy, HistoryPolicy
from nav_msgs.msg import Odometry
from geometry_msgs.msg import PoseStamped

class FastlioToVisionPose(Node):
    def __init__(self):
        super().__init__('fastlio_to_vision_pose')
        qos = QoSProfile(
            reliability=ReliabilityPolicy.RELIABLE,
            durability=DurabilityPolicy.VOLATILE,
            history=HistoryPolicy.KEEP_LAST,
            depth=10,
        )
        self.pub = self.create_publisher(PoseStamped, '/mavros/vision_pose/pose', qos)
        self.sub = self.create_subscription(Odometry, '/Odometry', self.cb, qos)
        self.count = 0
        self.get_logger().info('Republishing /Odometry -> /mavros/vision_pose/pose')

    def cb(self, msg: Odometry):
        out = PoseStamped()
        out.header.stamp = msg.header.stamp
        out.header.frame_id = 'odom'
        out.pose = msg.pose.pose
        self.pub.publish(out)
        self.count += 1
        if self.count % 50 == 0:
            self.get_logger().info(f'Republished {self.count} poses')

def main():
    rclpy.init()
    node = FastlioToVisionPose()
    try:
        rclpy.spin(node)
    except KeyboardInterrupt:
        pass
    node.destroy_node()
    rclpy.shutdown()

if __name__ == '__main__':
    main()
