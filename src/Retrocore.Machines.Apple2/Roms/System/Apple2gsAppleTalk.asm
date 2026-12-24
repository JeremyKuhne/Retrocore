; retrocore: style=strict
;; The Apple IIgs's AppleTalk code ($1C00-$3DFF of ROM 01's bank $FF)
;;
;; The protocols of the AppleTalk network assemble byte-identically from these files, in ROM 01's address order:
;;
;; - Apple2gsAppleTalk/CallNumbers.asm, $1C00-$1C71: the jumps to the start, and <CallTable>.
;; - Apple2gsAppleTalk/Calls.asm, $1C72-$1E32: <CallNetwork> and <PrepareNetwork>.
;; - Apple2gsAppleTalk/Lists.asm, $1E33-$1FAD: <WalkList>, and <FindEntry> for its entries.
;; - Apple2gsAppleTalk/SendRequests.asm, $1FAE-$229E: <SendRequest>, <EndCall> and <RunRoutine>.
;; - Apple2gsAppleTalk/Responses.asm, $229F-$2647: <SendResponse> and <ReceiveRequest>.
;; - Apple2gsAppleTalk/TimerCalls.asm, $2648-$28C0: <StartTimer>, <StartNetwork> and <SendTransactionPacket>.
;; - Apple2gsAppleTalk/Startup.asm, $28C1-$2A28: <StartFromNetwork>.
;; - Apple2gsAppleTalk/Link.asm, $2A29-$2E5F: <StartLink>, <WriteLink> and <ReadPacketBuffer>.
;; - Apple2gsAppleTalk/LinkInterrupts.asm, $2E60-$2FFA: <HandleLinkInterrupt> and <HandleQuarterSecond>.
;; - Apple2gsAppleTalk/LinkFrames.asm, $2FFB-$3342: <ReceivePacket> and <SendPacket>.
;; - Apple2gsAppleTalk/PacketQueue.asm, $3343-$343B: <StorePacket> and <GivePackets>.
;; - Apple2gsAppleTalk/Datagrams.asm, $343C-$379E: <SendDatagram> and <OpenSocket>.
;; - Apple2gsAppleTalk/Names.asm, $379F-$3D57: <RegisterName>, <LookUpName> and <AnswerLookup>.
;; - Apple2gsAppleTalk/DatagramStart.asm, $3D58-$3DFF: <StartDatagrams>.
;;
;; ROM 03 has them in bank $FD, $D8F0-$FFFF, with the last three first, and one more:
;;
;; - Apple2gsAppleTalk/StopLookup.asm, $E31A-$E358: NBPKill, which stops a lookup of names.
;;
;; A program makes a call with the address of a list of parameters, whose second byte is the call's number. The
;; *AppleShare Programmer's Guide for the Apple II* has the calls and their lists, and *Inside AppleTalk* the protocols
;; and their packets. The names here are Retrocore's; a call's comment starts with Apple's name.
;;
;; The protocols are in layers. The link sends and receives packets between two nodes of a cable, on one of the serial
;; ports. The datagrams go from a socket of a node to a socket of another, on any network. The names stand for sockets,
;; and a transaction is a request with its responses. The sessions, the printers and the zones are not in the ROM.
;;
;; The packets come with interrupts, and wait in a queue while a call holds the network's work.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. ROM 00 has this at ROM 01's addresses, an early version.
;;
;; Maintained by hand. Apple2gsSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest test checks.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The calls run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsAppleTalk/Equates.asm"

.if ROM_VERSION = 3
.org $D8F0

.include "Apple2gsAppleTalk/Datagrams.asm"
.include "Apple2gsAppleTalk/Names.asm"
.include "Apple2gsAppleTalk/StopLookup.asm"
.include "Apple2gsAppleTalk/DatagramStart.asm"
.include "Apple2gsAppleTalk/CallNumbers.asm"
.include "Apple2gsAppleTalk/Calls.asm"
.include "Apple2gsAppleTalk/Lists.asm"
.include "Apple2gsAppleTalk/SendRequests.asm"
.include "Apple2gsAppleTalk/Responses.asm"
.include "Apple2gsAppleTalk/TimerCalls.asm"
.include "Apple2gsAppleTalk/Startup.asm"
.include "Apple2gsAppleTalk/Link.asm"
.include "Apple2gsAppleTalk/LinkInterrupts.asm"
.include "Apple2gsAppleTalk/LinkFrames.asm"
.include "Apple2gsAppleTalk/PacketQueue.asm"

    ; Unused, up to the end of the bank.
    .res $10000 - *, 0
.else
.org $1C00

.include "Apple2gsAppleTalk/CallNumbers.asm"
.include "Apple2gsAppleTalk/Calls.asm"
.include "Apple2gsAppleTalk/Lists.asm"
.include "Apple2gsAppleTalk/SendRequests.asm"
.include "Apple2gsAppleTalk/Responses.asm"
.include "Apple2gsAppleTalk/TimerCalls.asm"
.include "Apple2gsAppleTalk/Startup.asm"
.include "Apple2gsAppleTalk/Link.asm"
.include "Apple2gsAppleTalk/LinkInterrupts.asm"
.include "Apple2gsAppleTalk/LinkFrames.asm"
.include "Apple2gsAppleTalk/PacketQueue.asm"
.include "Apple2gsAppleTalk/Datagrams.asm"
.include "Apple2gsAppleTalk/Names.asm"
.include "Apple2gsAppleTalk/DatagramStart.asm"
.endif
