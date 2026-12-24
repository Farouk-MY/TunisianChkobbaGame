#!/usr/bin/env python3
"""
Deterministic 3D-lit articulated mascot renderer for Tunisian Chkobba reactions.

Generates 12 genuine multi-frame transparent animated WebP assets (24 frames @ 24 fps):
  - assets/animations/reactions/king/{celebration,surprise,thinking,respect,applause,disappointed}.webp
  - assets/animations/reactions/queen/{celebration,surprise,thinking,respect,applause,disappointed}.webp

Each frame is rendered via vectorized 3D Z-buffered surface primitives
(ellipsoids, oriented 3D capsules, rounded crown spikes/tiara, 3D card-suit
emblems, eyeballs + pupils + eyelids + eyebrows + articulated mouth morphs)
with Blinn-Phong lighting, gold rim highlights, and clean alpha transparency.
"""

from __future__ import annotations

import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
import numpy as np


SIZE = 192
FRAMES = 24
FPS = 24

OUT_ROOT = Path(__file__).resolve().parent.parent / "assets" / "animations" / "reactions"
SCRATCH_DIR = (
    Path(os.environ.get("CHKOBBA_SCRATCH_DIR", ""))
    if os.environ.get("CHKOBBA_SCRATCH_DIR")
    else None
)

LIGHT_DIR = np.array([-0.42, 0.58, 0.69], dtype=np.float32)
LIGHT_DIR /= np.linalg.norm(LIGHT_DIR)
RIM_DIR = np.array([0.65, 0.35, -0.67], dtype=np.float32)
RIM_DIR /= np.linalg.norm(RIM_DIR)

# Royal Chkobba palette (linear RGB 0..1)
COL_IVORY = np.array([0.96, 0.92, 0.84], dtype=np.float32)
COL_SKIN = np.array([0.95, 0.78, 0.65], dtype=np.float32)
COL_CRIMSON = np.array([0.78, 0.08, 0.16], dtype=np.float32)
COL_DARK_CRIMSON = np.array([0.45, 0.04, 0.10], dtype=np.float32)
COL_CHARCOAL = np.array([0.13, 0.12, 0.15], dtype=np.float32)
COL_GOLD = np.array([0.98, 0.78, 0.22], dtype=np.float32)
COL_EYE_WHITE = np.array([0.99, 0.99, 1.00], dtype=np.float32)
COL_PUPIL = np.array([0.08, 0.06, 0.09], dtype=np.float32)
COL_MOUTH_IN = np.array([0.28, 0.04, 0.08], dtype=np.float32)
COL_HAIR_QUEEN = np.array([0.16, 0.10, 0.14], dtype=np.float32)


def rot_x(a: float) -> np.ndarray:
    c, s = math.cos(a), math.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]], dtype=np.float32)


def rot_y(a: float) -> np.ndarray:
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]], dtype=np.float32)


def rot_z(a: float) -> np.ndarray:
    c, s = math.cos(a), math.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]], dtype=np.float32)


class Canvas3D:
    def __init__(self, size: int = SIZE):
        self.size = size
        coords = np.linspace(-1.0, 1.0, size, dtype=np.float32)
        gx, gy = np.meshgrid(coords, -coords)
        self.gx = gx
        self.gy = gy
        self.zbuf = np.full((size, size), -1e9, dtype=np.float32)
        self.rgb = np.zeros((size, size, 3), dtype=np.float32)
        self.alpha = np.zeros((size, size), dtype=np.float32)

    def _shade(
        self,
        nx: np.ndarray,
        ny: np.ndarray,
        nz: np.ndarray,
        color: np.ndarray,
        shininess: float = 18.0,
        spec_strength: float = 0.25,
    ) -> np.ndarray:
        ndotl = np.clip(
            nx * LIGHT_DIR[0] + ny * LIGHT_DIR[1] + nz * LIGHT_DIR[2], 0.0, 1.0
        )
        # Half vector between view (0,0,1) and LIGHT_DIR
        hx, hy, hz = LIGHT_DIR[0], LIGHT_DIR[1], LIGHT_DIR[2] + 1.0
        hl = math.sqrt(hx * hx + hy * hy + hz * hz)
        hx, hy, hz = hx / hl, hy / hl, hz / hl
        ndoth = np.clip(nx * hx + ny * hy + nz * hz, 0.0, 1.0)
        spec = np.power(ndoth, shininess) * spec_strength

        rim = np.power(1.0 - np.clip(nz, 0.0, 1.0), 2.4) * 0.22
        ambient = 0.36
        diffuse = 0.64 * ndotl
        lit = color[None, :] * (ambient + diffuse)[:, None]
        lit += COL_GOLD[None, :] * (spec + rim)[:, None]
        return np.clip(lit, 0.0, 1.0)

    def draw_ellipsoid(
        self,
        center: tuple[float, float, float],
        radii: tuple[float, float, float],
        color: np.ndarray,
        rot: np.ndarray | None = None,
        shininess: float = 20.0,
        spec_strength: float = 0.24,
    ) -> None:
        cx, cy, cz = center
        rx, ry, rz = radii
        if rot is None:
            rot = np.eye(3, dtype=np.float32)
        inv_rot = rot.T

        # Bounding box optimization
        max_r = max(rx, ry, rz) * 1.1
        min_px = max(0, int((cx - max_r + 1.0) * 0.5 * self.size) - 1)
        max_px = min(self.size, int((cx + max_r + 1.0) * 0.5 * self.size) + 2)
        min_py = max(0, int((1.0 - (cy + max_r)) * 0.5 * self.size) - 1)
        max_py = min(self.size, int((1.0 - (cy - max_r)) * 0.5 * self.size) + 2)
        if min_px >= max_px or min_py >= max_py:
            return

        dx = self.gx[min_py:max_py, min_px:max_px] - cx
        dy = self.gy[min_py:max_py, min_px:max_px] - cy

        # Solve ellipsoid intersection along view ray (0,0,t)
        # p_local = inv_rot @ [dx, dy, t], (x/rx)^2 + (y/ry)^2 + (z/rz)^2 = 1
        S = np.diag([1.0 / rx, 1.0 / ry, 1.0 / rz]).astype(np.float32) @ inv_rot
        a_vec = S[:, 2]
        b_vec = S[:, 0][None, None, :] * dx[:, :, None] + S[:, 1][None, None, :] * dy[:, :, None]

        A = float(np.dot(a_vec, a_vec))
        B = 2.0 * np.sum(b_vec * a_vec[None, None, :], axis=-1)
        C = np.sum(b_vec * b_vec, axis=-1) - 1.0
        disc = B * B - 4.0 * A * C
        hit = disc >= 0.0
        if not np.any(hit):
            return

        t = (-B[hit] + np.sqrt(np.maximum(disc[hit], 0.0))) / (2.0 * A)
        z_world = cz + t
        ys, xs = np.where(hit)
        gy_idx = min_py + ys
        gx_idx = min_px + xs

        z_pass = z_world > self.zbuf[gy_idx, gx_idx]
        if not np.any(z_pass):
            return

        gy_idx = gy_idx[z_pass]
        gx_idx = gx_idx[z_pass]
        z_final = z_world[z_pass]
        dx_f = dx[ys[z_pass], xs[z_pass]]
        dy_f = dy[ys[z_pass], xs[z_pass]]
        dz_f = z_final - cz

        p_local = (
            inv_rot[None, :, 0] * dx_f[:, None]
            + inv_rot[None, :, 1] * dy_f[:, None]
            + inv_rot[None, :, 2] * dz_f[:, None]
        )
        n_local = p_local / np.array([rx * rx, ry * ry, rz * rz], dtype=np.float32)[None, :]
        n_world = n_local @ rot.T
        n_len = np.linalg.norm(n_world, axis=1, keepdims=True) + 1e-8
        n_world /= n_len

        # Soft anti-alias edge falloff at grazing angles
        edge_cov = np.clip((n_world[:, 2] + 0.05) * 4.5, 0.0, 1.0)
        shaded = self._shade(
            n_world[:, 0], n_world[:, 1], n_world[:, 2],
            color, shininess=shininess, spec_strength=spec_strength
        )
        self.zbuf[gy_idx, gx_idx] = z_final
        prev = self.rgb[gy_idx, gx_idx]
        self.rgb[gy_idx, gx_idx] = prev * (1.0 - edge_cov)[:, None] + shaded * edge_cov[:, None]
        self.alpha[gy_idx, gx_idx] = np.maximum(self.alpha[gy_idx, gx_idx], edge_cov)

    def draw_capsule(
        self,
        p0: tuple[float, float, float],
        p1: tuple[float, float, float],
        radius: float,
        color: np.ndarray,
        shininess: float = 20.0,
        spec_strength: float = 0.25,
    ) -> None:
        a = np.array(p0, dtype=np.float32)
        b = np.array(p1, dtype=np.float32)
        ab = b - a
        ab_len = float(np.linalg.norm(ab))
        if ab_len < 1e-5:
            self.draw_ellipsoid(p0, (radius, radius, radius), color, shininess=shininess, spec_strength=spec_strength)
            return
        z_axis = ab / ab_len
        up = np.array([0.0, 0.0, 1.0], dtype=np.float32)
        if abs(float(np.dot(z_axis, up))) > 0.95:
            up = np.array([1.0, 0.0, 0.0], dtype=np.float32)
        x_axis = np.cross(up, z_axis)
        x_axis /= np.linalg.norm(x_axis)
        y_axis = np.cross(z_axis, x_axis)
        rot = np.column_stack([x_axis, y_axis, z_axis]).astype(np.float32)
        mid = tuple(((a + b) * 0.5).tolist())
        self.draw_ellipsoid(
            mid,
            (radius, radius, ab_len * 0.5 + radius * 0.65),
            color,
            rot=rot,
            shininess=shininess,
            spec_strength=spec_strength,
        )

    def to_rgba_bytes(self) -> bytes:
        # Linear -> sRGB gamma
        rgb_srgb = np.power(np.clip(self.rgb, 0.0, 1.0), 1.0 / 2.2)
        rgba = np.zeros((self.size, self.size, 4), dtype=np.uint8)
        rgba[:, :, :3] = (rgb_srgb * 255.0 + 0.5).astype(np.uint8)
        rgba[:, :, 3] = (np.clip(self.alpha, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
        return rgba.tobytes()


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return max(lo, min(hi, v))


def pose_for(character: str, reaction: str, t: float) -> dict[str, float]:
    """Computes smooth looping 0..1 keyframed articulation + facial blend weights."""
    s1 = math.sin(2.0 * math.pi * t)
    s2 = math.sin(4.0 * math.pi * t)
    pulse = 0.5 - 0.5 * math.cos(2.0 * math.pi * t)
    quick = 0.5 - 0.5 * math.cos(4.0 * math.pi * t)

    p: dict[str, float] = {
        "body_y": 0.0,
        "body_pitch": 0.0,
        "body_yaw": 0.08 * s1,
        "head_tilt": 0.0,
        "head_pitch": 0.0,
        "head_yaw": 0.0,
        "l_sh_ang": 0.35,   # down from horizontal
        "r_sh_ang": 0.35,
        "l_el_in": 0.20,
        "r_el_in": 0.20,
        "l_arm_z": 0.06,
        "r_arm_z": 0.06,
        "eye_open": 1.0,
        "pupil_x": 0.0,
        "pupil_y": 0.0,
        "brow_raise": 0.0,
        "brow_tilt": 0.0,
        "mouth_smile": 0.3,
        "mouth_open": 0.05,
        "mouth_frown": 0.0,
        "leg_bend": 0.0,
    }

    if reaction == "celebration":
        jump = max(0.0, math.sin(math.pi * ((t * 2.0) % 1.0))) ** 0.85
        p["body_y"] = 0.14 * jump
        p["leg_bend"] = 0.08 * jump
        p["body_yaw"] = 0.20 * s1
        p["l_sh_ang"] = -1.25 - 0.35 * jump
        p["r_sh_ang"] = -1.25 - 0.35 * jump
        p["l_el_in"] = -0.10
        p["r_el_in"] = -0.10
        p["l_arm_z"] = 0.14
        p["r_arm_z"] = 0.14
        p["head_pitch"] = -0.12 * jump
        p["brow_raise"] = 0.45 * jump + 0.15
        p["mouth_smile"] = 1.0
        p["mouth_open"] = 0.55 * jump + 0.20
    elif reaction == "surprise":
        recoil = math.sin(math.pi * t) ** 0.7
        p["body_y"] = 0.04 * recoil
        p["body_pitch"] = -0.18 * recoil
        p["head_pitch"] = -0.15 * recoil
        p["l_sh_ang"] = -0.25 - 0.45 * recoil
        p["r_sh_ang"] = -0.25 - 0.45 * recoil
        p["l_arm_z"] = 0.18 * recoil
        p["r_arm_z"] = 0.18 * recoil
        p["eye_open"] = 1.0 + 0.38 * recoil
        p["brow_raise"] = 0.85 * recoil
        p["mouth_smile"] = 0.0
        p["mouth_open"] = 0.95 * recoil
    elif reaction == "thinking":
        # Right hand rises to chin; eyes scan side to side; brows concentrate
        hold = clamp(math.sin(math.pi * t) * 1.35)
        p["head_tilt"] = 0.18 * hold
        p["head_pitch"] = 0.10 * hold
        p["body_yaw"] = -0.14 * hold
        p["r_sh_ang"] = -0.55 * hold + 0.35 * (1.0 - hold)
        p["r_el_in"] = 0.88 * hold
        p["r_arm_z"] = 0.28 * hold
        p["l_sh_ang"] = 0.55
        p["eye_open"] = 0.78
        p["pupil_x"] = 0.32 * math.sin(4.0 * math.pi * t) * hold
        p["pupil_y"] = 0.15 * hold
        p["brow_raise"] = -0.18 * hold
        p["brow_tilt"] = 0.55 * hold
        p["mouth_smile"] = 0.05
        p["mouth_open"] = 0.04
    elif reaction == "respect":
        bow = math.sin(math.pi * t)
        p["body_pitch"] = 0.28 * bow
        p["head_pitch"] = 0.16 * bow
        p["body_y"] = -0.04 * bow
        # One hand placed warmly over heart emblem, other poised out
        p["r_sh_ang"] = 0.10
        p["r_el_in"] = 0.92 * bow
        p["r_arm_z"] = 0.25 * bow
        p["l_sh_ang"] = 0.50
        p["eye_open"] = 1.0 - 0.65 * (bow ** 2)
        p["brow_raise"] = 0.18 * bow
        p["mouth_smile"] = 0.85
        p["mouth_open"] = 0.08
    elif reaction == "applause":
        clap = 0.5 + 0.5 * math.sin(8.0 * math.pi * t)
        p["body_y"] = 0.03 * quick
        p["l_sh_ang"] = 0.08
        p["r_sh_ang"] = 0.08
        p["l_el_in"] = 0.48 + 0.42 * clap
        p["r_el_in"] = 0.48 + 0.42 * clap
        p["l_arm_z"] = 0.30
        p["r_arm_z"] = 0.30
        p["head_tilt"] = 0.08 * s2
        p["eye_open"] = 0.85
        p["brow_raise"] = 0.28
        p["mouth_smile"] = 0.95
        p["mouth_open"] = 0.22 + 0.15 * clap
    elif reaction == "disappointed":
        slump = math.sin(math.pi * t) ** 0.75
        p["body_y"] = -0.07 * slump
        p["body_pitch"] = 0.14 * slump
        p["head_pitch"] = 0.24 * slump
        p["head_tilt"] = 0.10 * s1 * slump
        p["l_sh_ang"] = 0.72 + 0.18 * slump
        p["r_sh_ang"] = 0.72 + 0.18 * slump
        p["eye_open"] = 1.0 - 0.55 * slump
        p["pupil_y"] = -0.22 * slump
        p["brow_raise"] = -0.28 * slump
        p["brow_tilt"] = -0.60 * slump
        p["mouth_smile"] = 0.0
        p["mouth_frown"] = 0.95 * slump
        p["mouth_open"] = 0.18 * (0.5 - 0.5 * math.cos(2.0 * math.pi * t))

    if character == "queen":
        p["head_tilt"] *= 1.08
    return p


def render_character_frame(character: str, reaction: str, t: float) -> bytes:
    c = Canvas3D(SIZE)
    p = pose_for(character, reaction, t)

    is_king = character == "king"
    by = -0.14 + p["body_y"]
    torso_rot = rot_y(p["body_yaw"]) @ rot_x(p["body_pitch"])

    def xform_torso(pt: tuple[float, float, float], pivot=(0.0, by, 0.0)) -> tuple[float, float, float]:
        v = np.array([pt[0], pt[1], pt[2]], dtype=np.float32)
        out = torso_rot @ v + np.array(pivot, dtype=np.float32)
        return (float(out[0]), float(out[1]), float(out[2]))

    # 1. Legs & Boots
    leg_len = 0.26 - p["leg_bend"]
    for sx in (-1.0, 1.0):
        hip = (sx * 0.11, by - 0.22, 0.0)
        foot = (sx * 0.12, by - 0.22 - leg_len, 0.04)
        c.draw_capsule(hip, foot, 0.068, COL_CHARCOAL, shininess=14.0)
        c.draw_ellipsoid(
            (sx * 0.125, foot[1] - 0.02, 0.08),
            (0.075, 0.048, 0.11),
            COL_GOLD if is_king else COL_CRIMSON,
            shininess=36.0,
            spec_strength=0.38,
        )

    # 2. 3D Torso & Tunic / Gown
    shoulder_w = 0.26 if is_king else 0.22
    c.draw_ellipsoid(
        xform_torso((0.0, 0.0, 0.0)),
        (shoulder_w, 0.28, 0.19),
        COL_CRIMSON,
        rot=torso_rot,
        shininess=18.0,
        spec_strength=0.18,
    )
    if not is_king:
        # Queen sculpted skirt flare
        c.draw_ellipsoid(
            xform_torso((0.0, -0.19, 0.0)),
            (0.28, 0.16, 0.21),
            COL_DARK_CRIMSON,
            rot=torso_rot,
        )
    # Ivory & gold royal chest bib + card suit emblem
    c.draw_ellipsoid(
        xform_torso((0.0, 0.04, 0.12)),
        (0.145, 0.175, 0.11),
        COL_IVORY,
        rot=torso_rot,
        shininess=24.0,
    )
    # Gold collar belt
    c.draw_ellipsoid(
        xform_torso((0.0, -0.11, 0.02)),
        (shoulder_w * 0.96, 0.048, 0.195),
        COL_GOLD,
        rot=torso_rot,
        shininess=48.0,
        spec_strength=0.45,
    )
    # Card emblem on chest (Gold Diamond for King, Crimson Heart for Queen)
    if is_king:
        c.draw_ellipsoid(
            xform_torso((0.0, 0.04, 0.225)),
            (0.052, 0.068, 0.025),
            COL_GOLD,
            rot=torso_rot @ rot_z(math.pi / 4.0),
            shininess=55.0,
            spec_strength=0.5,
        )
    else:
        for sx in (-1.0, 1.0):
            c.draw_ellipsoid(
                xform_torso((sx * 0.026, 0.065, 0.225)),
                (0.032, 0.032, 0.022),
                COL_CRIMSON,
                rot=torso_rot,
            )
        c.draw_ellipsoid(
            xform_torso((0.0, 0.035, 0.225)),
            (0.036, 0.044, 0.022),
            COL_CRIMSON,
            rot=torso_rot,
        )

    # 3. Articulated 3D Arms & Hands
    for side, sx in (("l", -1.0), ("r", 1.0)):
        sh_ang = p[f"{side}_sh_ang"]
        el_in = p[f"{side}_el_in"]
        arm_z = p[f"{side}_arm_z"]

        sh = np.array([sx * (shoulder_w - 0.025), 0.14, 0.02], dtype=np.float32)
        upper_vec = np.array(
            [
                sx * 0.15 * math.cos(sh_ang),
                -0.15 * math.sin(sh_ang),
                arm_z * 0.65,
            ],
            dtype=np.float32,
        )
        el = sh + upper_vec
        hand_vec = np.array(
            [
                sx * (0.14 * (1.0 - el_in * 1.45)),
                -0.14 * math.sin(sh_ang) * 0.8 + (0.14 if el_in > 0.45 else 0.02),
                arm_z + 0.11 * el_in,
            ],
            dtype=np.float32,
        )
        # Override hand target precisely for chin-thinking & heart-respect & applause clap
        if reaction == "thinking" and side == "r":
            hold = clamp(math.sin(math.pi * t) * 1.35)
            el_target = np.array([0.30, 0.11, 0.14], dtype=np.float32)
            hand_target = np.array([0.08, 0.28, 0.25], dtype=np.float32)
            el = el * (1.0 - hold) + el_target * hold
            hand = (el + hand_vec) * (1.0 - hold) + hand_target * hold
        elif reaction == "respect" and side == "r":
            bow = math.sin(math.pi * t)
            el_target = np.array([0.26, 0.02, 0.16], dtype=np.float32)
            hand_target = np.array([0.04, 0.06, 0.26], dtype=np.float32)
            el = el * (1.0 - bow) + el_target * bow
            hand = (el + hand_vec) * (1.0 - bow) + hand_target * bow
        elif reaction == "applause":
            clap = 0.5 + 0.5 * math.sin(8.0 * math.pi * t)
            el = np.array([sx * (0.26 - 0.03 * clap), 0.04, 0.18], dtype=np.float32)
            hand = np.array([sx * (0.17 - 0.115 * clap), 0.14, 0.30], dtype=np.float32)
        else:
            hand = el + hand_vec

        sh_w = xform_torso(tuple(sh.tolist()))
        el_w = xform_torso(tuple(el.tolist()))
        hd_w = xform_torso(tuple(hand.tolist()))
        c.draw_ellipsoid(sh_w, (0.064, 0.064, 0.064), COL_CRIMSON)
        c.draw_capsule(sh_w, el_w, 0.056, COL_CRIMSON)
        c.draw_capsule(el_w, hd_w, 0.050, COL_GOLD if is_king else COL_IVORY, shininess=32.0)
        c.draw_ellipsoid(hd_w, (0.060, 0.056, 0.056), COL_SKIN, shininess=16.0)

    # 4. Head, Face, Eyes, Eyelids, Eyebrows, Mouth, & Royal Crown
    head_pivot = np.array(xform_torso((0.0, 0.36, 0.02)), dtype=np.float32)
    head_rot = torso_rot @ rot_z(p["head_tilt"]) @ rot_x(p["head_pitch"]) @ rot_y(p["head_yaw"])

    def xform_head(pt: tuple[float, float, float]) -> tuple[float, float, float]:
        v = np.array([pt[0], pt[1], pt[2]], dtype=np.float32)
        out = head_rot @ v + head_pivot
        return (float(out[0]), float(out[1]), float(out[2]))

    # Neck
    c.draw_capsule(xform_torso((0.0, 0.21, 0.0)), tuple(head_pivot.tolist()), 0.075, COL_SKIN)

    # Queen flowing royal hair framing back & sides of head
    if not is_king:
        c.draw_ellipsoid(
            xform_head((0.0, 0.01, -0.055)),
            (0.275, 0.275, 0.22),
            COL_HAIR_QUEEN,
            rot=head_rot,
            shininess=26.0,
        )
        for sx in (-1.0, 1.0):
            c.draw_ellipsoid(
                xform_head((sx * 0.22, -0.08, -0.02)),
                (0.085, 0.16, 0.10),
                COL_HAIR_QUEEN,
                rot=head_rot @ rot_z(sx * -0.15),
            )

    # 3D Head sphere
    c.draw_ellipsoid(
        tuple(head_pivot.tolist()),
        (0.245, 0.240, 0.235),
        COL_SKIN,
        rot=head_rot,
        shininess=15.0,
        spec_strength=0.14,
    )

    # King royal beard trim & gold collar framing
    if is_king:
        c.draw_ellipsoid(
            xform_head((0.0, -0.125, 0.145)),
            (0.155, 0.095, 0.085),
            COL_CHARCOAL,
            rot=head_rot,
            shininess=14.0,
        )
        for sx in (-1.0, 1.0):
            c.draw_ellipsoid(
                xform_head((sx * 0.065, -0.065, 0.21)),
                (0.065, 0.024, 0.028),
                COL_CHARCOAL,
                rot=head_rot @ rot_z(sx * -0.22),
            )

    # Royal Crown (King: 5 tall spikes; Queen: flared diamond tiara)
    c.draw_ellipsoid(
        xform_head((0.0, 0.195, 0.0)),
        (0.215, 0.060, 0.205),
        COL_GOLD,
        rot=head_rot,
        shininess=56.0,
        spec_strength=0.52,
    )
    c.draw_ellipsoid(
        xform_head((0.0, 0.225, 0.0)),
        (0.17, 0.065, 0.16),
        COL_CRIMSON,
        rot=head_rot,
    )
    if is_king:
        for ang, h in ((-0.75, 0.13), (-0.36, 0.15), (0.0, 0.18), (0.36, 0.15), (0.75, 0.13)):
            px = 0.16 * math.sin(ang)
            pz = 0.16 * math.cos(ang)
            c.draw_capsule(
                xform_head((px, 0.20, pz)),
                xform_head((px * 1.12, 0.20 + h, pz * 1.12)),
                0.032,
                COL_GOLD,
                shininess=56.0,
                spec_strength=0.5,
            )
            c.draw_ellipsoid(
                xform_head((px * 1.12, 0.21 + h, pz * 1.12)),
                (0.034, 0.034, 0.034),
                COL_CRIMSON if ang == 0.0 else COL_IVORY,
                rot=head_rot,
                shininess=60.0,
            )
    else:
        for ang, h in ((-0.60, 0.10), (-0.28, 0.14), (0.0, 0.19), (0.28, 0.14), (0.60, 0.10)):
            px = 0.155 * math.sin(ang)
            pz = 0.155 * math.cos(ang)
            c.draw_capsule(
                xform_head((px, 0.20, pz)),
                xform_head((px * 1.18, 0.20 + h, pz * 1.18)),
                0.025,
                COL_GOLD,
                shininess=60.0,
            )
            c.draw_ellipsoid(
                xform_head((px * 1.18, 0.21 + h, pz * 1.18)),
                (0.032, 0.032, 0.032),
                COL_EYE_WHITE if abs(ang) > 0.01 else COL_CRIMSON,
                rot=head_rot,
                shininess=64.0,
            )

    # Eyes, Pupils, Upper/Lower Eyelids & Eyebrows
    eye_h = 0.052 * clamp(p["eye_open"], 0.18, 1.45)
    for sx in (-1.0, 1.0):
        ex = sx * 0.088
        ey = 0.032
        ez = 0.210
        c.draw_ellipsoid(
            xform_head((ex, ey, ez)),
            (0.048, max(0.015, eye_h), 0.032),
            COL_EYE_WHITE,
            rot=head_rot,
            shininess=48.0,
        )
        # Moving pupil
        c.draw_ellipsoid(
            xform_head((ex + 0.018 * p["pupil_x"], ey + 0.014 * p["pupil_y"], ez + 0.023)),
            (0.026, min(0.028, max(0.012, eye_h * 0.72)), 0.020),
            COL_PUPIL,
            rot=head_rot,
            shininess=72.0,
            spec_strength=0.6,
        )
        # Eyelid shade on blink / low-open reactions
        if p["eye_open"] < 0.92:
            lid_drop = (1.0 - p["eye_open"]) * 0.038
            c.draw_ellipsoid(
                xform_head((ex, ey + 0.035 - lid_drop, ez + 0.018)),
                (0.052, 0.028, 0.032),
                COL_SKIN,
                rot=head_rot,
            )
        # Articulated Eyebrow
        brow_y = 0.105 + 0.042 * p["brow_raise"]
        brow_ang = sx * (-0.28 * p["brow_tilt"] + (0.14 if p["brow_raise"] > 0.2 else 0.0))
        c.draw_ellipsoid(
            xform_head((ex, brow_y, ez + 0.018)),
            (0.054, 0.017, 0.020),
            COL_CHARCOAL,
            rot=head_rot @ rot_z(brow_ang),
            shininess=18.0,
        )

    # Expressive 3D Mouth Morph
    mouth_y = -0.085 if is_king else -0.092
    mouth_z = 0.222
    m_open = clamp(p["mouth_open"], 0.0, 1.0)
    m_smile = clamp(p["mouth_smile"], 0.0, 1.0)
    m_frown = clamp(p["mouth_frown"], 0.0, 1.0)

    if m_open > 0.35 and m_smile < 0.35:
        # Wide O-mouth for Surprise
        c.draw_ellipsoid(
            xform_head((0.0, mouth_y, mouth_z)),
            (0.045, 0.055 * m_open + 0.018, 0.028),
            COL_MOUTH_IN,
            rot=head_rot,
        )
    elif m_frown > 0.25:
        # Downturned arc for Disappointed
        for seg, sx in enumerate((-0.042, 0.0, 0.042)):
            yy = mouth_y - (0.016 * m_frown if seg != 1 else 0.0)
            c.draw_ellipsoid(
                xform_head((sx, yy, mouth_z)),
                (0.028, 0.015 + 0.010 * m_open, 0.022),
                COL_MOUTH_IN,
                rot=head_rot @ rot_z(-sx * 3.0 * m_frown),
            )
    else:
        # Smiling / open grin curve
        for seg, sx in enumerate((-0.044, 0.0, 0.044)):
            yy = mouth_y + (0.018 * m_smile if seg != 1 else 0.0)
            c.draw_ellipsoid(
                xform_head((sx, yy, mouth_z)),
                (0.032, 0.016 + 0.024 * m_open, 0.022),
                COL_EYE_WHITE if (m_smile > 0.55 and m_open > 0.2) else COL_MOUTH_IN,
                rot=head_rot @ rot_z(sx * 2.5 * m_smile),
            )

    return c.to_rgba_bytes()


def verify_webp_animated(path: Path) -> tuple[bool, int]:
    data = path.read_bytes()
    has_anim = b"ANIM" in data
    anmf_count = data.count(b"ANMF")
    return has_anim, anmf_count


def main() -> int:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        print("ERROR: ffmpeg not found on PATH", file=sys.stderr)
        return 1

    reactions = [
        "celebration",
        "surprise",
        "thinking",
        "respect",
        "applause",
        "disappointed",
    ]
    characters = ["king", "queen"]

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        for char in characters:
            out_dir = OUT_ROOT / char
            out_dir.mkdir(parents=True, exist_ok=True)
            for rx in reactions:
                raw_path = tmp_dir / f"{char}_{rx}.raw"
                with open(raw_path, "wb") as f:
                    for fi in range(FRAMES):
                        t = fi / FRAMES
                        f.write(render_character_frame(char, rx, t))

                webp_path = out_dir / f"{rx}.webp"
                cmd = [
                    ffmpeg,
                    "-y",
                    "-f", "rawvideo",
                    "-pixel_format", "rgba",
                    "-video_size", f"{SIZE}x{SIZE}",
                    "-framerate", str(FPS),
                    "-i", str(raw_path),
                    "-c:v", "libwebp_anim",
                    "-lossless", "0",
                    "-q:v", "85",
                    "-loop", "0",
                    "-pix_fmt", "yuva420p",
                    str(webp_path),
                ]
                res = subprocess.run(cmd, capture_output=True, text=True)
                if res.returncode != 0:
                    print(f"ffmpeg failed for {char}/{rx}: {res.stderr}", file=sys.stderr)
                    return res.returncode

                has_anim, frames = verify_webp_animated(webp_path)
                size_kb = webp_path.stat().st_size / 1024.0
                print(
                    f"Generated {webp_path.relative_to(OUT_ROOT.parent.parent.parent)}: "
                    f"{size_kb:.1f} KB, ANIM={has_anim}, ANMF={frames}"
                )
                if not has_anim or frames < FRAMES:
                    print(f"ERROR: {webp_path} not properly animated", file=sys.stderr)
                    return 2

                # Save a 4-frame contact sheet preview into scratch if requested
                if SCRATCH_DIR is not None:
                    SCRATCH_DIR.mkdir(parents=True, exist_ok=True)
                    sheet = SCRATCH_DIR / f"preview_{char}_{rx}.png"
                    subprocess.run(
                        [
                            ffmpeg, "-y", "-i", str(webp_path),
                            "-vf", "select='not(mod(n\\,6))',scale=128:128,tile=4x1",
                            "-frames:v", "1", str(sheet),
                        ],
                        capture_output=True,
                    )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
