; retrocore: style=strict
;; Port 4's ROM page in the IIc's ROMs from the third on, $C400-$C4FF: the memory expansion card as a disk, for `BASIC`,
;; ProDOS, SmartPort and DOS 3.3, and the start from it. The work is in the second ROM bank.
.scope MemoryCard

;; ProDOS's command, or SmartPort's.
Command = Address4

;; ProDOS's unit: bit 7 is set for the second drive.
Unit = Address4High

;; How many bytes from <MemoryCard::Command> a call saves and puts back.
SAVED_SIZE = 10

;; The page of the port.
PORT_PAGE = $C4

;; The page of the port where a power-up goes on when the card has no program: the disk drives', port 6, or in the IIc
;; Plus port 5, whose firmware runs its built-in 3.5-inch drive.
.if ROM_VERSION = 5
NEXT_PAGE = $C5
.else
NEXT_PAGE = $C6
.endif

;; The pointer with which a power-up looks for a port to start from (2 bytes).
StartPointer = SlotPointer

;; Where a disk's boot block goes.
BootBlock = $0800

;; The port times 16, which the boot block takes in X.
PORT_TIMES_16 = $40

;; The line of the message, the last but one.
MESSAGE_LINE = 23

;; The low byte of the switch that brings back what the language card had before the call.
LanguageCardSwitch = $0678

;; The second bank's result: the error.
ReturnedError = $04F8

;; The second bank's result for X.
ReturnedX = $0578

;; The second bank's result for Y.
ReturnedY = $05F8

; The calls that the second bank knows. SmartPort's come first, two for each command: one for unit 0, one for unit 1.

;; What a call of ProDOS's commands, 0 to 3, is numbered from.
FIRST_PRODOS_CALL = 20

;; The number after ProDOS's commands, for DOS's sectors.
DOS_SECTOR = 4

;; The number after it, for the card's test.
TEST_CARD = 5

; SmartPort's errors.

;; There is no such call.
BAD_CALL = $01

;; There is no such unit.
BAD_UNIT = $11

;; ProDOS's error for a unit that is not there.
NO_DEVICE = $28

; DOS 3.3.

;; DOS's pointer to the parameters of its sector reader and writer, RWTS.
DosParameters = SavedStatus

;; DOS's RWTS after its first two instructions, which <MemoryCard::DosEntry> has performed.
DosContinue = $BD04

;; The offset of the slot times 16 in DOS's parameters.
DOS_SLOT = 1

;; The offset of the error in DOS's parameters.
DOS_ERROR = $0D

;; DOS's error of a disk that can't be read or written.
DOS_DRIVE_ERROR = $80

;; Port 4's entry, which `PR#4` and a power-up run.
;;
;; At $C400. Bytes $C401, $C403, $C405 and $C407 are $20, $00, $03 and $00, by which programs know a SmartPort.
.proc FirstEntry
    .assert * = $C400, "MemoryCard::FirstEntry must stay at $C400."
    cmp #$20
    cmp #$00
    cmp #$03
    cmp #$00

    ; Always taken.
    bcs Start
.endproc

;; Tests the memory card: copies a test program to $2000, in the second bank, and runs it.
;;
;; At $C40A.
.proc Test
    .assert * = $C40A, "MemoryCard::Test must stay at $C40A."
    ldy #TEST_CARD
    bne Perform
.endproc

;; Starts the program on the card, if it has one. If not, a power-up goes on with a disk's start
;; (<MemoryCard::NEXT_PAGE>), and otherwise it shows <Port1::MemoryCardMessage> and goes to `BASIC`.
;;
;; `PR#4` while DOS 3.3 is in memory does not come back from <MemoryCard::ReadBootBlock>, which makes DOS use the card
;; (<MemoryCard::DosEntry>).
.proc Start
    sei
    lda InputHookHigh

    ; Never taken: the carry is set.
    bcc ProDosCall::CheckCommand
    pha
    jsr SetKeyboard
    jsr SetScreen
    pla
    jsr ReadBootBlock
    ldx BootBlock + 1
    beq NoProgram
    ldx #PORT_TIMES_16
    jmp BootBlock + 1

    ;; There is no program. At power-up the pointer has this page.
    NoProgram:
    lda StartPointer
    bne ShowMessage
    lda StartPointer + 1
    cmp #PORT_PAGE
    bne ShowMessage
    lda #NEXT_PAGE
    sta StartPointer + 1
    jmp (StartPointer)

    ;; X is 0 here.
    ShowMessage:
    lda #MESSAGE_LINE
    sta CV

    ;; The next character. The message ends with 0.
    NextCharacter:
    lda Port1::MemoryCardMessage,x
    beq Done
    jsr CharacterOut
    inx
    bne NextCharacter

    ;; Goes on in `BASIC`.
    Done:
    jmp BasicColdStart
.endproc

;; Goes to <Mouse::SetMouse>. Nothing in the ROM calls it.
.proc ToSetMouse
    jmp Mouse::SetMouse
.endproc

;; ProDOS's entry.
;;
;; At $C44E, the offset in <MemoryCard::DriverOffset>.
.proc ProDosEntry
    .assert * = $C44E, "MemoryCard::ProDosEntry must stay at $C44E."
    jmp ProDosCall
.endproc

;; SmartPort's entry, 3 bytes after ProDOS's: after the jsr come the command and the address of its parameters.
.proc SmartPortEntry
    .assert * = $C451, "MemoryCard::SmartPortEntry must stay at $C451."
    jmp SmartPortCall
.endproc

;; ProDOS's call, with its command in <MemoryCard::Command> and after that the unit, the buffer and the block. The card
;; is the port's first drive, and there is no second.
;; Out: carry = set for an error, A = the error or 0
;; Entry:
;;   CheckCommand = the same with the command in Y, and A the error for a wrong one
.proc ProDosCall
    lda #NO_DEVICE
    ldx Unit
    bmi Finish
    lda #BAD_CALL
    ldy Command

    ;; The same with the command in Y.
    ;; In: A = the error when the command is over 3
    CheckCommand:
    cpy #DOS_SECTOR
    bcs Finish
    ; Falls into Perform.
.endproc

;; Performs a call that is numbered from <MemoryCard::FIRST_PRODOS_CALL>, and leaves <MemoryCard::Command> and the 9
;; bytes after it as they were.
;; In: Y = the call: ProDOS's command, <MemoryCard::DOS_SECTOR> or <MemoryCard::TEST_CARD>
;; Out: carry = set for an error, A = the error or 0
.proc Perform
    ldx #SAVED_SIZE

    ;; The next byte, from the last.
    Next:
    lda Command - 1,x
    pha
    dex
    bne Next
    tya
    clc
    adc #FIRST_PRODOS_CALL
    ; Falls into PerformCall.
.endproc

;; Has the second bank make the call, and puts the bytes at <MemoryCard::Command> back from the stack.
;; In: A = the call
;; Out: carry = set for an error, A = the error or 0, X and Y = the results
;; Entry:
;;   Restore = only puts the bytes back, for the error in <MemoryCard::ReturnedError>
.proc PerformCall
    jsr CallInSecondBank

    ;; Only puts the bytes back.
    Restore:
    ldx #0

    ;; The next byte, from the first.
    Next:
    pla
    sta Command,x
    inx
    cpx #SAVED_SIZE
    bcc Next
    ldx ReturnedX
    ldy ReturnedY
    lda ReturnedError
    ; Falls into Finish.
.endproc

;; Sets the carry for an error, and zero for none.
;; In: A = the error or 0
.proc Finish
    cmp #1
    ora #0
    rts
.endproc

;; Ends <MemoryCard::SmartPortCall> with <MemoryCard::BAD_CALL>.
.proc BadCall
    lda #BAD_CALL
    bne BadUnit::Store
.endproc

;; Ends <MemoryCard::SmartPortCall> with <MemoryCard::BAD_UNIT>.
;; Entry:
;;   Store = ends it with the error in A
.proc BadUnit
    lda #BAD_UNIT

    ;; Ends it with the error in A, which is not 0.
    Store:
    sta ReturnedError
    bne PerformCall::Restore
.endproc

;; SmartPort's call.
;;
;; The parameters that the call's list has go to <MemoryCard::Command> + 1 up: how many there are, the unit, and what
;; the command takes. The unit is 0, for the port itself, or 1.
;; Out: carry = set for an error, A = the error or 0, X and Y = the results
.proc SmartPortCall
    ; The return address goes 3 bytes on, past the command and the list's address. Y and X keep it.
    pla
    tay
    cmp #$100 - INLINE_SIZE
    pla
    tax
    adc #0
    pha
    tya
    adc #INLINE_SIZE
    pha

    ; Saves the bytes, the last of which is a pointer's high byte.
    lda InlinePointer + 1
    pha
    stx InlinePointer + 1
    ldx #SAVED_SIZE - 1

    ;; The next byte, from the last but one.
    NextSaved:
    lda Command - 1,x
    pha
    dex
    bne NextSaved
    sty InlinePointer
    ldy #INLINE_SIZE

    ;; The list's address goes to <MemoryCard::Command>, and the command is left in A. The first byte stored is of no
    ;; use.
    NextInline:
    sta a:Command - 1,y
    lda (InlinePointer),y
    dey
    bne NextInline
    tax
    ldy #SAVED_SIZE - 2

    ;; The next byte of the list, from the last. The first goes over the pointer's high byte, once it is not needed.
    NextParameter:
    lda (Command),y
    sta Unit,y
    dey
    bpl NextParameter

    ; The unit goes into the carry, and from there with the command into the call's number.
    lsr ListUnit
    bne BadUnit
    txa
    rol a
    cmp #FIRST_PRODOS_CALL
    bcs BadCall
    bcc PerformCall

    ;; The unit in the parameters.
    ListUnit = Command + 2

    ;; The pointer to the byte before the command after the jsr.
    InlinePointer = Command + 8

    ;; How many bytes follow the jsr.
    INLINE_SIZE = 3
.endproc

;; DOS 3.3's sector reader and writer, for a disk in port 4: the second bank makes DOS's $BD00 jump here.
;;
;; At $C4D1.
;; In: Y/A = the address of DOS's parameters
;; Out: carry = set for an error, which the parameters have too
.proc DosEntry
    .assert * = $C4D1, "MemoryCard::DosEntry must stay at $C4D1."
    sty DosParameters
    sta DosParameters + 1
    ldy #DOS_SLOT
    lda (DosParameters),y
    cmp #PORT_TIMES_16
    beq Ours
    jmp DosContinue

    ;; For this port.
    Ours:
    ldy #DOS_SECTOR
    jsr Perform
    beq StoreError
    lda #DOS_DRIVE_ERROR

    ;; Stores the error, or 0.
    StoreError:
    ldy #DOS_ERROR
    sta (DosParameters),y
    rts
.endproc

    ; Unused.
    .res $C4FA - *

    ; This byte has no use that the IIc's documents tell.
    .byte $11

;; What programs read of a SmartPort's page, from $C4FB: the kind, a memory card; the blocks, 0 as only a status call
;; tells them; and ProDOS's byte for the drive: one drive, and status, reading, writing and formatting.
PageData:
.assert * = $C4FB, "MemoryCard::PageData must stay at $C4FB."
    .byte %00000001
    .word 0
    .byte %01001111

;; The offset of <MemoryCard::ProDosEntry> in the page.
DriverOffset:
    .byte <ProDosEntry
.assert * = $C500, "The memory card's page must end at $C4FF."

.endscope
