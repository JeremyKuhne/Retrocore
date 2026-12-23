# The Apple IIgs's AppleTalk code: conversion log

`src/Retrocore.Machines.Apple2/Roms/System/Apple2gsAppleTalk.asm` and its folder: the protocols of the network in ROM
01's bank `$FF`, `$1C00`-`$3DFF`. It is written by the SDK from the ROM's bytes; no Apple listing of it is known.
`Apple2gsSourceTests` checks it by SHA-256, and against the dump when it is there. `Apple2gsAppleTalkTests` makes most
of the calls in the ROMs, reads the packets that go out, and puts other nodes' packets in the firmware's queue.

Documents: the *AppleShare Programmer's Guide for the Apple II* (1990), chapter 3, for the calls, their lists and the
errors; *Inside AppleTalk* for the protocols and their packets; Apple's *AppleTalk* paper for the Apple II (preliminary,
1986) for the link; the *Apple IIGS Hardware Reference* (1989), chapter 7, for the serial chip.

## Decisions

- N1. ROM 01 only, as `Apple2gsAdb.asm`. The root refuses the other ROMs, which have other revisions of the code.
- N2. The routines have Retrocore's names. A call's comment starts with Apple's.
- N3. A list is an entry of the firmware's own linked lists while its call runs, so the offsets in a list are named once
  for the calls that share them: `RequestSocket` is a request's, a listener's, a response's and a transaction's.

## Found in the code

What differs from the guide:

- `SendDatagram` counts the header in its limit of 586, so the most data is 581 bytes, or 573 with the long header. A
  transaction has 573 bytes a packet for the same reason, or 565 to another network, where the protocol has 578. ROM 00
  does so too. ROM 03 has the guide's limits.
- `SendATPResp` with data that is too long gives `$0305`, where the guide has `$0501`. ROMs 00 and 03 do so too.
- `GetInfo` has the version `$10`, and does not give the node's number. ROM 03 gives the number.
- The calls that the guide gives for AppleShare's sessions, files, printers and zones are not in the ROM, nor is
  `AddATPResp`. Their entries are 0 until AppleShare's software comes, and give `$0101`.

Bugs:

- `GetGlobal` does not return: it pulls the flags off the stack twice, the second time from its return address. ROM 00
  does so too, and ROM 03 returns. The code would give the length of the packet in the list, at offset 8, and not after
  the 16 bytes in the buffer, where the guide has it.
- `SendATPReq` with data that is too long gives `$0501` and leaves the network's work held. After it no packet comes to
  a program and no timer ends. ROM 00 does so too. ROM 03 gives `$0508` and goes on.
- A request that is to happen exactly once is kept so that a second copy of it does not reach the program. Until the
  program responds or a second copy comes, the time for that is what the memory had: 0 at first, or what an older
  transaction had left. With 0 the next quarter-second forgets the request, and `SendATPResp` gives `$0503` then. ROM 03
  sets the 30 seconds.
- `SendATPResp` takes the flag for the checksum from offset `$1E`, as `SendATPReq` has it. Its own list ends before
  that, so a byte after it decides. It counts only for another network. ROMs 00 and 03 do so too.
- With exactly-once it does not look at the result of its packets. One that is too long is never sent, and the call goes
  on without an error.
- The reply to another node's lookup of names has the sending socket and the kind of this node's last lookup. Before the
  first one both are 0, where they have to be 2. `RegisterName` makes a lookup, unless its list says not to. ROM 03 does
  so too.
- The zone of a lookup is not compared, so a name answers for every zone.

Other facts:

- ROM 00 has a name with small letters as another one than with capitals.
- Slot 7 has the network in ROMs 00 and 01 when its setting is the built-in one. Slot 1's setting chooses the port: the
  modem port, or the printer port when it says that slot 1 has a card. In ROM 03 the network is a setting of slots 1 and
  2.
- The link finds out whether the line is quiet with the registers of the mouse's movement, `$C044` and `$C045`.
- The start of the machine from the network looks for a server of the type `Apple //gs`, in the own zone, and asks it
  for blocks of 512 bytes. Each block's request has 1 and the block's number as its user bytes.
- Nothing calls the entry at `$1C06`, the far entry of `UnlinkEntry`, or uses the table `SpareFields`.

## Not checked

The emulator's serial chip has no SDLC frames, so it sends the bytes of a packet, but receives none. What follows a
packet's first byte has not run: `HandleLinkInterrupt`, `StorePacket` and `ReadLine`. The tests put packets where that
code would. Nor have the start of the machine from a server, `StartFromNetwork`, and `RemoveProt`, in `DetachProtocol`;
`LAPWrite`, `ReadBuffer` and `AttachProt` ran only as the firmware's own calls use them.
