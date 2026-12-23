; retrocore: style=strict
;; The patch of an old GS/OS's drivers, and the call of the operating system with the parameters on the stack
;; ($E5A1-$E700).

;; Looks once, when the program calls the Toolbox, at the operating system. In a GS/OS of version 2.0 it sets a word
;; of a driver that is as <DriverChecks> says.
;; Out: SystemState = with the bits that are set
.proc CheckPatches
    ;; The caller's direct page.
    KeptPage = $01

    ;; The drivers that are left.
    Count = $03

    ;; The address of an entry of the list.
    Entry = $05

    ;; The address of a driver's record.
    Driver = $09

    lda SystemEntry
    and #$00FF
    cmp #JML_OPCODE
    bne Return
    lda l:SystemState
    tax
    and #SYSTEM_IS_GSOS
    beq LookAtSystem

    ;; Returns.
    Return:
    rtl

    ;; It hasn't seen GS/OS yet. Has it looked before, and is the bit for the old one clear?
    LookAtSystem:
    txa
    bit #SYSTEM_LOOKED
    beq Look
    bit #SYSTEM_OLD_GSOS
    beq Return

    ;; Is it GS/OS that the machine has started with, and does it run? No system may run at the first look.
    Look:
    lda SystemStarted
    and #$00FF
    cmp #KIND_GSOS
    bne Return
    lda SystemKind
    and #$00FF
    cmp #KIND_GSOS
    beq IsGsos
    cmp #KIND_NONE
    bne Return
    txa
    and #SYSTEM_LOOKED
    bne Return

    ;; Gets its version, into the word on the stack.
    IsGsos:
    txa
    ora #SYSTEM_CHECKED
    sta SystemState
    phb
    pea 0
    plb
    plb
    pha
    tsc
    inc a
    pea 0
    pha
    pea GET_VERSION
    jsl SystemStackEntry
    pla
    plb
    and #$7FFF
    cmp #OLD_GSOS_VERSION
    bne Return
    lda SystemState
    ora #SYSTEM_OLD_GSOS
    sta SystemState
    pha

    ; The list's address and three other words are the variables.
    pha
    lda l:PatchedDrivers + 2
    pha
    lda l:PatchedDrivers
    pha
    pha
    phd
    tsc
    tcd
    lda [Entry]
    beq Finish
    sta Count
    lda #DRIVER_FIRST
    bra AddToEntry

    ;; Is it one of the drivers for the patch?
    NextDriver:
    ldy #DRIVER_STATE
    lda [Entry],y
    bne StepDriver
    ldy #DRIVER_RECORD + 2
    lda [Entry],y
    sta Driver + 2
    dey
    dey
    lda [Entry],y
    sta Driver
    ldx #0

    ;; Compares a word of its record.
    NextCheck:
    lda l:FIRMWARE_BANK + DriverChecks,x
    tay
    lda [Driver],y
    cmp l:FIRMWARE_BANK + DriverChecks + 2,x
    bne StepDriver
    inx
    inx
    inx
    inx
    cpx #DRIVER_CHECKS_SIZE
    bcc NextCheck
    ldy #DRIVER_PATCH_TEST
    lda [Driver],y
    cmp #1
    beq StepDriver
    lda #2
    ldy #DRIVER_PATCHED
    sta [Driver],y
    bra Finish

    ;; Goes on to the next one.
    StepDriver:
    lda #DRIVER_ENTRY

    ;; Adds A to the entry's address.
    AddToEntry:
    clc
    adc Entry
    sta Entry
    bcc CountDown
    inc Entry + 2

    ;; Is there another one?
    CountDown:
    dec Count
    bpl NextDriver

    ;; Takes the variables off the stack.
    Finish:
    pld
    pla
    pla
    pla
    pla
    pla
    rtl
.endproc

;; What the record of a driver for the patch has: the place and the value of each word.
DriverChecks:
    .word $08, $43EC
    .word $2E, $0005
    .word $34, $0003
    .word $40, $0002
    .word $42, $0001
    .word $44, $00C0
    .word $4A, $0001

;; Sets <SystemStackEntry> to <CallSystemFromStack>. <SystemStackJump> is the jump.
.proc SetSystemStackEntry
    lda FIRMWARE_BANK + SystemStackJump
    sta SystemStackEntry
    lda FIRMWARE_BANK + SystemStackJump + 2
    sta SystemStackEntry + 2
    rtl
.endproc

;; The jump to <CallSystemFromStack>.
SystemStackJump:
    jml FIRMWARE_BANK + CallSystemFromStack

;; Calls the operating system with parameters that are on the stack: builds a call with them after it on the stack,
;; and runs that.
;; In: S = the return address, three bytes, then the call's number, two bytes, and the address of its parameters, four
;;   bytes
;; Out: A = 0 or the error, carry = set for an error, S = without the parameters
.proc CallSystemFromStack
    ldx #SYSTEM_CALL_SIZE - 2

    ;; Copies a word of <SystemCall> to the stack.
    CopyWord:
    lda l:FIRMWARE_BANK + SystemCall,x
    pha
    dex
    dex
    bpl CopyWord

    ; The call's number and the address go into the copy.
    lda 16,s
    sta 5,s
    lda 18,s
    sta 7,s
    lda 20,s
    sta 9,s

    ; The return address goes over the parameters.
    lda 13,s
    sta 19,s
    lda 14,s
    sta 20,s
    tsc
    jsl FIRMWARE_BANK + GoToStack
    tay
    ldx #16

    ;; Takes the copy off the stack.
    PullWord:
    pla
    dex
    dex
    bpl PullWord
    tya
    cmp #1
    rtl
.endproc

;; Goes to code on the stack.
;; In: A = its address, less one
.proc GoToStack
    pea 0
    phb
    sta 1,s
    rtl
.endproc

;; The call that <CallSystemFromStack> copies: the parts for the number and the address are 0 here.
SystemCall:
    jsl SystemEntry
    .word 0
    .dword 0
    rtl
    .byte 0
