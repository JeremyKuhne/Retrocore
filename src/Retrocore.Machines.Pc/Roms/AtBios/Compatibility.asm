; retrocore: style=strict

;; What programs look for at the addresses that it has in the IBM PC's BIOS, whose 8K began at $FE000: the services, the
;; tables, the characters, the date and the model. Most of the services moved to lower addresses, and have a jump here.
;; The gaps between hold the startup's messages, the fixed disks' types, and zeros.

;; A type of fixed disk in <DiskTypes>, 16 bytes.
;; Parameters: cylinders, heads = their numbers, precompensation = the cylinder from which on the writing changes, or
;;     <NO_CHANGE>, landing = the cylinder where the heads rest
.macro DiskType cylinders, heads, precompensation, landing
    .word cylinders
    .byte heads
    .word 0                             ; an XT's controller has a use for it
    .word precompensation
    .byte 0                             ; another one of the XT's
    .if heads > 8
        .byte %00001000                 ; <DiskControl>
    .else
        .byte 0
    .endif
    .byte 0, 0, 0                       ; the XT's time outs
    .word landing
    .byte 17                            ; the sectors of a track
    .byte 0
.endmacro

;; In <DiskType>: the writing never changes.
NO_CHANGE = $FFFF

;; The part number of one of the two chips, and the copyright.
CompatibilityCopyright:
.if VERSION = 3
    .byte "62X0820 COPR. IBM 1981, 1985    "
.endif
.if VERSION = 2
    .byte "6480090 COPR. IBM 1981, 1985    "
.endif
.if VERSION = 1
    .byte "6181028 COPR. IBM 1984"
.endif

.if VERSION >= 2

;; A parity error in the board's memory.
;; Also: D1 (PCAT86)
ParityCheck1Text:
    .byte "PARITY CHECK 1", CARRIAGE_RETURN, LINE_FEED

;; A parity error in the memory on an adapter.
;; Also: D2 (PCAT86)
ParityCheck2Text:
    .byte "PARITY CHECK 2", CARRIAGE_RETURN, LINE_FEED

;; In place of the address after a parity error, when it can't be found.
;; Also: D2A (PCAT86)
NoAddressText:
    .byte "?????", CARRIAGE_RETURN, LINE_FEED
    .res $FE05B-*, $00

.else

    .res $FE05B-*, $00

.endif

;; The address that the 80286's first jump goes to, and the PC's 8088's. It is also the first instruction of the tests.
;; Also: RESET (PCAT86)
.proc OldStart
    jmp TestProcessor
.endproc

.if VERSION = 1

;; Where <ChecksumRom> returns to in <TestRom>: the first tests have no stack in memory yet, so SP points at this and at
;; the words below.
;; Also: C1 (PCAT84)
ChecksumReturn:
    .word TestRom::HaveSum-ROM_BASE

;; Where <TestMemoryBlock> returns to in <TestLowMemory>.
;; Also: C2 (PCAT86)
LowMemoryReturn:
    .word TestLowMemory::Tested-ROM_BASE

;; Where <SendToController> and <WaitForController> return to in <TestKeyboardController>: this and the words below.
;; Also: C8042A (PCAT86)
TestSentReturn:
    .word TestKeyboardController::TestSent-ROM_BASE

;; After the controller's test.
;; Also: OBF_42A (PCAT86)
HaveResultReturn:
    .word TestKeyboardController::HaveResult-ROM_BASE

;; After the command to write the command byte.
;; Also: C8042B (PCAT86)
CommandSentReturn:
    .word TestKeyboardController::CommandSent-ROM_BASE

;; After the command to read the inputs.
;; Also: C8042C (PCAT86)
InputsAskedReturn:
    .word TestKeyboardController::InputsAsked-ROM_BASE

;; After the inputs came.
;; Also: OBF_42B (PCAT86)
HaveInputsReturn:
    .word TestKeyboardController::HaveInputs-ROM_BASE

;; Also: E0 (PCAT84)
Error101Text:
    .byte " 101-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E0_A (PCAT84)
Error102Text:
    .byte " 102-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E0_B (PCAT84)
Error103Text:
    .byte " 103-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: VIR_ERR (PCAT84)
Error104Text:
    .byte " 104-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: CM4 (PCAT84)
Error105Text:
    .byte " 105-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E1 (PCAT84)
Error201Text:
    .byte " 201-Memory Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E1_B (PCAT84)
Error401Text:
    .byte " 401-CRT Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E1_C (PCAT84)
Error501Text:
    .byte " 501-CRT Error", CARRIAGE_RETURN, LINE_FEED

;; Also: ADERR1 (PCAT84)
Error202Text:
    .byte " 202-Memory Address Error", CARRIAGE_RETURN, LINE_FEED

;; Also: ADERR (PCAT84)
Error203Text:
    .byte " 203-Memory Address Error", CARRIAGE_RETURN, LINE_FEED

;; An adapter's ROM whose bytes don't add up to 0. Its address comes before.
;; Also: F3A (PCAT86)
RomErrorText:
    .byte "ROM Error", CARRIAGE_RETURN, LINE_FEED

;; What follows the kilobytes of memory that are tested.
;; Also: F3B (PCAT86)
KbOkText:
    .byte " KB OK", CARRIAGE_RETURN

;; A parity error in the memory on an adapter.
;; Also: D1 (PCAT84)
ParityCheck2Text:
    .byte "PARITY CHECK 2", CARRIAGE_RETURN, LINE_FEED

;; A parity error in the board's memory.
;; Also: D2 (PCAT84)
ParityCheck1Text:
    .byte "PARITY CHECK 1", CARRIAGE_RETURN, LINE_FEED

;; In place of the address after a parity error, when it can't be found.
;; Also: D2A (PCAT86)
NoAddressText:
    .byte "?????", CARRIAGE_RETURN, LINE_FEED

;; After the errors that need not stop the system.
;; Also: F3D (PCAT86)
ResumeText:
    .byte " (RESUME = ", '"', "F1", '"', " KEY)", CARRIAGE_RETURN, LINE_FEED

;; After error 302.
;; Also: F3D1 (PCAT86)
UnlockText:
    .byte "    -Unlock System Unit Keylock", CARRIAGE_RETURN, LINE_FEED

;; Also: F1 (PCAT84)
Error301Text:
    .byte " 301-Keyboard Error", CARRIAGE_RETURN, LINE_FEED

;; Also: LOCK (PCAT84)
Error302Text:
    .byte " 302-System Unit Keylock is Locked", CARRIAGE_RETURN, LINE_FEED

;; Also: F1_A (PCAT84)
Error303Text:
    .byte " 303-Keyboard Or System Unit Error", CARRIAGE_RETURN, LINE_FEED

;; Also: F3 (PCAT84)
Error601Text:
    .byte " 601-Diskette Error", CARRIAGE_RETURN, LINE_FEED

;; Also: CM1 (PCAT84)
Error161Text:
    .byte " 161-System Options Not Set-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; Also: CM2 (PCAT84)
Error162Text:
    .byte " 162-System Options Not Set-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; Also: CM3 (PCAT84)
Error163Text:
    .byte " 163-Time & Date Not Set-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (PCAT86)
PossiblePrinters:
    .word $03BC
    .word $0378
    .word $0278
    .res $FE2C3-*, $00

.else

;; Also: E101 (PCAT86)
Error101Text:
    .byte " 101-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E102 (PCAT86)
Error102Text:
    .byte " 102-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E103 (PCAT86)
Error103Text:
    .byte " 103-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E104 (PCAT86)
Error104Text:
    .byte " 104-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E105 (PCAT86)
Error105Text:
    .byte " 105-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E106 (PCAT86)
Error106Text:
    .byte " 106-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E107 (PCAT86)
Error107Text:
    .byte " 107-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E108 (PCAT86)
Error108Text:
    .byte " 108-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E109 (PCAT86)
Error109Text:
    .byte " 109-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E161 (PCAT86)
Error161Text:
    .byte " 161-System Options Not Set-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; Also: E162 (PCAT86)
Error162Text:
    .byte " 162-System Options Not Set-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; Also: E163 (PCAT86)
Error163Text:
    .byte " 163-Time & Date Not Set-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; Also: E164 (PCAT86)
Error164Text:
    .byte " 164-Memory Size Error-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; Also: E201 (PCAT86)
Error201Text:
    .byte " 201-Memory Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E202 (PCAT86)
Error202Text:
    .byte " 202-Memory Address Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E203 (PCAT86)
Error203Text:
    .byte " 203-Memory Address Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E301 (PCAT86)
Error301Text:
    .byte " 301-Keyboard Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E302 (PCAT86)
Error302Text:
    .byte " 302-System Unit Keylock is Locked", CARRIAGE_RETURN, LINE_FEED

;; After the errors that need not stop the system.
;; Also: F3D (PCAT86)
ResumeText:
    .byte " (RESUME = ", '"', "F1", '"', " KEY)", CARRIAGE_RETURN, LINE_FEED
    .res $FE2C3-*, $00

.endif

;; Where the PC's BIOS has <NmiInterrupt>, for programs that go there.
.proc OldNmi
    jmp NmiInterrupt
.endproc

.if VERSION = 1

;; Also: CM4_A (PCAT84)
Error106Text:
    .byte " 106-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: CM4_B (PCAT84)
Error107Text:
    .byte " 107-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: CM4_C (PCAT84)
Error108Text:
    .byte " 108-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: CM4_D (PCAT84)
Error109Text:
    .byte " 109-System Board Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E1_A (PCAT84)
Error164Text:
    .byte " 164-Memory Size Error-(Run SETUP)", CARRIAGE_RETURN, LINE_FEED

;; Also: F1_B (PCAT84)
Error304Text:
    .byte " 304-Keyboard Or System Unit Error", CARRIAGE_RETURN, LINE_FEED

;; Also: BOOT_INVA (PCAT84)
Error602Text:
    .byte " 602-Diskette Boot Record Error", CARRIAGE_RETURN, LINE_FEED

.else

;; Also: E303 (PCAT86)
Error303Text:
    .byte " 303-Keyboard Or System Unit Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E304 (PCAT86)
Error304Text:
    .byte " 304-Keyboard Or System Unit Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E401 (PCAT86)
Error401Text:
    .byte " 401-CRT Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E501 (PCAT86)
Error501Text:
    .byte " 501-CRT Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E601 (PCAT86)
Error601Text:
    .byte " 601-Diskette Error", CARRIAGE_RETURN, LINE_FEED

;; Also: E602 (PCAT86)
Error602Text:
    .byte " 602-Diskette Boot Record Error", CARRIAGE_RETURN, LINE_FEED

.endif

;; Also: F1780 (PCAT86)
Error1780Text:
    .byte "1780-Disk 0 Failure", CARRIAGE_RETURN, LINE_FEED

;; Also: F1781 (PCAT86)
Error1781Text:
    .byte "1781-Disk 1 Failure", CARRIAGE_RETURN, LINE_FEED

;; Also: F1782 (PCAT86)
Error1782Text:
    .byte "1782-Disk Controller Failure", CARRIAGE_RETURN, LINE_FEED

;; Also: F1790 (PCAT86)
Error1790Text:
    .byte "1790-Disk 0 Error", CARRIAGE_RETURN, LINE_FEED

;; Also: F1791 (PCAT86)
Error1791Text:
    .byte "1791-Disk 1 Error", CARRIAGE_RETURN, LINE_FEED

.if VERSION >= 2

;; An adapter's ROM whose bytes don't add up to 0. Its address comes before.
;; Also: F3A (PCAT86)
RomErrorText:
    .byte "ROM  Error ", CARRIAGE_RETURN, LINE_FEED

;; After error 302.
;; Also: F3D1 (PCAT86)
UnlockText:
    .byte "    -Unlock System Unit Keylock ", CARRIAGE_RETURN, LINE_FEED

.endif

;; The types of fixed disks, from 1, by the numbers in the clock's memory. The size is that of the whole disk.
;; Also: FD_TBL (PCAT86)
DiskTypes:
    DiskType 306, 4, 128, 305           ; 1, 11 MB
    DiskType 615, 4, 300, 615           ; 2, 21 MB
    DiskType 615, 6, 300, 615           ; 3, 32 MB
    DiskType 940, 8, 512, 940           ; 4, 65 MB
    DiskType 940, 6, 512, 940           ; 5, 49 MB
    DiskType 615, 4, NO_CHANGE, 615     ; 6, 21 MB
    DiskType 462, 8, 256, 511           ; 7, 32 MB
    DiskType 733, 5, NO_CHANGE, 733     ; 8, 32 MB
    DiskType 900, 15, NO_CHANGE, 901    ; 9, 118 MB
    DiskType 820, 3, NO_CHANGE, 820     ; 10, 21 MB
    DiskType 855, 5, NO_CHANGE, 855     ; 11, 37 MB
    DiskType 855, 7, NO_CHANGE, 855     ; 12, 52 MB
    DiskType 306, 8, 128, 319           ; 13, 21 MB
    DiskType 733, 7, NO_CHANGE, 733     ; 14, 45 MB
    .res 16, 0                          ; 15, no disk
.if VERSION >= 2
    DiskType 612, 4, 0, 663             ; 16, 21 MB
    DiskType 977, 5, 300, 977           ; 17, 43 MB
    DiskType 977, 7, NO_CHANGE, 977     ; 18, 60 MB
    DiskType 1024, 7, 512, 1023         ; 19, 62 MB
    DiskType 733, 5, 300, 732           ; 20, 32 MB
    DiskType 733, 7, 300, 732           ; 21, 45 MB
    DiskType 733, 5, 300, 733           ; 22, 32 MB
    DiskType 306, 4, 0, 336             ; 23, 11 MB
    .res 24*16, 0                       ; 24 to 47, none
.endif
    .res $FE6F2-*, $00

;; Where the PC's BIOS has <BootServices>, for programs that go there.
.proc OldBoot
    jmp BootServices
.endproc

.if VERSION >= 2

;; What function $C0 of <SystemServices> gives.
;; Also: CONF_TBL (PCAT86)
SystemDescription:
    .word 8                             ; the bytes that follow
    .byte AT_MODEL
.if VERSION = 3
    .byte 1                             ; a kind of the model: 8 MHz
    .byte 0                             ; the BIOS's revision
.else
    .byte 0                             ; a kind of the model: 6 MHz
    .byte 1                             ; the BIOS's revision
.endif
    .byte %01110000                     ; two interrupt controllers, a clock, and calls for each key
    .byte 0, 0, 0, 0
.endif
    .res $FE729-*, $00

;; What the 8250's clock is divided by for each speed: 110, 150, 300, 600, 1200, 2400, 4800 and 9600 baud.
;; Also: A1 (PCAT86)
BaudDivisors:
    .word 1047
    .word 768
    .word 384
    .word 192
    .word 96
    .word 48
    .word 24
    .word 12

;; Where the PC's BIOS has <SerialServices>, for programs that go there.
.proc OldSerial
    jmp SerialServices
.endproc

    .res $FE82E-*, $00

;; Where the PC's BIOS has <KeyboardServices>, for programs that go there.
.proc OldKeyboard
    jmp KeyboardServices
.endproc

    .res $FE87E-*, $00

;; The scan codes of the shift and lock keys: Ins, Caps Lock, Num Lock, Scroll Lock, Alt, Ctrl, left Shift and right
;; Shift.
;; Also: K6 (PCAT86)
ShiftKeys:
    .byte INSERT_KEY
    .byte CAPS_LOCK_KEY, NUM_LOCK_KEY, SCROLL_LOCK_KEY, ALT_KEY, CTRL_KEY
    .byte LEFT_SHIFT_KEY, RIGHT_SHIFT_KEY

;; The bits of <ShiftKeys> in <ShiftState> and <ShiftKeysDown>.
;; Also: K7 (PCAT86)
ShiftBits:
    .byte INSERT_DOWN
    .byte CAPS_LOCK_DOWN, NUM_LOCK_DOWN, SCROLL_LOCK_DOWN, ALT_DOWN, CTRL_DOWN
    .byte LEFT_SHIFT_DOWN, RIGHT_SHIFT_DOWN

.if VERSION = 3

;; What the keys with scan codes 1 to 58 are with Ctrl, and then, from 59 on, what F1 to F10, Num Lock, Scroll Lock and
;; the keypad give in place of a character, as Tab and the keypad's * do before, or $FF for nothing. The last two are
;; F11 and F12.
;; Also: K8 (PCAT86)
CtrlCharacters:
    .byte 27, $FF, 0, $FF, $FF, $FF
    .byte 30, $FF, $FF, $FF, $FF, 31
    .byte $FF, 127, 148, 17, 23, 5
    .byte 18, 20, 25, 21, 9, 15
    .byte 16, 27, 29, 10, $FF, 1
    .byte 19, 4, 6, 7, 8, 10
    .byte 11, 12, $FF, $FF, $FF, $FF
    .byte 28, 26, 24, 3, 22, 2
    .byte 14, 13, $FF, $FF, $FF, $FF
    .byte 150, $FF, ' ', $FF
    .byte 94, 95, 96, 97, 98, 99
    .byte 100, 101, 102, 103, $FF, $FF
    .byte 119, 141, 132, 142, 115, 143
    .byte 116, 144, 117, 145, 118, 146
    .byte 147, $FF, $FF, $FF, 137, 138

;; What the keys with scan codes 1 to 58 are without Shift, or $FF for nothing, and then what F1 to F10 give in place of
;; a character. <KeypadScanCodes> goes on with scan code 71.
;; Also: K10 (PCAT86)
LowerCharacters:
    .byte 27, "12345"
    .byte "67890-"
    .byte '=', 8, 9, "qwe"
    .byte "rtyuio"
    .byte "p[]", $0D, $FF, 'a'
    .byte "sdfghj"
    .byte "kl;'`", $FF
    .byte "\zxcvb"
    .byte "nm,./"
    .byte $FF, '*', $FF, ' ', $FF
    .byte 59, 60, 61, 62, 63
    .byte 64, 65, 66, 67, 68
    .byte $FF, $FF

;; What the keypad's keys give without Num Lock, and then the key beside the left Shift of a keyboard with 102 keys, F11
;; and F12.
;; Also: K15 (PCAT86)
KeypadScanCodes:
    .byte 71, 72, 73, $FF, 75, $FF
    .byte 77, $FF, 79, 80, 81, 82
    .byte 83
    .byte $FF, $FF, '\', 133, 134
    .res $FE987-*, $00

;; Where the PC's BIOS has <KeyboardInterrupt>, for programs that go there.
.proc OldKeyboardInterrupt
    jmp KeyboardInterrupt
.endproc

;; What the keys with scan codes 1 to 58 are with Shift, or $FF for nothing. <ShiftScanCodes> and <KeypadCharacters> go
;; on with those from 59.
;; Also: K11 (PCAT86)
UpperCharacters:
    .byte 27, "!@#$%"
    .byte "^&*()_"
    .byte '+', 8, 0, "QWE"
    .byte "RTYUIO"
    .byte "P{}", $0D, $FF, 'A'
    .byte "SDFGHJ"
    .byte "KL:", '"', '~', $FF
    .byte "|ZXCVB"
    .byte "NM<>?"
    .byte $FF, '*', $FF, ' ', $FF

;; What F1 to F10 give with Shift in place of a character.
;; Also: K12 (PCAT86)
ShiftScanCodes:
    .byte 84, 85, 86, 87, 88
    .byte 89, 90, 91, 92, 93
    .byte $FF, $FF

;; What the keypad's keys are with Num Lock, and then the key beside the left Shift, F11 and F12 with Shift.
;; Also: K14 (PCAT86)
KeypadCharacters:
    .byte "789-456+1230."
    .byte $FF, $FF, '|', 135, 136

.else

;; What the keys with scan codes 1 to 58 are with Ctrl, or $FF for nothing.
;; Also: K8 (PCAT86)
CtrlCharacters:
    .byte 27, $FF, 0, $FF, $FF, $FF, 30, $FF
    .byte $FF, $FF, $FF, 31, $FF, 127, $FF, 17
    .byte 23, 5, 18, 20, 25, 21, 9, 15
    .byte 16, 27, 29, 10, $FF, 1, 19
    .byte 4, 6, 7, 8, 10, 11, 12, $FF, $FF
    .byte $FF, $FF, 28, 26, 24, 3, 22, 2
    .byte 14, 13, $FF, $FF, $FF, $FF, $FF, $FF
    .byte ' ', $FF

;; What the keys from scan code 59 on give with Ctrl in place of a character: F1 to F10, Num Lock, Scroll Lock, and then
;; the keypad.
;; Also: K9 (PCAT86)
CtrlScanCodes:
    .byte 94, 95, 96, 97, 98, 99, 100, 101
    .byte 102, 103, $FF, $FF, 119, $FF, 132, $FF
    .byte 115, $FF, 116, $FF, 117, $FF, 118, $FF
    .byte $FF

;; What the keys with scan codes 1 to 58 are without Shift.
;; Also: K10 (PCAT86)
LowerCharacters:
    .byte $1B, "1234567890-=", $08, $09
    .byte "qwertyuiop[]", $0D, $FF, "asdfghjkl;", $27
    .byte $60, $FF, $5C, "zxcvbnm,./", $FF, '*', $FF, ' '
    .byte $FF

;; What the keys with scan codes 1 to 58 are with Shift.
;; Also: K11 (PCAT86)
UpperCharacters:
    .byte 27, "!@#$", 37, $5E, "&*()_+", $08, 0
    .byte "QWERTYUIOP{}", $0D, $FF, "ASDFGHJKL:", '"'
    .byte $7E, $FF, "|ZXCVBNM<>?", $FF, 0, $FF, ' ', $FF

;; What F1 to F10 give with Shift.
;; Also: K12 (PCAT86)
ShiftScanCodes:
    .byte 84, 85, 86, 87, 88, 89, 90
    .byte 91, 92, 93

;; What F1 to F10 give with Alt.
;; Also: K13 (PCAT86)
AltScanCodes:
    .byte 104, 105, 106, 107, 108
    .byte 109, 110, 111, 112, 113

;; What the keypad's keys are with Num Lock, from scan code 71 on.
;; Also: K14 (PCAT86)
KeypadCharacters:
    .byte "789-456+1230."

;; What the keypad's keys give without Num Lock.
;; Also: K15 (PCAT86)
KeypadScanCodes:
    .byte 71, 72, 73, $FF, 75, $FF, 77
    .byte $FF, 79, 80, 81, 82, 83
    .res $FE987-*, $00

;; Where the PC's BIOS has <KeyboardInterrupt>, for programs that go there.
.proc OldKeyboardInterrupt
    jmp KeyboardInterrupt
.endproc

.endif
    .res $FEC59-*, $00

;; Where the PC's BIOS has <DisketteServices>, for programs that go there.
.proc OldDiskette
    jmp DisketteServices
.endproc

    .res $FEF57-*, $00

;; Where the PC's BIOS has <DisketteInterrupt>, for programs that go there.
.proc OldDisketteInterrupt
    jmp DisketteInterrupt
.endproc

    .res $FEFC7-*, $00

;; The parameters of a diskette drive, as the startup sets <DisketteTableVector>: those of a 1.2 MB diskette.
;; Also: DISK_BASE (PCAT86)
DisketteParameters:
    .byte %11011111, 2                  ; the head's times
    .byte 37                            ; how long the motor stays on, in ticks
    .byte 2                             ; 512 bytes in a sector
    .byte 15                            ; sectors in a track
    .byte $1B                           ; the gap between them
    .byte $FF                           ; the data's length for sectors of 128 bytes
    .byte $54                           ; the gap for a format
    .byte $F6                           ; what a format fills the sectors with
    .byte 15                            ; the time for the head to settle, in milliseconds
    .byte 8                             ; the time for the motor to start, in eighths of a second

;; Where the PC's BIOS has <PrinterServices>, for programs that go there.
.proc OldPrinter
    jmp PrinterServices
.endproc

    .res $FF045-*, $00

;; The display's services by AH, as the PC has them. The BIOS itself uses <DisplayFunctions>.
OldDisplayFunctions:
    .word SetMode-ROM_BASE
    .word SetCursorShape-ROM_BASE
    .word MoveCursor-ROM_BASE
    .word ReadCursor-ROM_BASE
    .word ReadPen-ROM_BASE
    .word ShowPage-ROM_BASE
    .word ScrollUp-ROM_BASE
    .word ScrollDown-ROM_BASE
    .word ReadCharacter-ROM_BASE
    .word WriteWithAttribute-ROM_BASE
    .word WriteCharacter-ROM_BASE
    .word SetColors-ROM_BASE
    .word WriteDot-ROM_BASE
    .word ReadDot-ROM_BASE
    .word WriteTerminal-ROM_BASE
    .word ReadMode-ROM_BASE

;; Where the PC's BIOS has <DisplayServices>, for programs that go there.
.proc OldDisplay
    jmp DisplayServices
.endproc

    .res $FF0A4-*, $00

;; The values of the 6845's 16 registers: for modes 0 and 1, for modes 2 and 3, for the graphics modes 4 to 6, and for
;; the monochrome adapter's mode 7. <ModeTableVector> has this table unless a program changes it.
;; Also: VIDEO_PARMS (PCAT86)
ModeTables:
    .byte $38, $28, $2D, $0A, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $71, $50, $5A, $0A, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $38, $28, $2D, $0A, $7F, 6, $64
    .byte $70, 2, 1, 6, 7
    .byte 0, 0, 0, 0
    .byte $61, $50, $52, $0F, $19, 6, $19
    .byte $19, 2, $0D, $0B, $0C
    .byte 0, 0, 0, 0

;; The bytes of a page, for each two modes.
;; Also: M5 (PCAT86)
PageLengths:
    .word 2048
    .word 4096
    .word 16384
    .word 16384

;; The characters in a line, for each mode.
;; Also: M6 (PCAT86)
ModeColumns:
    .byte 40, 40, 80, 80, 40, 40, 80, 80

;; What goes into <ColorMode>, or <MonochromeMode>, for each mode: bit 0, 80 columns; 1, graphics; 2, no colors; 3, the
;; display on; 4, 640 dots; 5, the attribute's bit 7 blinks.
;; Also: M7 (PCAT86)
ModeRegisters:
    .byte $2C, $28, $2D, $29, $2A, $2E, $1E, $29
    .res $FF841-*, $00

;; Where the PC's BIOS has <ReadMemorySize>, for programs that go there.
.proc OldMemorySize
    jmp ReadMemorySize
.endproc

    .res $FF84D-*, $00

;; Where the PC's BIOS has <ReadEquipment>, for programs that go there.
.proc OldEquipment
    jmp ReadEquipment
.endproc

    .res $FF859-*, $00

;; Where the PC's BIOS has <SystemServices>, for programs that go there.
.proc OldSystem
    jmp SystemServices
.endproc

    .res $FFA6E-*, $00

; The characters are the same as the PC's.
.include "../Bios/Font.asm"

;; Where the PC's BIOS has <ClockServices>, for programs that go there.
.proc OldClock
    jmp ClockServices
.endproc

    .res $FFEA5-*, $00

;; Where the PC's BIOS has <TimerInterrupt>, for programs that go there.
.proc OldTimer
    jmp TimerInterrupt
.endproc

    .res $FFEF3-*, $00

;; The offsets of the vectors of interrupts 8 to $1F, which are in <BIOS_SEGMENT>, or 0 where the BIOS has nothing.
;; Also: VECTOR_TABLE (PCAT86)
VectorTable:
    .word OldTimer-ROM_BASE             ; 8, the timer
    .word OldKeyboardInterrupt-ROM_BASE ; 9, the keyboard
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word OldDisketteInterrupt-ROM_BASE ; $0E, the diskette
    .word UnexpectedInterrupt-ROM_BASE
    .word OldDisplay-ROM_BASE           ; $10, the display
    .word OldEquipment-ROM_BASE
    .word OldMemorySize-ROM_BASE
    .word OldDiskette-ROM_BASE
    .word OldSerial-ROM_BASE
    .word OldSystem-ROM_BASE
    .word OldKeyboard-ROM_BASE
    .word OldPrinter-ROM_BASE
    .word 0                             ; $18, Cassette BASIC, which has a segment of its own
    .word OldBoot-ROM_BASE
    .word OldClock-ROM_BASE
    .word OldReturn-ROM_BASE            ; $1B, for a program, when Ctrl and Break are pressed
    .word OldReturn-ROM_BASE            ; $1C, for a program, at each tick
    .word ModeTables-ROM_BASE           ; $1D, <ModeTableVector>
    .word DisketteParameters-ROM_BASE   ; $1E, <DisketteTableVector>
    .word 0                             ; $1F, <FontVector>, none

;; The offsets of the vectors of interrupts $70 to $77, IRQ 8 to 15.
;; Also: SLAVE_VECTOR_TABLE (PCAT86)
SecondVectorTable:
    .word ClockInterrupt-ROM_BASE
    .word RedirectInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word MathInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .res $FFF53-*, $00

;; Where the PC's BIOS has the interrupt that does nothing.
.proc OldReturn
    iret
.endproc

;; Where the PC's BIOS has <PrintScreen>, for programs that go there.
.proc OldPrintScreen
    jmp PrintScreen
.endproc
    .res $FFF5A-*, $00

;; Ways to four of the BIOS's routines at addresses that are the same in all versions, three of them for calls from
;; another segment. IBM's listing has none of them, and nothing in the BIOS uses them.
.proc FarSetUpDisks
    call SetUpDisks
    retf
.endproc

;; See <FarSetUpDisks>.
.proc FarSetUpDiskettes
    call SetUpDiskettes
    retf
.endproc

;; See <FarSetUpDisks>.
.proc FarMoveHead
    call MoveHead
    retf
.endproc

;; See <FarSetUpDisks>. Goes on with a key as <KeyboardInterrupt> does.
.proc GoToHandleKey
    jmp KeyboardInterrupt::HandleKey
.endproc

    .res $FFFF0-*, $00

;; The first instruction after a reset, where the 80286 starts.
;; Also: P_O_R (PCAT86)
.proc PowerOn
    jmpf BIOS_SEGMENT:OldStart-ROM_BASE
.endproc

;; The date of the BIOS.
ReleaseDate:
.if VERSION = 3
    .byte "11/15/85"
.endif
.if VERSION = 2
    .byte "06/10/85"
.endif
.if VERSION = 1
    .byte "01/10/84"
.endif
    .byte 0

;; What the machine is, for programs.
ModelByte:
    .byte AT_MODEL

;; Makes the sum of the ROM's bytes 0, with Cassette BASIC's among them.
RomChecksum:
.if VERSION = 3 && ANY_SPEED = 0
    .byte $B7
.endif
.if VERSION = 3 && ANY_SPEED != 0
    .byte $AA
.endif
.if VERSION = 2
    .byte $07
.endif
.if VERSION = 1
    .byte $AD
.endif
