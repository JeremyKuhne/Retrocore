; retrocore: style=strict
;; The RAM disk and the ROM disk ($70AA-$713F).

;; Runs a command of the RAM disk's, by a function of the Toolbox's RAM disk. The function reads the parameters from
;; page zero.
;; In: Command = the command, and the parameters from <BufferPointer> on
;; Out: PacketStatus = the error or 0, carry = set for an error
;; Keeps: DBR
.proc CallRamDisk
    phb
    jsr UseBankE1
    lda StateRegister
    pha

    ; <BufferPointer> needs its true bank when auxiliary memory is on for what the command does with the buffer.
    lda Command
    and #%00001111
    tay
    rep #%00110000
    .a16
    .i16
    lda #RAM_DISK_TAKES

    ;; A bit of <RAM_DISK_TAKES> for each command, from Status's.
    NextCommand:
    ror a
    dey
    bpl NextCommand
    sep #%00110000
    .a8
    .i8
    lda StateRegister
    and #STATE_AUX_READ_WRITE
    beq Run
    bcs CheckRead
    and #STATE_AUX_WRITE
    beq Run
    jsr FindBufferBank
    bra Run

    ;; It takes something from the buffer, which can be in auxiliary memory for reads.
    CheckRead:
    and #STATE_AUX_READ
    beq Run
    jsr FindBufferBank

    ;; Calls the function.
    Run:
    rep #%00110000
    .a16
    .i16
    ldx #TOOL_RAM_DISK
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    pla
    sta StateRegister
    plb
    bcc Done
    lda #ERROR_IO
    sta PacketStatus

    ;; A carry gave <ERROR_IO>. Without one, the error that the function left counts.
    Done:
    clc
    lda PacketStatus
    beq Return
    sec

    ;; The carry is set for an error.
    Return:
    rts
.endproc

;; Finds the bank of a buffer in bank 0 or $E0 for a caller that has auxiliary memory turned on: bank 1 or $E1 when the
;; buffer is in the part that switches. The switches are turned off, for the RAM disk's code uses whole banks.
;; In: BufferPointer = the buffer, DBR = $E1
;; Keeps: DBR
.proc FindBufferBank
    lda BufferPointer + 2
    beq CheckAddress
    cmp #$E0
    bne Return

    ;; Turns both switches off.
    CheckAddress:
    lda #STATE_AUX_READ_WRITE
    trb StateRegister
    lda BufferPointer + 1
    cmp #$D0
    bcs Return
    cmp #$02
    bcc Return
    inc BufferPointer + 2

    ;; The bank is right.
    Return:
    rts
.endproc

;; Calls the code of the ROM disk, at <RomDiskEntry>. The machine has none of its own: a card has it. Init looks for its
;; name first.
;; Out: PacketStatus = the error or 0, carry = set for an error
.proc CallRomDisk
    lda Command
    and #%00111111
    cmp #COMMAND_INIT
    bne Call

    ; Init looks for the disk.
    ldx #ROM_DISK_NAME_SIZE - 1

    ;; The next character of the name.
    NextLetter:
    lda RomDisk,x
    cmp l:FIRMWARE_BANK + RomDiskName,x
    bne None
    dex
    bpl NextLetter

    ;; The ROM disk gets the command in page zero.
    Call:
    jsl RomDiskEntry
    clc
    lda PacketStatus
    beq Return
    sec

    ;; The carry is set for an error.
    Return:
    rts

    ;; There is no ROM disk.
    None:
    sec
    lda #ERROR_IO
    sta PacketStatus
    rts
.endproc

;; What a ROM disk starts with, in characters with bit 7 set.
RomDiskName:
    .byte 'R' | $80, 'O' | $80, 'M' | $80, 'D' | $80, 'I' | $80, 'S' | $80
