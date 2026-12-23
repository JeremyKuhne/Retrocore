; retrocore: style=strict
;; THE ATARI ST'S KEYBOARD CONTROLLER ($F000-$FFFF)
;;
;; The program of the HD6301V1 in the ST's keyboard (MAME's keyboard.u1), a microcomputer with 4K of ROM and 128 bytes
;; of RAM that runs at 1 MHz. It reads the keys, the mouse, the joysticks and their buttons, keeps the time of day, and
;; talks to the computer over a serial line at 7,812.5 bits a second.
;;
;; <Reset> tests the memory and the ROM, reports a key that is stuck, and goes to <MainLoop>, which goes round without
;; end: it runs a command when one has come (<RunCommand>), follows the mouse (<FollowMouse>) and reads the joysticks
;; (<FollowJoysticks>). Two interrupts do the rest. <TimerInterrupt> comes a thousand times a second: it keeps the
;; clock, counts the waits, and every second time reads one of the 15 columns of keys (<ScanColumn>), but not
;; while the joysticks are monitored. <SerialInterrupt>
;; collects a command's bytes and sends those that <QueueReport> has put in the queue.
;;
;; Atari's *Intelligent Keyboard (ikbd) Protocol* (IKBD85) describes the commands and the reports. It gives no names of
;; the program's own, so these are Retrocore's, after what the code does. Where the program does something else than
;; the document says, the routine's comment tells.
;;
;; It assembles byte-identically to the ROM, which StKeyboardRomSourceTests checks.

.cpu HD6301

.include "IntelligentKeyboard.Equates.asm"
.include "IntelligentKeyboard.Memory.asm"

.org $F000

.include "IntelligentKeyboard.Start.asm"
.include "IntelligentKeyboard.Keys.asm"
.include "IntelligentKeyboard.Mouse.asm"
.include "IntelligentKeyboard.Joysticks.asm"
.include "IntelligentKeyboard.Commands.asm"
.include "IntelligentKeyboard.Inquiries.asm"
.include "IntelligentKeyboard.Reports.asm"
.include "IntelligentKeyboard.Interrupts.asm"
