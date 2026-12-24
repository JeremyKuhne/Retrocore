; retrocore: style=strict
;; The Apple IIgs's sound tools ($3E00-$47FF of ROM 01's bank $FF)
;;
;; The Toolbox's set that plays waves on the sound chip assembles byte-identically from these files, in address order:
;;
;; - Apple2gsSound/Tools.asm, $3E00-$407A: <SoundFunctions>, <StartSoundTools> and <StopSoundTools>.
;; - Apple2gsSound/Registers.asm, $407B-$425A: <SoundRoutines>, the blocks of the sound RAM and the volumes.
;; - Apple2gsSound/Generators.asm, $425B-$4615: <StartGenerator>, <StopGenerators> and most of what tells about
;;   them.
;; - Apple2gsSound/Interrupts.asm, $4616-$47FF: <HandleSoundInterrupt>, <FillBuffer> and <GetDoneStatus>.
;;
;; The *Apple IIGS Toolbox Reference*, volume 2, has the functions, which a program calls through the Toolbox's
;; dispatcher. The names here are Retrocore's; a function's comment starts with the Toolbox's name.
;;
;; The sound chip plays waves from its own 64 KB of RAM. A generator is two of its oscillators, each with a half of a
;; buffer there. One plays its half, stops with an interrupt and starts the other, and the tools fill the half that was
;; played with the next pages of the wave from the machine's memory.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's. ROM 00 has this at $3E00-$4AFF of bank $FF, and ROM 03 at $CB53-$D6B1 of bank $FC.
;;
;; Maintained by hand. Apple2gsSourceTests checks that every build assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest test checks.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The Toolbox's functions run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsSound/Equates.asm"

.if ROM_VERSION = 3
.org $CB53
.else
.org $3E00
.endif

.include "Apple2gsSound/Tools.asm"
.include "Apple2gsSound/Registers.asm"
.include "Apple2gsSound/Generators.asm"
.include "Apple2gsSound/Interrupts.asm"
