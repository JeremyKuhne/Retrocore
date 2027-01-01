; retrocore: style=strict
;; The entries in a port's ROM page ($Cn00-$Cn79), the same in slots 1 and 2.
;;
;; `SlotPages.asm` includes this file in each port's scope, with `PAGE` as the page. A program calls the entries in
;; emulation mode in bank $00, and each calls the firmware in native mode at the fast speed.

;; `PR#`'s and `IN#`'s entry: starts the port, connects BASIC to it, and prints or reads.
;;
;; At $Cn00.
;; In: A = the character to print, or the one under the cursor
;; Out: A = the character
;; Keeps: X, Y
.proc InitializeEntry
    .assert <* = 0, "InitializeEntry must start its page."
    sep #%01000000
    bvs OutputEntry::Call

    ; Unused.
    nop
.endproc

;; BASIC's input entry. Its sec, and <OutputEntry>'s clc, tell programs that the card has Pascal's entries.
;;
;; At $Cn05.
;; In: A = the character under the cursor
;; Out: A = the character read
;; Keeps: X, Y
.proc InputEntry
    .assert <* = $05, "InputEntry must stay at $Cn05."
    sec
    ; The opcode of bcc, which is not taken: its operand is OutputEntry's clc.
    .byte BCC_OPCODE
.endproc

;; BASIC's output entry.
;;
;; At $Cn07.
;; In: A = the character to print
;; Keeps: A, X, Y
.proc OutputEntry
    .assert <* = $07, "OutputEntry must stay at $Cn07."
    clc
    clv
    bvc Call

    ; Pascal's table: its signature, the kind of device (a serial or parallel card), and its entries for init, read,
    ; write and status; then 0 for the optional entries, and the extended interface's.
    .assert <* = $0B, "Pascal's table must stay at $Cn0B."
    .byte PASCAL_SIGNATURE, PASCAL_SERIAL_CARD
    .byte <PascalInitialize, <PascalRead, <PascalWrite, <PascalStatus
    .byte 0, <ExtendedEntry, 0

    ;; The extended interface's entry.
    ;;
    ;; At $Cn14.
    ;; In: A, X, Y = the address of the call's list, from its low byte to its bank
    ;; Keeps: carry in ROM 00 and ROM 01, so only the list's result tells of an error
    ;; Out: carry = set for an error in ROM 03
    ExtendedEntry:
    pha
    pha
    jsr EnterFirmware
    php
    sei
    xba
    lda #PAGE
    sta ExpansionRomSlot
    xba
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ChooseExtended
.else
    jsl FIRMWARE_BANK + SerialEntries::Extended
.endif
.if ROM_VERSION = 3
    ; The call's carry stays, in bit 0 of A while the plp puts the interrupts back.
    rol a
    plp
    lsr a
.else
    plp
.endif
    bra LeaveFirmware

    ;; Calls the firmware for BASIC.
    Call:
    pha
    pha
    jsr EnterFirmware
    phx
    ldx #PAGE
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ChooseBasic
.else
    jsl FIRMWARE_BANK + SerialEntries::Basic
.endif
    plx

    ;; Puts the speed and the program's banks back, and returns in emulation mode with the firmware's flags.
    LeaveFirmware:
    xba
    pla
    sta SpeedRegister
    pla
    sta StateRegister
    xba
    php
    sec
    xce
    plp
    rts
.endproc

;; Pascal's entry that starts the port.
;; In: X = the page
;; In: Y = the slot times 16
;; Out: X = 0
.proc PascalInitialize
    iny
    ; Falls into PascalRead.
.endproc

;; Pascal's entry that waits for a character.
;; In: X = the page
;; In: Y = the slot times 16
;; Out: A = the character, X = 0
.proc PascalRead
    iny
    ; Falls into PascalWrite.
.endproc

;; Pascal's entry that sends a character.
;; In: A = the character
;; In: X = the page
;; In: Y = the slot times 16
;; Out: X = 0
.proc PascalWrite
    iny
    ; Falls into PascalStatus.
.endproc

;; Pascal's entry that says whether the port can send, or has a character. <PascalPort> has the entries' work.
;; In: A = 0 to send, 1 to receive
;; In: X = the page
;; In: Y = the slot times 16
;; Out: carry = set for yes
;; Out: X = 0, or <PASCAL_BAD_REQUEST> for another A
.proc PascalStatus
    iny
    pha
    pha
    jsr EnterFirmware
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + ChoosePascal
.else
    jsl FIRMWARE_BANK + SerialEntries::Pascal
.endif
    bra OutputEntry::LeaveFirmware
.endproc

;; Goes to native mode with 8-bit registers, the fast speed and main memory, and says that the port is the chip's.
;; In: S = the stack, with two bytes under the return address for the speed and the state
;; Keeps: A, X, Y, carry, overflow
.proc EnterFirmware
    php
    clc
    xce
    pha
    lda SpeedRegister
    sta 5,s
    ora #SPEED_FAST
    sta SpeedRegister
    lda StateRegister
    sta 6,s
    and #<~STATE_PROGRAM_BANKS
    sta StateRegister
    lda #0
    sta NetworkFlag + PAGE
    pla
    plp
    sep #%00110000
    rts
.endproc

;; Three letters that nothing in the ROM reads.
Initials:
    .byte 'M' & ASCII_BITS, 'S' & ASCII_BITS, 'A' & ASCII_BITS
