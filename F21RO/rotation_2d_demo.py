
#!/usr/bin/env python3
"""
rotation_2d_demo.py

Interactive demo of a rotating vector in 2D.
Run: python rotation_2d_demo.py
Close the window to end.
"""

import numpy as np
import matplotlib.pyplot as plt

def R(phi):
    return np.array([[np.cos(phi), -np.sin(phi)],
                     [np.sin(phi),  np.cos(phi)]])

def main():
    r = 3.0
    theta = np.deg2rad(20.0)
    p0 = np.array([r*np.cos(theta), r*np.sin(theta)])

    fig, ax = plt.subplots()
    ax.set_aspect('equal', 'box')
    ax.grid(True)
    ax.set_xlim(-4, 4)
    ax.set_ylim(-4, 4)
    ax.set_xlabel('x')
    ax.set_ylabel('y')
    ax.set_title('2D rotation demo')
    ax.axhline(0)
    ax.axvline(0)

    # plot original vector
    v0, = ax.plot([0, p0[0]], [0, p0[1]], marker='o', linewidth=2, label='p0')
    v1, = ax.plot([0, 0], [0, 0], marker='o', linewidth=2, label='rotated')
    ax.legend()

    for deg in range(0, 361, 2):
        phi = np.deg2rad(deg)
        p1 = R(phi) @ p0
        v1.set_data([0, p1[0]], [0, p1[1]])
        plt.pause(0.02)

    plt.show()

if __name__ == '__main__':
    main()
