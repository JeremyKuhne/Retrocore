; retrocore: style=strict
;; SCSI CARD FIRMWARE, BANK 5: THE DISKS AND THEIR VOLUMES
;;
;; Finds the disks on the bus and fills <VolumeTable> with their volumes, up to seven, and finds a call's volume in
;; it.

.cpu W65C816
.a8
.i8

.include "ScsiEquates.asm"
.include "ScsiCalls.asm"

;; This bank's number, which `CallBank` needs to come back.
THIS_BANK = 5

.org $CC00

;; Goes to the 65816's native mode.
;; Keeps: X, Y
.proc GoNative
    clc
    xce
    rts
.endproc

;; Goes back to emulation mode, on a IIgs in an extended call.
;; Keeps: X, Y
.proc LeaveNative
    lda CallKind
    and #CALL_EXTENDED
    beq Done
    lda IsGs
    beq Done
    sec
    xce

    Done:
    rts
.endproc

;; Calls `DetectGs`.
.proc ToDetectGs
    lda #CALL_DETECT_GS
    ; Falls into CallFromBank5.
.endproc

;; Calls a routine in another bank.
;; In: A = the call, a `CALL_` value
.proc CallFromBank5
    ldx #THIS_BANK
    jsr CallBank
    rts
.endproc

;; Has the volume start at the disk's block 0.
;; Keeps: X, Y
.proc ClearVolumeStart
    lda #0
    sta VolumeStart
    sta VolumeStart+1
    sta VolumeStart+2
    rts
.endproc

;; Points <BufferPointer> to <BlockBuffer>.
;; Keeps: X, Y
.proc UseBlockBuffer
    lda #0
    sta BufferPointer+2
    sta BufferPointer+3
    sta BufferPointer
    lda #>BlockBuffer
    sta BufferPointer+1
    rts
.endproc

;; Puts back what <KeepPointer> kept.
;; Keeps: X, Y
.proc RestorePointer
    lda SavedPointer
    sta BufferPointer
    lda SavedPointer+1
    sta BufferPointer+1
    rts
.endproc

;; Keeps <BufferPointer>'s address.
;; Keeps: X, Y
.proc KeepPointer
    lda BufferPointer
    sta SavedPointer
    lda BufferPointer+1
    sta SavedPointer+1
    rts
.endproc

;; Keeps <BufferPointer>'s address.
;;
;; Nothing calls it.
;; Keeps: X, Y
.proc KeepDiskPointer
    lda BufferPointer
    sta SavedDiskPointer
    lda BufferPointer+1
    sta SavedDiskPointer+1
    rts
.endproc

;; Puts back the address that <KeepDiskPointer> would have kept.
;; Keeps: X, Y
.proc RestoreDiskPointer
    lda SavedDiskPointer
    sta BufferPointer
    lda SavedDiskPointer+1
    sta BufferPointer+1
    rts
.endproc

;; Adds the volumes of a disk that answered: the ProDOS partitions of its map, or the whole disk if it has none.
.proc AddDisk
    inc DisksFound
    lda BufferPointer
    sta SavedScanPointer
    lda BufferPointer+1
    sta SavedScanPointer+1
    lda BlockNumber
    sta SavedBlockNumber
    lda BlockNumber+1
    sta SavedBlockNumber+1
    lda #CALL_WAIT_UNTIL_READY
    jsr CallFromBank5

    ; Its map, whose partitions `FindVolumes` adds.
    lda #CALL_FIND_VOLUMES
    jsr CallFromBank5
    lda MapFound
    bne RestorePointers

    ; With none, a new entry for the disk, with READ CAPACITY's parameter list and answer in it.
    lda #CALL_FIND_FREE_ENTRY
    jsr CallFromBank5
    lda EntryPointer
    sta BufferPointer
    lda EntryPointer+1
    sta BufferPointer+1
    lda #VOLUME_IN_USE
    ldx #0
    sta (BufferPointer,x)
    inc BufferPointer
    lda BufferPointer
    sta ParameterPointer
    lda BufferPointer+1
    sta ParameterPointer+1
    lda #0
    sta ParameterPointer+2
    sta ParameterPointer+3
    ldy #2

    ; The parameter list is the entry's bytes from +1; it holds the address of itself.
    lda ParameterPointer
    sta (ParameterPointer),y
    iny
    lda ParameterPointer+1
    sta (ParameterPointer),y
    ldy SlotOffset
    jsr KeepPointer
    lda #CALL_READ_CAPACITY
    jsr CallFromBank5

    ; The answer's last block number stands for the disk's size.
    jsr ClearVolumeStart

    ; The volume starts at block 0, on this disk, and its commands have the usual time.
    jsr RestorePointer
    ldx #2
    ldy #VolumeEntry::FIRST_BLOCK + 2 - 1

    CopyStart:
    lda VolumeStart,x
    sta (BufferPointer),y
    dey
    dex
    bpl CopyStart
    lda TargetId
    ldy #VolumeEntry::TARGET - 1
    sta (BufferPointer),y
    iny
    lda #DEFAULT_TIMEOUT
    sta (BufferPointer),y

    RestorePointers:
    jsr RestoreDiskPointer
    ldy SlotOffset
    lda SavedScanPointer
    sta BufferPointer
    lda SavedScanPointer+1
    sta BufferPointer+1
    lda SavedBlockNumber
    sta BlockNumber
    lda SavedBlockNumber+1
    sta BlockNumber+1
    ldy SlotOffset
    rts
.endproc

;; Finds the disks on the bus, from ID 6 down, and their volumes.
.proc FindDisks
    lda #DEFAULT_TIMEOUT
    sta CommandTimeout

    ; In bank 1 of the RAM, an RTS for each of the three hooks, which a program may replace.
    lda #$15
    sta BankLatch,y
    lda #RTS_OPCODE
    sta UnitNumber
    sta TimerHigh
    sta TargetId
    lda #$05
    sta BankLatch,y

    ; The usual interleave for a format.
    lda #5
    sta FormatInterleave
    lda InitState
    cmp #INITIALIZED
    beq FindDisksAgain::Done
    jsr ClearTables
    ; Falls into FindDisksAgain.
.endproc

;; Finds the disks, even if it has been done.
;; Entry:
;;   Done = where <FindDisks> goes
.proc FindDisksAgain
    jsr ToDetectGs
    lda #0
    sta DisksFound
    sta UnitNumber
    lda #6
    sta TryCount

    NextId:
    jsr SetTargetId
    lda #0
    sta ErrorCode
    lda #CALL_REACH_DISK
    jsr CallFromBank5
    lda ErrorCode
    bne NotThere
    jsr AddDisk

    NotThere:
    dec TryCount
    lda TryCount
    bpl NextId
    lda DisksFound
    beq NoDisks
    lda #INITIALIZED
    sta InitState

    Finish:
    lda #0
    sta ErrorCode
    sta ResetChip,y

    Done:
    rts

    NoDisks:
    ; At the startup, having no disk is no error yet.
    lda StartupFlag
    cmp #STARTING_UP
    beq Finish
    ; Falls into IoErrorFailure.
.endproc

;; Ends the call with <ERROR_IO>.
.proc IoErrorFailure
    lda #ERROR_IO
    jsr Fail
    ; Falls into SetTargetId.
.endproc

;; Turns the ID in <TryCount> into its bit.
;; Keeps: Y
.proc SetTargetId
    ldx TryCount
    lda a:IdBits,x
    sta TargetId
    rts
.endproc

;; The IDs as bits.
IdBits:
    .byte $01, $02, $04, $08, $10, $20, $40

;; Empties <VolumeTable> and <DeviceTable>.
;; Keeps: Y
.proc ClearTables
    ldx #7 * VOLUME_ENTRY_SIZE - 1
    lda #0

    ClearVolumes:
    sta VolumeTable,x
    sta DeviceTable,x
    dex
    bpl ClearVolumes
    ldx #4 * DEVICE_ENTRY_SIZE - 1
    lda #0

    ClearDevices:
    sta DeviceTable + 3 * DEVICE_ENTRY_SIZE,x
    dex
    bpl ClearDevices
    rts
.endproc

;; Loads what the volume's entry says: its block size, its first block, its disk and its timeout.
;; In: UnitNumber = the entry's place in the table, from 0
;; Out: Y = <SlotOffset>
.proc LoadVolume
    ldx UnitNumber
    lda #<VolumeTable

    NextEntry:
    dex
    bmi Found
    clc
    adc #VOLUME_ENTRY_SIZE
    jmp NextEntry

    Found:
    sta EntryPointer
    lda #>VolumeTable
    sta EntryPointer+1
    ldy #VolumeEntry::BLOCK_SIZE
    lda (EntryPointer),y
    sta VolumeBlockSize
    sta UnusedBlockSize
    iny
    lda (EntryPointer),y
    sta VolumeBlockSize+1
    ldy #VolumeEntry::FIRST_BLOCK + 2
    ldx #2

    CopyStart:
    lda (EntryPointer),y
    sta VolumeStart,x
    dey
    dex
    bpl CopyStart
    ldy #VolumeEntry::TARGET
    lda (EntryPointer),y
    sta TargetId
    iny
    lda (EntryPointer),y
    sta CommandTimeout
    ldy SlotOffset
    rts
.endproc

;; An end that nothing goes to.
.proc UnusedFailure
    ldy SlotOffset
    jmp IoErrorFailure
.endproc

;; Calls `FindDiskBlock`.
.proc ToFindDiskBlock
    lda #CALL_FIND_DISK_BLOCK
    jsr CallFromBank5
    rts
.endproc

;; Loads the volume and the block's number on its disk, and reads the device's kind.
.proc PrepareUnit
    lda IsGs
    cmp #1
    bne LoadIt
    lda GsSpeedRegister
    sta SavedSpeed

    LoadIt:
    jsr LoadVolume
    jsr ToFindDiskBlock
    jsr UseBlockBuffer
    lda #CALL_READ_DEVICE_STATUS
    jsr CallFromBank5
    rts
.endproc

;; Ends a startup that found nothing to start: goes on with the scan if this is one, or says so.
;;
;; The scan keeps the slot's page in $00 and $01, the low byte 0, which tells it from a `PR#n`.
.proc BootFailed
    ldx $00
    bne ShowError
    ldx $01
    cpx MainSlot
    bne ShowError
    lda #CALL_GO_ON_WITH_SCAN
    bne Leave                       ; always

    ShowError:
    lda #CALL_RELAY_BOOT_ERROR

    Leave:
    jsr CallBank
    ; Falls into SelectProDosUnit.
.endproc

;; Finds the volume of ProDOS's unit, and loads its size.
.proc SelectProDosUnit
    jsr UnitFromProDos
    ; Falls into SelectUnit.
.endproc

;; Finds the volume of <UnitNumber>, and loads its size.
.proc SelectUnit
    jsr FindUnit
    ; Falls into LoadUnit.
.endproc

;; Loads the size of the volume that <EntryPointer> points to, and keeps a IIgs's speed.
.proc LoadUnit
    jsr LoadVolumeSize
    lda IsGs
    cmp #1
    bne Done
    lda GsSpeedRegister
    sta SavedSpeed

    Done:
    ldy SlotOffset
    rts
.endproc

;; Points <EntryPointer> to the volume of <UnitNumber>.
;; Out: UnitNumber = the entry's place in <VolumeTable>, from 0; with no volume at the startup, a place that has none
.proc FindUnit
    jsr KeepProDosUnit
    lda #<VolumeTable
    sta EntryPointer
    lda #>VolumeTable
    sta EntryPointer+1
    lda #1
    sta Timer
    ldx #6
    ldy #0

    NextEntry:
    lda (EntryPointer),y
    cmp #VOLUME_IN_USE
    bne Advance

    ; The volumes are counted, so an empty entry has no number.
    lda UnitNumber
    cmp Timer
    beq Found
    inc Timer

    Advance:
    lda EntryPointer
    clc
    adc #VOLUME_ENTRY_SIZE
    sta EntryPointer
    dex
    bpl NextEntry

    ; At the startup, no disk is no error yet.
    lda StartupFlag
    cmp #STARTING_UP
    bne TryMirror
    ldx #1
    bne Found                       ; always

    TryMirror:
    ; Slot 5's third and fourth volumes are slot 2's for ProDOS. If they aren't there, the first two are given.
    lda CallProDosUnit
    cmp #2 * 16
    bne CheckDrive2
    beq IsSlot2

    CheckDrive2:
    cmp #$80 + 2 * 16
    bne NoDevice

    IsSlot2:
    lda SlotOffset
    cmp #$80 + 5 * 16
    bne NoDevice
    lda UnitNumber
    sec
    sbc #2
    sta UnitNumber
    bmi NoDevice
    bpl FindUnit

    NoDevice:
    lda CallKind
    cmp #CALL_PRODOS
    bne NoDeviceForCall
    lda #ERROR_NO_DEVICE
    bne GiveUp                      ; always

    NoDeviceForCall:
    lda #ERROR_NO_DEVICE

    GiveUp:
    ldy SlotOffset
    jmp Fail

    Found:
    ; Then <PrepareUnit> reads the disk's ID from the entry instead.
    lda a:EntryIds,x
    sta TargetId
    lda a:EntryUnits,x
    sta UnitNumber
    rts
.endproc

;; An ID's bit for each entry, from the last.
EntryIds:
    .byte $40, $20, $10, $08, $04, $02, $01

;; Each entry's place in <VolumeTable>, from the last.
EntryUnits:
    .byte $06, $05, $04, $03, $02, $01, $00

;; Loads the volume's size from its entry.
.proc LoadVolumeSize
    ldx #2
    ldy #VolumeEntry::SIZE + 3

    CopySize:
    lda (EntryPointer),y
    sta VolumeSize,x
    dey
    dex
    bpl CopySize
    rts
.endproc

;; Turns ProDOS's unit into a volume's number: 1 or 2 for the slot's own drives, 3 or 4 for those of slot 2 when the
;; card is in slot 5.
;; Keeps: Y
.proc UnitFromProDos
    jsr KeepProDosUnit

    ; The carry is clear, so this takes $81 off, and drive 2 of slot 0 would count as drive 1.
    lda CallProDosUnit
    clc
    sbc #$80
    bcs Drive2
    ldx #1

    KeepUnit:
    stx UnitNumber
    lda SlotOffset
    cmp #$80 + 5 * 16
    bne Done
    lda CallProDosUnit
    and #$7F
    cmp #2 * 16
    bne Done
    inx
    inx
    stx UnitNumber

    Done:
    rts

    Drive2:
    ldx #2
    bne KeepUnit                    ; always
.endproc

;; Keeps ProDOS's unit, in a call of ProDOS's.
;; Keeps: X, Y
.proc KeepProDosUnit
    lda CallKind
    cmp #CALL_PRODOS
    bne Done
    lda ProDosUnit
    sta CallProDosUnit

    Done:
    rts
.endproc

;; Starts the timer for a transfer by <SendDevicePages> or <ReceiveDevicePages>.
;; Out: X = <SlotOffset>; Y = 0
.proc StartWait
    jsr EnterNative
    tya
    tax
    ldy #0
    sty Timer
    sty TimerHigh
    rts
.endproc

;; Gives a device that has no blocks as many bytes as it takes.
.proc SendDevicePages
    jsr StartWait
    txa
    clc
    adc #INDEX_BIAS
    tax

    NextByte:
    lda DmaRequest-INDEX_BIAS,x
    bmi Give
    lda ChipStatus-INDEX_BIAS,x
    and #CHIP_PHASE_MATCH
    beq FinishTransfer
    dec Timer
    bne NextByte
    dec TimerHigh
    beq TransferTimedOut
    bne NextByte

    Give:
    lda (BufferPointer),y
    sta DmaData-INDEX_BIAS,x
    iny
    bne NextByte
    inc BufferPointer+1
    jmp NextByte
.endproc

;; Ends the two transfers.
;; Out: Y = <SlotOffset>
;; Entry:
;;   Done = where <EnterNative> goes
;; Keeps: X
.proc FinishTransfer
    ldy SlotOffset
    jsr LeaveNative

    Done:
    rts
.endproc

;; Ends the two transfers with an error.
;; Keeps: X
.proc TransferTimedOut
    lda #ERROR_IO
    sta ErrorCode
    bne FinishTransfer              ; always
.endproc

;; Takes as many bytes as a device that has no blocks gives.
;;
;; A buffer in the card's own space starts again after $CEFF.
.proc ReceiveDevicePages
    jsr StartWait
    ldx SlotOffset

    NextByte:
    lda DmaRequest,x
    bmi Take
    lda ChipStatus,x
    and #CHIP_PHASE_MATCH
    beq FinishTransfer
    dec Timer
    bne NextByte
    dec TimerHigh
    beq TransferTimedOut
    bne NextByte

    Take:
    lda DmaData,x
    sta (BufferPointer),y
    iny
    bne NextByte
    inc BufferPointer+1
    lda BufferPointer+1
    cmp #>BlockBuffer + 5
    bne PageDone
    lda #>BlockBuffer
    sta BufferPointer+1

    PageDone:
    jmp NextByte
.endproc

;; Goes to native mode in an extended call.
;;
;; This doesn't look whether the computer is a IIgs.
;; Keeps: X, Y
.proc EnterNative
    lda CallKind
    and #CALL_EXTENDED
    beq FinishTransfer::Done
    jmp GoNative
.endproc

;; Takes a block, with the kind of pointer the call has.
.proc ReceiveBlockForCall
    lda CallKind
    and #CALL_EXTENDED
    beq ShortPointer
    lda #CALL_RECEIVE_LONG_BLOCK
    bne Call                        ; always

    ShortPointer:
    lda #CALL_TAKE_BLOCK

    Call:
    jmp CallFromBank5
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

.assert * = $CFA1, "The table is where the ROM has it."

;; The addresses of the routines that `CallBank` finds here, by the number in the upper half of a `CALL_` value.
BankTable:
    .assert * = BankTable + (CALL_FIND_DISKS >> 4) * 2, "The calls look elsewhere."
    .word FindDisks
    .assert * = BankTable + (CALL_PREPARE_UNIT >> 4) * 2, "The calls look elsewhere."
    .word PrepareUnit
    .assert * = BankTable + (CALL_SELECT_PRO_DOS_UNIT >> 4) * 2, "The calls look elsewhere."
    .word SelectProDosUnit
    .assert * = BankTable + (CALL_LOAD_VOLUME >> 4) * 2, "The calls look elsewhere."
    .word LoadVolume
    .assert * = BankTable + (CALL_BOOT_FAILED >> 4) * 2, "The calls look elsewhere."
    .word BootFailed
    .assert * = BankTable + (CALL_RECEIVE_DEVICE_PAGES >> 4) * 2, "The calls look elsewhere."
    .word ReceiveDevicePages
    .assert * = BankTable + (CALL_SEND_DEVICE_PAGES >> 4) * 2, "The calls look elsewhere."
    .word SendDevicePages
    .assert * = BankTable + (CALL_SELECT_UNIT >> 4) * 2, "The calls look elsewhere."
    .word SelectUnit
    .assert * = BankTable + (CALL_LOAD_UNIT >> 4) * 2, "The calls look elsewhere."
    .word LoadUnit
    .assert * = BankTable + (CALL_ADD_DISK >> 4) * 2, "The calls look elsewhere."
    .word AddDisk
    .assert * = BankTable + (CALL_FIND_DISKS_AGAIN >> 4) * 2, "The calls look elsewhere."
    .word FindDisksAgain
    .assert * = BankTable + (CALL_RECEIVE_BLOCK_FOR_CALL >> 4) * 2, "The calls look elsewhere."
    .word ReceiveBlockForCall

.include "ScsiCallBank.asm"

    ; Nothing reads these.
    .byte $02, "140"
