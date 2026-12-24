; retrocore: style=strict
;; The RAM disk ($11A4-$17FF).

;; Function $0C of the RAM disk: puts the bytes of memory that it has in the caller's result.
;; Out: A = 0, carry = clear
.proc GetRamDiskSize
    lda RamDiskBytes
    sta 7,s
    lda RamDiskBytes + 2
    sta 9,s
    jmp ReturnGood
.endproc

.if ROM_VERSION = 3
;; Makes the RAM disk: one block of the size that the battery RAM has for its largest, but at most all of the memory
;; less two banks. The smallest size does not count.
;; In: X, Y = 16 bits wide
;; Out: carry = set when it has no size, or no room
.proc MakeRamDisk
    ; No memory yet, no handle and no directory.
    stz a:RamDiskBytes
    stz a:RamDiskBytes + 2
    stz a:RamDiskHandles
    stz a:RamDiskHandles + 2
    stz a:RamDiskFormatted

    ; The banks of memory.
    pea 0
    pea 0
    ldx #TOOL_TOTAL_MEMORY
    jsl ToolDispatcher
    pla
    pla

    ; Two of them are not for it.
    sep #%00110000
    .a8
    .i8
    dec a
    dec a
    asl a
    cmp a:SettingRamDiskMinimum + 1
    bcc MakeDisk
    lda a:SettingRamDiskMinimum + 1

    ;; X has the size, in units of 32 KB.
    MakeDisk:
    tax
    rep #%00110000
    .a16
    .i16
    txa
    beq Fail
    pha

    ; Gets the block: the result, the size, the owner, the attributes and no address.
    pea 0
    pea 0
    lsr a
    pha
    sta a:RamDiskBytes + 2
    lda #0
    ror a
    pha
    sta a:RamDiskBytes
    pea OWNER_RAM_DISK
    pea ATTRIBUTE_NO_SPECIAL | ATTRIBUTE_PAGE
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    sta WorkHandle
    pla
    sta WorkHandle + 2
    bcs DropCount
    sta a:RamDiskHandles + 2
    lda WorkHandle
    sta a:RamDiskHandles
    ldy #0
    lda [WorkHandle],y
    sta BlockAddress
    iny
    iny
    lda [WorkHandle],y
    sta BlockAddress + 2

    ; A unit has 64 blocks.
    pla
    tax
    asl a
    asl a
    asl a
    asl a
    asl a
    asl a
    sta a:RamDiskBlocks

    ;; Clears the next 32 KB.
    ClearUnit:
    lda #0
    tay

    ;; The next word.
    ClearNext:
    sta [BlockAddress],y
    iny
    iny
    bpl ClearNext
    tya
    clc
    adc BlockAddress
    sta BlockAddress
    bcc CountUnit
    inc BlockAddress + 2

    ;; One less.
    CountUnit:
    dex
    bne ClearUnit
    clc
    rts

    ;; There is no room.
    DropCount:
    pla
    stz a:RamDiskBytes
    stz a:RamDiskBytes + 2

    ;; There is no RAM disk.
    Fail:
    sec
    rts
.endproc

;; Finds a block of the RAM disk.
;; The caller's parameters have the block's number, 4 bytes.
;; Out: BlockAddress = its address, carry = clear
;; Out: carry = set for an error, with <CallError>
;; Entry:
;;   FindBlockOfA = finds the block whose number is in A
.proc FindRamBlock
    lda l:DeviceParameters + 2
    bne BadBlock
    lda l:DeviceParameters

    ;; The block's number is in A.
    FindBlockOfA:
    cmp a:RamDiskBlocks
    bcs BadBlock
    pha
    lda a:RamDiskHandles
    sta WorkHandle
    lda a:RamDiskHandles + 2
    sta WorkHandle + 2
    beq NoMemory
    ldy #0
    lda [WorkHandle],y
    sta BlockAddress
    iny
    iny
    lda [WorkHandle],y
    sta BlockAddress + 2

    ; A block has two pages.
    pla
    asl a
    adc BlockAddress + 1
    sta BlockAddress + 1
    clc
    rts

    ;; The disk has no such block.
    BadBlock:
    lda #ERROR_BAD_BLOCK
    bra Fail

    ;; There is no handle. <RamDiskBlocks> is 0 then, so the code does not get here. The block's number, which has to
    ;; come from the stack, would take the error's place in A.
    NoMemory:
    lda #ERROR_IO
    pla

    ;; The error.
    Fail:
    sta CallError
    sec
    rts
.endproc
.else
;; Makes the RAM disk: a table with a handle for each 16 KB of its largest size, which get their memory when they are
;; first used. Its smallest size gets the memory here.
;; In: X, Y = 16 bits wide
;; Out: carry = set when it has no size, or no room for the table
.proc MakeRamDisk
    ; No memory yet, no handles and no directory.
    stz a:RamDiskBytes
    stz a:RamDiskBytes + 2
    stz a:RamDiskHandles
    stz a:RamDiskHandles + 2
    stz a:RamDiskFormatted

    ; <MakeHandleTable> gives the handles this owner.
    lda #OWNER_RAM_DISK
    sta BlockOwner

    ; Two banks are not for it.
    sep #%00110000
    .a8
    .i8
    lda a:TopBank
    dec a
    dec a
    asl a
    cmp a:SettingRamDiskMinimum + 1
    bcc MakeTable
    lda a:SettingRamDiskMinimum + 1

    ;; X has the size, in units of 32 KB: two handles each.
    MakeTable:
    tax
    rep #%00110000
    .a16
    .i16
    txa
    asl a
    beq Fail
    pha
    jsl MakeHandleTableVector
    bcc DropCount
    jsr AddToPurgeListAfterTable
    lda WorkHandle
    sta a:RamDiskHandles
    lda WorkHandle + 2
    sta a:RamDiskHandles + 2

    ; A handle has 32 blocks.
    pla
    tax
    asl a
    asl a
    asl a
    asl a
    asl a
    sta a:RamDiskBlocks
    ldy #HandleAttributes

    ;; The next handle: 16 KB that must not be in the screens' memory.
    NextHandle:
    lda #ATTRIBUTE_NO_SPECIAL
    sta [WorkHandle],y
    iny
    iny
    iny
    iny
    lda #RAM_DISK_PART
    sta [WorkHandle],y
    iny
    iny
    lda #0
    sta [WorkHandle],y
    tya
    clc
    adc #HANDLE_BYTES + HandleAttributes - HandleSize - 2
    tay
    dex
    bne NextHandle

    ; The smallest size, 64 blocks for each 32 KB, gets its memory now.
    lda a:SettingRamDiskMinimum
    and #$00FF
    xba
    lsr a
    lsr a

    ;; The next 16 KB, from the last.
    NextUnit:
    sec
    sbc #RAM_DISK_PART_BLOCKS
    bmi Made
    pha
    jsr FindRamBlock::FindBlockOfA
    pla
    bra NextUnit

    ;; The RAM disk is ready.
    Made:
    clc
    rts

    ;; There is no room for the table.
    DropCount:
    pla

    ;; There is no RAM disk.
    Fail:
    sec
    rts
.endproc

;; Finds a block of the RAM disk, and gives it memory when it has none.
;; The caller's parameters have the block's number, 4 bytes.
;; Out: BlockAddress = its address, carry = clear
;; Out: carry = set for an error, with <CallError>
;; Entry:
;;   FindBlockOfA = finds the block whose number is in A
.proc FindRamBlock
    lda l:DeviceParameters + 2
    bne GoToBadBlock
    lda l:DeviceParameters

    ;; The block's number is in A.
    FindBlockOfA:
    cmp a:RamDiskBlocks
    bcc GetHandle

    ;; The number has more than 16 bits, or the disk is not so large.
    GoToBadBlock:
    jmp BadBlock

    ;; The disk has the block. Its handle is the one of 32 blocks.
    GetHandle:
    ; 20 bytes for each handle: 16 and 4 times its number.
    pha
    and #(~(RAM_DISK_PART_BLOCKS - 1)) & $FFFF
    lsr a
    pha
    lsr a
    lsr a
    adc 1,s
    plx
    adc a:RamDiskHandles
    sta WorkHandle
    lda a:RamDiskHandles + 2
    adc #0
    sta WorkHandle + 2
    beq NoMemory
    ldy #0
    lda [WorkHandle],y
    sta BlockAddress
    iny
    iny
    lda [WorkHandle],y
    sta BlockAddress + 2

    ;; A handle without a block gets one.
    CheckMemory:
    lda BlockAddress + 2
    bne AddOffset
    jsl AllocateBlockVector
    bcs NoMemory

    ; The memory counts, and is cleared.
    lda BlockSize
    tay
    clc
    adc a:RamDiskBytes
    sta a:RamDiskBytes
    lda a:RamDiskBytes + 2
    adc #0
    sta a:RamDiskBytes + 2
    lda #0

    ;; The next word, from the last.
    ClearNext:
    dey
    dey
    sta [BlockAddress],y
    bne ClearNext

    ;; The block's place in the 16 KB.
    AddOffset:
    pla
    and #RAM_DISK_PART_BLOCKS - 1
    xba
    asl a
    adc BlockAddress
    sta BlockAddress
    lda BlockAddress + 2
    adc #0
    sta BlockAddress + 2
    rts

    ;; The disk has no such block.
    BadBlock:
    lda #ERROR_BAD_BLOCK
    bra Fail

    ;; There is no memory for it, or no table. The block's number, which has to come from the stack, takes the error's
    ;; place in A, so the caller gets that for an error, and none for block 0.
    NoMemory:
    lda #ERROR_IO
    pla

    ;; The error.
    Fail:
    sta CallError
    sec
    rts
.endproc
.endif

;; Writes an empty directory on the RAM disk before the first command, unless that is Init: Pascal's when there is a 0
;; at the entry of ProDOS 8, and otherwise ProDOS's. The volume's name is RAM5.
;; In: A = the command
;; Keeps: A
.proc FormatRamDisk
    cmp #COMMAND_INIT
    beq Return
    bit a:RamDiskFormatted
    bmi Return

    ; The blocks come after each other, for they are in one handle.
    pha
    lda #0
    jsr FindRamBlock::FindBlockOfA
    bcs RestoreCommand

    ; ProDOS 8 has a jump at its entry. With a 0 there the directory is Pascal's.
    lda l:PRODOS_ENTRY
    ldx #PascalDirectory - ProDosDirectory
    ldy #PASCAL_BLOCK_COUNT
    and #$00FF
    beq StoreCount

    ; The first word of the bit map: the blocks before the first free one are used. The larger the disk, the more blocks
    ; has the map.
    lda a:RamDiskBlocks
    lsr a
    lsr a
    lsr a
    lsr a
    tay
    xba
    asl a
    and #%00001111
    tax
    lda FIRMWARE_BANK + BitMapStarts,x
    tyx
    ldy #PRODOS_BIT_MAP

    ;; The next word: the blocks are free.
    FillNext:
    sta [BlockAddress],y
    iny
    iny
    lda #$FFFF
    dex
    bne FillNext
    ldx #0
    ldy #PRODOS_BLOCK_COUNT

    ;; The count of blocks.
    StoreCount:
    lda a:RamDiskBlocks
    sta [BlockAddress],y

    ;; The next word, or a new place.
    NextWord:
    lda FIRMWARE_BANK + ProDosDirectory,x
    inx
    inx
    cmp #DIRECTORY_PLACE
    bne StoreWord
    lda FIRMWARE_BANK + ProDosDirectory,x
    beq Formatted
    inx
    inx
    tay
    bra NextWord

    ;; A word of the directory.
    StoreWord:
    sta [BlockAddress],y
    iny
    iny
    bra NextWord

    ;; The directory is there.
    Formatted:
    lda #$FFFF
    sta a:RamDiskFormatted

    ;; The command goes back to A.
    RestoreCommand:
    pla

    ;; The end.
    Return:
    rts
.endproc

;; ProDOS's directory, in block 2 and the three blocks after it: words, with <DIRECTORY_PLACE> before each new place.
ProDosDirectory:
    .word DIRECTORY_PLACE, $0402
    .word 3
    .byte $F0 | 4, "RAM5", 0
    .word DIRECTORY_PLACE, $0422
    .byte %11000011, 39, 13
    .word 0
    .byte PRODOS_BIT_MAP / BLOCK_SIZE
    .word DIRECTORY_PLACE, $0600
    .word 2, 4
    .word DIRECTORY_PLACE, $0800
    .word 3, 5
    .word DIRECTORY_PLACE, $0A00
    .word 4
    .word DIRECTORY_PLACE, 0

;; The first word of the bit map, by the disk's count of blocks / 4096: a bit for each block, bit 7 of the first
;; byte for block 0. The blocks up to the map's last are used, and one more for a multiple of 4096.
BitMapStarts:
    .byte $01, $FF, $00, $FF, $00, $7F, $00, $3F, $00, $1F, $00, $0F, $00, $07, $00, $03

;; Pascal's directory, in block 2.
PascalDirectory:
    .word DIRECTORY_PLACE, $0402
    .word 6, 0
    .byte 4, "RAM5", 0
    .word DIRECTORY_PLACE, 0

;; Function $0A of the RAM disk: runs a command of SmartPort's.
;; The command and its parameters are in page zero of bank 0.
;; Out: PacketStatus = the error or 0, with the count of bytes after it, whose low byte ROM 00 clears
;; Out: A = 0 or the error, carry = set for an error
.proc CallRamDisk
    jsl FIRMWARE_BANK + EnterRamDiskCall

    ; A standard call has 0-9, and an extended one <COMMAND_EXTENDED> more.
    lda l:Command
    and #$00FF
    cmp #COMMAND_COUNT
    bcc RunCommand
.if ROM_VERSION = 3
    and #(~COMMAND_EXTENDED) & $FF
    cmp #COMMAND_COUNT
    bcc RunCommand
    jsr RejectCommand
    bra GiveError
.else
    sbc #COMMAND_EXTENDED
    cmp #COMMAND_COUNT
    bcs RejectCommand
.endif

    ;; Runs the command.
    RunCommand:
    jsr FormatRamDisk
    asl a
    tax
    jsr (RamDiskCommands, x)

.if ROM_VERSION = 3
    ;; The end.
    GiveError:
.endif
.if ROM_VERSION = 0
    ; The error goes to SmartPort, and to the caller by <LeaveCall>. The store clears the low byte of the count of
    ; bytes after <PacketStatus> too.
    lda CallError
    sta l:PacketStatus
.else
    ; The error goes to SmartPort, and to the caller by <LeaveCall>.
    sep #%00100000
    .a8
    lda CallError
    sta l:PacketStatus
    rep #%00100000
    .a16
.endif
    jmp LeaveCall
.endproc

;; The commands' routines.
RamDiskCommands:
    .word GetRamDiskStatus, ReadRamBlock, WriteRamBlock, RejectCommand::Return, ControlRamDisk, StartRamDisk
    .word RejectCommand, RejectCommand, RejectCommand, RejectCommand

;; A command that a RAM disk does not have.
;; Out: CallError = the error
;; Entry:
;;   Return = returns, which is all that the command `Format` does
.proc RejectCommand
    lda #ERROR_BAD_COMMAND
    sta CallError

    ;; The end.
    Return:
    rts
.endproc

;; Status: gives the status byte with the count of blocks, and for code 3 the name and the type too.
;; Out: PacketStatus = with the count of bytes that it gives after it
.proc GetRamDiskStatus
    lda l:DeviceParameters
    and #$00FF
    beq GiveStatus
    cmp #3
    beq GiveStatus
    lda #ERROR_BAD_CONTROL
    sta CallError
    rts

    ;; The two codes that it has.
    GiveStatus:
    pha
    lda l:BufferPointer
    sta BlockAttributes
    lda l:BufferPointer + 2
    and #$00FF
    sta BlockOwner
    ldy #2

    ; An extended call has a count of 4 bytes.
    lda l:Command
    and #COMMAND_EXTENDED
    beq StoreCount
    iny

    ;; The high word of the count is 0. An extended call has 4 bytes for it, and otherwise 3.
    StoreCount:
    lda #0
    sta [BlockAttributes],y
    iny
    iny

    ; A disk without blocks is not online.
    lda RamDiskBlocks
    tax
    beq StoreByte
    lda #STATUS_BLOCK_DEVICE | STATUS_ONLINE

    ;; The status byte.
    StoreByte:
    ora #STATUS_BLOCK_DEVICE
    sta [BlockAttributes]
    txa
    tyx
    ldy #1
    sta [BlockAttributes],y
    txy

    ; Code 3 has more.
    pla
    beq StoreSize
    sep #%00110000
    .a8
    .i8
    ldx #0

    ;; The next byte of the name and the type.
    NextByte:
    lda FIRMWARE_BANK + RamDiskName,x
    sta [BlockAttributes],y
    iny
    inx
    cpx #RAM_DISK_NAME_SIZE
    bcc NextByte
    rep #%00110000

    ;; The count of bytes goes to the caller.
    StoreSize:
    .a16
    .i16
    tya
    sta l:PacketStatus + 1
    rts
.endproc

;; `ReadBlock`: copies a block to the buffer.
;; Entry:
;;   CopyRamBlock = copies the block from <MoveSource> to <MoveTarget>
.proc ReadRamBlock
    jsr FindRamBlock
    bcs Return
    lda l:BufferPointer
    sta MoveTarget
    lda l:BufferPointer + 2
    and #$00FF
    sta MoveTarget + 2

    ;; Copies the 512 bytes.
    CopyRamBlock:
    stz MoveSize + 2
    lda #BLOCK_SIZE
    sta MoveSize
    sta l:PacketStatus + 1
    jsl MoveBytesVector

    ;; The end.
    Return:
    rts
.endproc

;; `WriteBlock`: copies the buffer to a block.
.proc WriteRamBlock
    jsr FindRamBlock
    bcs Return
    lda MoveSource
    sta MoveTarget
    lda MoveSource + 2
    sta MoveTarget + 2
    lda l:BufferPointer
    sta MoveSource
    lda l:BufferPointer + 2
    and #$00FF
    sta MoveSource + 2
    bra ReadRamBlock::CopyRamBlock

    ;; The end.
    Return:
    rts
.endproc

;; Control: takes code 0 alone, which does nothing.
.proc ControlRamDisk
    lda l:DeviceParameters
    and #$00FF
    beq Return
    lda #ERROR_BAD_CONTROL
    sta CallError

    ;; The end.
    Return:
    rts
.endproc

;; Init: makes the RAM disk when there is none.
.proc StartRamDisk
    lda #0
    sta l:PacketStatus + 1
    lda a:RamDiskBlocks
    bne Return
    jsr MakeRamDisk
    bcc Return
    lda #ERROR_NO_DRIVE
    sta CallError

    ;; The end.
    Return:
    rts
.endproc

;; The name of the RAM disk for status code 3: the count of characters, 16 characters, the type, the subtype and the
;; version.
RamDiskName:
    .byte 7, "RAMCARD         ", 0, $C0
    .word $1000
.if ROM_VERSION != 3

    .res $1800 - *, 0
.endif
