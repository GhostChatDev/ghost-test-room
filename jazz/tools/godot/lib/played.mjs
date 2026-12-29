// `game` as it was really used once: the new game of `studio new side-action`, played to its goal. The help shows it, and tests/played.test.mjs plays it,
// so it can not grow old. [the words typed after "game", what the answer said, what was thought then]
export const STORY = [
  [['start'], '[step 1; game/main.tscn]', 'state shows the actions, a shot the title: "press jump".'],
  [['input', 'tap jump', 'show=scene.mode'], 'scene.mode = 1', 'It plays. shot and get foe#2.position: a block at x 744, a foe behind it.'],
  [['until', 'hero.position.x > 690', 'do=hold right'], 'True after', 'Before the block.'],
  [['until', 'hero.on_floor and hero.position.x > 820', 'do=hold jump for 20', 'show=hero.hp,foe#2.st'], 'foe#2.st = "warn"', 'Over it, and the foe lifts its arm: cut first.'],
  [['step', 'n=110', 'do=release right,tap attack at 2,tap attack at 14,tap attack at 26,tap attack at 50,tap attack at 62,tap attack at 74,tap attack at 86,tap attack at 98', 'show=hero.hp,foe#2.hp'], 'foe#2.hp = 6', 'It had 18 and flies far. The hero lost nothing. strip around=hero shows which cuts hit.'],
  [['until', 'hero.position.x > 1330', 'n=200', 'do=hold right,hold jump at 2 for 20,tap dash at 24', 'show=hero.hp'], 'hero.hp = 12', 'Past the next one: a jump, and a dash at the top of it.'],
  [['until', 'hero.on_floor and hero.position.y < 500', 'n=90', 'do=hold jump at 1 for 24,release right at 14', 'show=hero.position'], 'Vector2(1402, 432)', 'On the plank in the corner.'],
  [['until', 'hero.st == "wall"', 'n=60', 'do=hold right,hold jump at 1 for 20', 'show=hero.position'], 'Vector2(1402, 297)', 'It hangs on the wall.'],
  [['until', 'hero.on_floor', 'n=90', 'do=release right,hold jump for 20,hold left at 6', 'show=hero.position'], 'Vector2(1218, 240)', 'Off the wall and up. left stays held.'],
  [['until', 'hero.position.x < 1090', 'n=90'], 'True after', 'Another foe is near.'],
  [['until', 'hero.position.x < 760', 'n=200', 'do=hold jump at 1 for 20,tap dash at 20', 'show=hero.hp'], 'hero.hp = 12', 'Over it, to the edge. The light is far below on the left.'],
  [['until', 'scene.mode == 3', 'n=200', 'do=hold jump at 5 for 24,tap dash at 31'], 'True after', 'Won. A shot says "you are there".'],
  [['record', 'tests/played/won.json'], 'tests/played/won.json', 'From now on replay tells whether a change of the rules still lets it be won.'],
  [['stop'], 'stopped', ''],
];

const typed = (word) => (/[\s><"$#]/.test(word) ? `'${word}'` : word);
export const told = () => STORY.map(([words, seen, thought]) => `  game ${words.map(typed).join(' ')}\n      ${[seen, thought].filter(Boolean).join('   ')}`).join('\n');
