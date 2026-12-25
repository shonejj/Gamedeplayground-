"""How ice and water cut a mountain: valleys branch like trees and leave sharp ridges between them.

Every point drains to its lowest neighbour. The more ground drains through a point, the deeper the water cuts there.
This is the stream power law of geology, solved the way Braun and Willett (2013) do it: from the valley upwards, so
large steps in time stay calm.
"""
import numpy as np

AROUND = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]


def downhill(h, cell):
    """For each point the lowest-lying way out: the index of that neighbour (or itself in a hole) and how far it is."""
    rows, cols = h.shape
    own = np.arange(h.size).reshape(h.shape)
    best = np.zeros_like(h)
    to, away = own.copy(), np.full(h.shape, cell, float)
    for dz, dx in AROUND:
        far = cell * np.hypot(dz, dx)
        here = np.s_[max(0, -dz) : rows - max(0, dz), max(0, -dx) : cols - max(0, dx)]
        there = np.s_[max(0, dz) : rows + min(0, dz), max(0, dx) : cols + min(0, dx)]
        fall = (h[here] - h[there]) / far
        steeper = fall > best[here]
        best[here] = np.where(steeper, fall, best[here])
        to[here] = np.where(steeper, own[there], to[here])
        away[here] = np.where(steeper, far, away[here])
    # Water leaves the picture at its border.
    for edge in (np.s_[0], np.s_[-1], np.s_[:, 0], np.s_[:, -1]):
        to[edge] = own[edge]
    return to.ravel(), away.ravel()


def layers(to):
    """Points in groups that can be worked on at once: the outlets first, then all that drain into them, and so on."""
    steps, jump = (to != np.arange(to.size)).astype(np.int32), to.copy()
    while True:
        more = steps[jump]
        if not more.any():
            break
        steps += more
        jump = jump[jump]
    order = np.argsort(steps, kind="stable")
    return np.split(order, np.cumsum(np.bincount(steps))[:-1])


def carve(h, cell, strength, rounds=20, uplift=0.0, power=0.45, limit=None):
    """strength: how deep water cuts in one round (0.05 little, 0.5 a lot). uplift: metres the ground rises in each round.
    limit: the steepest slope that holds (rise per metre); what is steeper falls down."""
    h = h.astype(float).copy()
    for _ in range(rounds):
        to, away = downhill(h, cell)
        groups = layers(to)
        area = np.ones(h.size)
        for group in groups[:0:-1]:
            np.add.at(area, to[group], area[group])
        cut = np.ravel(strength) * area**power * (cell / away) * 0.02
        flat = (h + uplift).ravel()
        for group in groups[1:]:
            low = flat[to[group]]
            f = cut[group]
            flat[group] = np.maximum(np.minimum(flat[group], (flat[group] + f * low) / (1 + f)), low)
        h = flat.reshape(h.shape)
        if limit is not None:
            h = settle(h, cell, limit, 3)
    return h


def settle(h, cell, limit, rounds=10):
    """Rock and snow steeper than the limit slide down to the next point."""
    h = h.copy()
    for _ in range(rounds):
        change = np.zeros_like(h)
        for axis in (0, 1):
            step = np.diff(h, axis=axis)
            room = limit if np.isscalar(limit) else (limit[1:] if axis == 0 else limit[:, 1:])
            over = (np.maximum(np.abs(step) - room * cell, 0) * np.sign(step)) * 0.24
            lower, upper = (np.s_[:-1], np.s_[1:]) if axis == 0 else (np.s_[:, :-1], np.s_[:, 1:])
            change[lower] += over
            change[upper] -= over
        h += change
    return h
