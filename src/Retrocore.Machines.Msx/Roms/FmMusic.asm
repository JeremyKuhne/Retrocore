; retrocore: style=strict

;; THE FM MUSIC OF PANASONIC'S MSX2+ AND MSX TURBO R ($4000-$7FFF)
;;
;; The 16K ROM that makes music with a YM2413, the FM chip that MSX-MUSIC adds to the first MSX's sound chip, in two
;; versions: that of the FS-A1WX (1988), an MSX2+, and that of the FS-A1ST (1990), an MSX turbo R. This file assembles
;; either from the modules below, in the order of their addresses, which are given for the FS-A1WX.
;;
;; `MODEL` chooses the version. The FS-A1ST's waits for the FM chip by a timer, as the R800 is faster than the Z80, has
;; `CALL PAUSE`, `CALL PCMPLAY` and `CALL PCMREC`, and has the logo of the computer's start in what the FS-A1WX's leaves
;; free.
;;
;; The ROM has two parts that hardly use each other:
;;
;; - The FM BIOS, which programs call at the entries from <FmBios> on, writes to the chip and plays a song from
;;   memory.
;; - The BASIC extension has the `CALL` statements (<DoStatement>). After `CALL MUSIC`, every `PLAY` of BASIC comes
;;   here (<PlayFmStatement>), and one with a `#2` has strings for the FM chip. It makes the strings into codes in a
;;   queue for each voice, for the sound chip in <PsgCommands> and for the FM chip in <FmCommands>, and <MusicTick>
;;   plays them, from the interrupt.
;;
;; The modules:
;;
;; - `Constants.asm`, `WorkArea.asm`, `BiosCalls.asm`, `BasicCalls.asm`, `Basic/Tokens.asm` and `Music/Equates.asm`:
;;   ports, variables, hooks and entries, and the player's own data.
;; - `Music/Start.asm` ($4000), `Bios.asm` ($4128) and `RomVoices.asm` ($4751): the FM BIOS and its voices.
;; - `Music/Statements.asm` ($5000): the `CALL` statements.
;; - `Music/Play.asm`, `PsgMacros.asm` and `FmMacros.asm`: `PLAY`, up to the queues.
;; - `Music/Interrupt.asm`: from the queues to the chips.
;; - `Music/Setup.asm`, `Macros.asm`, `Queues.asm`, `Calls.asm` and `Channels.asm`: what these share.
;; - `Music/Voices.asm`: BASIC's voices.
;; - `Logo.asm` ($7900): the FS-A1ST's logo.
;; - `Music/TimerHook.asm` ($7FED).
;;
;; The names here are ours, and say what each does. Those that documents give, of the FM BIOS, the BIOS, the variables
;; and the hooks, are under `Also:`.

.ifndef MODEL
MODEL = 4
.endif

.cpu Z80
.org $4000

.include "Constants.asm"
.assert MODEL = MODEL_FSA1WX || MODEL = MODEL_FSA1ST, "MODEL is 4 or 5, for the FS-A1WX or the FS-A1ST."
.include "WorkArea.asm"
.include "BiosCalls.asm"
.include "BasicCalls.asm"
.include "Basic/Tokens.asm"
.include "Music/Equates.asm"
.include "Music/Start.asm"
.include "Music/Bios.asm"
.include "Music/RomVoices.asm"
.include "Music/Statements.asm"
.include "Music/Play.asm"
.include "Music/PsgMacros.asm"
.include "Music/FmMacros.asm"
.include "Music/Interrupt.asm"
.include "Music/Setup.asm"
.include "Music/Macros.asm"
.include "Music/Queues.asm"
.include "Music/Calls.asm"
.include "Music/Channels.asm"
.include "Music/Voices.asm"
.if MODEL = MODEL_FSA1ST
    .res $7900 - *, $FF
.include "Logo.asm"
.endif
.include "Music/TimerHook.asm"
