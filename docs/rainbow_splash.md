# Rainbow Splash

`rainbow_splash.gd` is a `Node2D` script that spawns expanding rainbow shockwave rings at the cursor on keyboard or mouse input. Each splash draws wavy concentric rings with a soft outer glow and a brief bright core flash at spawn. Splashes are pooled and age out over `lifetime`. The node is transparent and does not fill the viewport.

## Quick Start

1. Add a `Node2D` to your scene.
2. Attach `res://scripts/rainbow_splash.gd` as its script.
3. Place the node in the scene tree so mouse coordinates align with your layout.

The project's main scene (`res://scenes/main.tscn`) places a `RainbowSplash` node under a full-rect `Control`, alongside `RainbowTrail`. If you want a solid backdrop, add it on a separate node behind the splash (e.g. a `ColorRect` on the parent).

## Lifecycle / Pool Model

Unlike the trail's state machine, splash uses a simple instance pool. Each input spawns a new splash entry; expired entries are removed each frame.

```mermaid
flowchart LR
    inputEvent["Key or mouse press"] --> spawnSplash["_spawn_splash"]
    spawnSplash --> poolCheck{"_active.size >= pool_size?"}
    poolCheck -->|yes| evictOldest["remove_at(0)"]
    poolCheck -->|no| appendNew
    evictOldest --> appendNew["append position, age, hue_offset"]
    appendNew --> processLoop["_process: age += delta"]
    processLoop --> expired{"age >= lifetime?"}
    expired -->|yes| removeInstance["remove_at(i)"]
    expired -->|no| redraw["_draw rings + core"]
```

### Expected Behavior

1. **Key press** (non-echo) or **mouse button press** spawns a splash at the current cursor position.
2. **Rings expand** from the center over `lifetime`, reaching `max_radius` at the end.
3. **Alpha fades** during the last 40% of life (`progress > 0.6`).
4. **Bright core flash** appears during the first 25% of life, shrinking as the splash ages.
5. **Pool capped** at `pool_size`; the oldest splash is evicted when a new one is spawned at capacity.

## Per-Frame Flow

Each input in `_input`:

1. Detect a key press (ignoring echo repeats) or mouse button press.
2. Call `_spawn_splash()` at `get_viewport().get_mouse_position()`.

Each frame in `_process`:

1. Advance `age` on every active splash by `delta`.
2. Remove splashes whose `age >= lifetime`.
3. Call `queue_redraw()` when any splashes remain.

Each redraw in `_draw`:

1. For each active splash, draw `ring_count` concentric rings: glow polyline (2.2× `ring_thickness`) then core polyline.
2. If `progress < 0.25`, draw a shrinking bright core circle at the splash center.

## Geometry Model

Each ring is a closed polyline built by `_build_ring_points()`:

- **Segments** — `SEGMENTS` (64) vertices per ring, plus one duplicate point to close the loop.
- **Base radius** — `progress * max_radius + ring_t * ring_thickness * 2.0`, where `ring_t` is the normalized ring index (0 for innermost, 1 for outermost).
- **Wave displacement** — `sin(angle * wave_count + progress * TAU) * wave_amplitude * (1.0 - progress)`. Waviness dampens as the splash expands.
- **Vertex position** — `center + Vector2(cos(angle), sin(angle)) * radius`.

## Color Model

Each vertex color is computed in HSV space by `_build_ring_colors()`:

- **Hue** — `fmod(hue_offset + angle / TAU + ring_t * 0.3 + progress * hue_speed, 1.0)`. Each splash gets a random `hue_offset`; hue also varies around the ring and shifts over the splash lifetime.
- **Saturation / Value** — Fixed at 1.0 for vivid colors.
- **Per-ring alpha** — `ring_fade = fade * (1.0 - ring_t * 0.3)`, then multiplied by 0.85. Outer rings are slightly dimmer.
- **Global fade** — `fade = clamp(1.0 - (progress - 0.6) / 0.4, 0.0, 1.0)`. Alpha stays at 1.0 until 60% of `lifetime`, then linearly fades to 0.

The glow layer reuses the same RGB values but multiplies alpha by 0.4.

The core circle uses `fmod(hue_offset + progress * hue_speed * 0.2, 1.0)` for hue and `fade * 0.9` for alpha.

## Exported Properties

| Property | Script Default | `main.tscn` Override | Purpose |
|---|---|---|---|
| `max_radius` | 120.0 | — | Final ring expansion radius |
| `lifetime` | 0.6 s | — | Splash duration before removal |
| `pool_size` | 16 | — | Max concurrent splashes |
| `hue_speed` | 1.0 | — | Hue shift speed over splash lifetime |
| `wave_count` | 8.0 | — | Angular frequency of edge waviness |
| `wave_amplitude` | 12.0 | — | Max wave displacement (scaled by `1 - progress`) |
| `ring_count` | 3 | — | Concentric rings per splash |
| `ring_thickness` | 8.0 | — | Core stroke width; glow uses 2.2× |

All properties are editable in the Godot Inspector via `@export`.

## Private State

| Variable | Purpose |
|---|---|
| `_active` | Pool of active splashes: `{ position, age, hue_offset }` per entry |

## Customization Tips

- **Faster bursts** — Reduce `lifetime` for quick, snappy shockwaves.
- **Dense clicking** — Raise `pool_size` so rapid input does not evict visible splashes.
- **Smoother circles** — Increase the `SEGMENTS` constant in the script for rounder ring geometry.
- **Wilder edges** — Raise `wave_count` and `wave_amplitude` for more pronounced waviness.
- **Thicker glow** — Increase the glow-to-core width ratio (default 2.2× on `ring_thickness`).
- **Faster rainbow shift** — Raise `hue_speed` to cycle hues more quickly over each splash's lifetime.
