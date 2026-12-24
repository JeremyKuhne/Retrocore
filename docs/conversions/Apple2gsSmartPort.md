# The Apple IIgs's SmartPort firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSmartPort.asm` and its folder: the code behind slot 5's ROM page in
bank `$FF`, `$5900`-`$64FF` in ROM 00, `$6540`-`$713F` in ROM 01 and `$5600`-`$63FF` in ROM 03. It is written by the SDK
from the ROM's bytes; no Apple listing of it is known. `Apple2gsSourceTests` checks it by SHA-256, and against the dump
when it is there. `Apple2gsSmartPortFirmwareTests`, `Apple2gsSlotFirmwareTests` and `Apple2gsDisk35FirmwareTests` call
it in the ROMs. No test has a device on the bus, or a ROM disk: Retrocore has neither for the Apple IIgs.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 7, for the calls, the units, the ROM disk's
interface and the bus's packets; the *Apple IIGS Technical Notes*, which correct it; Neil Parker's "Controlling the 3.5
Drive Hardware on the Apple IIGS" (1994) and the IWM's specification (1982) for the IWM's registers.

## Decisions

- N1. `ROM_VERSION` picks ROM 00 (0), ROM 01 (1, the default) or ROM 03 (3), and where they differ the source has `.if
  ROM_VERSION`.
- N2. The bus's constants and tables follow the 3.5 Disk Controller Card's source (`Roms/Disk35/Disk35Bus.asm`): the
  packet's begin and end, its types and the checksum's fill have its names, and the routines say more, as `SendPacket`
  for its `Bus::Send`. ACK is the sense line when it is high, as there.
- N3. The IWM's switches are the Disk II's, from `DiskII/Switches.asm`, with slot 6's offset, `IWM_SWITCHES`.
- N4. Page zero has several names for one place where a call uses it for one thing after another: `$50` is the size of a
  packet to send, the group that goes out next, and the status that comes back.

## Found in the code

These are ROM 01's, unless a line names another ROM. The last ones say what ROM 03 changed. What ROM 00 does otherwise
is under [ROM 00](#rom-00).

- A SmartPort call changes the caller's `$57`-`$5A`: they have the call's return address before page zero is saved. ROM
  00 does it too, and ROM 03 does not. The code saves `$40`-`$6E`, where IIGSFR87 says `$40`-`$62` for the ROM disk's
  part.
- A SmartPort call that ends before it gets to a device returns its return address in X and Y. Only unit 0's status with
  code 0 gives a count then.
- `Control` of unit 0 has no codes: 0 and 1 give the error `$1F`, and others `$21`.
- The ROM disk's name is checked up to `ROMDIS`: any seventh letter does.
- A ProDOS call gives the error `$27` for every one but `$28`, `$2B` and `$2F`, and none from `$40` on. Its status gives
  `$2B` for a disk that is write-protected before it looks whether there is one: ROM 01 gives it for an empty 3.5-inch
  drive.
- With the RAM disk or the ROM disk chosen as the startup device in the Control Panel and none there, unit 1 becomes 0,
  which the code takes for the RAM disk when there is none, and otherwise for a ROM disk: it calls `$F00007` for any
  command but Init, though nothing is there.
- An extended call has its bit in the packet's type, `$C0`; the auxiliary type is always `$80`, where IIGSFR87 has the
  bit too.
- An extended `Write` to a device on the bus sends a packet whose size is taken from a standard call's place, one byte
  from its own.
- A packet that no device takes is sent 1,000 times. Then the bus is reset, and its devices get their units again. A
  command is sent up to 1,000 times more, an extended one with a standard packet's type by then.
- After a bad packet from a device REQ stays high until a later try gets a good packet or none at all, or
  the bus is idle: the call that would lower it has the data bank `$FF`, where the switches are not.
- A call that starts again after a bad answer looks its unit up in the map again, so for a unit that the startup device
  moved it can go to another device.
- `PreparePacket` sets the bank of the pointer to the second half of whole pages only after it has used it: the first
  try of a block outside bank `$00` can have a wrong checksum, and the next one is right.
- A SmartPort call that finds that the devices have no units loses the address of its list as it gives them theirs:
  `FindDevices` uses its place.
- While it waits for a device's answer, the code lets the caller's interrupts in, with the caller's page zero.
- A buffer in bank `$00` or `$E0` is the RAM disk's in the next bank when the caller has auxiliary memory on for what
  the command does, reading or writing.
- Nothing calls `UnusedDelay`, and nothing reads `SendData`'s first two values, `$0005`.
- In ROM 03 `SendPacket` returns with the carry clear, as for a packet that arrived, when no device answers at all. ROM
  01 sets it.
- ROM 03 saves `$40`-`$62`, and gives `$28` for a call to a ROM disk that is not there.

### ROM 00

- The first letter of the ROM disk's name is not compared, so any one does.
- A standard `Read` or `Write` passes on only the low byte of the block's number, with a 0 after it.
- A call can come in native mode, so its return address is three bytes further on the stack.
