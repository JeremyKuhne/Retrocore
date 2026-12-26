; retrocore: style=strict

;; THE AMSTRAD CPC'S FIRMWARE ($0000-$3FFF)
;;
;; The lower ROM of the Amstrad CPC 464 (1984), 664 and 6128 (1985), which Locomotive Software wrote for Amstrad: the
;; screen, the keyboard, the sound, the cassette recorder, the events and the arithmetic of the computer. This file
;; assembles all of it from the modules below, in the order of their addresses, byte for byte the same as the chip's
;; first half. `MODEL` chooses the computer: 464, 664 or 6128. The chip's second half is Locomotive BASIC.
;;
;; The firmware is made of packs, and each has a scope here. A program never calls them directly, because their
;; addresses aren't the same in all models. It calls the firmware jump block at <JUMP_BLOCK> in the RAM instead, which
;; <Machine::RestoreJumps> writes. A program can put a jump of its own there, and the firmware's other parts then use it
;; as far as they go through the indirections, such as <Text::OutputJump>.
;;
;; - After a reset <Machine::Restart> sets the hardware up, and <Kernel::StartForeground> starts the program in an upper
;;   ROM: BASIC, unless another one is there.
;; - The restarts (<Kernel::Restart08> and others) and the high kernel, from <HIGH_KERNEL> in the RAM, change the ROMs.
;;   The lower ROM lies over the RAM from $0000 and the upper ROM over the screen, and only reading sees them.
;; - Six interrupts come in each frame of the screen, and <Kernel::Interrupt> counts the time with them. It kicks
;;   events: routines that run in the interrupt or, for synchronous events, when the program looks for them.
;; - <Keyboard::ScanKeys> looks at the keys in every sixth interrupt, and puts them into a buffer.
;;
;; The modules:
;;
;; - `Constants.asm` and `Variables.asm`: the ports, the sizes and the codes, and the packs' variables.
;; - `Restarts.asm` ($0000), `Kernel.asm` ($0040) and `HighKernel.asm`: events, ROMs and memory.
;; - `Machine.asm`: the hardware and the start; `JumpBlock.asm`: the firmware jump block.
;; - `Screen.asm`, `Text.asm` and `Graphics.asm`: the three layers of the display.
;; - `Keyboard.asm`, `Sound.asm` and `Cassette.asm`.
;; - `Editor.asm`: the line editor; `Math.asm`: the arithmetic. BASIC uses them.
;; - `Font.asm` ($3800): the shapes of the characters.
;;
;; The names here are ours, and say what each does. The names of the entries in the firmware's manual (SOFT968) are
;; under `Also:`.

.ifndef MODEL
MODEL = 6128
.endif
.assert MODEL = 464 || MODEL = 664 || MODEL = 6128, "MODEL is 464, 664 or 6128."

.cpu Z80
.org $0000

.include <ascii.inc>
.include "Constants.asm"
.include "Variables.asm"
.include "Restarts.asm"
.include "Kernel.asm"
.include "HighKernel.asm"
.include "Machine.asm"
.include "JumpBlock.asm"
.include "Screen.asm"
.include "Text.asm"
.include "Graphics.asm"
.include "Keyboard.asm"
.include "Sound.asm"
.include "Cassette.asm"
.include "Editor.asm"
.include "Math.asm"
.include "Font.asm"
