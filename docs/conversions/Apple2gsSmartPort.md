# The Apple IIgs's SmartPort firmware: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsSmartPort.asm` and its folder: the code behind slot 5's ROM page in
ROM 01's bank `$FF`, `$6540`-`$713F`. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there. `Apple2gsSmartPortFirmwareTests`,
`Apple2gsSlotFirmwareTests` and `Apple2gsDisk35FirmwareTests` call it in the ROMs. No test has a device on the bus, or a
ROM disk: Retrocore has neither for the Apple IIgs.

Documents: IIGSFR87 (the *Apple IIGS Firmware Reference*), chapter 7, for the calls, the units, the ROM disk's
interface and the bus's packets; the *Apple IIGS Technical Notes*, which correct it; Neil Parker's "Controlling the 3.5
Drive Hardware on the Apple IIGS" (1994) for the IWM's registers.

## Decisions

- N1. ROM 01 only, as `Apple2gsDisk35.asm`. The root refuses the other ROMs, which have other revisions of the code.
- N2. The bus's lines and packets have the names of the 3.5 Disk Controller Card's source (`Roms/Disk35/Disk35Bus.asm`)
  where that has them. ACK is the sense line when it is high, as there.
- N3. The IWM's switches are the Disk II's, from `DiskII/Switches.asm`, with slot 6's offset, `IWM_SWITCHES`.
- N4. Page zero has several names for one place where a call uses it for one thing after another: `$50` is the size of a
  packet to send, the group that goes out next, and the status that comes back.

## Found in the code

- A SmartPort call changes the caller's `$57`-`$59`: they have the call's return address before page zero is saved. ROM
  00 does it too, and ROM 03 does not. The code saves `$40`-`$6E`, where IIGSFR87 says `$40`-`$62` for the ROM disk's
  part.
- A SmartPort call that fails, or that has no count of bytes to give, returns its return address in X and Y.
- `Control` of unit 0 has no codes: 0 and 1 give the error `$1F`, and others `$21`.
- The ROM disk's name is checked up to `ROMDIS`: any seventh letter does.
- A ProDOS call gives the error `$27` for every one but `$28`, `$2B` and `$2F`, and none from `$40` on. Its status gives
  `$2B` for a disk that is write-protected before it looks whether there is one: ROM 01 gives it for an empty 3.5-inch
  drive.
- With the RAM disk or the ROM disk chosen as the startup device in the Control Panel and none there, unit 1 is mapped to
  no device.
- An extended call has its bit in the packet's type, `$C0`; the auxiliary type is always `$80`, where IIGSFR87 has the
  bit too.
- An extended `Write` to a device on the bus sends a packet whose size is taken from a standard call's place, one byte
  from its own.
- A packet that no device takes is sent 1,000 times, then the bus is reset, its devices get their units again, and a
  command is sent up to 1,000 times more.
- While it waits for a device's answer, the code lets the caller's interrupts in, with the caller's page zero.
- A buffer in bank `$00` or `$E0` is the RAM disk's in the next bank when the caller has auxiliary memory on for what the
  command does, reading or writing.
- Nothing calls `UnusedDelay`, and nothing reads `SendData`'s first two values, `$0005`.
