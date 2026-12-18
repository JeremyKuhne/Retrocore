# ColecoVision

[`ColecoVisionMachine`](../src/Retrocore.Machines.Coleco/ColecoVisionMachine.cs) runs the Z80, OS7, video, sound and
two controllers. Its cartridge is at `$8000-$FFFF`. Standard ROMs up to 32 KB, MegaCart banked ROMs and X-in-1
multicarts are ROM-only: they can be inserted, replaced or ejected in Desktop's Machine pane and VS Code's Drives view.
A change says **reset to start**; it does not reset silently or write the image back.

A launch's `cartridge` can be one `.col`, `.rom` or `.bin` file, or an ordered list of files put together as MAME's
software list splits them. A split-file mount is launch-only: the slot says so and offers no live Insert or Eject.
Restart with another launch configuration to change it. A single-file mount keeps its path and hash for stale-target
checks; a failed candidate leaves the old cartridge in place.

A debugger program loaded at `$8000` is an in-memory overlay, distinct from an image. Replacing or ejecting it asks to
discard that overlay for its mount generation. It is never described as a saved image. The existing debugger refusal
to load a program over a bank-switching cartridge remains.

The shared [cartridge contract](CartridgeSlots.md) describes the DAP fields and reset policy. The
[Coleco Adam backlog](backlog/ColecoAdam.md#2-the-colecovision) has the hardware and ROM provenance.
