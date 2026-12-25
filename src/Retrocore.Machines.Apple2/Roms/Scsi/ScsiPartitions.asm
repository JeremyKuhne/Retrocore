; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 7: PARTITION MAPS, AND DEVICES WITHOUT BLOCKS
;;
;; Reads a disk's partition map, which starts with `ER` in block 0 and has an entry, which starts with `PM`, in each
;; block from 1 up; and moves bytes for devices such as tape drives and scanners.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 7

.org $CC00

;; READ and WRITE for a device without blocks, such as a tape drive or a scanner: moves the bytes that the device
;; gives or takes.
.proc TransferBytes
    jsr CallCommandHook
    jsr MakeByteTransfer
    jsr ToStartCommand
    lda CommandBlock
    cmp #READ_BLOCKS
    beq Reading
    jsr WaitForDataOut
    jsr ToStartDmaOut
    lda #CALL_SEND_DEVICE_PAGES
    bne MoveData                    ; always

    Reading:
    jsr WaitForDataIn
    jsr ToStartDmaIn
    lda #CALL_RECEIVE_DEVICE_PAGES

    MoveData:
    jsr CallFromBank7
    jmp TakeStatusAndFinish
.endproc

;; Waits for the status, takes it, and ends the call's work.
.proc TakeStatusAndFinish
    jsr WaitForStatusIn
    lda #CALL_WAIT_FOR_STATUS
    jmp CallFromBank7
.endproc

;; Calls the first of the three hooks in the card's RAM.
.proc CallCommandHook
    lda #$17
    sta BankLatch,y
    jsr UnitNumber
    lda #$07
    sta BankLatch,y
    rts
.endproc

;; Calls `StartCommand`.
.proc ToStartCommand
    lda #CALL_START_COMMAND
    ; Falls into CallFromBank7.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank7
    ldy SlotOffset
    ldx #THIS_BANK
    jsr CallBank
    rts
.endproc

;; Calls `StartDmaIn`.
.proc ToStartDmaIn
    lda #CALL_START_DMA_IN
    bne CallFromBank7               ; always
.endproc

;; Calls `StartDmaOut`.
.proc ToStartDmaOut
    lda #CALL_START_DMA_OUT
    bne CallFromBank7               ; always
.endproc

;; Makes a READ or a WRITE for bytes.
.proc MakeByteTransfer
    jsr ReadByteParameters
    lda SmartPortCommand
    and #$0F
    cmp #8
    bne Writing

    KeepCode:
    sta CommandBlock
    rts

    Writing:
    lda #WRITE_BLOCKS
    bne KeepCode                    ; always
.endproc

;; Waits for the disk's REQ.
;;
;; Nothing calls it.
;; Out: carry = set if it took too long
;; Keeps: Y
.proc WaitForRequest
    ldx #$FF

    CountDown:
    dex
    beq TimedOut
    lda BusStatus,y
    and #BUS_REQUEST
    beq CountDown
    clc
    rts

    TimedOut:
    sec
    rts
.endproc

;; Goes to the 65816's native mode.
;; Keeps: X, Y
.proc GoNative
    clc
    xce
    rts
.endproc

;; Goes to the 65816's emulation mode.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc GoEmulation
    sec
    xce
    rts
.endproc

;; Goes to native mode, on a IIgs in an extended call.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc EnterNative
    lda CallKind
    and #CALL_EXTENDED
    beq UnusedReturn
    lda IsGs
    beq UnusedReturn
    jsr GoNative
    ; Falls into UnusedReturn.
.endproc

;; The end of <EnterNative> and of a loop that can't end there.
;; Keeps: X, Y
.proc UnusedReturn
    rts
.endproc

;; Clears the byte after a six-byte command.
;;
;; It means to clear them all, but the loop's branch tests for the end the wrong way.
.proc ClearCommand
    lda #0
    ldx #6
    sta CommandBlock,x
    dex
    beq UnusedReturn
    ; Falls into ReadByteParameters.
.endproc

;; Reads the buffer and the byte count of a READ or a WRITE.
;;
;; In an extended call on a IIgs it reads only the buffer.
;; Out: BufferPointer = the buffer; <CommandBlock>+3 = the count
.proc ReadByteParameters
    jsr ClearCommand
    lda CallKind
    and #CALL_EXTENDED
    beq ShortPointers
    lda IsGs
    bne LongPointers

    ShortPointers:
    lda #6
    sta CommandLength
    ldy #2
    lda (ParameterPointer),y
    sta BufferPointer
    iny
    lda (ParameterPointer),y
    sta BufferPointer+1
    iny

    ; The count's low byte goes before its high byte, though the command has them the other way round.
    lda (ParameterPointer),y
    sta CommandBlock+3
    iny
    lda (ParameterPointer),y
    sta CommandBlock+4
    lda #0
    sta BufferPointer+2
    sta BufferPointer+3

    Done:
    ldy SlotOffset
    rts

    LongPointers:
    lda #TRANSFER_FAST
    sta TransferMode
    ldy #2
    lda [ParameterPointer],y
    sta BufferPointer
    iny
    lda [ParameterPointer],y
    sta BufferPointer+1
    iny
    lda [ParameterPointer],y
    sta BufferPointer+2
    iny
    lda [ParameterPointer],y
    sta BufferPointer+3
    jmp Done
.endproc

;; Waits for the device to have data.
;; Keeps: X, Y
.proc WaitForDataIn
    jsr StartLongTimer

    Look:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_DATA_IN
    beq Done
    jsr CountLongTimer
    bcs IoErrorFailure
    bcc Look

    Done:
    rts
.endproc

;; Waits for the device to want data.
;; Keeps: X, Y
.proc WaitForDataOut
    jsr StartLongTimer

    Look:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_DATA_OUT
    beq Done
    jsr CountLongTimer
    bcs IoErrorFailure
    bcc Look

    Done:
    rts
.endproc

;; Waits for the device to have its status.
;; Keeps: X, Y
.proc WaitForStatusIn
    jsr StartLongTimer

    Look:
    lda BusStatus,y
    and #PHASE_MASK
    cmp #PHASE_STATUS
    beq Done
    jsr CountLongTimer
    bcs IoErrorFailure
    bcc Look

    Done:
    rts
.endproc

;; Starts the timer for <CountLongTimer>.
;; Keeps: X, Y
.proc StartLongTimer
    lda #$FF
    sta Timer
    sta TimerMiddle
    lda #3
    sta TimerHigh
    rts
.endproc

;; Counts the timer down.
;; Out: carry = set when the time is up
;; Keeps: X, Y
.proc CountLongTimer
    dec Timer
    bne TimeLeft
    dec TimerMiddle
    bne TimeLeft
    dec TimerHigh
    beq TimeUp

    TimeLeft:
    clc
    rts

    TimeUp:
    sec
    rts
.endproc

;; Ends the call with <ERROR_IO>.
.proc IoErrorFailure
    lda #ERROR_IO
    jmp Fail
.endproc

;; Looks for the disk's ProDOS partitions, and adds each to <VolumeTable>.
;;
;; A CD-ROM drive is set to blocks of 512 bytes first, and if no ProDOS partition is found on the disc, back to 2,048.
;; Out: MapFound = how many there are
.proc FindVolumes
    lda #0
    sta PartitionsFound
    sta MapFound

    ; A disk whose block size a control call is changing is left alone.
    lda ScanHint
    cmp TargetId
    bne LookAtDisk
    lda ChangingFlag
    cmp #CHANGING_SIZE
    beq Done

    LookAtDisk:
    jsr CheckForCdRom
    jsr CheckForMap
    lda MapFound
    beq CheckCdRom
    jsr AddPartitions
    lda SavedMode
    sta TransferMode

    CheckCdRom:
    lda ScanHint
    cmp #5
    bne Done
    sty ScanHint
    lda MapFound
    bne Done
    lda #CALL_USE_LARGE_BLOCKS
    jmp CallFromBank7

    Done:
    ldy SlotOffset
    rts
.endproc

;; Asks the disk what it is, and sets a CD-ROM drive to blocks of 512 bytes.
;; Out: ScanHint = 5, a CD-ROM drive's type, if it is one
.proc CheckForCdRom
    lda ChangingFlag
    cmp #CHANGING_SIZE
    beq ClearEnd
    lda #CALL_INQUIRE_FOR_ENTRY
    jsr CallFromBank7
    ldx #0
    lda BlockBuffer,x
    cmp #5
    bne ClearEnd
    sta ScanHint
    lda #CALL_USE_SMALL_BLOCKS
    jmp CallFromBank7
.endproc

;; An entry that nothing calls.
;; Keeps: X, Y
.proc UnusedClear
    sty ScanHint
    ; Falls into ClearEnd.
.endproc

;; The end of <CheckForCdRom> when there is nothing to do.
;; Keeps: X, Y
.proc ClearEnd
    rts
.endproc

;; Looks for a partition map: `ER` in block 0 and `PM` in block 1.
;; Out: MapFound = $FF if there is one, 0 if not; <BlockBuffer> = the map's first entry, if there is one
.proc CheckForMap
    lda TransferMode
    sta SavedMode
    lda CallKind
    and #~CALL_EXTENDED & $7F
    sta CallKind
    jsr ReadDiskMap
    bcs NoMap
    lda #1
    sta BlockNumber
    jsr ReadMapEntry
    bcs NoMap
    lda #$FF
    bne KeepAnswer                  ; always

    NoMap:
    lda #0

    KeepAnswer:
    sta MapFound
    lda SavedMode
    sta TransferMode
    rts
.endproc

;; Adds the map's ProDOS partitions to <VolumeTable>.
;; In: BlockBuffer = the map's first entry
.proc AddPartitions
    lda #0
    sta MapEntry

    ; How many entries the map has: the low byte of the entry's second long.
    ldy #7
    lda (BufferPointer),y
    sta MapEntries

    CheckEntry:
    jsr IsProDosEntry
    bcs NextEntry
    jsr AddPartition

    NextEntry:
    inc MapEntry
    lda MapEntry
    cmp MapEntries
    beq Finish
    clc
    adc #1
    sta BlockNumber
    jsr ReadMapEntry
    jmp CheckEntry

    Finish:
    lda PartitionsFound
    sta MapFound
    rts
.endproc

;; Adds the partition whose map entry is in <BlockBuffer>.
.proc AddPartition
    inc PartitionsFound
    jsr FindFreeEntry
    ldy #0
    lda #VOLUME_IN_USE
    sta (EntryPointer),y
    jsr ReadPartition
    jsr FillEntry
    jmp FinishEntry
.endproc

;; Reads the partition's size and first block from its map entry.
.proc ReadPartition
    ldy #MapEntry::BLOCKS
    ldx #0

    CopySize:
    lda (BufferPointer),y
    sta PartitionSize,x
    iny
    inx
    cpy #MapEntry::BLOCKS + 4
    bne CopySize
    ldy #9
    ldx #0

    CopyStart:
    lda (BufferPointer),y
    sta VolumeStart,x
    iny
    inx
    cpy #MapEntry::FIRST_BLOCK + 4
    bne CopyStart
    rts
.endproc

;; Fills the volume's entry: the block size, the partition's size and its first block.
.proc FillEntry
    jsr ClearEntry
    ldy #VolumeEntry::BLOCK_SIZE
    lda BlockSize
    sta (EntryPointer),y
    iny
    lda BlockSize+1
    sta (EntryPointer),y
    ldy #VolumeEntry::SIZE
    ldx #0

    CopySize:
    lda PartitionSize,x
    sta (EntryPointer),y
    iny
    inx
    cpy #5
    bne CopySize
    ldy #VolumeEntry::FIRST_BLOCK
    ldx #0

    CopyStart:
    lda VolumeStart,x
    sta (EntryPointer),y
    iny
    inx
    cpy #VolumeEntry::FIRST_BLOCK + 3
    bne CopyStart
    rts
.endproc

;; Puts the disk's ID and the usual time in the volume's entry.
;; Keeps: X
.proc FinishEntry
    ldy #VolumeEntry::TARGET
    lda TargetId
    sta (EntryPointer),y
    iny
    lda #DEFAULT_TIMEOUT
    sta (EntryPointer),y
    rts
.endproc

;; Points <EntryPointer> to the first free entry of <VolumeTable>.
;;
;; When all seven are taken, it gives the $CB00 of <BlockBuffer>, so an eighth volume is lost.
;; Keeps: X
.proc FindFreeEntry
    lda #<VolumeTable
    sta EntryPointer
    lda #>VolumeTable
    sta EntryPointer+1
    ldy #0
    lda (EntryPointer),y
    cmp #VOLUME_IN_USE
    beq NextEntry
    bne Done

    NextEntry:
    lda EntryPointer
    clc
    adc #VOLUME_ENTRY_SIZE
    cmp #<(VolumeTable + 7 * VOLUME_ENTRY_SIZE - 16)
    bcs TableFull
    jsr IsEntryTaken
    bcs NextEntry
    bcc Done

    TableFull:
    lda #0
    sta EntryPointer
    lda #>(BlockBuffer + $100)
    sta EntryPointer+1

    Done:
    ldy SlotOffset
    rts
.endproc

;; Gets whether an entry has a volume.
;; In: A = the entry's address, low byte
;; Out: carry = set if it has
;; Keeps: X
.proc IsEntryTaken
    sta EntryPointer
    ldy #0
    lda (EntryPointer),y
    cmp #VOLUME_IN_USE
    bne IsFree
    sec
    rts

    IsFree:
    clc
    rts
.endproc

;; Reads two bytes of a partition's start.
;;
;; Nothing calls it.
;; Keeps: X
.proc ReadStartBack
    tya
    sec
    sbc #5
    tay
    lda (BufferPointer),y
    sta VolumeStart
    iny
    lda (BufferPointer),y
    sta VolumeStart+1
    ldy SlotOffset
    rts
.endproc

;; Reads a block of the partition map.
;; In: BlockNumber = the block
;; Out: carry = clear if it starts with `PM`
;; Entry:
;;   NotFound = where <ReadDiskMap> goes
.proc ReadMapEntry
    jsr UseBlockBuffer
    lda #TRANSFER_BLOCK
    sta TransferMode
    sta BlockNumber+1
    jsr ReadMapBlock
    ldy #0
    jsr UseBlockBuffer
    lda (BufferPointer),y
    cmp #'P'
    bne NotFound
    iny
    lda (BufferPointer),y
    cmp #'M'
    bne NotFound
    clc
    bcc LeaveReading                ; always

    NotFound:
    sec
    ; Falls into LeaveReading.
.endproc

;; The end of <ReadMapEntry> and <ReadDiskMap>.
;; Out: Y = <SlotOffset>
;; Keeps: X
.proc LeaveReading
    ldy SlotOffset
    rts
.endproc

;; Reads block 0.
;; Out: carry = clear if it starts with `ER`; BlockSize = the block size it gives
.proc ReadDiskMap
    jsr UseBlockBuffer
    lda #TRANSFER_BLOCK
    sta TransferMode
    lda #0
    sta BlockNumber+1
    sta BlockNumber
    jsr ReadMapBlock
    ldy #0
    jsr UseBlockBuffer
    lda (BufferPointer),y
    cmp #'E'
    bne NotFound
    iny
    lda (BufferPointer),y
    cmp #'R'
    bne NotFound
    ldy #2
    lda (BufferPointer),y
    sta BlockSize
    iny
    lda (BufferPointer),y
    sta BlockSize+1
    clc
    bcc LeaveReading                ; always

    NotFound:
    jmp ReadMapEntry::NotFound
.endproc

;; Points <BufferPointer> to <BlockBuffer>.
;; Keeps: X, Y
.proc UseBlockBuffer
    lda #0
    sta BufferPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    rts
.endproc

;; Goes to the map's next ProDOS partition.
;;
;; Nothing calls it.
.proc FindProDosEntry
    ldy #7
    lda (BufferPointer),y
    sta MapEntries

    CheckEntry:
    jsr IsProDosEntry
    bcc Done
    ldy #0
    inc BlockNumber
    lda BlockNumber
    cmp MapEntries
    beq NoMore
    lda #1
    sta BlockNumber
    jsr ReadMapEntry
    jmp CheckEntry

    Done:
    rts

    NoMore:
    sec
    rts
.endproc

;; Gets whether the map entry in <BlockBuffer> is a ProDOS partition's.
;; Out: carry = clear if it is
.proc IsProDosEntry
    lda #CALL_CHECK_PARTITION_TYPE
    jsr CallFromBank7
    lda MapFound
    beq IsNot
    clc
    rts

    IsNot:
    sec
    rts
.endproc

;; A return that nothing reaches.
;; Keeps: X, Y
.proc UnusedReturn2
    rts
.endproc

;; Reads a block to <BufferPointer>.
;; In: BlockNumber = the block
.proc ReadMapBlock
    lda #READ_BLOCKS
    sta CommandBlock
    lda #6
    sta CommandLength
    lda #0
    sta CommandBlock+1
    lda BlockNumber+1
    sta CommandBlock+2
    lda BlockNumber
    sta CommandBlock+3
    lda #1
    sta CommandBlock+4
    lda #CALL_RUN_READ
    jmp CallFromBank7
.endproc

;; Clears an entry of <VolumeTable>, but for its first byte.
;; Keeps: X
.proc ClearEntry
    lda #0
    ldy #VOLUME_ENTRY_SIZE - 1

    ClearByte:
    sta (EntryPointer),y
    dey
    bne ClearByte
    rts
.endproc

;; Keeps <ParameterPointer>'s address.
;; Keeps: X, Y
.proc KeepParameterPointer
    lda ParameterPointer
    sta SavedScanPointer
    lda ParameterPointer+1
    sta SavedScanPointer+1
    rts
.endproc

;; Puts back what <KeepParameterPointer> kept.
;; Keeps: X, Y
.proc RestoreParameterPointer
    lda SavedScanPointer
    sta ParameterPointer
    lda SavedScanPointer+1
    sta ParameterPointer+1
    rts
.endproc

;; Ends the call with an error, through `Abort`.
;; In: A = the error
.proc Fail
    sta ErrorCode
    lda #CALL_ABORT
    ldx #0
    jmp CallBank
.endproc

; The routines that the other banks call, and the way to them.

.assert * = $CFB0, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_TRANSFER_BYTES >> 4) * 2, "The calls look elsewhere."
    .word TransferBytes
    .word CheckForMap
    .word CheckForMap
    .assert * = BankTable + (CALL_FIND_VOLUMES >> 4) * 2, "The calls look elsewhere."
    .word FindVolumes
    .assert * = BankTable + (CALL_CHECK_FOR_MAP >> 4) * 2, "The calls look elsewhere."
    .word CheckForMap
    .assert * = BankTable + (CALL_FIND_FREE_ENTRY >> 4) * 2, "The calls look elsewhere."
    .word FindFreeEntry
    .assert * = BankTable + (CALL_KEEP_PARAMETER_POINTER >> 4) * 2, "The calls look elsewhere."
    .word KeepParameterPointer
    .assert * = BankTable + (CALL_RESTORE_PARAMETER_POINTER >> 4) * 2, "The calls look elsewhere."
    .word RestoreParameterPointer

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $D7, 0, 0, 0
