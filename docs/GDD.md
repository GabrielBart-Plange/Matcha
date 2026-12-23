# Matcha - Game Design Document

## Project Setup

- **Engine:** Godot 4.7.2 Standard (GDScript)
- **Project Root:** `Matcha/` (no nested project folder)
- **Status:** Fresh, independent project (separate from Audrey's Magical Adventures)

## Pitch

An endless, relaxing Match-3 puzzle game with zero timers, lives, or energy limits, where points earned from matches and cascades serve as both your score and your sole currency for tactical power-ups.

## 30-Second Core Loop

1. **Action:** Swap two adjacent tiles (click-click or drag) on the `8x8` board.
2. **Feedback:** Matched runs of 3+ pop smoothly, remaining tiles fall, and new tiles drop in.
3. **Reward:** Earn **points** scaled by match size, run bonuses, and cascade step (`x1`, `x2`, `x3`, ...).
4. **Repeat:** Automatic cascades resolve continuously; spend points on consumable power-ups whenever useful.
5. **Deadlock handling:** When no valid swaps remain, the board attempts to shuffle into a playable state. If no playable configuration can be generated after retries, the session ends cleanly with instant restart.

## Economy Rule (POINTS Only)

- There are **no coins, gems, secondary currencies, timers, lives, energy, or real-money purchases**.
- **Session Score:** Cumulative total earned in the current session. Purchasing a power-up **never** reduces it.
- **Spendable Points:** Earned alongside score and reduced when activating a power-up.
- **Personal Best Score:** Persisted locally (`user://matcha_save.cfg`) and preserved across restarts and spending.

## Scoring Formula

- Base: **20 points** per distinct cleared tile (L/T/cross intersections count each tile once)
- Run-length bonus: **+60** for a 4-tile run, **+200** for a 5+ tile run
- Cascade multiplier: multiplied by the cascade step (`x1`, `x2`, `x3`, ...)
- Power-up blast clears: **10 points** per cleared tile (strictly below cost to prevent farming loops), with resulting gravity cascades scoring normally.

## Consumable Power-Ups

| Power-Up | Cost | Effect |
| --- | --- | --- |
| Hammer | 100 pts | Remove one selected tile |
| Shuffle | 150 pts | Rearrange the board into a playable state |
| Row Sweeper | 350 pts | Clear one selected row |
| Column Sweeper | 350 pts | Clear one selected column |
| Bomb | 450 pts | Clear a `3x3` area around the selected tile |
| Rainbow Star | 700 pts | Clear all tiles matching the selected tile's colour |

## Controls

- **Click tile A, then adjacent tile B:** Swap.
- **Click-and-drag a tile:** Swap in the dragged cardinal direction.
- **Click a power-up button:** Arm it (or click again / press `Esc` to cancel without spending points).
- **Restart button:** Starts a fresh session while keeping Personal Best Score.
