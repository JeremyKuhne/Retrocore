; retrocore: style=strict
;; The Apple IIgs's keyboard microcontroller, Mitsubishi's M50740 or M50741
;;
;; A microcomputer of its own on the logic board, with a 6502's instructions and some more. It runs the Apple Desktop
;; Bus: it asks the mouse and the keyboard for what they have, turns the keys into characters for the 65C816, repeats
;; them, and does the commands that the 65C816 sends through the GLU, a chip between the two.
;;
;; Two chips assemble byte-identically, by <ROM_VERSION>:
;;
;; - 1, the 341S0345 of the logic boards with ROM 00 or 01: an M50740 with 3 KB of ROM, $1400-$1FFF. It also reads the
;;   built-in keyboard of an Apple IIe that was made into a IIgs.
;; - 3, the 341S0632-2 of the 1 MB logic board: an M50741 with 4 KB, $1000-$1FFF. It has sticky keys and a mouse on the
;;   keypad, and no built-in keyboard.
;;
;; The chips have 13 address lines. The second one's source is at $F000-$FFFF, where the same memory answers, because
;; its code has those addresses.
;;
;; The source is in these files, in address order:
;;
;; - Apple2gsMicrocontroller/Equates.asm: the ports, the variables and the numbers of their bits.
;; - Apple2gsMicrocontroller/Main.asm: <StartProgram>, <MainLoop> and <PollKeyboard>.
;; - Apple2gsMicrocontroller/Commands.asm: <DoCommand> and <SendResponse>.
;; - Apple2gsMicrocontroller/Bus.asm: <SendListen>, <SendBusCommand> and <ReceiveBytes>.
;; - Apple2gsMicrocontroller/Keys.asm: <Tick>, <RepeatKey>, <DoKeyCode> and <QueueKey>.
;; - Apple2gsMicrocontroller/Characters.asm: <FindCharacter>, and which key each of the bus's codes is.
;; - Apple2gsMicrocontroller/Layouts.asm: the characters of the ten keyboard layouts.
;; - Apple2gsMicrocontroller/SpecialPage.asm: the routines that a call of two bytes reaches, and the vectors.
;;
;; The commands, the modes and the status byte are in chapter 9 of the *Apple IIgs Firmware Reference*, and the sticky
;; keys and the keypad's mouse in chapter 6 of the *Apple IIgs Hardware Reference*. Neither has the commands of the
;; second chip that the first one lacks: their names here come from what the code does.
;;
;; Maintained by hand. Apple2gsMicrocontrollerSourceTests checks that it assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest tests check.
.assert ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 1 or 3."
.cpu M50740

.include "Apple2gsMicrocontroller/Equates.asm"

.if ROM_VERSION = 3
.org $F000
.else
.org $1400
.endif

.include "Apple2gsMicrocontroller/Main.asm"
.include "Apple2gsMicrocontroller/Commands.asm"
.include "Apple2gsMicrocontroller/Bus.asm"
.include "Apple2gsMicrocontroller/Keys.asm"
.include "Apple2gsMicrocontroller/Characters.asm"
.include "Apple2gsMicrocontroller/Layouts.asm"
.include "Apple2gsMicrocontroller/SpecialPage.asm"
