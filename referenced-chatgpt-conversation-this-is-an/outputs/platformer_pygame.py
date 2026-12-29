import json
from pathlib import Path
from types import SimpleNamespace

import pygame


VERSION = "alfa 0.003"
WIDTH = 1280
HEIGHT = 720
DEBUG_HEIGHT = 120
FPS = 60

SKY = (92, 178, 255)
GROUND = (70, 150, 78)
DIRT = (126, 84, 49)
ITEM_COLOR = (255, 214, 64)
TEXT_COLOR = (30, 42, 56)

GRAVITY = 0.65
MOVE_SPEED = 5
DASH_SPEED = 12
DASH_DURATION = 0.22
DOUBLE_TAP_WINDOW = 280
BARK_COLLISION_MULTIPLIER = 3.5
BARK_SWITCH_COOLDOWN_MS = 1000
NON_CONSUMABLE_ITEM_INTERVAL_MS = 2000
HIT_KNOCKBACK_SPEED = 8
HIT_SHAKE_DURATION = 0.22
JUMP_SPEED = -14
WALL_BOUNCE_DURATION = 0.22
WALL_BOUNCE_SPEED_MULTIPLIER = 1.3
WALL_BOUNCE_TYPES = ("character_1",)
ASSET_DIR = Path(__file__).resolve().parent
CHARACTER_IMAGE = ASSET_DIR / "dog_character.png"
SPRITE_DIRS = {
    "character_1": ASSET_DIR / "character1_sprites",
    "character_2": ASSET_DIR / "character2_sprites",
    "character_3": ASSET_DIR / "character3_sprites",
}
LEVEL_FILE = ASSET_DIR / "level_01_teste.json"
TITLE_SCREEN_DIR = ASSET_DIR / "titlescreen_sprites"
if not TITLE_SCREEN_DIR.is_dir():
    TITLE_SCREEN_DIR = ASSET_DIR / "titlecreen_sprites"
TITLE_SCREEN_DEFAULTS = {
    "background": "titlecreen_sprites/title_background.png",
    "logo": "titlecreen_sprites/title_logo.png",
    "new_game": "titlecreen_sprites/01A_item_menu_novojogo.png",
    "new_game_highlight": "titlecreen_sprites/01B_item_menu_novojogo_highlight.png",
    "options": "titlecreen_sprites/02A_item_menu_opcoes.png",
    "options_highlight": "titlecreen_sprites/02B_item_menu_opcoes_highlight.png",
    "credits": "titlecreen_sprites/03A_item_menu_creditos.png",
    "credits_highlight": "titlecreen_sprites/03B_item_menu_creditos_highlight.png",
    "exit": "titlecreen_sprites/04A_item_menu_sair.png",
    "exit_highlight": "titlecreen_sprites/04B_item_menu_sair_highlight.png",
    "credits_text": "Feito por Rafson Rafael Silva Agosto/2026",
}
LEVEL_WIDTH = 1600
LEVEL_HEIGHT = 620
SHOW_COLLISION_BOXES = False
PLAYER_SPAWN = (55, 420)
LEVEL_END = (900, 420)
LEVEL_CHARACTERS = []
LEVEL_CLOUDS = []
LEVEL_BUSHES = []
LEVEL_CHARACTER_COLLISIONS = {}
LEVEL_BARK_COLLISIONS = {}
LEVEL_BACK_COLLISIONS = {}
LEVEL_CHARACTER_HEALTH = {}
LEVEL_PARALLAX = []
PLAYER_IMAGE = None
LEVEL_END_IMAGE = None
PLAYER_TEXTURE_MODE = "stretch"
LEVEL_END_TEXTURE_MODE = "stretch"
PLAYER_ROTATION = 0
LEVEL_END_ROTATION = 0
PLAYER_TEXTURE_SCALE = (100, 100)
LEVEL_END_TEXTURE_SCALE = (100, 100)
SPRITE_SIZE = (112, 92)
CHARACTER_CONFIG = {
    "character_1": {"size": (112, 92), "collision": (44, 48), "move_speed": 5, "jump_speed": -14, "max_jumps": 2, "dash": True, "outline": None},
    "character_2": {"size": (132, 108), "collision": (58, 70), "move_speed": 2.5, "jump_speed": -14, "max_jumps": 1, "dash": False, "outline": None},
    "character_3": {"size": (61, 50), "collision": (25, 29), "move_speed": 15, "jump_speed": -14, "max_jumps": 3, "dash": False, "outline": None},
}
CHARACTER_TYPE_ALIASES = {
    "character_player": "character_1",
    "character_enemy": "character_2",
    "character_npc": "character_3",
}
BACK_CARRIER_TYPE = "character_2"
BACK_RIDER_TYPES = ("character_1", "character_3")
DEATH_LINE = HEIGHT - 20
STATE_LABELS = {
    "idle": "Parado",
    "walk": "Andando",
    "crouch": "Abaixado",
    "look_up": "Olhando para cima",
    "bark": "Latindo",
    "jump_prepare": "Preparando salto",
    "jump": "Pulando",
    "fall": "Caindo",
    "land": "Amortecendo",
    "dead": "Morrendo",
}


def place_on_canvas(surface, size=SPRITE_SIZE, offset=(0, 0)):
    canvas = pygame.Surface(size, pygame.SRCALPHA)
    x = (size[0] - surface.get_width()) // 2 + offset[0]
    y = (size[1] - surface.get_height()) // 2 + offset[1]
    canvas.blit(surface, (x, y))
    return canvas


def make_pose(base, *, scale=(1.0, 1.0), angle=0, offset=(0, 0), tint=None):
    width = max(1, int(base.get_width() * scale[0]))
    height = max(1, int(base.get_height() * scale[1]))
    image = pygame.transform.scale(base, (width, height))

    if tint:
        overlay = pygame.Surface(image.get_size(), pygame.SRCALPHA)
        overlay.fill(tint)
        image.blit(overlay, (0, 0), special_flags=pygame.BLEND_RGBA_MULT)

    if angle:
        image = pygame.transform.rotate(image, angle)

    return place_on_canvas(image, offset=offset)


def resolve_level_asset(image_path):
    path = ASSET_DIR / image_path
    if not path.is_file():
        path = ASSET_DIR / "image" / Path(image_path).name
    return path


def load_texture(image_path, size, texture_mode="stretch", rotation=0, scale_x=100, scale_y=100):
    if not image_path:
        return None
    size = (max(1, round(float(size[0]))), max(1, round(float(size[1]))))
    path = resolve_level_asset(image_path)
    if not path.is_file():
        return None
    image = pygame.image.load(path).convert_alpha()
    scale_x = max(1, float(scale_x)) / 100
    scale_y = max(1, float(scale_y)) / 100
    if texture_mode == "stretch":
        image = pygame.transform.scale(image, (max(1, round(size[0] * scale_x)), max(1, round(size[1] * scale_y))))
        texture = pygame.Surface(size, pygame.SRCALPHA)
        texture.blit(image, (0, 0))
    else:
        if texture_mode == "stretch_horizontal":
            image = pygame.transform.scale(image, (max(1, round(size[0] * scale_x)), max(1, round(image.get_height() * scale_y))))
        elif texture_mode == "stretch_vertical":
            image = pygame.transform.scale(image, (max(1, round(image.get_width() * scale_x)), max(1, round(size[1] * scale_y))))
        else:
            image = pygame.transform.scale(image, (max(1, round(image.get_width() * scale_x)), max(1, round(image.get_height() * scale_y))))

        texture = pygame.Surface(size, pygame.SRCALPHA)
        for y in range(0, size[1], image.get_height()):
            for x in range(0, size[0], image.get_width()):
                texture.blit(image, (x, y))
    if not rotation:
        return texture
    rotated = pygame.transform.rotate(texture, rotation)
    result = pygame.Surface(size, pygame.SRCALPHA)
    result.blit(rotated, rotated.get_rect(center=(size[0] // 2, size[1] // 2)))
    return result


def load_parallax_layers():
    return [
        (
            pygame.image.load(resolve_level_asset(layer["image"])).convert_alpha(),
            float(layer["factor"]),
            int(layer.get("x", 0)),
            int(layer.get("y", 0)),
        )
        for layer in LEVEL_PARALLAX
    ]


def draw_parallax(screen, layers, camera_x, camera_y):
    for image, factor, base_x, base_y in layers:
        y = HEIGHT - image.get_height() + base_y - round(camera_y * factor)
        offset_x = (base_x - round(camera_x * factor)) % image.get_width() - image.get_width()
        for x in range(offset_x, WIDTH + image.get_width(), image.get_width()):
            screen.blit(image, (x, y))


class AnimationSet:
    def __init__(self, animations, frame_times=None, default_frame_time=0.12):
        self.animations = animations
        self.frame_times = frame_times or {}
        self.default_frame_time = default_frame_time
        self.state = "idle"
        self.frame_index = 0
        self.timer = 0

    def set_state(self, state):
        if state == self.state:
            return
        self.state = state
        self.frame_index = 0
        self.timer = 0

    def update(self, dt):
        frames = self.animations[self.state]
        if len(frames) == 1:
            return

        self.timer += dt
        frame_time = self.frame_times.get(self.state, self.default_frame_time)
        if self.timer >= frame_time:
            self.timer = 0
            self.frame_index = (self.frame_index + 1) % len(frames)

    def current_frame(self, facing_right=True):
        frame = self.animations[self.state][self.frame_index]
        if facing_right:
            return frame
        return pygame.transform.flip(frame, True, False)


def add_outline(image, color):
    mask = pygame.mask.from_surface(image)
    outline = mask.to_surface(setcolor=color, unsetcolor=(0, 0, 0, 0))
    result = pygame.Surface(image.get_size(), pygame.SRCALPHA)
    for offset_x in (-2, -1, 0, 1, 2):
        for offset_y in (-2, -1, 0, 1, 2):
            result.blit(outline, (offset_x, offset_y))
    result.blit(image, (0, 0))
    return result


def load_character_animations(character_type="character_1"):
    config = CHARACTER_CONFIG[character_type]
    sprite_dir = SPRITE_DIRS[character_type]

    def sprite(name):
        image = pygame.image.load(sprite_dir / name).convert_alpha()
        image = pygame.transform.scale(image, config["size"])
        if config["outline"]:
            image = add_outline(image, config["outline"])
        return image

    idle = sprite("idle_0.png")

    return AnimationSet(
        {
            "idle": [
                place_on_canvas(idle, size=config["size"], offset=(0, 0)),
                place_on_canvas(idle, size=config["size"], offset=(0, -1)),
                place_on_canvas(idle, size=config["size"], offset=(0, 0)),
                place_on_canvas(idle, size=config["size"], offset=(0, 1)),
            ],
            "walk": [
                sprite("walk_0.png"),
                sprite("walk_1.png"),
            ],
            "crouch": [sprite("crouch_0.png")],
            "look_up": [sprite("look_up_0.png")],
            "bark": [
                sprite("bark_0.png"),
                sprite("bark_1.png"),
            ],
            "jump_prepare": [sprite("jump_prepare_0.png")],
            "jump": [
                sprite("jump_0.png"),
            ],
            "fall": [
                sprite("fall_0.png"),
            ],
            "land": [
                sprite("land_0.png"),
                sprite("land_1.png"),
            ],
            "dead": [
                place_on_canvas(make_pose(idle, angle=-75, offset=(0, 6), tint=(190, 190, 190, 255)), size=config["size"]),
                place_on_canvas(make_pose(idle, angle=-90, offset=(0, 8), tint=(150, 150, 150, 230)), size=config["size"]),
            ],
        },
        frame_times={"idle": 0.16, "walk": 0.09, "bark": 0.08, "land": 0.07, "dead": 0.12},
        default_frame_time=0.1,
    )


class Player(pygame.sprite.Sprite):
    def __init__(self, x, y, character_type="character_1", controllable=True, image_path=None, texture_mode="stretch", rotation=0, texture_scale_x=100, texture_scale_y=100):
        super().__init__()
        config = CHARACTER_CONFIG[character_type]
        self.character_type = character_type
        self.controllable = controllable
        self.move_speed = config["move_speed"]
        self.speed_multiplier = 1.0
        self.jump_speed = config["jump_speed"]
        self.max_jumps = config["max_jumps"]
        self.max_health = int(LEVEL_CHARACTER_HEALTH.get(character_type, {}).get("max", 100))
        self.health = self.max_health
        self.dash_enabled = config["dash"]
        self.animations = load_character_animations(character_type)
        self.image = self.animations.current_frame()
        self.texture = load_texture(image_path, config["size"], texture_mode, rotation, texture_scale_x, texture_scale_y)
        if self.texture:
            self.image = self.texture
        self.rect = pygame.Rect(x, y, *config["collision"])
        self.velocity = pygame.Vector2(0, 0)
        self.on_ground = False
        self.spawn = pygame.Vector2(x, y)
        self.facing_right = True
        self.state = "idle"
        self.dead_timer = 0
        self.jump_prepare_timer = 0
        self.jumps_used = 0
        self.landing_timer = 0
        self.bark_timer = 0
        self.bark_requested = False
        self.hit_timer = 0
        self.dash_timer = 0
        self.dash_direction = 0
        self.wall_bounce_timer = 0
        self.wall_bounce_direction = 0
        self.last_tap_time = {"left": -DOUBLE_TAP_WINDOW * 2, "right": -DOUBLE_TAP_WINDOW * 2}
        self.crouching = False
        self.looking_up = False
        self.bark_requested = False
        self.jump_key_was_down = False
        self.bark_key_was_down = False
        self.left_key_was_down = False
        self.right_key_was_down = False

    def handle_input(self):
        if self.hit_timer > 0:
            return
        if not self.controllable or self.state == "dead":
            self.velocity.x = 0
            return

        keys = pygame.key.get_pressed()
        self.velocity.x = 0
        self.crouching = False
        self.looking_up = False

        jump_key_is_down = keys[pygame.K_SPACE]
        look_up_key_is_down = keys[pygame.K_UP] or keys[pygame.K_w]
        down_key_is_down = keys[pygame.K_DOWN] or keys[pygame.K_s]
        bark_key_is_down = keys[pygame.K_x]
        left_key_is_down = keys[pygame.K_LEFT] or keys[pygame.K_a]
        right_key_is_down = keys[pygame.K_RIGHT] or keys[pygame.K_d]
        now = pygame.time.get_ticks()

        if bark_key_is_down and not self.bark_key_was_down and self.on_ground:
            self.bark_timer = 0.28
            self.bark_requested = True
            self.jump_prepare_timer = 0
            self.landing_timer = 0

        if down_key_is_down and self.on_ground and self.bark_timer <= 0:
            self.crouching = True
        elif look_up_key_is_down and self.on_ground and self.bark_timer <= 0:
            self.looking_up = True

        can_move = self.bark_timer <= 0 and not self.crouching and self.jump_prepare_timer <= 0
        if can_move and self.on_ground and self.dash_enabled:
            for direction_name, is_down, was_down, direction in (
                ("left", left_key_is_down, self.left_key_was_down, -1),
                ("right", right_key_is_down, self.right_key_was_down, 1),
            ):
                if is_down and not was_down:
                    if now - self.last_tap_time[direction_name] <= DOUBLE_TAP_WINDOW:
                        self.dash_timer = DASH_DURATION
                        self.dash_direction = direction
                    self.last_tap_time[direction_name] = now

        if self.wall_bounce_timer > 0:
            self.velocity.x = self.wall_bounce_direction * self.move_speed * self.speed_multiplier * WALL_BOUNCE_SPEED_MULTIPLIER
            self.facing_right = self.wall_bounce_direction > 0
        elif can_move and self.dash_enabled and self.dash_timer > 0:
            self.velocity.x = self.dash_direction * self.move_speed * self.speed_multiplier * 2.4
            self.facing_right = self.dash_direction > 0
        elif can_move and left_key_is_down:
            self.velocity.x = -self.move_speed * self.speed_multiplier
            self.facing_right = False
        elif can_move and right_key_is_down:
            self.velocity.x = self.move_speed * self.speed_multiplier
            self.facing_right = True

        can_prepare_jump = (
            self.on_ground
            and self.jump_prepare_timer <= 0
            and self.bark_timer <= 0
            and not self.crouching
        )
        if jump_key_is_down and not self.jump_key_was_down:
            if can_prepare_jump and self.jumps_used == 0:
                self.jump_prepare_timer = 0.12
                self.landing_timer = 0
                self.velocity.x = 0
            elif not self.on_ground and self.jumps_used < self.max_jumps and self.bark_timer <= 0:
                self.velocity.y = self.jump_speed
                self.jumps_used += 1
                self.landing_timer = 0

        self.jump_key_was_down = jump_key_is_down
        self.bark_key_was_down = bark_key_is_down
        self.left_key_was_down = left_key_is_down
        self.right_key_was_down = right_key_is_down

    def apply_gravity(self):
        if self.jump_prepare_timer > 0:
            return

        self.velocity.y += GRAVITY
        if self.velocity.y > 18:
            self.velocity.y = 18

    def move_and_collide(self, platforms):
        landed = False
        falling_speed = self.velocity.y

        can_wall_bounce = not self.on_ground and self.character_type in WALL_BOUNCE_TYPES

        self.rect.x += self.velocity.x
        for platform in platforms:
            if getattr(platform, "one_way", False):
                continue
            if self.rect.colliderect(platform.rect):
                if self.velocity.x > 0:
                    self.rect.right = platform.rect.left
                    if can_wall_bounce:
                        self.wall_bounce_timer = WALL_BOUNCE_DURATION
                        self.wall_bounce_direction = -1
                elif self.velocity.x < 0:
                    self.rect.left = platform.rect.right
                    if can_wall_bounce:
                        self.wall_bounce_timer = WALL_BOUNCE_DURATION
                        self.wall_bounce_direction = 1

        self.rect.y += self.velocity.y
        self.on_ground = False
        for platform in platforms:
            one_way = getattr(platform, "one_way", False)
            if self.rect.colliderect(platform.rect):
                if self.velocity.y > 0:
                    self.rect.bottom = platform.rect.top
                    self.velocity.y = 0
                    self.on_ground = True
                    if falling_speed > 7:
                        landed = True
                elif self.velocity.y < 0 and not one_way:
                    self.rect.top = platform.rect.bottom
                    self.velocity.y = GRAVITY
                    break

        return landed

    def choose_animation_state(self):
        if self.state == "dead":
            return "dead"
        if self.bark_timer > 0:
            return "bark"
        if self.jump_prepare_timer > 0:
            return "jump_prepare"
        if self.landing_timer > 0:
            return "land"
        if self.velocity.y < -1:
            return "jump"
        if self.velocity.y > 1 and not self.on_ground:
            return "fall"
        if self.crouching:
            return "crouch"
        if self.looking_up:
            return "look_up"
        if self.velocity.x != 0:
            return "walk"
        return "idle"

    def update(self, platforms, dt):
        self.handle_input()

        if self.jump_prepare_timer > 0:
            self.jump_prepare_timer -= dt
            if self.jump_prepare_timer <= 0:
                self.velocity.y = self.jump_speed
                self.jumps_used = 1
                self.on_ground = False

        self.apply_gravity()
        landed = self.move_and_collide(platforms)

        if self.on_ground:
            self.jumps_used = 0

        if landed:
            self.landing_timer = 0.16
        elif self.landing_timer > 0:
            self.landing_timer -= dt

        if self.bark_timer > 0:
            self.bark_timer -= dt

        if self.dash_timer > 0:
            self.dash_timer -= dt

        if self.wall_bounce_timer > 0:
            self.wall_bounce_timer -= dt

        if self.hit_timer > 0:
            self.hit_timer -= dt

        if self.rect.top > LEVEL_HEIGHT - 20:
            self.die()

        if self.state == "dead":
            self.dead_timer += dt
            if self.dead_timer >= 0.7:
                self.reset()

        self.animations.set_state(self.choose_animation_state())
        self.animations.update(dt)
        self.image = self.texture or self.animations.current_frame(self.facing_right)

    def die(self):
        if self.state != "dead":
            self.state = "dead"
            self.dead_timer = 0
            self.velocity.update(0, -7)

    def take_damage(self, amount):
        if self.state == "dead":
            return
        self.health = max(0, self.health - max(0, amount))
        if amount > 0:
            self.velocity.x = -HIT_KNOCKBACK_SPEED if self.facing_right else HIT_KNOCKBACK_SPEED
            self.velocity.y = -3
            self.hit_timer = HIT_SHAKE_DURATION
        if self.health == 0:
            self.die()

    def draw(self, screen, camera_x=0, camera_y=0):
        image_rect = self.image.get_rect(midbottom=self.rect.midbottom)
        image_rect.y += 4
        image_rect.x -= camera_x
        image_rect.y -= camera_y
        if self.hit_timer > 0:
            image_rect.x += 3 if int(self.hit_timer * 60) % 2 else -3
        screen.blit(self.image, image_rect)

    def reset(self):
        self.rect.topleft = self.spawn
        self.velocity.update(0, 0)
        self.speed_multiplier = 1.0
        self.health = self.max_health
        self.hit_timer = 0
        self.state = "idle"
        self.dead_timer = 0
        self.jump_prepare_timer = 0
        self.jumps_used = 0
        self.landing_timer = 0
        self.bark_timer = 0
        self.bark_requested = False
        self.dash_timer = 0
        self.dash_direction = 0
        self.wall_bounce_timer = 0
        self.wall_bounce_direction = 0
        self.crouching = False
        self.looking_up = False
        self.jump_key_was_down = False
        self.bark_key_was_down = False
        self.left_key_was_down = False
        self.right_key_was_down = False
        self.last_tap_time = {"left": -DOUBLE_TAP_WINDOW * 2, "right": -DOUBLE_TAP_WINDOW * 2}
        self.on_ground = False


class Platform(pygame.sprite.Sprite):
    def __init__(self, x, y, width, height=32, image_path=None, texture_mode="stretch", rotation=0, texture_scale_x=100, texture_scale_y=100):
        super().__init__()
        self.image = pygame.Surface((width, height))
        self.image.fill(GROUND)
        pygame.draw.rect(self.image, DIRT, (0, height - 8, width, 8))
        texture = load_texture(image_path, (width, height), texture_mode, rotation, texture_scale_x, texture_scale_y)
        if texture:
            self.image = texture
        self.rect = self.image.get_rect(topleft=(x, y))


class MovingPlatform(Platform):
    def __init__(self, x, y, width, height=32, image_path=None, texture_mode="stretch", rotation=0, texture_scale_x=100, texture_scale_y=100):
        super().__init__(x, y, width, height, image_path, texture_mode, rotation, texture_scale_x, texture_scale_y)
        if image_path:
            self.velocity = pygame.Vector2(0, 0)
            return
        self.image.fill((22, 75, 135))
        pygame.draw.rect(self.image, (113, 53, 166), (0, height - 8, width, 8))
        self.velocity = pygame.Vector2(0, 0)

    def update(self, platforms, pusher, dt):
        self.velocity.y = min(self.velocity.y + GRAVITY, 18)
        if pusher is not None:
            vertical_overlap = pusher.rect.bottom > self.rect.top + 4 and pusher.rect.top < self.rect.bottom - 4
            pushing_from_left = pusher.velocity.x > 0 and pusher.rect.right >= self.rect.left - 8 and pusher.rect.right <= self.rect.left + 8
            pushing_from_right = pusher.velocity.x < 0 and pusher.rect.left <= self.rect.right + 8 and pusher.rect.left >= self.rect.right - 8
            if vertical_overlap and (pushing_from_left or pushing_from_right):
                direction = 1 if pushing_from_left else -1
                self.velocity.x = direction * max(1.0, abs(pusher.velocity.x) * 0.5)
                pusher.velocity.x *= 0.35
            else:
                self.velocity.x *= 0.85
        else:
            self.velocity.x *= 0.85

        self.rect.x += int(self.velocity.x)
        for platform in platforms:
            if platform is self or isinstance(platform, MovingPlatform):
                continue
            if self.rect.colliderect(platform.rect):
                if self.velocity.x > 0:
                    self.rect.right = platform.rect.left
                elif self.velocity.x < 0:
                    self.rect.left = platform.rect.right
                self.velocity.x = 0

        self.rect.y += int(self.velocity.y)
        supported = False
        for platform in platforms:
            if platform is self or isinstance(platform, MovingPlatform):
                continue
            if self.rect.colliderect(platform.rect):
                if self.velocity.y > 0:
                    self.rect.bottom = platform.rect.top
                    self.velocity.y = 0
                    supported = True
                elif self.velocity.y < 0:
                    self.rect.top = platform.rect.bottom
                    self.velocity.y = GRAVITY
        return supported


class Item(pygame.sprite.Sprite):
    def __init__(self, x, y, width=22, height=22, points=1, image_path=None, texture_mode="stretch", rotation=0, texture_scale_x=100, texture_scale_y=100, add_points_enabled=False, add_points=0, add_health_enabled=False, add_health=0, remove_points_enabled=False, remove_points=0, remove_health_enabled=False, remove_health=0, consumable=True):
        super().__init__()
        self.image = pygame.Surface((width, height), pygame.SRCALPHA)
        radius = min(width, height) // 2 - 1
        pygame.draw.circle(self.image, ITEM_COLOR, (width // 2, height // 2), radius)
        pygame.draw.circle(self.image, (255, 245, 150), (width // 2 - radius // 3, height // 2 - radius // 3), max(1, radius // 3))
        texture = load_texture(image_path, (width, height), texture_mode, rotation, texture_scale_x, texture_scale_y)
        if texture:
            self.image = texture
        self.points = int(points)
        self.add_points_enabled = add_points_enabled
        self.add_points = int(add_points)
        self.add_health_enabled = add_health_enabled
        self.add_health = int(add_health)
        self.remove_points_enabled = remove_points_enabled
        self.remove_points = int(remove_points)
        self.remove_health_enabled = remove_health_enabled
        self.remove_health = int(remove_health)
        self.consumable = consumable
        self.touch_state = {}
        self.is_spike = bool(image_path) and Path(str(image_path).replace("\\", "/")).name.lower() == "espinho.png"
        self.rect = self.image.get_rect(topleft=(x, y))

    def get_touch_state(self, character):
        return self.touch_state.setdefault(
            id(character), {"was_touching": False, "last_effect_time": -NON_CONSUMABLE_ITEM_INTERVAL_MS}
        )


class LevelEnd(pygame.sprite.Sprite):
    def __init__(self, x, y, image_path=None, texture_mode="stretch", rotation=0, texture_scale_x=100, texture_scale_y=100):
        super().__init__()
        self.image = pygame.Surface((38, 58), pygame.SRCALPHA)
        pygame.draw.line(self.image, (45, 35, 28), (8, 4), (8, 54), 4)
        pygame.draw.polygon(self.image, (210, 65, 52), [(10, 6), (34, 14), (10, 24)])
        texture = load_texture(image_path, (38, 58), texture_mode, rotation, texture_scale_x, texture_scale_y)
        if texture:
            self.image = texture
        self.rect = self.image.get_rect(topleft=(x, y))


class Cloud(pygame.sprite.Sprite):
    def __init__(self, x, y, width, height, speed=25, direction="right", layer="behind", image_path=None, texture_mode="stretch", rotation=0, texture_scale_x=100, texture_scale_y=100):
        super().__init__()
        self.image = pygame.Surface((width, height), pygame.SRCALPHA)
        texture = load_texture(image_path, (width, height), texture_mode, rotation, texture_scale_x, texture_scale_y)
        if texture:
            self.image = texture
        else:
            color = (255, 255, 255, 210)
            pygame.draw.ellipse(self.image, color, (0, height // 3, width * 2 // 3, height * 2 // 3))
            pygame.draw.ellipse(self.image, color, (width // 4, 0, width * 2 // 3, height * 3 // 4))
        self.rect = self.image.get_rect(topleft=(x, y))
        self.speed = float(speed)
        self.direction = 1 if direction == "right" else -1
        self.layer = layer

    def update(self, dt):
        self.rect.x += round(self.speed * self.direction * dt)
        if self.rect.left > LEVEL_WIDTH:
            self.rect.right = 0
        elif self.rect.right < 0:
            self.rect.left = LEVEL_WIDTH


class Bush(pygame.sprite.Sprite):
    def __init__(self, x, y, width, height, support_index=0, layer="behind", image_path=None, texture_mode="stretch", rotation=0, texture_scale_x=100, texture_scale_y=100):
        super().__init__()
        self.image = pygame.Surface((width, height), pygame.SRCALPHA)
        texture = load_texture(image_path, (width, height), texture_mode, rotation, texture_scale_x, texture_scale_y)
        if texture:
            self.image = texture
        else:
            pygame.draw.ellipse(self.image, (52, 120, 62), (0, height // 3, width * 2 // 3, height * 2 // 3))
            pygame.draw.ellipse(self.image, (72, 150, 77), (width // 4, 0, width * 2 // 3, height * 3 // 4))
        self.rect = self.image.get_rect(topleft=(x, y))
        self.support_index = int(support_index)
        self.layer = layer
        self.offset = None

    def update(self, platforms):
        supports = platforms.sprites()
        if not 0 <= self.support_index < len(supports):
            return
        support = supports[self.support_index]
        if self.offset is None:
            self.offset = pygame.Vector2(self.rect.x - support.rect.x, self.rect.y - support.rect.y)
        self.rect.topleft = support.rect.x + self.offset.x, support.rect.y + self.offset.y


def build_level():
    global LEVEL_WIDTH, LEVEL_HEIGHT, SHOW_COLLISION_BOXES, PLAYER_SPAWN, LEVEL_END, LEVEL_CHARACTERS, LEVEL_CLOUDS, LEVEL_BUSHES, LEVEL_CHARACTER_COLLISIONS, LEVEL_BARK_COLLISIONS, LEVEL_BACK_COLLISIONS, LEVEL_CHARACTER_HEALTH, LEVEL_PARALLAX, PLAYER_IMAGE, LEVEL_END_IMAGE, PLAYER_TEXTURE_MODE, LEVEL_END_TEXTURE_MODE, PLAYER_ROTATION, LEVEL_END_ROTATION, PLAYER_TEXTURE_SCALE, LEVEL_END_TEXTURE_SCALE
    platforms = pygame.sprite.Group()
    items = pygame.sprite.Group()

    with LEVEL_FILE.open(encoding="utf-8") as level_file:
        level_data = json.load(level_file)

    world_data = level_data.get("world", {})
    LEVEL_WIDTH = max(1, int(world_data.get("width", LEVEL_WIDTH)))
    LEVEL_HEIGHT = max(1, int(world_data.get("height", LEVEL_HEIGHT)))
    SHOW_COLLISION_BOXES = bool(world_data.get("show_collision_boxes", False))
    LEVEL_PARALLAX = level_data.get("parallax", [])
    LEVEL_CHARACTER_COLLISIONS = level_data.get("character_collisions", {})
    LEVEL_BARK_COLLISIONS = level_data.get("bark_collisions", {})
    LEVEL_BACK_COLLISIONS = level_data.get("back_collisions", {})
    LEVEL_CHARACTER_HEALTH = level_data.get("character_health", {})
    for character_type, collision in LEVEL_CHARACTER_COLLISIONS.items():
        if character_type in CHARACTER_CONFIG:
            CHARACTER_CONFIG[character_type]["collision"] = (int(collision["width"]), int(collision["height"]))
    spawn_data = level_data.get("player_spawn", {})
    end_data = level_data.get("level_end", {})
    LEVEL_END = (int(end_data.get("x", LEVEL_END[0])), int(end_data.get("y", LEVEL_END[1])))
    PLAYER_IMAGE = spawn_data.get("image")
    LEVEL_END_IMAGE = end_data.get("image")
    PLAYER_TEXTURE_MODE = spawn_data.get("texture_mode", "stretch")
    LEVEL_END_TEXTURE_MODE = end_data.get("texture_mode", "stretch")
    PLAYER_ROTATION = spawn_data.get("rotation", 0)
    LEVEL_END_ROTATION = end_data.get("rotation", 0)
    PLAYER_TEXTURE_SCALE = (spawn_data.get("texture_scale_x", 100), spawn_data.get("texture_scale_y", 100))
    LEVEL_END_TEXTURE_SCALE = (end_data.get("texture_scale_x", 100), end_data.get("texture_scale_y", 100))
    character_data = []
    for index, data in enumerate(level_data.get("characters", [])):
        normalized = {**data}
        normalized["type"] = "character_2" if index == 0 else "character_3" if index == 1 else CHARACTER_TYPE_ALIASES.get(data.get("type"), data.get("type"))
        character_data.append(normalized)

    LEVEL_CHARACTERS = [
        data for data in character_data
        if data.get("type") in ("character_2", "character_3")
    ]
    LEVEL_CLOUDS = level_data.get("clouds", [])
    LEVEL_BUSHES = level_data.get("bushes", [])
    PLAYER_SPAWN = (
        int(spawn_data.get("x", PLAYER_SPAWN[0])),
        int(spawn_data.get("y", PLAYER_SPAWN[1])),
    )
    platform_data = level_data["platforms"]
    item_data = level_data["items"]

    for data in platform_data:
        platform_class = MovingPlatform if data.get("type") == "moving_platform" else Platform
        platforms.add(platform_class(data["x"], data["y"], data["width"], data["height"], data.get("image"), data.get("texture_mode", "stretch"), data.get("rotation", 0), data.get("texture_scale_x", 100), data.get("texture_scale_y", 100)))

    for data in item_data:
        items.add(Item(data["x"], data["y"], data.get("width", 22), data.get("height", 22), data.get("points", 1), data.get("image"), data.get("texture_mode", "stretch"), data.get("rotation", 0), data.get("texture_scale_x", 100), data.get("texture_scale_y", 100), data.get("add_points_enabled", False), data.get("add_points", data.get("points", 1)), data.get("add_health_enabled", False), data.get("add_health", 0), data.get("remove_points_enabled", False), data.get("remove_points", 0), data.get("remove_health_enabled", False), data.get("remove_health", 0), data.get("consumable", True)))

    return platforms, items


def draw_hud(screen, font, score, state):
    help_text = "Mover: A/D ou setas | Espaco: pular | Cima: olhar | Baixo: abaixar | X: latir | R: reiniciar"
    score_text = f"Itens coletados: {score}"
    state_text = f"Movimento: {STATE_LABELS[state]}"

    screen.blit(font.render(score_text, True, TEXT_COLOR), (24, 18))
    screen.blit(font.render(help_text, True, TEXT_COLOR), (24, 46))
    screen.blit(font.render(state_text, True, TEXT_COLOR), (24, 74))


def collect_item(player, item, score):
    if item.add_points_enabled:
        score += item.add_points
    else:
        score += item.points
    if item.remove_points_enabled:
        score = max(0, score - item.remove_points)
    if item.add_health_enabled:
        player.health = min(player.max_health, player.health + item.add_health)
    if item.remove_health_enabled:
        player.take_damage(item.remove_health)
    return score


def draw_health_bars(screen, font, players):
    colors = {"character_1": (40, 130, 255), "character_2": (235, 70, 65), "character_3": (60, 175, 80)}
    labels = {"character_1": "Personagem 1", "character_2": "Personagem 2", "character_3": "Personagem 3"}
    bar_width = 180
    bar_height = 14
    x = 24
    for index, character in enumerate(players):
        y = 18 + index * 38
        panel = pygame.Surface((bar_width + 16, 38), pygame.SRCALPHA)
        panel.fill((10, 18, 28, 150))
        screen.blit(panel, (x - 8, y - 6))
        screen.blit(font.render(labels[character.character_type], True, (245, 248, 250)), (x, y))
        pygame.draw.rect(screen, (70, 76, 84), (x, y + 20, bar_width, bar_height))
        health_width = round(bar_width * character.health / character.max_health)
        pygame.draw.rect(screen, colors[character.character_type], (x, y + 20, health_width, bar_height))
        pygame.draw.rect(screen, TEXT_COLOR, (x, y + 20, bar_width, bar_height), 1)


def create_players():
    return [
        Player(*PLAYER_SPAWN, controllable=True, image_path=PLAYER_IMAGE, texture_mode=PLAYER_TEXTURE_MODE, rotation=PLAYER_ROTATION, texture_scale_x=PLAYER_TEXTURE_SCALE[0], texture_scale_y=PLAYER_TEXTURE_SCALE[1]),
        *[
            Player(data["x"], data["y"], data["type"], controllable=False, image_path=data.get("image"), texture_mode=data.get("texture_mode", "stretch"), rotation=data.get("rotation", 0), texture_scale_x=data.get("texture_scale_x", 100), texture_scale_y=data.get("texture_scale_y", 100))
            for data in LEVEL_CHARACTERS
        ],
    ]


def get_bark_area(player):
    collision = LEVEL_BARK_COLLISIONS.get(player.character_type)
    if collision:
        offset_x = int(collision.get("offset_x", 0))
        offset_y = int(collision.get("offset_y", 0))
        width = int(collision.get("width", player.rect.width * BARK_COLLISION_MULTIPLIER))
        height = int(collision.get("height", player.rect.height * BARK_COLLISION_MULTIPLIER))
        x = player.rect.x + offset_x
        if not player.facing_right:
            x = player.rect.x + player.rect.width - offset_x - width
        return pygame.Rect(
            x,
            player.rect.y + offset_y,
            width,
            height,
        )
    return player.rect.inflate(
        player.rect.width * (BARK_COLLISION_MULTIPLIER - 1),
        player.rect.height * (BARK_COLLISION_MULTIPLIER - 1),
    )


def get_back_area(carrier):
    if carrier is None:
        return None
    collision = LEVEL_BACK_COLLISIONS.get(carrier.character_type)
    width = carrier.rect.width
    height = 14
    offset_x = 0
    offset_y = -14
    if collision:
        width = int(collision.get("width", width))
        height = int(collision.get("height", height))
        offset_x = int(collision.get("offset_x", offset_x))
        offset_y = int(collision.get("offset_y", offset_y))
    return pygame.Rect(carrier.rect.x + offset_x, carrier.rect.y + offset_y, width, height)


def create_clouds():
    return [
        Cloud(
            data["x"],
            data["y"],
            data["width"],
            data["height"],
            data.get("speed", 25),
            data.get("direction", "right"),
            data.get("layer", "behind"),
            data.get("image"),
            data.get("texture_mode", "stretch"),
            data.get("rotation", 0),
            data.get("texture_scale_x", 100),
            data.get("texture_scale_y", 100),
        )
        for data in LEVEL_CLOUDS
    ]


def create_bushes():
    return [
        Bush(
            data["x"],
            data["y"],
            data["width"],
            data["height"],
            data.get("support_index", 0),
            data.get("layer", "behind"),
            data.get("image"),
            data.get("texture_mode", "stretch"),
            data.get("rotation", 0),
            data.get("texture_scale_x", 100),
            data.get("texture_scale_y", 100),
        )
        for data in LEVEL_BUSHES
    ]


def transfer_control(players, active_index, now, last_transfer_time):
    active_player = players[active_index]
    if not active_player.bark_requested:
        return active_index, last_transfer_time
    if now - last_transfer_time < BARK_SWITCH_COOLDOWN_MS:
        active_player.bark_requested = False
        return active_index, last_transfer_time

    active_player.bark_requested = False
    bark_area = get_bark_area(active_player)
    for index, target in enumerate(players):
        if index == active_index or target.state == "dead":
            continue
        if bark_area.colliderect(target.rect):
            active_player.controllable = False
            active_player.velocity.x = 0
            active_player.dash_timer = 0
            active_player.bark_timer = 0
            active_player.state = "idle"
            target.controllable = True
            target.bark_timer = 0
            target.bark_requested = False
            target.jump_key_was_down = False
            target.bark_key_was_down = False
            return index, now

    return active_index, last_transfer_time


def draw_collision_boxes(screen, players, camera_x, camera_y, bark_area, back_area=None):
    colors = {"character_1": (40, 130, 255), "character_2": (235, 70, 65), "character_3": (60, 175, 80)}
    for character in players:
        pygame.draw.rect(screen, colors[character.character_type], character.rect.move(-camera_x, -camera_y), 2)
    if bark_area:
        pygame.draw.rect(screen, (255, 230, 70), bark_area.move(-camera_x, -camera_y), 2)
    if back_area:
        pygame.draw.rect(screen, (255, 140, 220), back_area.move(-camera_x, -camera_y), 2)


def draw_debug_panel(screen, font, score, state):
    screen.fill((28, 38, 52))
    title_font = pygame.font.SysFont("arial", 18, bold=True)
    screen.blit(title_font.render("DEBUG", True, (255, 214, 64)), (16, 10))
    lines = [
        f"Itens coletados: {score}",
        f"Movimento: {STATE_LABELS[state]}",
        "Mover: A/D ou setas | Espaco: pular | Cima: olhar | Baixo: abaixar | X: latir | R: reiniciar",
    ]
    for index, line in enumerate(lines):
        screen.blit(font.render(line, True, (235, 241, 245)), (16, 40 + index * 25))


def resolve_title_screen_asset(configured_path):
    path = ASSET_DIR / configured_path
    if path.is_file():
        return path
    return TITLE_SCREEN_DIR / Path(configured_path).name


def load_title_screen_assets(window_size):
    title_screen = dict(TITLE_SCREEN_DEFAULTS)
    try:
        with LEVEL_FILE.open(encoding="utf-8") as level_file:
            title_screen.update(json.load(level_file).get("title_screen", {}))
    except (OSError, json.JSONDecodeError):
        pass

    background = pygame.image.load(resolve_title_screen_asset(title_screen["background"])).convert()
    background = pygame.transform.smoothscale(background, window_size)

    logo = pygame.image.load(resolve_title_screen_asset(title_screen["logo"])).convert_alpha()
    logo_width = min(560, window_size[0] - 80)
    logo_height = round(logo.get_height() * logo_width / logo.get_width())
    logo = pygame.transform.smoothscale(logo, (logo_width, logo_height))

    menu_images = []
    for name in ("new_game", "options", "credits", "exit"):
        normal = pygame.image.load(resolve_title_screen_asset(title_screen[name])).convert_alpha()
        highlighted = pygame.image.load(resolve_title_screen_asset(title_screen[f"{name}_highlight"])).convert_alpha()
        menu_images.append((normal, highlighted))
    return background, logo, menu_images, title_screen["credits_text"]


def draw_title_overlay(window, title, message, title_font, message_font):
    overlay = pygame.Surface(window.get_size(), pygame.SRCALPHA)
    overlay.fill((0, 0, 0, 204))
    window.blit(overlay, (0, 0))

    title_image = title_font.render(title, True, (255, 201, 67))
    message_image = message_font.render(message, True, (255, 255, 255))
    window.blit(title_image, title_image.get_rect(center=(window.get_width() // 2, window.get_height() // 2 - 35)))
    window.blit(message_image, message_image.get_rect(center=(window.get_width() // 2, window.get_height() // 2 + 35)))


def run_title_screen(window, clock):
    background, logo, menu_images, credits_text = load_title_screen_assets(window.get_size())
    title_font = pygame.font.SysFont("arial", 42, bold=True)
    message_font = pygame.font.SysFont("arial", 28)
    selected_option = 0
    overlay = None

    logo_rect = logo.get_rect(midtop=(window.get_width() // 2, 4))
    menu_top = min(window.get_height() - len(menu_images) * 104 - 16, logo_rect.bottom + 8)
    menu_rects = [
        normal.get_rect(midtop=(window.get_width() // 2, menu_top + index * normal.get_height()))
        for index, (normal, _) in enumerate(menu_images)
    ]

    while True:
        clock.tick(FPS)
        for event in pygame.event.get():
            if event.type == pygame.QUIT:
                return False
            if event.type != pygame.KEYDOWN:
                continue
            if overlay:
                if event.key == pygame.K_ESCAPE:
                    overlay = None
                continue
            if event.key in (pygame.K_UP, pygame.K_w):
                selected_option = (selected_option - 1) % len(menu_images)
            elif event.key in (pygame.K_DOWN, pygame.K_s):
                selected_option = (selected_option + 1) % len(menu_images)
            elif event.key in (pygame.K_RETURN, pygame.K_KP_ENTER, pygame.K_SPACE):
                if selected_option == 0:
                    return True
                if selected_option == 1:
                    overlay = "options"
                elif selected_option == 2:
                    overlay = "credits"
                else:
                    return False

        window.blit(background, (0, 0))
        window.blit(logo, logo_rect)
        for index, ((normal, highlighted), rect) in enumerate(zip(menu_images, menu_rects)):
            window.blit(highlighted if index == selected_option else normal, rect)

        if overlay == "options":
            draw_title_overlay(window, "Opções", "Em construção", title_font, message_font)
        elif overlay == "credits":
            draw_title_overlay(window, "Créditos", credits_text, title_font, message_font)

        pygame.display.flip()


def main():
    pygame.init()
    window = pygame.display.set_mode((WIDTH, HEIGHT + DEBUG_HEIGHT))
    pygame.display.set_caption(f"Protótipo de Plataforma 2D - {VERSION}")
    clock = pygame.time.Clock()
    if not run_title_screen(window, clock):
        pygame.quit()
        return

    screen = pygame.Surface((WIDTH, HEIGHT))
    debug_screen = pygame.Surface((WIDTH, DEBUG_HEIGHT))
    font = pygame.font.SysFont("arial", 20)

    platforms, items = build_level()
    parallax_layers = load_parallax_layers()
    players = create_players()
    clouds = create_clouds()
    bushes = create_bushes()
    active_index = 0
    level_end = LevelEnd(*LEVEL_END, image_path=LEVEL_END_IMAGE, texture_mode=LEVEL_END_TEXTURE_MODE, rotation=LEVEL_END_ROTATION, texture_scale_x=LEVEL_END_TEXTURE_SCALE[0], texture_scale_y=LEVEL_END_TEXTURE_SCALE[1])
    score = 0
    camera_x = 0
    camera_y = 0
    end_reached = False
    last_transfer_time = -BARK_SWITCH_COOLDOWN_MS
    bark_area = None
    bark_area_timer = 0
    running = True

    while running:
        clock.tick(FPS)

        for event in pygame.event.get():
            if event.type == pygame.QUIT:
                running = False
            if event.type == pygame.KEYDOWN and event.key == pygame.K_r:
                platforms, items = build_level()
                parallax_layers = load_parallax_layers()
                players = create_players()
                clouds = create_clouds()
                bushes = create_bushes()
                active_index = 0
                level_end = LevelEnd(*LEVEL_END, image_path=LEVEL_END_IMAGE, texture_mode=LEVEL_END_TEXTURE_MODE, rotation=LEVEL_END_ROTATION, texture_scale_x=LEVEL_END_TEXTURE_SCALE[0], texture_scale_y=LEVEL_END_TEXTURE_SCALE[1])
                score = 0
                camera_x = 0
                camera_y = 0
                end_reached = False
                last_transfer_time = -BARK_SWITCH_COOLDOWN_MS
                bark_area = None
                bark_area_timer = 0

        dt = clock.get_time() / 1000
        for cloud in clouds:
            cloud.update(dt)
        pusher = next(
            (character for character in players if character.character_type == "character_2"),
            None,
        )
        for character in players:
            character.speed_multiplier = 1.0
        if pusher is not None:
            for platform in platforms:
                if isinstance(platform, MovingPlatform) and pusher.rect.inflate(8, 8).colliderect(platform.rect):
                    pusher.speed_multiplier = 0.35
                    break
        carrier_prev_pos = pusher.rect.topleft if pusher is not None else None
        back_area = get_back_area(pusher) if pusher is not None and pusher.state != "dead" else None
        back_platform = SimpleNamespace(rect=back_area, one_way=True) if back_area is not None else None
        for character in players:
            if back_platform is not None and character is not pusher and character.character_type in BACK_RIDER_TYPES:
                character.update(list(platforms) + [back_platform], dt)
            else:
                character.update(platforms, dt)
        if back_area is not None and carrier_prev_pos is not None:
            delta_x = pusher.rect.x - carrier_prev_pos[0]
            delta_y = pusher.rect.y - carrier_prev_pos[1]
            for character in players:
                if character is pusher or character.character_type not in BACK_RIDER_TYPES:
                    continue
                riding_back = (
                    character.on_ground
                    and character.rect.bottom == back_area.top
                    and character.rect.right > back_area.left
                    and character.rect.left < back_area.right
                )
                if riding_back:
                    character.rect.x += delta_x
                    character.rect.y += delta_y
        for platform in platforms:
            if isinstance(platform, MovingPlatform):
                platform.update(platforms, pusher, dt)
        for bush in bushes:
            bush.update(platforms)
        active_player = players[active_index]
        if active_player.bark_requested:
            bark_area = get_bark_area(active_player)
            bark_area_timer = 0.28
        active_index, last_transfer_time = transfer_control(
            players,
            active_index,
            pygame.time.get_ticks(),
            last_transfer_time,
        )
        player = players[active_index]
        bark_area_timer = max(0, bark_area_timer - dt)
        if bark_area_timer == 0:
            bark_area = None

        now = pygame.time.get_ticks()
        for character in players:
            if character.state == "dead":
                continue
            for item in items:
                if item.is_spike and character.character_type == "character_2":
                    continue
                touch_state = item.get_touch_state(character)
                touching = character.rect.colliderect(item.rect)
                can_apply_effect = item.consumable or not touch_state["was_touching"] or now - touch_state["last_effect_time"] >= NON_CONSUMABLE_ITEM_INTERVAL_MS
                if touching and can_apply_effect:
                    score = collect_item(character, item, score)
                    if item.consumable:
                        item.kill()
                    else:
                        touch_state["last_effect_time"] = now
                touch_state["was_touching"] = touching
        if player.state != "dead" and pygame.sprite.collide_rect(player, level_end):
            end_reached = True

        target_camera_x = player.rect.centerx - WIDTH * 0.45
        target_camera_y = player.rect.bottom - HEIGHT * 0.88
        camera_x = max(0, min(max(0, LEVEL_WIDTH - WIDTH), target_camera_x))
        camera_y = max(0, min(max(0, LEVEL_HEIGHT - HEIGHT), target_camera_y))

        screen.fill(SKY)
        draw_parallax(screen, parallax_layers, camera_x, camera_y)
        for cloud in clouds:
            if cloud.layer == "behind":
                screen.blit(cloud.image, (cloud.rect.x - camera_x, cloud.rect.y - camera_y))
        for bush in bushes:
            if bush.layer == "behind":
                screen.blit(bush.image, (bush.rect.x - camera_x, bush.rect.y - camera_y))
        for platform in platforms:
            screen.blit(platform.image, (platform.rect.x - camera_x, platform.rect.y - camera_y))
        for item in items:
            screen.blit(item.image, (item.rect.x - camera_x, item.rect.y - camera_y))
        for index, character in enumerate(players):
            if index == active_index:
                continue
            character.draw(screen, camera_x, camera_y)
        players[active_index].draw(screen, camera_x, camera_y)
        screen.blit(level_end.image, (level_end.rect.x - camera_x, level_end.rect.y - camera_y))
        for cloud in clouds:
            if cloud.layer == "front":
                screen.blit(cloud.image, (cloud.rect.x - camera_x, cloud.rect.y - camera_y))
        for bush in bushes:
            if bush.layer == "front":
                screen.blit(bush.image, (bush.rect.x - camera_x, bush.rect.y - camera_y))
        if SHOW_COLLISION_BOXES:
            draw_collision_boxes(screen, players, camera_x, camera_y, bark_area, back_area)
        draw_health_bars(screen, font, players)

        draw_debug_panel(debug_screen, font, score, player.animations.state)

        if not items:
            message = font.render("Voce coletou todos os itens!", True, TEXT_COLOR)
            screen.blit(message, (WIDTH // 2 - message.get_width() // 2, 100))
        if end_reached:
            message = font.render("FIM DA TELA", True, TEXT_COLOR)
            screen.blit(message, (WIDTH // 2 - message.get_width() // 2, 135))

        window.blit(screen, (0, 0))
        window.blit(debug_screen, (0, HEIGHT))
        pygame.display.flip()

    pygame.quit()


if __name__ == "__main__":
    main()
