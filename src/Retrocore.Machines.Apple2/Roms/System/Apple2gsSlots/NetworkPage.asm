; retrocore: style=strict
;; Slot 7's ROM page ($C700-$C7FF): the entries of AppleTalk, which go through jumps in bank $E1 to the network's code.
.scope NetworkSlot

.if ROM_VERSION = 3
    ; Unused: this page has neither the entries for `PR#7` and Pascal nor the start from the network. Slots 1 and 2 have
    ; them.
    .res $C796 - *, 0

.else
;; `PR#7`'s and `IN#7`'s entry: it calls <NetworkBasicVector> with V set.
;;
;; At $C700.
;; In: A = the character to print, or the one under the cursor
.proc InitializeEntry
    .assert * = $C700, "InitializeEntry must stay at $C700."
    sep #%01000000
    bvs OutputEntry::Call

    ; Unused.
    nop
.endproc

;; BASIC's input entry. Its sec, and <OutputEntry>'s clc, tell programs that the page has Pascal's entries.
;;
;; At $C705.
.proc InputEntry
    .assert * = $C705, "InputEntry must stay at $C705."
    sec
    ; The opcode of bcc, which is not taken: its operand is OutputEntry's clc.
    .byte BCC_OPCODE
.endproc

;; BASIC's output entry.
;;
;; At $C707.
;; In: A = the character to print
.proc OutputEntry
    .assert * = $C707, "OutputEntry must stay at $C707."
    clc
    clv
    bvc Call

    ; Pascal's table: its signature, the kind of device, and its entries for init, read, write and status; then 0 for
    ; the optional entries, and the entry at $C714.
    .assert * = $C70B, "Pascal's table must stay at $C70B."
    .byte PASCAL_SIGNATURE, PASCAL_SERIAL_CARD
    .byte <PascalInitialize, <PascalRead, <PascalWrite, <PascalStatus
    .byte 0, <ControlEntry, 0

    ;; The entry that is the serial ports' extended interface: it calls <NetworkControlVector>.
    ;;
    ;; At $C714.
    ControlEntry:
    pha
    pha
    jsr EnterFirmware
    jsl NetworkControlVector
    bra LeaveFirmware

    ;; Calls the network's code for BASIC.
    Call:
    pha
    pha
    jsr EnterFirmware
    jsl NetworkBasicVector

    ;; Puts the speed and the program's banks back, and returns in emulation mode with the call's carry and overflow.
    LeaveFirmware:
    xba
    pla
    sta StateRegister
    pla
    sta SpeedRegister
    xba
    php
    sec
    xce
    plp
    rts
.endproc

;; Pascal's entry that starts the network. Y says which of the four entries it was: the slot times 16, and 4 more here.
.proc PascalInitialize
    iny
    ; Falls into PascalRead.
.endproc

;; Pascal's entry that reads: Y is 3 more.
.proc PascalRead
    iny
    ; Falls into PascalWrite.
.endproc

;; Pascal's entry that writes: Y is 2 more.
.proc PascalWrite
    iny
    ; Falls into PascalStatus.
.endproc

;; Pascal's entry for the status: Y is 1 more. All four call <NetworkPascalVector>.
;; Out: X = the error
.proc PascalStatus
    iny
    pha
    pha
    jsr EnterFirmware
    jsl NetworkPascalVector
    bra OutputEntry::LeaveFirmware
.endproc

;; Goes to native mode with 8-bit registers, the fast speed, and main memory but for page zero, which stays.
;; In: S = the stack, with two bytes under the return address for the state and the speed
;; Keeps: A, X, Y, carry, overflow
.proc EnterFirmware
    php
    clc
    xce
    plp
    sep #%00110000
    xba
    lda SpeedRegister
    sta 4,s
    ora #SPEED_FAST
    sta SpeedRegister
    lda StateRegister
    sta 3,s
    and #<~STATE_PROGRAM_BANKS
    sta StateRegister
    xba
    rts
.endproc

;; The names of the people who wrote AppleTalk's code.
Copyright:
    .byte "(C) Apple, 1986, Greg Seitz, Peter Richert, Ed Lai", 0

.endif
.include "NetworkEntries.asm"
.if ROM_VERSION = 3

    ; Unused.
    .res $C7F9 - *, 0

;; What tells programs that the page is AppleTalk's, and three bytes that nothing in the ROM reads.
Signature:
    .assert * = $C7F9, "Signature must stay at $C7F9."
    .byte 'A' & ASCII_BITS, 'T' & ASCII_BITS, 'L' & ASCII_BITS, 'K' & ASCII_BITS
    .byte $00, $20, $10
.else
.include "NetworkStart.asm"

;; What tells programs that the page is AppleTalk's, and three bytes that nothing in the ROM reads.
Signature:
    .assert * = $C7F9, "Signature must stay at $C7F9."
    .byte 'A' & ASCII_BITS, 'T' & ASCII_BITS, 'L' & ASCII_BITS, 'K' & ASCII_BITS
.if ROM_VERSION = 0
    .byte $00, $00, $10
.else
    .byte $00, $10, $10
.endif
.endif

.endscope
