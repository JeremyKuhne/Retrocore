# Backlog: the memory viewer and editor

Status: **built, but for the later steps.** Retrocore Memory's bytes, labels, snapshots, RAM search, listing, inspector,
map and editing are done ([Memory views](../Memory.md)). What is left is below, in order.

## 1. Access tracking

Know when each byte was last read, written and executed, and by which PC:

- the inspector's **history** of a byte: its last read, write and execute, each with the PC that did it, its label and
  the cycle, and **Go to** for the PC;
- the map bar as a **heat map**, each address lit by reads, writes and execution;
- bytes that change while the machine runs **fading** out over a second, as Mesen's do.

It costs time on every bus access, which the core is tuned to avoid ([CoreOptimization.md](../CoreOptimization.md)), so it
is off until a view asks for it, per address space, and costs nothing when off. Whether it is a separate bus path or a
hook in the existing one is decided with measurements. A `retro/memory/track` request turns it on or off for a space.

## 2. Structures

Overlays that lay named fields over memory, colored in the bytes and listed in the inspector:

- **Built in:** the stack page, with return addresses found and labeled; the BASIC program, with each line's link,
  number and listing; BASIC's variable tables; DOS 3.3's VTOC and file buffers; vectors such as `$3F0`-`$3FF` and the
  6809's at `$FFF0`.
- **From source:** a `.struct` in a native or ca65 source becomes a type that can be laid at any address.

## 3. Larger spaces

The CoCo 3's 512K behind its MMU, the Apple III's extended addressing and the Model 4's 128K exceed 64K. A physical
space, as MAME separates logical and physical addresses, would name these, such as `phys:0x1A000`, with the map bar
showing the MMU's current mapping onto it. Larger spaces are searched by the debug host rather than in the webview,
which keeps a whole 64K space.

## The bytes

- **Column groups** of 1, 2 or 4 bytes, shown as hex, decimal or signed in the CPU's byte order. The grid shows single
  bytes in hex.
- **Markers** beside the bytes for the PC, the stack pointer, breakpoints and data breakpoints. Only the listing shows
  breakpoints.

## Hovers on keyboard focus

The editor's hovers show for the mouse only. VS Code's own also show when an item gets keyboard focus. The editor's
buttons, toggles and fields should too, after the same delay on focus, and hide on blur, Escape or a key that acts.
