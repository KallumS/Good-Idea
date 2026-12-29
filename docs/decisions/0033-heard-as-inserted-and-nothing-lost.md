# 0033. An idea is heard as it is inserted, and nothing fails in silence

Taken 2026-12-29. Stands. Changes [0029](0029-play-with-reaper-and-the-export-folder.md)
on where playing along starts and on the edit cursor.

## Context

Another service reviewed the code. Its bugs were reproduced here against the
mocked REAPER, and more turned up beside them. The musician asked for all of
them fixed, with tests and no new features.

## Decision

- **One note-off for every note-on.** A Measure on Tracks has every part on
  channel 1, so 97 ideas in 100 struck a key already down and let it go once.
  A key is now let go before it is struck again, and stays down for the longest
  note on it. The review suggested a channel per part for the preview; an
  instrument listening only to channel 1 would then lose the chords and bass.
- **Nothing plays while REAPER records**, however it was started, and recording
  begun during an audition stops it. The window says why.
- **Start at**: Edit Cursor (the default) or Start of Bar, for Insert and Play
  with REAPER alike. Before, Insert used the cursor and playing along its bar.
  The cursor is the default because it leaves what Insert does unchanged.
- **A click on the roll leaves the edit cursor** where it was. It moved with
  the play position before, and Insert then put the idea in the wrong place.
- **An insert goes in whole or not at all**, counted from the take itself, and
  the undo step and the screen are let go even after an error. An export whose
  write or close fails says so, and its half a file is removed.
- **Back and forward restore the whole idea**: number, settings, swing and time
  signature. A number typed over an idea is an entry of its own.
- **No pitch over itself in a part.** The last note of a triplet could run into
  the same pitch on the next sixteenth; it is now cut there. The same drum
  twice at once is one stroke.
- **Bars under a quarter note** (3/16, 1/8) are as long as they say. A bar of
  one beat has no fill: in 1/4 one was written past the end of the bar.

## Consequences

- An idea number gives the same music as before, but for those trimmed or
  doubled notes, and bars of a quarter note or less.
- Metres that do not divide into sixteenths (5/32) are still rounded: the engine
  counts in sixteenths.
- `gi_idea.lua` changed, and Kalibre, Noterator and Miderator carry copies of
  it: they have these fixes once they copy the file across.
- Not yet tried inside REAPER, above all putting the edit cursor back after a
  click on the roll.
