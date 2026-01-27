
#!/usr/bin/env python3
"""
homogeneous_2d_demo.py

Compose translation and rotation using homogeneous coordinates.
Run: python homogeneous_2d_demo.py
"""

import numpy as np
import matplotlib.pyplot as plt

def R2(theta):
    return np.array([[np.cos(theta), -np.sin(theta), 0.0],
                     [np.sin(theta),  np.cos(theta), 0.0],
                     [0.0,            0.0,           1.0]])

def T2(tx, ty):
    return np.array([[1.0, 0.0, tx],
                     [0.0, 1.0, ty],
                     [0.0, 0.0, 1.0]])

def main():
    # A simple link polygon (3xN, homogeneous)
    P = np.array([[0.0, 2.0, 2.0, 0.0],
                  [0.0, 0.0, 0.4, 0.4],
                  [1.0, 1.0, 1.0, 1.0]])

    theta = np.deg2rad(35.0)
    tx, ty = 2.0, 1.0

    H = T2(tx, ty) @ R2(theta)  # rotate then translate
    PinA = P
    PoutA = H @ PinA

    fig, ax = plt.subplots()
    ax.set_aspect('equal', 'box')
    ax.grid(True)
    ax.set_xlim(-1, 5)
    ax.set_ylim(-1, 5)
    ax.set_xlabel('x')
    ax.set_ylabel('y')
    ax.set_title('Homogeneous transform: H = T R')

    ax.plot(np.r_[PinA[0,:], PinA[0,0]], np.r_[PinA[1,:], PinA[1,0]], linewidth=2, label='original')
    ax.plot(np.r_[PoutA[0,:], PoutA[0,0]], np.r_[PoutA[1,:], PoutA[1,0]], linewidth=2, label='transformed')
    ax.legend()

    # Show H and H^{-1} in console and verify round-trip
    Hinv = np.linalg.inv(H)
    print('H =\n', H)
    print('H^{-1} =\n', Hinv)
    Pback = Hinv @ PoutA
    err = np.max(np.linalg.norm(Pback - PinA, axis=0))
    print(f'Max reconstruction error: {err:.3e}')

    plt.show()

if __name__ == '__main__':
    main()
