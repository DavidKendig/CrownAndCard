# SPDX-License-Identifier: AGPL-3.0-or-later
"""Painting on a mesh through its UV map with NumPy: every covered texel knows its spot on the surface, in millimeters."""
import bpy
import numpy as np


def ramp(x, a, b):
    """0 at a, 1 at b, eased."""
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def normals(points, quads):
    c = points[quads]
    n = np.cross(c[:, 2] - c[:, 0], c[:, 3] - c[:, 1])
    out = np.zeros_like(points)
    for k in range(4):
        for i in range(3):
            out[:, i] += np.bincount(quads[:, k], n[:, i], len(points))
    return unit(out)


class Canvas:
    """The texels of a square map that quads cover, plus a margin, each with its quad and place inside it."""

    def __init__(self, points, quads, uv, size):
        self.quads, self.size = quads, size
        self.points, self.normals = points.astype(np.float32), normals(points, quads).astype(np.float32)
        self.centers = self.points[quads].mean(1)
        uv = uv * size
        owner = np.full(size * size, -1, np.int32)
        across, up = np.empty(size * size, np.float32), np.empty(size * size, np.float32)
        # Quads on the rim of the unwrap also paint a margin, and the true texels then go over it.
        for some, margin in ((self._rim(uv), 5.), (np.arange(len(quads)), 0.)):
            c = uv[some]
            span = np.maximum(*(np.maximum(np.linalg.norm(c[:, i] - c[:, i - 1], axis=1), np.linalg.norm(c[:, i - 2] - c[:, i - 3], axis=1)) for i in (1, 2)))
            steps = (np.ceil(span * 1.3 / 4) * 4 + 1).astype(int)
            for m in np.unique(steps):
                here = some[steps == m]
                extra = min(margin / m, 1.)
                n = int(m * (1 + 2 * extra))
                t = (np.arange(n) + .5) / n * (1 + 2 * extra) - extra
                a, b = (g.ravel()[None].astype(np.float32) for g in np.meshgrid(t, t))
                c = uv[here].astype(np.float32)[:, :, None]
                p = c[:, 0] * (1 - a[..., None]) * (1 - b[..., None]) + c[:, 1] * a[..., None] * (1 - b[..., None]) + c[:, 2] * a[..., None] * b[..., None] + c[:, 3] * (1 - a[..., None]) * b[..., None]
                da = (c[:, 1] - c[:, 0]) * (1 - b[..., None]) + (c[:, 2] - c[:, 3]) * b[..., None]
                db = (c[:, 3] - c[:, 0]) * (1 - a[..., None]) + (c[:, 2] - c[:, 1]) * a[..., None]
                cell = np.floor(p)
                off = cell + .5 - p
                det = da[..., 0] * db[..., 1] - da[..., 1] * db[..., 0]
                det = np.where(np.abs(det) < 1e-6, 1e-6, det)
                fix_a = (off[..., 0] * db[..., 1] - off[..., 1] * db[..., 0]) / det
                fix_b = (da[..., 0] * off[..., 1] - da[..., 1] * off[..., 0]) / det
                cell = np.clip(cell, 0, size - 1).astype(np.int64)
                k = (cell[..., 1] * size + cell[..., 0]).ravel()
                owner[k] = np.repeat(here, a.shape[1])
                across[k], up[k] = (a + np.clip(fix_a, -1, 1)).ravel(), (b + np.clip(fix_b, -1, 1)).ravel()
        # Texels are kept in the order of their quads, which makes picking them fast.
        self.texels = np.flatnonzero(owner >= 0)
        self.texels = self.texels[np.argsort(owner[self.texels], kind="stable")]
        self.count = np.bincount(owner[self.texels], minlength=len(quads))
        self.owner, self.across, self.up = owner[self.texels], across[self.texels], up[self.texels]

    @staticmethod
    def _rim(uv):
        a, b = uv, np.roll(uv, -1, axis=1)
        flip = (a[..., 0] > b[..., 0]) | ((a[..., 0] == b[..., 0]) & (a[..., 1] > b[..., 1]))
        e = np.where(flip[..., None], np.concatenate((b, a), -1)[..., [0, 1, 2, 3]], np.concatenate((a, b), -1))
        _, back, count = np.unique(np.round(e.reshape(-1, 4) * 8).astype(np.int64), axis=0, return_inverse=True, return_counts=True)
        return np.flatnonzero((count[back.ravel()].reshape(-1, 4) == 1).any(1))

    def pick(self, chosen):
        """The texels of the chosen quads (a mask)."""
        return np.flatnonzero(np.repeat(chosen, self.count))

    def read(self, values, texels):
        """A value per vertex, blended to the texels."""
        q, a, b = self.quads[self.owner[texels]], self.across[texels], self.up[texels]
        v = values.astype(np.float32)
        if v.ndim > 1:
            a, b = a[:, None], b[:, None]
        return (v[q[:, 0]] * (1 - a) + v[q[:, 1]] * a) * (1 - b) + (v[q[:, 3]] * (1 - a) + v[q[:, 2]] * a) * b

    def along(self, line, reach):
        """Texels near a line on the surface: their numbers, the signed distance to it and the length along it."""
        line = line.astype(np.float32)
        near = np.full(len(self.quads), 1e9, np.float32)
        which = np.zeros(len(self.quads), np.int64)
        low, high = line.min(0) - reach - 2, line.max(0) + reach + 2
        some = np.flatnonzero(((self.centers > low) & (self.centers < high)).all(1))
        for k in range(0, len(some), 4000):
            d = np.linalg.norm(self.centers[some[k:k + 4000], None] - line[None], axis=2)
            which[some[k:k + 4000]], near[some[k:k + 4000]] = d.argmin(1), d.min(1)
        ends = np.linalg.norm(np.diff(line, axis=0), axis=1)
        run = np.concatenate(([0], np.cumsum(ends))).astype(np.float32)
        texels = self.pick(near < reach + 1.2)
        p, n = self.read(self.points, texels), self.read(self.normals, texels)
        best, side, length = np.full(len(texels), 1e9, np.float32), np.ones(len(texels), np.float32), np.zeros(len(texels), np.float32)
        middle = which[self.owner[texels]]
        for step in range(-3, 3):
            i = np.clip(middle + step, 0, len(line) - 2)
            a, d = line[i], line[i + 1] - line[i]
            t = np.clip(((p - a) * d).sum(1) / np.maximum((d * d).sum(1), 1e-9), 0, 1)
            off = p - a - d * t[:, None]
            far = np.sqrt((off * off).sum(1))
            closer = far < best
            best = np.where(closer, far, best)
            length = np.where(closer, run[i] + ends[i] * t, length)
            side = np.where(closer, np.sign((np.cross(d, n) * off).sum(1)), side)
        keep = best < reach
        return texels[keep], (best * side)[keep], length[keep], run[-1]

    def image(self, name, channels, plain=(0, 0, 0, 1), shrink=1, precise=False):
        """Writes up to four texel arrays as an image packed into the file. Plain fills the texels outside the unwrap."""
        n = self.size
        out = np.empty((n // shrink, n // shrink, 4), np.float32)
        out[:] = plain
        for i, c in enumerate(channels):
            full = np.full(n * n, plain[i], np.float32)
            full[self.texels] = c
            full = full.reshape(n, n)
            if shrink > 1:
                full = full.reshape(n // shrink, shrink, n // shrink, shrink).mean((1, 3))
            out[..., i] = full
        im = bpy.data.images.new(name, n // shrink, n // shrink, alpha=True, float_buffer=precise)
        im.alpha_mode = "CHANNEL_PACKED"
        im.colorspace_settings.name = "Non-Color"
        im.pixels.foreach_set(out.ravel())
        im.pack()
        return im
