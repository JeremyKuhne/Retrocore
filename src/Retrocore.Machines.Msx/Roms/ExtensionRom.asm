; retrocore: style=strict

;; THE EXTENSION ROM ($0000-$3FFF) OF AN MSX2 AND LATER
;;
;; The second ROM of the BIOS and BASIC, 16K that came with the MSX2: the work of the V9938's screens, of the clock chip
;; and of the statements that the main ROM of `Msx.asm` has no room for. MSX2TH calls it the sub ROM. It is in a slot of
;; its own, which <ExtensionSlot> has. This file assembles all of it from the modules below, in the order of their
;; addresses.
;;
;; `MODEL` chooses the computer, by the numbers that `Msx.asm` has:
;;
;; - 3, <MODEL_NMS8250>: the Philips NMS 8250, an MSX2. The addresses below are its.
;; - 4, <MODEL_FSA1WX>: the Panasonic FS-A1WX, an MSX2+. It has the V9958's scrolling and colors, a second ROM of kanji,
;;   kana typed in Roman letters, and a memory disk that uses the 32K of RAM under BASIC.
;; - 5, <MODEL_FSA1ST>: the Panasonic FS-A1ST, an MSX turbo R. It reads and writes files through MSX-DOS2 in `COPY`,
;;   takes most of its times from the system timer, has no light pen, and copies the ROMs to RAM for the R800.
;;
;; How the parts work together:
;;
;; - The main ROM's start calls <Initialize>, by the address in <Extension::Header>. It looks for devices, moves the
;;   picture as the clock chip's memory says, and shows the logo. <ShowTitle> sets the screen up later.
;; - The main ROM calls an entry of the table in <Extension>, by its fixed address, with this ROM in page 0 in its
;;   place. Programs may too.
;; - While it is there, the restarts of page 0 are this ROM's, and so the code here fetches BASIC's text by itself
;;   (`Text.asm`). For the rest of BASIC it calls the main ROM back, through <CallMain>.
;; - The new screens' pixels go through the video chip's own commands (`VideoCommands.asm` and `BlockCopies.asm`).
;;
;; The modules:
;;
;; - `Constants.asm`, `WorkArea.asm`, `Basic/Tokens.asm` and `BiosCalls.asm`: the computer's constants, variables,
;;   hooks, and entries, as `Msx.asm` has them.
;; - `Extension/Constants.asm` and `BasicCalls.asm`: this ROM's constants, and the places in BASIC that it calls.
;; - `Extension/Entries.asm` ($0000) and `Slots.asm`: the entries, and calls and bytes in other slots.
;; - `Extension/Start.asm` ($0336), `MainCalls.asm` ($052E) and `MapperRam.asm`, which the MSX2 hasn't: the start, the
;;   calls of the main ROM, and the count of the RAM.
;; - `Extension/Registers.asm` ($061D), `Sprites.asm`, `VideoMemory.asm` ($078A), `Modes.asm` ($09BF), `Console.asm`,
;;   `Palette.asm`, `Characters.asm`, `Pixels.asm` and `PaintLines.asm` ($14C7): the screen.
;; - `Extension/Statements.asm` ($1649), `ClockStatements.asm` ($16DB), `Beep.asm` ($1A62), `Prompt.asm`, `Password.asm`
;;   ($1B6D) and `Clock.asm` ($1CD0): `SET` and `GET`, and what the clock chip's memory keeps.
;; - `Extension/Text.asm` ($1D32), `ScreenStatements.asm` ($1DF6), `Copy.asm` ($2342), `DrawStatements.asm` and
;;   `Paint.asm`: the statements for the screen.
;; - `Extension/VideoCommands.asm` ($27B6), `Logo.asm` ($2A0E), which the others have in another ROM, and
;;   `BlockCopies.asm` ($2EB9): the video chip's commands.
;; - `Extension/Pointer.asm` and `Superimpose.asm` ($35AF): the mouse and the light pen, and the television's picture.
;; - `Extension/MemoryDisk.asm` ($372A) and `MemoryTexts.asm` ($3E3D), or `MemoryDisk32.asm`, `KanaTyping.asm` and
;;   `RomCopies.asm`: the memory disk, and the later computers' additions.
;;
;; The names of the entries and the variables are in the MSX2 Technical Handbook (MSX2TH). The names here are ours, and
;; say what each does; the old ones are under `Also:`.

.ifndef MODEL
MODEL = 3
.endif

.cpu Z80
.org $0000

.include "Constants.asm"
.include "WorkArea.asm"
.include "Basic/Tokens.asm"
.include "BiosCalls.asm"
.include "Extension/Constants.asm"
.include "Extension/BasicCalls.asm"
.assert MODEL >= MODEL_NMS8250 && MODEL <= MODEL_FSA1ST, "MODEL is 3 to 5: an MSX2 or later."
.include "Extension/Entries.asm"
.include "Extension/Slots.asm"
.include "Extension/Start.asm"
.if MODEL < MODEL_FSA1WX
.include "Extension/MainCalls.asm"
.else
.include "Extension/MapperRam.asm"
.endif
.include "Extension/Registers.asm"
.include "Extension/Sprites.asm"
.include "Extension/VideoMemory.asm"
.include "Extension/Modes.asm"
.include "Extension/Console.asm"
.include "Extension/Palette.asm"
.include "Extension/Characters.asm"
.include "Extension/Pixels.asm"
.include "Extension/PaintLines.asm"
.include "Extension/Statements.asm"
.include "Extension/ClockStatements.asm"
.include "Extension/Beep.asm"
.include "Extension/Prompt.asm"
.if MODEL < MODEL_FSA1WX
.include "Extension/Password.asm"
.endif
.include "Extension/Clock.asm"
.include "Extension/Text.asm"
.include "Extension/ScreenStatements.asm"
.include "Extension/Copy.asm"
.if MODEL < MODEL_FSA1WX
.include "Extension/DrawStatements.asm"
.include "Extension/Paint.asm"
.else
.include "Extension/Paint.asm"
.include "Extension/MainCalls.asm"
.include "Extension/DrawStatements.asm"
.endif
.include "Extension/VideoCommands.asm"
.if MODEL < MODEL_FSA1WX
.include "Extension/Logo.asm"
.else
.include "Extension/Password.asm"
.endif
.include "Extension/BlockCopies.asm"
.include "Extension/Pointer.asm"
.include "Extension/Superimpose.asm"
.if MODEL < MODEL_FSA1WX
.include "Extension/MemoryDisk.asm"
.include "Extension/MemoryTexts.asm"
.else
.include "Extension/MemoryDisk32.asm"
.include "Extension/KanaTyping.asm"
.endif
.if MODEL >= MODEL_FSA1ST
.include "Extension/RomCopies.asm"
.endif

; The rest of the ROM is unused.
.if MODEL < MODEL_FSA1WX
    .res $4000 - *, $00
.else
    .res $4000 - *, $FF
.endif
