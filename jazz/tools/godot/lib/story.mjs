// A small room that plays, made from an empty project with these tools alone: the example that shows how they go together.
// help tool=story prints it, and tests/story.test.mjs makes exactly this room, walks through it and looks at it; so it can not grow old.
//   STORY.files     what the writer writes with his own hands first: scripts here, pictures by any means
//   STORY.steps     [{ why, tool, op, args }]

const HERO = `class_name RoomHero
extends CharacterBody2D
## Walks with left and right, and jumps. Its origin is between the feet.

@export var speed: float = 90.0
@export var leap: float = 260.0

@onready var body: AnimatedSprite2D = $Body


func _physics_process(delta: float) -> void:
	velocity.y += 800.0 * delta
	velocity.x = Input.get_axis("left", "right") * speed
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = -leap
	if velocity.x != 0.0:
		body.flip_h = velocity.x < 0.0
	body.play("run" if velocity.x != 0.0 else "idle")
	move_and_slide()
`;
const DOOR = `class_name RoomDoor
extends StaticBody2D
## Goes up once when somebody steps on its plate. The scene connects the signal of the plate with open().

var is_open: bool = false

@onready var moves: AnimationPlayer = $Moves


func open(_who: Node2D) -> void:
	if not is_open:
		is_open = true
		moves.play("open")
`;

const step = (why, tool, op, args) => ({ why, tool, op, args });
const rect = (width, height) => ({ new: 'RectangleShape2D', size: [width, height] });

export const STORY = {
  files: { 'hero.gd': HERO, 'door.gd': DOOR },
  pictures: { 'art/tiles.png': '8 x 3 tiles of 16 px, 0 to 15 the ground, 16 a plank', 'art/hero.png': '6 cells of 16 x 24 px: 2 idle, 4 run', 'art/door.png': '16 x 32 px' },
  steps: [
    step('Pixels stay sharp, and the layers get names.', 'project', 'set', { values: {
      'application/config/name': 'One room', 'display/window/size/viewport_width': 320, 'display/window/size/viewport_height': 180, 'display/window/stretch/mode': 'viewport',
      'rendering/textures/canvas_textures/default_texture_filter': 'Nearest', 'layer_names/2d_physics/layer_1': 'world', 'layer_names/2d_physics/layer_2': 'hero' } }),
    step('The keys.', 'project', 'input_set', { action: 'left', keys: ['left', 'a', 'pad_left_x-'] }),
    step('', 'project', 'input_set', { action: 'right', keys: ['right', 'd', 'pad_left_x+'] }),
    step('', 'project', 'input_set', { action: 'jump', keys: ['space', 'pad_a'] }),
    step('What is in the sheet? It says the size of the cells and where the feet are.', 'asset', 'slice', { path: 'art/hero.png' }),
    step('The moves of the hero.', 'resource', 'frames', { path: 'art/hero.tres', sheet: 'art/hero.png', size: [16, 24], moves: { idle: { cells: '0-1', fps: 3 }, run: { cells: '2-5', fps: 10 } } }),
    step('The hero: the picture hangs above the feet, the shape is a little smaller.', 'scene', 'new', { path: 'hero.tscn', type: 'RoomHero', name: 'Hero', steps: [
      { do: 'set', node: '.', set: { collision_layer: ['hero'], collision_mask: ['world'] } },
      { do: 'add', type: 'AnimatedSprite2D', name: 'Body', set: { position: [0, -12], sprite_frames: 'art/hero.tres', animation: 'idle' } },
      { do: 'add', type: 'CollisionShape2D', name: 'Shape', set: { position: [0, -10], shape: rect(8, 20) } }] }),
    step('The door, and how it opens.', 'scene', 'new', { path: 'door.tscn', type: 'RoomDoor', name: 'Door', steps: [
      { do: 'add', type: 'Sprite2D', name: 'Body', set: { position: [0, -16], texture: 'art/door.png' } },
      { do: 'add', type: 'CollisionShape2D', name: 'Shape', set: { position: [0, -16], shape: rect(10, 32) } },
      { do: 'add', type: 'AnimationPlayer', name: 'Moves' }] }),
    step('', 'animation', 'make', { path: 'door.tscn', name: 'open', tracks: [
      { node: 'Body', prop: 'position', keys: [[0, [0, -16]], [0.5, [0, -46], 'in']] },
      { node: 'Shape', prop: 'disabled', keys: [[0, false], [0.35, true]] }] }),
    step('The tiles: # joins its neighbours, - carries from above.', 'tiles', 'set_make', { path: 'art/tiles.tres', sheet: 'art/tiles.png', layer: 'world', signs: { '#': { cells: '0-15', terrain: 'ground', solid: true }, '-': { cells: 16, oneway: true } } }),
    step('The room. The answer says where the marks H, P and D stand.', 'scene', 'new', { path: 'room.tscn', name: 'Room' }),
    step('', 'tiles', 'paint', { path: 'room.tscn', tileset: 'art/tiles.tres', joined: true, marks: 'HPD', rows: [
      '####################',
      '#............#.....#',
      '#............#.....#',
      '#............#.....#',
      '#...---......#.....#',
      '#............#..--.#',
      '#........--..#.....#',
      '#............#.....#',
      '#..................#',
      '#.H.....P....D.....#',
      '####################',
      '####################'] }),
    step('Hero, door and plate go to their marks; the plate tells the door through its signal.', 'scene', 'edit', { path: 'room.tscn', steps: [
      { do: 'instance', scene: 'door.tscn', at: 0, set: { position: [216, 160] } },
      { do: 'instance', scene: 'hero.tscn', set: { position: [40, 160] } },
      { do: 'add', type: 'Area2D', name: 'Plate', at: 0, set: { position: [136, 160], collision_layer: 0, collision_mask: ['hero'] } },
      { do: 'add', type: 'CollisionShape2D', in: 'Plate', name: 'Shape', set: { position: [0, -2], shape: rect(12, 4) } },
      { do: 'add', type: 'ColorRect', in: 'Plate', name: 'Look', set: { position: [-7, -3], size: [14, 3], color: '#e8a33d' } },
      { do: 'connect', node: 'Plate', signal: 'body_entered', to: 'Door', method: 'open' }] }),
    step('It is the main scene, and nothing is broken.', 'project', 'set', { name: 'application/run/main_scene', value: 'res://room.tscn' }),
    step('', 'scene', 'check', {}),
    step('', 'animation', 'check', {}),
    step('', 'project', 'broken', {}),
  ],
};

export function told() {
  const lines = STORY.steps.flatMap((s) => [...(s.why ? [s.why] : []), `  ${s.tool} ${JSON.stringify({ op: s.op, ...s.args })}`]);
  const files = Object.entries(STORY.files).map(([path, text]) => `--- ${path}\n${text}`);
  return ['A room to play, made from an empty project.godot: every call, in this order. Then start the game and look at it.', `First, by your own hand: the pictures ${Object.entries(STORY.pictures).map(([p, w]) => `${p} (${w})`).join(', ')}, and two scripts, at the end of this text.`, ...lines, ...files].join('\n').trimEnd();
}
