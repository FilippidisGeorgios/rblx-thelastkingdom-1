# The new map: eight places where there were nine

Decided on 30 December 2026, after the developer's words of that day: *the kitchens are not a perfect idea; take some areas out, put new ones in, join some two in one, make one big and beautiful game
out of something, something big with action; new ideas.* It replaces the table in [PartTwo.md](PartTwo.md) §1. How a place with a hunter is made: [Hunters.md](../systems/Hunters.md). How each hard thing here is
to be built: [NewMapHowTo.md](NewMapHowTo.md). **Second version**, the same day: read by one critic with a player's eyes and one with an engineer's, and the water tried in Studio.

## 1. The whole in ten lines

1. The train, the hill, the gate. An old toymaker at a fire: "Every toy you find, take it. You will need them." He gives you a torch, and goes on talking while you walk. A door shuts behind you; fifteen seconds
   later the candles of a long corridor go out, one after another, towards you.
2. **The Pest House.** Your flame is your life, and it leans away from what hunts you. (indoors, quick)
3. **The Drowned Yards.** The gate opens and there is a black lake where the castle's yards were. Roof to roof, plank to plank. (open, leaping; at the end a run)
4. **The Catacombs.** Silence. (under the ground, creeping)
5. **The Great Pit.** A hole as wide as the castle, a giant with a lamp at the bottom. Then powder, a blast, and a ride. (huge, action)
6. **The King's Wood.** Do not look away. (open, staring)
7. **The Weeping Rows.** Cover your light and listen. (narrow, whispering; at the end a run)
8. **The House of Mirrors.** What follows you is only in the glass. (closed, dizzy)
9. **The Throne.** The roof comes down on a King whom nothing hurts; then a table, a row of toys, and the whole story. (action, then tears)
10. Between them the camps, the only places to breathe. Count your friends there: twice in a run there is one too many.

A run is about an hour; so **the train remembers the farthest camp you have reached** and a party may begin there.

## 2. What becomes of the nine areas

| Old area | What happens to it |
|---|---|
| 1 Outer Ward (cut the ropes) | the task goes. The yard becomes **the Pest House**, one great roofed building from wall to wall, closed from the door on |
| 2 Stables (turn the winch) + 3 Kitchens (bell, cauldrons, cellar) | both tasks go. **Two in one: the Drowned Yards**, under one lake; the houses stay as islands, the wall between them has fallen into the water |
| 4 Catacombs | stays; the Embalmer comes in |
| 5 Smithy (ram, forge, mine) | goes whole. **The Great Pit**, dug out of its ground, open to the sky |
| 6 The King's Wood | stays |
| 7 The Rows (wake the mother) | half the houses stay, the task goes: **the Weeping Rows** |
| 8 Inner Ward (siege engine) | goes: **the House of Mirrors** |
| 9 Keep Steps (fight with a health bar) | the fight goes: **the Throne**, and the end of the story |

Why eight and not nine: two of the first three were yards with a task in them, and there the developer and their friend were bored. Joined and flooded they are one place nobody forgets. The numbers in the
code stay as they are (1, 2 with 3, 4 … 9); no player ever sees a number.

## 3. One rule each, and no fear twice

| # | Place | Hunter | The rule (one line, on the screen, on a wall, and shown once) | You move like this | Made of |
|---|---|---|---|---|---|
| 1 | Pest House | the Nurse, tall, veiled, without steps | *She fears fire. Do not let yours go out.* | from flame to flame, quickly | dark that closes in |
| 2 | Drowned Yards | the Drowned One: a wake, and at the end all of it | *It feels the water. Stay out of it.* | leap, balance, climb out, run | open black water |
| 3 | Catacombs | the Doctor; the Embalmer behind you | *He is blind. He hears.* | slowly, crouched, still | silence |
| 4 | Great Pit | the Overseer, twice as tall as a man, with a lamp | *His light turns you to stone. Hide.* | dash from cover to cover; then ride | height, a sweeping light |
| 5 | King's Wood | the Huntsman | *He moves only when nobody looks.* | walking backwards | being followed |
| 6 | Weeping Rows | the Weeping Women, seven of them | *Do not wake them. No light. Crouch.* | in the dark, by ear; then run | grief |
| 7 | House of Mirrors | your own shadow | *You can see it only in the mirrors.* | looking sideways as you walk | yourself |
| 8 | Throne | the King | *Nothing hurts him. Let him break himself.* | bait, dodge, let him charge | weight |

Laws for all of them:
- Nobody who hunts is hurt by a weapon. A touch is death at once, **and it costs little: whoever is alone wakes free at the last camp, always** (done on 2026-12-31: DeathSystem.md §7.1; until then it asked 100 gold, and a new player has none).
- Seven to ten of the common dead in a place, and in each they have something to do with the rule.
- **Outdoors every hunter must be seen: a mist** (`Lighting.Fog`, no Atmosphere) in which he is a dark shape; tried in the wood on 30 December, the best picture of the game so far.
- Every place has: a first showing that harms nobody, one loud minute, one second of quiet after it, and in that quiet **a toy and the framed picture beside it**.

## 4. The Drowned Yards (area 2 with 3: it stands where the kitchens were)

**Tried in Studio on 30 December, in a running game:** the lake over both yards costs one call of 8 thousandths of a second; any height of the water is possible, it sinks smoothly while you look, the houses rise out of
it with the light of their own fires on the water, the moon lies on it in a road of silver. It is the finest view of the castle. Whoever floats has the eyes 1.3 over the water; swimming is 14 a second. **Nobody can
climb out by themselves** (Roblox gives no way), and looking down dives: both are ours to make.

- **First three seconds.** The gate opens on a small dry court. Before you a dam of old planks and stone, eleven high, and water spurts through its seams at the height of your head. A stair. On top: a black lake 340 wide
  and 500 long between the walls of the castle, roofs in it, and at the far end two fires over a drowned arch. Line: **Open the sluices (0 of 2).** Note: "The way out is under the water."
- **The rule is shown.** On a raft forty studs off one of the dead sees you, comes, and steps into the water. Rings. From far away a wedge of ripples comes, faster than a horse. He is gone. "It feels the water."
- **The way.** Islands: the grooms' cottages, the tack room, the stables, the hay barn, the forge, the fallen wall, the bakehouse, the granary, the kitchen hall. Between them whatever floats: barrels, doors, hay, wagon beds. Wall
  tops and boards are 4 wide, gaps at most 5 for whoever only jumps, 8 for a run; a floating thing sinks a little under you, tilts, and will not bear you long (6 s; at 4.5 it is struck from below; it comes up
  again after 8). Planks lie ready at some gaps (E, 1.2 s): laid, they stay for everybody.
- **You fall, and you live**: whoever swims against anything climbs it, by themselves, in half a second (roofs too). Wherever you fall in, a dry edge is at most 16 away, and it needs four seconds to be there unless you woke it before.
- **The hunter.** You see only the wake, and hear it. It wanders in slow rings, goes to any splash (26 studs a second), and to anybody in the water (44). An arrow shot into the water, or a barrel pushed in, draws it away for 8 s,
  once in 15. The dead whom you knock off a roof are taken too.
- **The work.** Two sluices in the outer walls, one after the other (west in the first yard, far west in the second), each a wheel on a ledge: 12 s of turning for one, faster for two. It comes to the sound; when the wake is at the ledge a wave
  goes over it: **let go and crouch**, or be washed in. The first takes the water from 12 to 7: roofs become upper floors, wagons and walls come up, the way on is another way. The second takes it all.
- **The end.** The ground lies bare: mud, wrecks, pools. In the last pool lies what it was. It is long, white and very quick on its hands. **Run.** 280 studs to the gate; whoever only walks is caught just before it, whoever runs is not.
  The gate falls behind the last of you. An arm comes through the bars.
- **The guide.** A child's little boat with a candle drifts on the lake, always a few leaps ahead. At the end it lies in the mud on your way: the toy of this place.
- **Alone / friends.** Alone everything can be done. With friends: one turns, one watches the wake and calls "down!", one shoots arrows to lead it off.
- **Harder:** it wanders nearer, floating things bear you 4 s.
- **Why open water and not the flooded maze of the big order:** the Catacombs are a maze already, right after it; and a lake can be seen, let out, and run across. The maze's planks, barrels, wake and lures are all here.
- **New on Roblox:** a whole castle yard whose water you let out in steps, so that one place is three places; a monster that is only ripples until you yourself take its water away.

## 5. The Pest House (area 1)

The whole plan with its numbers: [designs/pest-house.md](designs/pest-house.md).

- **Ground.** Between the arrival and the first gate, wall to wall, one long roofed house of plaster and black timber; a bundle of straw on a pole over the door (that is how such houses were marked). One door. Inside: the washing room with a
  fire; a corridor of thirty candles; the great ward with rows of curtained beds; the linen room, a maze of hanging sheets; the still room with jars; the cold room with covered biers; the last door.
- **First seconds.** The door falls shut. Far down the corridor a candle goes out. Then the next. Then the next, towards you. At the edge of your torch she stands, veiled, twice as thin as a person, and does not come in. You step forward:
  **she steps back.** "She fears fire."
- **The rule, in your hand.** Your flame leans away from her, always: the torch is also the compass. It burns 25 s if you walk, 8 if you run (the wind eats it). Four fever fires, once lit, burn for good and light a torch again. Candles go out before her.
- **The work.** Carry fire: light the four fever fires. **Terror.** The sheets: your own torch throws shadows on them, and one shadow is not yours. **Action.** The third fire lit, a window breaks and the wind takes every torch at once, and the
  third fire with them: 110 studs in the dark to one candle beside the fourth.
- **Friends** light their torch at yours: "Mine is out! Here! Come here!" **The dead** lie in the beds; they rise when it is dark beside them and lie down again in the light.

## 6. The Catacombs

As they stand ([Catacombs.md](../systems/Catacombs.md)), with their frights, and **the Embalmer** from the second lever on: a mummy, from behind. **His dry linen rustles** at 14, 9 and 5 studs, a second and a half apart, before he may touch. Look at him for one second and he shrieks and runs, and the
shriek runs away with him: the Doctor follows him, not you. So the blind one makes you slow, and the other makes you turn round.

## 7. The Great Pit

- **Ground.** The whole of the fifth area dug out: a pit 230 by 180 and 42 deep, five ledges with timber galleries, cranes, ladders, rails. The gate opens on its rim.
- **Hunter.** At the bottom walks the Overseer, with a crystal lamp as high as the rim; its beam, 36 degrees wide, goes round the ledges like a lighthouse, 7 s a round, and stops when it hears something fall. Cover every 45 studs.
- **The rule.** In his light your picture turns grey and you slow; after 0.6 s you are stone. A friend breaks you free (3 s). Alone you break free yourself in 6 s, if he is not there first: he comes to fetch his statues.
- **The statues are your own:** you and your party, in stone, wherever one of you was caught (six at most). Nobody else's name or shape.
- **The work.** Three switches on the way down, thrown while a cart of black powder stands braked at the top. Pull the brake: the cart rolls, and you run ahead of it and hide from the lamp as you go. At the bottom, light the fuse. Run.
- **Action.** The blast brings half the pit down; his lamp burns red. **Into the carts:** a cut rope, a falling counterweight, and the cart is torn upwards round the pit, 22 seconds: duck under the beams. Out into cold air, and the quiet of the wood.

## 8. The King's Wood

As it stands ([Forest.md](../systems/Forest.md)), with its frights and its mist. With three players or more a watch-fire burns only 40 s, and all three must burn at once; alone as today.

## 9. The Weeping Rows

- Lanes of dead houses, no lamp lit. In them seven women sit and weep, each with her own voice. **You cover your lantern (F)** and go by ear: where one weeps you know where she is. When she stops weeping, she has heard you: do not move. Each can also be *seen*:
  a pale veil at 20 studs, shaking; still when she listens (nobody needs ears to play this).
- Light, a run beside her, or a blow wakes her. She takes only the one who woke her, at 23 studs a second. A door shut in her face (E) ends it.
- **The work, one choice.** The rope of the gate runs through the lanes, and on it hang the three house bells. Tie them, one by one (2 s each), and pull in silence; or pull now and run: every bell you did not tie wakes two. Either way it ends in a run.
- **One of them is not dead.** An old woman walks through the lanes with a loaf and a covered light, humming. You have learnt to hide from such. She stops at a door, leaves the loaf beside a toy, and goes. At the end you are told who she was.

## 10. The House of Mirrors

- A roofed hall of crossings. At each of seven stands a great cracked mirror that shows both ways ahead; and they are **true mirrors**: behind the frame stands the same corridor built the other way round, with your own body in it.
- What waits for you is in the glass only: a black thing of your own shape stands in one of the two ways. Look, and take the other. Dawdle for 6 s and it changes sides.
- **The work.** Seven crossings. At three of them the mirror must be broken with the sword; each breaks with a scream, and in the next your reflection no longer does what you do.
- **Terror.** Your reflection stops, turns, and looks behind you.

## 11. The Throne

- A great hall, twelve pillars, a roof. The King has his back to you. No bar of health. Blows ring off him.
- He scrapes the stone for 1.2 s, then charges, 40 studs a second, in a lane 8 wide. Stand before a pillar and leave it late: it breaks, a part of the roof falls on him, for five seconds he kneels, a plate hangs loose: **tear it off (E, 1 s)**, and he says something he remembers.
  Three times. Each time more sky is over you, and it grows light.
- What falls from him at last is a key. The small door behind the throne. A room, a table, a chair for a child.
- **The end of the story**: §13. You hand over the toys one by one; 70 seconds in all.

## 12. What goes through all places

- **One too many.** At the camp after the third place and after the sixth there may be one more of you than there should be, with the shape and the name of one of you. "One of you is not one of you." Twenty seconds; everybody walks up to one and holds the light to their face (E). Right: there is no face,
  and he runs. Wrong: three seconds of dark, and he is gone. Nobody dies of it. Alone, you find yourself sitting there, once, with your back to you. (This is the Face Thief; a place of his own would only work with friends.)
- **The train remembers** the farthest camp: a party can begin there with the toys it has. Built third, not last: whoever dies in the Pit must not play an hour again.
- **Light**: torch in 1, moon in 2, lantern from 3 on, covered with F from 6 on. **Heart, mending, tint**: as they are.
- **A second run is another one**: which bed is empty, which floating things, which lane, which pillar holds; the frights that you have seen do not come again soon.
- Left out: the player's real voice, statues and names of strangers, a Thief who follows you into the next place.

| # | The toy (on the way, after the danger) | What it says: "Papa..." and breaks off. At the last table, the rest |
|---|---|---|
| 1 | a lamb of rag | she fears fire. Do not let yours go out. |
| 2 | a little boat | it feels the water. Stay out of it. |
| 3 | a clay bird that whistles | he is blind. He hears. |
| 4 | a wooden knight | his light turns you to stone. Hide. |
| 5 | a wooden owl with round eyes | he moves only when nobody looks. |
| 6 | a rattle, wrapped in a cloth | do not wake them. |
| 7 | a puppet with two faces | you can see it only in the mirrors. |
| 8 | a crown of wood | nothing hurts him. Let him break himself. |
| 9 | the wooden horse: **the old man at the gate has it** ("Not this one.") | |

## 13. The story, in the order of the places

**Locked on 31 December 2026 in [Story.md](../Story.md)**, out of the three drafts in `designs/`; where this section says something else, that page is right. Its heart: in every place a child's voice in a toy says "Papa..." and breaks off. At the last table you hear the rest, and it is **word for word the rule that kept you alive**: "Papa... it feels the water. Stay out of it."
A boy of eight went after his father to the war and left him the safe way, toy by toy. The father never came. The boy is the old toymaker who sent you in, and who has made toys for forty winters. The sister he never knew of has waited with the table. The mother's candle is still warm: she went out this very night; you hid from
her in the Rows.

## 14. Order of building

1. Catacombs and wood finished in Studio (done on 30 December, but for a few frights nobody has looked at).
2. **The Drowned Yards**: the developer named the place of the kitchens first, and the water has been tried. 3. **The Pest House** beside it: other files, and the first place every player sees. 4. The train that remembers, and waking free when alone.
5. The Great Pit. 6. The Weeping Rows. 7. The Mirrors. 8. The Throne and the end. 9. One too many; the Embalmer. 10. Toys, pictures, voices, films, the book.

**A good first evening** ends after the ride out of the Pit: until then every ten minutes something happens that nobody has seen before.
Each: numbers and words, the brain with its spec, the builder, the trial, the screen, its own check offline, then Studio with photographs.

**Worth asking an upload for, when the time comes:** a face for the Nurse's veil and one for the Drowned One, a body for the Overseer, the child's voice, the weeping, the eight toys. Until then: what is on the shelf.
