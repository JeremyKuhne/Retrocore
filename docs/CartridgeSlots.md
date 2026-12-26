# ROM cartridge slots

The shared contract is in [`Retrocore.Core`](../src/Retrocore.Core/Machines/Devices). It is separate from mutable
media: a cartridge is ROM-only, always write-protected and never changed as media. It has no save or record formats,
save-back, journal or Undo; it does not implement or require `IMedium`. A machine can still own volatile board state,
but that state is not persisted by this contract: the MSX host keeps a cartridge's battery-backed RAM in the launch's
`cartridgeRam` file, and a second slot's in `cartridge2Ram`.

`IDevice.Id` names the physical slot, not the image: `cartridge` for C64, VIC-20, ColecoVision, MSX, ZX Spectrum, Atari ST, the PCjr's left slot, direct
CoCo and the 8-bit Atari's left slot; `cartridge2` for the second slot of the MSX's CX5M without drives, NMS 8250, FS-A1WX and FS-A1ST, and the PCjr's right slot; `rightCartridge` for the
Atari's right slot; `multiPakSlot1` through `multiPakSlot4` for CoCo's Multi-Pak. `CartridgeSlotIds` names these
constants. The CoCo row describing the CTS-selected ROM is not a replacement target. The ID stays stable across mounts
and rebuilt slots. `ICartridgeSlot.MountGeneration` is process-wide, shared with writable media drives, and changes
once on a successful insert, replacement or nonempty eject; failed changes and empty ejects leave it alone. An insert
replaces directly, without an intervening empty mount.

`CartridgeSlotCapabilities` advertises `Insert` and `Eject` independently. `LaunchOnly` excludes both runtime actions;
an initial cartridge can still be supplied at launch. `ResetRequired` can be fixed or conditional on the slot's
selection. `ICartridgeSlot.ResetRequired` is a pending requirement from a successful runtime change, not a reset
performed by Core: the caller acknowledges a reset that actually happened, optionally with the generation it was
requested for so a stale acknowledgement cannot clear a newer mount's requirement. An active/selected cartridge
requires reset; an unselected CoCo Multi-Pak slot need not. Failed replacement leaves the outgoing cartridge,
metadata, generation and any already-pending reset untouched. The PCjr's slots reset the machine themselves, by their contacts, so they never
ask for one: `CartridgeSlotCapabilities.ResetsMachine` says so, and `retro/device` then has the session follow the
reset as `retro/reset` does.

`CartridgeSlot<TCartridge>` owns the shared state. A machine supplies its own cartridge type and optional validation
and selection predicate; it owns bus mapping and any board state. The mount also carries optional board, source and
source-hash metadata. A source can identify an in-memory overlay separately from an image; Core does not read files
or compute hashes. `IDevice.Media` reports the mount's label and format with `WriteProtected: true` and
`Changed: false`.

The CoCo, Dragon, ColecoVision, MSX, ZX Spectrum, Atari ST and PCjr wire this contract through the hosts, DAP, Desktop's Machine pane and
VS Code's Drives view. Desktop's pane offers the change only while the machine is off, as the real cartridges were
changed. `retro/devices` gives `mountGeneration` even for an empty slot; a mounted cartridge also gives
`media.generation`.
`retro/device` accepts `generation` (or `mountGeneration`) for insert and eject and refuses a stale mount before the
machine acts. It returns `resetRequired` when a completed change still needs reset, and `resetOnChange` says whether a
change now would need one; `resetsMachine` says that a change resets the machine itself. `launchOnly` is explicit; such a slot offers no runtime Insert or Eject. `board`, `source`
and `sourceHash` describe the ROM without implying save-back.

Reset to Start sends the slot `id` and `generation` (also accepted as `mountGeneration`) to `retro/reset`. The host
checks and resets under one lock; a newer mount returns `outcome: "stale"` and is left untouched.

CoCo's direct port and each Multi-Pak slot have their own IDs. A disk controller or RS-232 Pak in a slot is
launch-only: it is never replaced through a ROM action. The CTS-selected Multi-Pak slot needs reset; an unselected
slot can change without it. Saved ROMs in every slot of an implicit Multi-Pak are fitted before boot. ColecoVision's
standard, MegaCart and X-in-1 ROMs can change live; a cartridge assembled
from several launch files is launch-only. A debugger-loaded Coleco program is an in-memory `overlay`: the host asks
for `discard: true` with that mount's generation before replacement, and never calls it a saved image.

The approved ROM-only policy keeps unsupported or volatile boards launch-only: C64 Action Replay and EasyFlash,
VIC-20 cartridges that add RAM, and split-file live replacement. C64, VIC-20 and Atari 8-bit wiring is separate; no
cartridge image is written back here.
