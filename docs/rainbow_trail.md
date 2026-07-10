# Rainbow Trail

`rainbow_trail.gd` is a `Node2D` script that draws an animated rainbow polyline following the mouse. The trail includes a soft outer glow and fades out smoothly when the cursor stops moving. The node is transparent and does not fill the viewport.

## Quick Start

1. Add a `Node2D` to your scene.
2. Attach `res://scripts/rainbow_trail.gd` as its script.
3. Place the node in the scene tree so mouse coordinates align with your layout.

The project’s main scene (`res://scenes/main.tscn`) places a `RainbowTrail` node under a full-rect `Control`. If you want a solid backdrop, add it on a separate node behind the trail (e.g. a `ColorRect` on the parent).

## State Machine

The trail alternates between two states:

| State | Behavior |
|---|---|
| `TRAILING` | Mouse is moving (or recently moved). New points are appended to `_positions`; oldest points are trimmed once `max_points` is exceeded. |
| `FADING` | Entered after `stop_delay` seconds of idle. Active geometry is snapshotted into `_fade_layers` and cleared. Each snapshot fades head-to-tail until `fading_lifetime` elapses. Resumed movement switches to `TRAILING` and draws a new opaque trail while snapshots keep fading. |

```mermaid
stateDiagram-v2
    direction LR
    Trailing --> Fading: mouse_idle_for_stop_delay
    Fading --> Trailing: mouse_moves_again
    Fading --> Trailing: all_fade_layers_expired
```

Movement is detected by comparing the current mouse position to the previous frame’s position. A movement counts only if the distance exceeds `movement_threshold` (squared distance is used for efficiency).

### Expected Behavior

1. Move — opaque trail grows (`TRAILING`).
2. Stop — after `stop_delay`, active trail snapshots into `_fade_layers` and fade begins (`FADING`).
3. Resume moving mid-fade — frozen snapshot keeps fading in place; a new opaque trail draws at the cursor (`TRAILING`).
4. After `fading_lifetime` — each snapshot is removed; when all layers expire while still idle, state returns to `TRAILING`.

## Per-Frame Flow

Each frame in `_process`:

1. Read the mouse position and current time.
2. Update `_last_move_time` if the mouse moved beyond `movement_threshold`.
3. Transition `TRAILING → FADING` when idle for `stop_delay` and at least two active points exist: snapshot `_positions` into `_fade_layers`, clear the active buffer. Transition `FADING → TRAILING` when the mouse moves again, or when all fade layers expire (reset `_last_move_time` to avoid immediate re-fade flicker).
4. In `TRAILING` only, append a new trail point if the mouse moved at least `min_point_distance` from the last stored point.
5. In `TRAILING`, drop the oldest points when count exceeds `max_points`. Each frame, remove expired fade layers (`now - start_time >= fading_lifetime`). Stopping again while layers are still fading can push additional snapshots.
6. Call `queue_redraw()`.

Each redraw in `_draw`:

1. For each fade layer with at least two points, build fade colors via `_build_fade_colors()` and draw glow + core polylines.
2. If the active trail has at least two points, build full-opacity colors via `_build_colors()` and draw glow + core polylines on top.

## Color Model

Each vertex color is computed in HSV space:

- **Hue** — `fmod(now * hue_speed + t * 0.8, 1.0)`, where `t` is the normalized index along the trail (0 at the tail, 1 at the head). The `0.8` factor spreads hue variation along the polyline.
- **Saturation / Value** — Fixed at 1.0 for vivid colors.
- **Alpha** — 1.0 for the active trail in `TRAILING`. Fade layers use per-layer alpha over the full `fading_lifetime`, computed from each layer’s frozen `point_count`:

  ```
  step = fading_lifetime / fade_point_count
  point_fade_age = fade_age - index * step
  alpha = clamp(1.0 - point_fade_age / step, 0, 1)
  ```

  The head (highest index) fades first; the tail lingers longest, producing a dissipating effect.

The glow layer reuses the same RGB values but multiplies alpha by 0.4.

## Exported Properties

| Property | Script Default | `main.tscn` Override | Purpose |
|---|---|---|---|
| `max_points` | 64 | 256 | Maximum trail points kept while trailing |
| `stop_delay` | 0.3 s | — | Idle time before fade begins |
| `fading_lifetime` | 0.5 s | 1.0 s | Total fade duration; trail clears when elapsed |
| `movement_threshold` | 1.0 px | — | Minimum movement to reset the idle timer |
| `min_point_distance` | 3.0 px | 1.0 px | Minimum spacing between stored vertices |
| `line_width` | 8.0 px | — | Core stroke width |
| `glow_width` | 18.0 px | — | Outer glow stroke width |
| `hue_speed` | 0.5 | — | Rainbow hue animation speed (cycles per second) |

All properties are editable in the Godot Inspector via `@export`.

## Private State

| Variable | Purpose |
|---|---|
| `_positions` | Active `PackedVector2Array` of mouse positions while `TRAILING` |
| `_fade_layers` | Array of fading snapshots: `{ positions, start_time, point_count }` per layer |
| `_birth_times` | Timestamp recorded when each active point was added (kept in sync with `_positions`) |
| `_last_mouse` | Previous frame’s mouse position for movement detection |
| `_last_move_time` | Timestamp of the last detected movement; used to enter `FADING`, reset when all layers expire |
| `_state` | Current `TrailState` (`TRAILING` or `FADING`) |

## Customization Tips

- **Smoother curves** — Lower `min_point_distance` (as in `main.tscn` at 1.0) to store more vertices along tight turns.
- **Longer trails** — Increase `max_points`; the main scene uses 256 for a more persistent path.
- **Snappier fade** — Reduce `stop_delay` and `fading_lifetime` for a trail that disappears quickly after the mouse stops.
- **Lingering fade** — Raise `fading_lifetime` (the main scene uses 1.0 s) so the dissipating effect lasts longer.
- **Thicker glow** — Increase `glow_width` relative to `line_width`; the defaults use an 18 / 8 ratio.
- **Faster rainbow shift** — Raise `hue_speed` to cycle hues more quickly over time.
