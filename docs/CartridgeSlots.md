# ROM cartridge slots

The shared contract is in [`Retrocore.Core`](../src/Retrocore.Core/Machines/Devices). It is separate from mutable
media: a cartridge is ROM-only, always write-protected and never changed as media. It has no save or record formats,
save-back, journal or Undo; it does not implement or require `IMedium`. A machine can still own volatile board state,
but that state is not persisted by this contract.

`IDevice.Id` names the physical slot, not the image: `cartridge` for C64, VIC-20, ColecoVision, direct CoCo and
Atari's left slot; `rightCartridge` for Atari's right slot; `multiPakSlot1` through `multiPakSlot4` for CoCo's
Multi-Pak. `CartridgeSlotIds` names these constants. The CoCo row describing the CTS-selected ROM is not a
replacement target. The ID stays stable across mounts and rebuilt slots. `ICartridgeSlot.MountGeneration` is
process-wide, shared with writable media drives, and changes once on a successful insert, replacement or nonempty
eject; failed changes and empty ejects leave it alone. An insert replaces directly, without an intervening empty
mount.

`CartridgeSlotCapabilities` advertises `Insert` and `Eject` independently. `LaunchOnly` excludes both runtime actions;
an initial cartridge can still be supplied at launch. `ResetRequired` can be fixed or conditional on the slot's
selection. `ICartridgeSlot.ResetRequired` is a pending requirement from a successful runtime change, not a reset
performed by Core: the caller acknowledges a reset that actually happened, optionally with the generation it was
requested for so a stale acknowledgement cannot clear a newer mount's requirement. An active/selected cartridge
requires reset; an unselected CoCo Multi-Pak slot need not. Failed replacement leaves the outgoing cartridge,
metadata, generation and any already-pending reset untouched.

`CartridgeSlot<TCartridge>` owns the shared state. A machine supplies its own cartridge type and optional validation
and selection predicate; it owns bus mapping and any board state. The mount also carries optional board, source and
source-hash metadata. A source can identify an in-memory overlay separately from an image; Core does not read files
or compute hashes. `IDevice.Media` reports the mount's label and format with `WriteProtected: true` and
`Changed: false`.

This is preparatory Core work only. Host, DAP, UI and machine buses are not wired here. The approved ROM-only policy
keeps unsupported or volatile boards launch-only: C64 Action Replay and EasyFlash, VIC-20 cartridges that add RAM,
and split-file live replacement. A later machine PR owns those boundaries and must not treat a disk controller or
RS-232 Pak as a ROM replacement target.
