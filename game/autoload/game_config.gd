extends Node

## Global gameplay, physics, and arena constants (Autoload: GameConfig).

const BASE_VIEWPORT_WIDTH: float = 1920.0
const BASE_VIEWPORT_HEIGHT: float = 1080.0

## Flat 2D ground Y coordinate in world space.
const GROUND_Y: float = 820.0
const ARENA_MIN_X: float = -600.0
const ARENA_MAX_X: float = 3400.0
const MAX_PROJECTILE_LIFETIME_SEC: float = 6.0

## Directional hit classification threshold (degrees from horizontal).
const TOP_HIT_ANGLE_THRESHOLD_DEG: float = 38.0

## Match rules (GDD / TDD).
const TURN_TIMER_SEC: float = 30.0
const MAX_GLOBAL_TURNS: int = 20
const STARTING_HEARTS: int = 2

## Slingshot tuning (screen-height normalized so phone/tablet/desktop feel identical).
const SLINGSHOT_DEADZONE_HEIGHT_RATIO: float = 0.032
const SLINGSHOT_MAX_PULL_HEIGHT_RATIO: float = 0.28
const AIM_PREVIEW_DURATION_SEC: float = 0.55
const AIM_PREVIEW_DOT_COUNT: int = 9

## Physics collision layer bitmasks (1-indexed layers in project.godot -> bit = 1 << (layer - 1)).
const LAYER_GROUND_BIT: int = 1 << 0
const LAYER_PLAYER_HURTBOX_BIT: int = 1 << 1
const LAYER_ENEMY_HURTBOX_BIT: int = 1 << 2
const LAYER_PLAYER_PROJECTILE_BIT: int = 1 << 3
const LAYER_ENEMY_PROJECTILE_BIT: int = 1 << 4
const LAYER_GROUND_HAZARDS_BIT: int = 1 << 5
