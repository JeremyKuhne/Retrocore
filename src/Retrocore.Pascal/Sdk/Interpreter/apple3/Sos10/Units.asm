; retrocore: style=strict
;; The rest of the first interpreter's BIOS: writing to block devices, the character devices, which read and write a
;; byte at a time, the attached units, the device table, and code for debugging that nothing calls.

; Block devices.

;; The BIOS's disk read, to the data's banks: see <ReadBlocks>.
.proc DiskRead
    lda #0
    sta ReadBlocks::ToBank
    jmp ReadBlocks
.endproc

;; The BIOS's disk write: writes whole blocks, the last one filled with whatever follows the bytes.
;; In: Stack = under the return address: the first block, the count of bytes, their address, the drive, a byte that is
;;   not used, and the control word
;; Out: X = the SOS error
.proc DiskWrite

    ;; The count's low byte.
    CountLow = $00

    ;; The return address.
    Caller = $04

    ;; The bytes' address, in the data's banks.
    WriteBuffer = $FC

    ; Pull the return address, the block and the count, rounded up to blocks.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta SosParameter+5
    pla
    sta SosParameter+6
    pla
    sta CountLow
    lda #0
    sta SosParameter+3
    pla
    ror a
    bcs RoundUp
    ldx CountLow
    beq Rounded
    RoundUp:
    clc
    adc #1
    Rounded:
    asl a
    sta SosParameter+4

    ; Pull the address, which SOS finds through zero page, and the drive.
    pla
    sta WriteBuffer
    pla
    sta WriteBuffer+1
    lda XBytes+DataBase+1
    sta XBytes+WriteBuffer+1
    lda #<WriteBuffer
    sta SosParameter+1
    lda #0
    sta SosParameter+2
    pla
    tax
    lda DiskDevices,x
    sta SosParameter
    pla
    pla
    pla

    ; Write.
    lda #4
    sta SosParameters
    SosCall SOS_DEVICE_WRITE, SosParameters
    tax
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

;; The BIOS's disk init, which does nothing, and does not look whether there is a drive.
;; Out: X = <IO_OK>
.proc DiskInit
    ldx #IO_OK
    rts
.endproc

;; The BIOS's disk status: see <UnitRequest>. <StandardProcedures::UnitStatus> does not let a disk come here.
;; In: A = the drive
.proc DiskStatus
    tax
    lda DiskDevices,x
    sta SosParameter
    lda #0
    sta UnitRequest::SplitsRemote
    jmp UnitRequest
.endproc

;; Reads from a block device to a buffer in any banks: see <ReadBlocks>.
.proc DiskReadToBank
    lda #1
    sta ReadBlocks::ToBank
    jmp ReadBlocks
.endproc

; The printer.

;; Reads a byte from the printer.
;; Out: A = the byte, X = the SOS error
.proc PrinterRead
    lda #5
    sta SosParameters
    lda PrinterDevice
    sta SosParameter
    lda CharacterAddress
    sta SosParameter+1
    lda CharacterAddress+1
    sta SosParameter+2
    lda #1
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_READ, SosParameters
    tax
    lda Character
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Writes a byte to the printer.
;; In: A = the byte
;; Out: X = the SOS error
.proc PrinterWrite
    sta Character
    lda #4
    sta SosParameters
    lda PrinterDevice
    sta SosParameter
    lda CharacterAddress
    sta SosParameter+1
    lda CharacterAddress+1
    sta SosParameter+2
    lda #1
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_WRITE, SosParameters
    tax
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Resets the printer.
;; Out: X = the SOS error
.proc PrinterInit
    lda PrinterDevice
    sta SosParameter
    jmp ResetDevice
.endproc

;; The status of the printer: see <UnitRequest>.
.proc PrinterStatus
    lda PrinterDevice
    sta SosParameter
    lda #0
    sta UnitRequest::SplitsRemote
    jmp UnitRequest
.endproc

; The remote line.

;; Reads a byte from the remote line.
;; Out: A = the byte, X = the SOS error
.proc RemoteRead
    lda #5
    sta SosParameters
    lda RemoteInDevice
    sta SosParameter
    lda CharacterAddress
    sta SosParameter+1
    lda CharacterAddress+1
    sta SosParameter+2
    lda #1
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_READ, SosParameters
    tax
    lda Character
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Writes a byte to the remote line.
;; In: A = the byte
;; Out: X = the SOS error
.proc RemoteWrite
    sta Character
    lda #4
    sta SosParameters
    lda RemoteOutDevice
    sta SosParameter
    lda CharacterAddress
    sta SosParameter+1
    lda CharacterAddress+1
    sta SosParameter+2
    lda #1
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_WRITE, SosParameters
    tax
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; Resets the remote line.
;; Out: X = the SOS error
.proc RemoteInit
    lda RemoteInDevice
    sta SosParameter
    jmp ResetDevice
.endproc

;; The status of the remote line: see <UnitRequest>. A request for output goes to <RemoteOutDevice>.
.proc RemoteStatus
    lda RemoteInDevice
    sta SosParameter
    lda RemoteOutDevice
    sta UnitRequest::OutputDevice
    lda #1
    sta UnitRequest::SplitsRemote
    jmp UnitRequest
.endproc

; The graphics screen.

;; Reads a byte from the graphics screen.
;; Out: A = the byte, X = the SOS error
.proc GraphicsRead
    lda #5
    sta SosParameters
    lda GraphicsDevice
    sta SosParameter
    lda CharacterAddress
    sta SosParameter+1
    lda CharacterAddress+1
    sta SosParameter+2
    lda #1
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_READ, SosParameters
    tax
    lda Character
    rts

    ;; The byte.
    Character:
    .byte 0

    ;; Its address.
    CharacterAddress:
    .word Character
.endproc

;; How many bytes of the graphics screen's command are still to come.
ArgumentsLeft:
    .byte 0

;; How many bytes <GraphicsBuffer> has.
GraphicsCount:
    .byte 0

;; The bytes of a command to the graphics screen, until it is whole. The longest has 21.
GraphicsBuffer:
    .res 25

;; Writes a byte to the graphics screen. It keeps the bytes of a command, a control character that
;; <ArgumentCounts> gives arguments for, until the last has come, and writes them together.
;; In: A = the byte
;; Out: X = the SOS error, or <IO_OK> for a byte it keeps
.proc GraphicsWrite
    ; Keep the byte. Is a command still coming?
    ldy GraphicsCount
    sta GraphicsBuffer,y
    inc GraphicsCount
    ldx ArgumentsLeft
    beq NewCommand
    dec ArgumentsLeft
    beq Write
    ldx #IO_OK
    rts

    ; No: does this byte start one with arguments?
    NewCommand:
    cmp #ASCII_SPACE
    bcs Write
    tax
    lda ArgumentCounts,x
    beq Write
    sta ArgumentsLeft
    ldx #IO_OK
    rts

    ; Write what there is.
    Write:
    lda #4
    sta SosParameters
    lda GraphicsDevice
    sta SosParameter
    lda BufferAddress
    sta SosParameter+1
    lda BufferAddress+1
    sta SosParameter+2
    lda GraphicsCount
    sta SosParameter+3
    lda #0
    sta SosParameter+4
    SosCall SOS_DEVICE_WRITE, SosParameters
    tax
    lda #0
    sta GraphicsCount
    rts

    ;; The address of <GraphicsBuffer>.
    BufferAddress:
    .word GraphicsBuffer
.endproc

;; How many bytes follow each control character written to the graphics screen, by the character. `.GRAFIX` 1.10 takes
;; the same but for 3, Character Set, which there has 5, and 4, Drawblock, which has 13.
ArgumentCounts:
    .byte 0, 0, 8, 4, 20, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    .byte 1, 0, 5, 1, 1, 1, 0, 0, 4, 4, 4, 0, 0, 0, 0, 0

;; Resets the graphics screen, and forgets a command that is not whole.
;; Out: X = the SOS error
.proc GraphicsInit
    lda #0
    sta ArgumentsLeft
    sta GraphicsCount
    lda GraphicsDevice
    sta SosParameter
    jmp ResetDevice
.endproc

;; The status of the graphics screen: see <UnitRequest>.
.proc GraphicsStatus
    lda GraphicsDevice
    sta SosParameter
    lda #0
    sta UnitRequest::SplitsRemote
    jmp UnitRequest
.endproc

; The attached units, 128 to 147: the SOS devices that have no unit of their own.

;; Reads from an attached unit.
;; In: Stack = under the return address: the block, the count of bytes, the buffer's address, the unit, a byte that is
;;   not used, and the control word
;; Out: X = the SOS error, or <IO_BAD_UNIT>
.proc AttachedRead

    ;; The return address.
    Caller = $04

    ;; The buffer's address, in the data's banks.
    ReadBuffer = $FC

    ; Pull the return address, the block, the count and the address, which SOS finds through zero page.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta SosParameter+5
    pla
    sta SosParameter+6
    pla
    sta SosParameter+3
    pla
    sta SosParameter+4
    pla
    sta ReadBuffer
    pla
    sta ReadBuffer+1
    lda XBytes+DataBase+1
    sta XBytes+ReadBuffer+1
    lda #<ReadBuffer
    sta SosParameter+1
    lda #0
    sta SosParameter+2

    ; Find the unit's device, and read.
    pla
    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    tax
    lda AttachedDevices,x
    sta SosParameter
    pla
    pla
    pla
    lda #5
    sta SosParameters
    SosCall SOS_DEVICE_READ, SosParameters
    tax
    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts

    NoUnit:
    pla
    pla
    pla
    ldx #IO_BAD_UNIT
    bne Done
.endproc

;; Writes to an attached unit, as the bytes are: the control word makes no difference.
;; In: Stack = under the return address: the block, the count of bytes, their address, the unit, a byte that is
;;   not used, and the control word
;; Out: X = the SOS error, or <IO_BAD_UNIT>
.proc AttachedWrite

    ;; The return address.
    Caller = $04

    ;; The bytes' address, in the data's banks.
    WriteBuffer = $FC

    ; Pull the return address, the block, the count and the address, which SOS finds through zero page.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta SosParameter+5
    pla
    sta SosParameter+6
    pla
    sta SosParameter+3
    pla
    sta SosParameter+4
    pla
    sta WriteBuffer
    pla
    sta WriteBuffer+1
    lda XBytes+DataBase+1
    sta XBytes+WriteBuffer+1
    lda #<WriteBuffer
    sta SosParameter+1
    lda #0
    sta SosParameter+2

    ; Find the unit's device, and write.
    pla
    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    tax
    lda AttachedDevices,x
    sta SosParameter
    pla
    pla
    pla
    lda #4
    sta SosParameters
    SosCall SOS_DEVICE_WRITE, SosParameters
    tax
    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts

    NoUnit:
    pla
    pla
    pla
    ldx #IO_BAD_UNIT
    jmp Done
.endproc

;; Resets an attached unit.
;; In: A = the unit
;; Out: X = the SOS error, or <IO_BAD_UNIT>
.proc AttachedInit
    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    tax
    lda AttachedDevices,x
    sta SosParameter
    jmp ResetDevice

    NoUnit:
    ldx #IO_BAD_UNIT
    rts
.endproc

;; The status of an attached unit: see <UnitRequest>.
;; In: A = the unit
.proc AttachedStatus

    ;; The return address.
    Caller = $04

    and #<~ATTACHED_UNIT
    cmp AttachedCount
    bpl NoUnit
    tax
    lda AttachedDevices,x
    sta SosParameter
    lda #0
    sta UnitRequest::SplitsRemote
    jmp UnitRequest

    ; Drop the list's address and the control word.
    NoUnit:
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    pla
    pla
    pla
    lda Caller+1
    pha
    lda Caller
    pha
    ldx #IO_BAD_UNIT
    rts
.endproc

;; What <UNITSTATUS at StandardProcedures::UnitStatus> does for unit 0. A control word of 0 gives the SOS device number
;; of each unit, a byte each: units 1 to 20, then 128 to 147. Any other does nothing, and reports no error of its own.
;; In: Stack = under the return address: the list's address, then the control word
;; Out: X = <MAX_ATTACHED> for a control word of 0, which <StandardProcedures::UnitStatus> takes as the I/O result; or
;;   0 for another, the unit the call is for
.proc DeviceTable

    ;; The control word's low byte.
    ControlWord = $00

    ;; The return address.
    Caller = $04

    ;; The list's address, in the data's banks.
    List = $FE

    ; Pull the return address, the list and the control word.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta List
    pla
    sta List+1
    lda XBytes+DataBase+1
    sta XBytes+List+1
    pla
    sta ControlWord
    pla
    ora ControlWord
    bne Done

    ; Units 1 and 2: the console.
    ldy #0
    lda ConsoleDevice
    sta (List),y
    iny
    sta (List),y

    ; Units 3 to 8: the graphics screen, two disks, the printer and the remote line.
    iny
    lda GraphicsDevice
    sta (List),y
    iny
    lda DiskDevices
    sta (List),y
    iny
    lda DiskDevices+1
    sta (List),y
    iny
    lda PrinterDevice
    sta (List),y
    iny
    lda RemoteInDevice
    sta (List),y
    iny
    lda RemoteOutDevice
    sta (List),y

    ; Units 9 to 12: the other disks.
    iny
    ldx #2
    NextDisk:
    lda DiskDevices,x
    sta (List),y
    iny
    inx
    cpx #MAX_DISKS
    bne NextDisk

    ; Units 13 to 20: none.
    ldx #8
    lda #0
    NextUnused:
    sta (List),y
    iny
    dex
    bne NextUnused

    ; Units 128 to 147: the attached devices. X is 0.
    NextAttached:
    lda AttachedDevices,x
    sta (List),y
    iny
    inx
    cpx #MAX_ATTACHED
    bne NextAttached

    Done:
    lda Caller+1
    pha
    lda Caller
    pha
    rts
.endproc

; Code for debugging, which nothing calls: patched into a build of the interpreter, the first two show each call and
; each return on the console.

;; Shows a call: `*`, the segment (`FF` for the current one) and the procedure, in hexadecimal. It ends with the
;; instruction it was patched in over, in <FindProcedure>.
;; Out: A = <ProgramStackTop>'s X-byte
.proc TraceCall
    lda #'*'
    jsr WriteCharacter
    lda FindProcedure::Segment
    jsr WriteHex
    lda ProcedureNumber
    jsr WriteHex
    lda XBytes+ProgramStackTop+1
    rts
.endproc

;; Shows a return: `-`, the segment and the procedure, in hexadecimal. It ends with a jump to where some older build
;; went on.
.proc TraceReturn

    ;; Where the older build went on.
    OldAddress = $803B

    lda #'-'
    jsr WriteCharacter
    ldy #SEG_SEGMENT_NUMBER
    lda (ProcedureDictionary),y
    jsr WriteHex
    ldy #ATTR_PROCEDURE_NUMBER
    lda (JumpTable),y
    jsr WriteHex
    jmp OldAddress
.endproc

;; The hexadecimal digits.
HexDigits:
    .byte "0123456789ABCDEF"

;; Writes a byte to the console in hexadecimal.
;; In: A = the byte
.proc WriteHex
    pha
    ror a
    ror a
    ror a
    ror a
    and #$0F
    tay
    lda HexDigits,y
    jsr WriteCharacter
    pla
    and #$0F
    tay
    lda HexDigits,y
    jsr WriteCharacter
    rts
.endproc

;; Apple's notice.
Copyright:
    .byte "COPYRIGHT (C) 1980 APPLE COMPUTER INC."
