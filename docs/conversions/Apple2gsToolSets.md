# The Apple IIgs's tool sets in ROM 03: conversion log

ROM 03 has tool sets that ROMs 00 and 01 load from a system disk, in banks `$FC` and `$FD`. Five of them have their
source in `src/Retrocore.Machines.Apple2/Roms/System/`, each a root file with a folder:

| Source | Tool set | Bank `$FC` |
| --- | --- | --- |
| `Apple2gsLineEdit.asm` | 20, LineEdit | `$4765`-`$6655` |
| `Apple2gsDialogManager.asm` | 21, the Dialog Manager | `$6656`-`$9381` |
| `Apple2gsScrapManager.asm` | 22, the Scrap Manager | `$9382`-`$9E1D` |
| `Apple2gsFontManager.asm` | 27, the Font Manager | `$9E1E`-`$CB52` |
| `Apple2gsListManager.asm` | 28, the List Manager | `$E701`-`$FAEA` |

They are written by the SDK from the ROM's bytes; no Apple listing of them is known. `Apple2gsToolSetSourceTests` checks
them by SHA-256, and against the dump when it is there. `Apple2gsToolSetTests` starts the tool sets on ROM 03 and calls
functions of each.

Documents: the *Apple IIgs Toolbox Reference*, volumes 1 to 3, called the guide here, for the functions, their
parameters, errors and records; the *GS/OS Reference*, volume 1, for the calls of the operating system.

## Decisions

- N1. ROM 03 only. A tool set that a system disk loads on another ROM is Apple's software, not the ROM's.
- N2. A function has the guide's name. Other routines have Retrocore's.
- N3. A function's parameters are constants of its procedure, as their offsets on the stack or in the direct page that
  it makes of its stack frame. A routine that works in its caller's frame names the caller's constants, as in
  `ListDefinition::Top`.
- N4. A routine that ends with `rts` to an address from a table has that table as words, `TextDraw - 1`.

## Found in the code

What `Apple2gsToolSetTests` shows is marked (tested). The rest is from reading the code.

LineEdit:

- Drawing a line with its text in the middle or at the right moves the sides of the rectangle in the edit record, and
  those that the program gave are lost: with `LESetJust` back to the left, the text stays where it was (tested).
- `LENew` gives the block for the text the size that is in X, where the limit should be: `txa` stands for `tax`. X has
  what `NewHandle` left there, which is over 256 with a limit of 20 (tested). No call makes the block larger.
- `LETextBox` with no characters does not erase the rectangle, and takes as many bytes of parameters off the stack as
  the last call that locked an edit record had. `LETextBox2` gives part of an address as an error for an empty
  rectangle, and after an error of its first `NewHandle` calls it puts wrong fields back in the port.
- `LETextBox2` has changes for `Q` and `R` in its text that the guide does not list.

The Dialog Manager:

- `DialogSelect` loses an arrow key with Apple, which moves the caret to the start or the end of the line: where it
  means the key it reads the event's kind (tested). `ModalDialog` has its own code, which reads the key.
- `DialogStartUp` does not come back when the tool set is active already: its error `$1501` ends the call with the user
  ID still on the stack.
- `DialogStartUp` does not look at the error of `NewHandle`. `GetNewModalDialog` and `Alert` do not look at the errors
  of the items that they make from a template.
- Function `$1D` makes a control of the program's an item of its dialog. The guide does not have it.
- The definition procedure of a picture does nothing.

The Scrap Manager:

- `ScrapReset` starts the tool set again with what `SetWAP` left in the registers as its work area, so the work area
  pointer is no handle and `PutScrap` gives the Memory Manager's error `$0204` (tested). Control-Reset does this too.
- `GetScrap` leaves the table locked when there is no scrap of the type, or no room for it. `UnloadScrap` leaves its
  file open after an error.
- `UnloadScrap` does not end for data of more than 65,535 bytes, but for an error: it stores the count of a part in the
  high word of the bytes that are left. `LoadScrap` reads such data in parts, but all to the same place in memory.
- `PutScrap` does not come back when there is no memory for a new entry's block: it leaves the 4 bytes for the handle on
  the stack.
- `PutScrap` and `GetScrap` go on after an error in reading the scrap's file.

The Font Manager:

- `FMStartUp` loses the error of `NewHandle`, and gives what the call left as its result instead. It loses an error in
  reading the fonts' folder too, and gives 0 or an older error without its lists. `FixFontMenu` gives `$24` for any
  error.
- When the list of fonts cannot grow for a scaled font, the routine that adds it takes its own return address off the
  stack.
- The routine that scales a font does not look at the error of `NewHandle` for its two lines, and fails when the second
  of them starts in the next bank. For an image of a whole number of 64 KB it clears 64 KB more.
- The width that a character of the ROM's font may reach is only stored when the lists are made from the fonts' files,
  not when they come from `FONT.LISTS`.
- When a family does not have the chosen size, `ChooseFont` selects the member whose number is the family's last size,
  which can be after the end of its list.
- A port's font with bit 15 of its high word set is the handle of a block that has the font's handle 10 bytes in. The
  guide does not say so.
- Two tables of rectangles and styles, a routine that unlocks the buffer and a string of the dialog are not used.

The List Manager:

- `NewList2` compares the wrong register with `$FFFFFFFF`, which means no change, for the routine that draws a member.
- With a member's text as a handle or a resource, the code that reads it stores the attributes of the handle back as
  they are.
- The guide has inactive members, bit 5 of the flags, show dimmed and never be selected. Only bit 6, disabled, dims a
  member, and a click selects an inactive one unless bit 6 of the list's type is set, which the guide does not have but
  the technical notes do.
- A program's routine can give a pointer to the member's text instead of drawing it.
