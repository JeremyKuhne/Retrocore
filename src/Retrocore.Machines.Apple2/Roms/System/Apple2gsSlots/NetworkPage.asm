; retrocore: style=strict
;; Slot 7's ROM page ($C700-$C7FF): the entries of AppleTalk, which go through jumps in bank $E1 to the network's code.
.scope NetworkSlot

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

;; Says that a routine is not to be interrupted by the network's work, through <NetworkEnterVector>.
;;
;; At $C796.
.proc Enter
    .assert * = $C796, "Enter must stay at $C796."
    jsl NetworkEnterVector
    rts
.endproc

;; Says that such a routine has ended, through <NetworkLeaveVector>.
;;
;; At $C79B.
.proc Leave
    .assert * = $C79B, "Leave must stay at $C79B."
    jsl NetworkLeaveVector
    rts
.endproc

;; Goes to <NetworkRoutine>, with its bank as the data bank. AppleTalk's code calls it far for the routine that a
;; program wants to run when a call has ended.
;;
;; At $C7A0.
;; In: carry = set for emulation mode
;; In: NetworkRoutine = the routine's address and bank
;; In: D = 0
;; Entry:
;;   Native = stays in native mode
.proc CallRoutine
    .assert * = $C7A0, "CallRoutine must stay at $C7A0."
    xce

    Native:
    ; Pushes the address's high byte and its bank, and pulls both.
    pei (NetworkRoutine + 1)
    plb
    plb
    jml [NetworkRoutine]
.endproc

;; A routine for the end of a call that does nothing but go back to native mode.
;;
;; At $C7A8.
.proc EmptyRoutine
    .assert * = $C7A8, "EmptyRoutine must stay at $C7A8."
    clc
    xce
    rtl
.endproc

;; What <NetworkPascalVector> goes to without the network's code.
;;
;; At $C7AB.
;; Out: X = $FF
.proc NoPascal
    .assert * = $C7AB, "NoPascal must stay at $C7AB."
    ldx #$FF
    rtl
.endproc

;; Calls <NetworkRunVector> from emulation mode, and goes on at <NetworkContinuation> when it returns with V set.
;;
;; At $C7AE.
.proc Run
    .assert * = $C7AE, "Run must stay at $C7AE."
    clc
    xce
    jsl NetworkRunVector
    php
    sec
    xce
    plp
    bvc Return
    lda NetworkContinuation + 1
    pha
    lda NetworkContinuation
    pha

    ;; Returns to the caller, or to the address that was pushed.
    Return:
    rts

    ; Unused.
    .res $C7D8 - *, 0
.endproc

;; Goes to the serial firmware for BASIC. Nothing in the ROM calls it.
;;
;; At $C7D8.
.proc ToSerialBasic
    .assert * = $C7D8, "ToSerialBasic must stay at $C7D8."
    jml SerialBasic
.endproc

;; Goes to the serial firmware for Pascal. Nothing in the ROM calls it.
;;
;; At $C7DC.
.proc ToSerialPascal
    .assert * = $C7DC, "ToSerialPascal must stay at $C7DC."
    jml SerialPascal
.endproc

;; Starts the machine from the network, for the Monitor's <Apple2gsMonitor:Startup>.
;;
;; At $C7E0.
.proc Start
    .assert * = $C7E0, "Start must stay at $C7E0."
    clc
    xce
    rep #%00110000
    .a16
    .i16
    ldx #.loword(NetworkStartList)
    ldy #.bankbyte(NetworkStartList)
    lda #NETWORK_START_CALL
    sta NetworkStartList
    jml NetworkCallVector
    .a8
    .i8

    ; Unused.
    .byte 0, 0, 0, 0
.endproc

;; What tells programs that the page is AppleTalk's, and three bytes that nothing in the ROM reads.
Signature:
    .assert * = $C7F9, "Signature must stay at $C7F9."
    .byte 'A' & ASCII_BITS, 'T' & ASCII_BITS, 'L' & ASCII_BITS, 'K' & ASCII_BITS
    .byte $00, $10, $10

.endscope
