# Papers, and the "E" (0.65.0, 2026-12-27)

## 1. What is written

The developer: the texts are too many and too long, the letters tiny, the paper cannot be read. Pictures should carry the story (`Album.md`).

- **At most three short lines on a paper** (the table of the Catacombs has four). One thought to a line, a point before each. Under ten words.
- Letters are **black, on cream papyrus**, with air between the lines. On a sheet of 800 units: heading 62, text 46, signature 36; the sheet takes 90% of the screen's height, so on a 1080 screen a
  text letter is about 55 pixels.
- Green "Keep it" for something you take with you, bordeaux "Put it back" for the rest. `E` closes it too.
- The same sheet everywhere: letters in the castle, old pictures, the journal in the lobby's chapel (`Client/UI/DocumentUi`, `DocumentController`). The paper itself is drawn by
  `node tools/ui/paper.js`.
- The words are in `configs/Pages`, `configs/Trials`, `configs/Catacombs`, `configs/Forest`. A line that begins with "- " is a point.

## 2. When the "E" shows (`configs/Prompts`, `Shared/PromptRule`, `Client/Controllers/PromptController`)

Roblox's own way fails twice in first person: right at a table its mark is under your eyes, off the screen, so the E goes out just when you come near; and it shines through
walls. So every prompt is kept shut on each player's machine, and the game opens **one**, the best:

- **30% nearer** than it was made for (never less than 4.2 studs);
- only when the thing is **before you or slantwise before you** (58 degrees; 80 when it is at your chest);
- **never through a wall**: a line from the eyes to the thing must be free;
- it is there when you stand **right at** the thing.

A prompt may carry an ObjectValue `Thing`: the model it belongs to, which then never counts as a wall before itself (a tree's own trunk hid its E from three sides).
A thing that must be used from farther carries the attribute `Reach`.
