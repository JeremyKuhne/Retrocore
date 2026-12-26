; retrocore: style=strict
; The memory expansion card in the second bank below $D000, $C580-$C6C1 in ROMs 3 and 4: copying between the card and
; memory, which has to work with the language card's RAM in place of the ROM, and the tables.
.include "MemoryCardEquates.asm"

.scope MemoryCard continued

;; Copies bytes from the card to memory.
;;
;; The language card's RAM is in during the copy, if the caller had it in, so a buffer there works too. Main or
;; auxiliary memory is written by bit 7 of the address on the card.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError = <MemoryCard::BAD_BLOCK> for an address past the card's end
;; Out: MemoryCard::ReturnedY = the count's high byte
;; Out: MemoryCard::ReturnedX = the count's low byte, or for a low byte of 0 what it was before
;; Keeps: X
;; Entry:
;;   BadAddress = reports <MemoryCard::BAD_BLOCK> and reads the ROM again
;; Also: PREAD (IICMEM87)
.proc ReadBytes
    phx
    ldx LanguageCardSwitch
    inc Keyboard,x
    plx
    lda CardOffset
    sta CardAddress,x
    lda CardOffset + 1
    sta CardAddressMiddle,x
    lda CardOffset + 2
    and #<~AUX_BUFFER
    cmp CardBanks,y
    bcs BadAddress
    sta CardAddressHigh,x
    bit AuxWriteState
    php
    sta AuxWriteOff
    bit CardOffset + 2
    bpl CopyPages
    sta AuxWriteOn

    ;; The whole pages, two bytes at a time.
    CopyPages:
    ldy #0
    lda ByteCount + 1
    sta ReturnedY
    beq CopyRest

    ;; The next two bytes.
    NextPair:
    lda CardData,x
    sta (Buffer),y
    iny
    lda CardData,x
    sta (Buffer),y
    iny
    bne NextPair
    inc Buffer + 1
    dec ByteCount + 1
    bne NextPair

    ;; The bytes after the pages. An odd count starts with the second of a pair.
    CopyRest:
    lda ByteCount
    beq RestoreAux
    sta ReturnedX
    lsr a
    bcs SecondByte

    ;; The next two bytes.
    NextOfRest:
    lda CardData,x
    sta (Buffer),y
    iny

    ;; The second byte of a pair.
    SecondByte:
    lda CardData,x
    sta (Buffer),y
    iny
    cpy ByteCount
    bne NextOfRest

    ;; Puts the write switch back as it was.
    RestoreAux:
    sta AuxWriteOff
    plp
    bpl ToDone
    sta AuxWriteOn

    ;; Goes past the error.
    ToDone:
    bra Done

    ;; Reports <MemoryCard::BAD_BLOCK> and reads the ROM again.
    BadAddress:
    lda #BAD_BLOCK
    sta ReturnedError

    ;; Reads the ROM again in place of the language card's RAM.
    Done:
    sta LanguageCardRomWriteBank2
    rts
.endproc

;; The bit of <MemoryCard::CardOffset>'s third byte for a buffer in auxiliary memory.
AUX_BUFFER = %10000000

;; Copies bytes from memory to the card, as <MemoryCard::ReadBytes> does the other way, but gives the count's low byte
;; for a count of whole pages too.
;; In: X = <MemoryCard::CARD_SWITCHES>, Y = <MemoryCard::PORT_PAGE>
;; Out: MemoryCard::ReturnedError = <MemoryCard::BAD_BLOCK> for an address past the card's end
;; Out: MemoryCard::ReturnedX, MemoryCard::ReturnedY = the count of bytes, low byte first
;; Keeps: X
;; Also: PWRITE (IICMEM87)
.proc WriteBytes
    phx
    ldx LanguageCardSwitch
    inc Keyboard,x
    plx
    lda CardOffset
    sta CardAddress,x
    lda CardOffset + 1
    sta CardAddressMiddle,x
    lda CardOffset + 2
    and #<~AUX_BUFFER
    cmp CardBanks,y
    bcs ReadBytes::BadAddress
    sta CardAddressHigh,x
    bit AuxReadState
    php
    sta AuxReadOff
    bit CardOffset + 2
    bpl CopyPages
    sta AuxReadOn

    ;; The whole pages, two bytes at a time.
    CopyPages:
    ldy #0
    lda ByteCount + 1
    sta ReturnedY
    beq CopyRest

    ;; The next two bytes.
    NextPair:
    lda (Buffer),y
    sta CardData,x
    iny
    lda (Buffer),y
    sta CardData,x
    iny
    bne NextPair
    inc Buffer + 1
    dec ByteCount + 1
    bne NextPair

    ;; The bytes after the pages. An odd count starts with the second of a pair.
    CopyRest:
    lda ByteCount
    sta ReturnedX
    beq RestoreAux
    lsr a
    bcs SecondByte

    ;; The next two bytes.
    NextOfRest:
    lda (Buffer),y
    sta CardData,x
    iny

    ;; The second byte of a pair.
    SecondByte:
    lda (Buffer),y
    sta CardData,x
    iny
    cpy ByteCount
    bne NextOfRest

    ;; Puts the read switch back as it was.
    RestoreAux:
    sta AuxReadOff
    plp
    bpl Done
    sta AuxReadOn

    ;; Reads the ROM again in place of the language card's RAM.
    Done:
    sta LanguageCardRomWriteBank2
    rts
.endproc

;; What `Status` gives for unit 1: the status, which has the size in blocks, and the rest of the device's information
;; block. <MemoryCard::UnitStatus> puts the size's middle byte in.
;; Also: STATTBL (IICMEM87)
Information:
    ; A block device that is on line, and can be written, read and formatted.
    .byte %11111000
    .byte 0, 0, 0
.assert * - Information = STATUS_SIZE, "The status must have STATUS_SIZE bytes."

    ; The name's length and the name, without bits 7.
    .byte 7
    .byte 'R' & $7F, 'A' & $7F, 'M' & $7F, 'C' & $7F, 'A' & $7F, 'R' & $7F, 'D' & $7F
    .res 9, ' ' & $7F

    ; The device's type and subtype, a memory card's, and the firmware's version.
    .byte 0, 0
    .if ROM_VERSION = 3
    .byte 1, 1
    .else
    .byte 2, 1
    .endif
.assert * - Information = INFORMATION_SIZE, "The information block must have INFORMATION_SIZE bytes."

;; Bit 7 is set for a call without a list.
ANY_COUNT = $FF

;; How many calls there are.
CALL_COUNT = FIRST_PRODOS_CALL + TEST_CARD + 1

;; How many parameters the list of each call must have, by the call's number, or <MemoryCard::ANY_COUNT>.
;; Also: PARMTBL (IICMEM87)
ParameterCounts:
    ; Status, ReadBlock, WriteBlock, Format, Control, Init, Open, Close, Read and Write.
    .byte 3, 3
    .byte 3, 3
    .byte 3, 3
    .byte 1, 1
    .byte 3, 3
    .byte 1, 1
    .byte 1, 1
    .byte 1, 1
    .byte 4, 4
    .byte 4, 4
.assert * - ParameterCounts = FIRST_PRODOS_CALL, "SmartPort has FIRST_PRODOS_CALL calls."
    .res CALL_COUNT - FIRST_PRODOS_CALL, ANY_COUNT

;; One entry of <MemoryCard::Routines>: the low byte of a routine's address, less one as rts needs it.
;; Parameters:
;;   routine = the routine, in the page <MemoryCard::ROUTINE_PAGE>
.macro CardRoutine routine
    .assert >(routine - 1) = ROUTINE_PAGE, "A call's routine must be in ROUTINE_PAGE."
    .byte <(routine - 1)
.endmacro

;; The routine of each call, by the call's number.
;; Also: UNDTBL (IICMEM87)
Routines:
    ; Status.
    CardRoutine PortStatus
    CardRoutine UnitStatus

    ; ReadBlock.
    CardRoutine Perform::BadCall
    CardRoutine ReadBlock

    ; WriteBlock.
    CardRoutine Perform::BadCall
    CardRoutine ReadBlock::Write

    ; Format, which has nothing to do for unit 1.
    CardRoutine Perform::BadCall
    CardRoutine Perform::Return

    ; Control.
    CardRoutine ControlUnit
    CardRoutine ControlUnit

    ; Init.
    CardRoutine Perform::Return
    CardRoutine Perform::Return

    ; Open and Close, which are for devices that aren't disks.
    CardRoutine Perform::BadCall
    CardRoutine Perform::BadCall
    CardRoutine Perform::BadCall
    CardRoutine Perform::BadCall

    ; Read.
    CardRoutine Perform::BadCall
    CardRoutine ToReadBytes

    ; Write.
    CardRoutine Perform::BadCall
    CardRoutine ToWriteBytes

    ; ProDOS's status, read, write and format.
    CardRoutine ProDosStatus
    CardRoutine ProDosRead
    CardRoutine ProDosRead::Write
    CardRoutine Perform::Return

    ; DOS's sectors and the test.
    CardRoutine ToDosSector
    CardRoutine ToTest
.assert * - Routines = CALL_COUNT, "Each call has a routine."

;; Starts the card's program for the first bank, or makes DOS use the card: <MemoryCard::ReadBootBlock> with the ROM
;; read in place of the language card's RAM.
;; In: A = <InputHookHigh>
.proc Start
    .assert * = SecondBank::StartMemoryCard, "MemoryCard::Start must stay where SecondBank has it."
    phx
    jsr SwitchRomIn
    phy
    sty LanguageCardSwitch
    jsr ReadBootBlock
    .if ROM_VERSION = 5
    bra MouseCalls::ReturnToFirst
    .else
    jmp ReturnWithLanguageCard
    .endif
.endproc

.endscope
