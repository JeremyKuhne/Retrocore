# The Apple IIgs's Memory Manager, RAM disk and Memory Peeker: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsMemory.asm` and its folder: the Toolbox's tool set 2, the disk in RAM
that SmartPort uses, and the Memory Peeker desk accessory: bank `$FF` of ROMs 00 and 01, `$0000`-`$1BFF`, and ROM 03's
bank `$FC`, `$0000`-`$1AE6`. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there. `Apple2gsMemoryToolTests` calls the
tools in the ROMs, through the Toolbox's dispatcher, and `Apple2gsSmartPortFirmwareTests` reads the RAM disk's
directories.

Documents: the *Apple IIGS Toolbox Quick Reference* (1989) and *Toolbox Reference*, volume 1 (1988), for the functions,
their arguments, attributes and errors; volume 3 (draft of 1989) for what later versions add; IIGSFR87 (the *Apple IIGS
Firmware Reference*) for SmartPort's commands and the vectors; Apple II technical note IIgs #57 and the notes on
routines that run when memory is short.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`.
- N2. The functions have Retrocore's names. A comment starts with the Toolbox's.
- N3. A function's page zero is on the stack, so its names in `Equates.asm` are offsets from the page.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last part has what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

The Memory Manager:

- ROM 00 purges no block to make room for a new one: `NewHandle` gives `$0201`. ROM 01 added that code. It purges the
  blocks of level 3 first, then level 2, then level 1. With one of level 3 go the others of level 3 that its owner has.
- A handle that `DisposeHandle` freed is still valid for `CheckHandle`, as it is in the list of free handles. It has no
  address.
- `NewHandle` with a fixed address in the screens of bank `$E1`, and the attribute that keeps a block off them, makes
  the block after them, at `$A000`, and gives no error.
- When a new block needs a purge and the purge list was empty before, the code writes over `$0C`-`$0F` of bank 0. ROM 03
  does so too.
- After it purged a block of level 3 it looks at the wrong half of the count of bytes that it still needs, so it can
  stop too early or purge too much.
- The first 51 handles are in the Memory Manager's own data. More come in tables of 51, each a block, whose first handle
  is the table's.
- `SetHandleSize` can move a locked block that must be in one bank: up to the next bank, when it does not fit in its
  own and the gap goes on there.
- `$E116B4` is a jump that a program can change, to a routine that frees memory when purging did not. The ROM's own
  frees nothing.

The RAM disk:

- Beyond its smallest size it gets memory as its blocks are first read or written: 16 KB for each 32 blocks.
- When there is no memory left, the block's number takes the place of the error `$27`, so for block 0 the command ends
  without an error.
- Its directory depends on what runs when a program first uses it: Pascal's when the byte at `$BF00` is
  0, and ProDOS's otherwise. A machine that looks for a disk to start from makes Pascal's in ROMs 00 and 01, and
  ProDOS's in ROM 03. The volume's name is `RAM5` in both.
- A SmartPort command `$0A`-`$3F` or `$4A`-`$FF` returns to the wrong place. SmartPort itself does not pass one on.

The Memory Peeker:

- The total that it prints for a list covers the `=` before it.
- It does not show the total of the free memory when that is a whole number of banks, because its test for 0 leaves out
  the byte with the bank.

ROM 03:

- It has three functions more: `AddToOOMQueue`, `RemoveFromOOMQueue` and `RealFreeMem`. `NewHandle` asks the queue's
  routines, to which `$E116B4` leads, before it purges anything and again when that and moving blocks were not enough.
- When there is no room after all the steps, and a routine says at the last one that it freed enough, the search goes on
  after the last step and `NewHandle` does not return. `Apple2gsMemoryToolTests` checks this.
- The RAM disk is one block of its largest size setting from the start, and the setting of the smallest size does not
  count. A wrong SmartPort command gives an error correctly. Without the disk every block gives the error `$2D`, so
  the lost error of block 0 does not happen.
- `SetHandleSize` reads the block's address again after it looked for room. ROM 01 can copy from the block's old place
  when compaction moved it.
- `PurgeAll` with owner 0 takes the blocks of all owners. The comparison of types is by bits: type `$3` also finds type
  `$7`, and type 0 finds any type.
- `DisposeAll` for the caller's own number does nothing.
- It keeps the handle that the last search for a block that can move gave a place to, and starts the next such search
  there. It keeps the same for blocks that cannot move, but no search uses it.
- The Memory Peeker prints the gaps between blocks on lines of their own. A key stops the list and starts it again, and
  Escape ends it.

### ROM 00

- The reset puts no handle in the free list as `DropHandles` unlinks it, so the handles of the programs before are lost.
- The reset's test of a handle that `MarkHandles` marked looks at the wrong half of its owner. When a table of handles
  has none of the system's, the table should go too, but the code marks its second handle in place of its own. So it
  goes only when its own owner is a program's, and one that was made for a block of the system's stays.
- A handle's purge level stays on while `SetHandleSize` looks for room. As nothing is purged for that, it does no harm.
- A new table of handles has the owner of the block that needed it.
- A call to the RAM disk clears the low byte of the count of bytes that it gives.
- `MMShutDown` does nothing.
