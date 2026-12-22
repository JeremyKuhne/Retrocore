; retrocore: style=strict
;; The first interpreter's reads from block devices. A unit's drive number is its place in <DiskDevices>.

;; Reads from a block device to anywhere in memory.
;;
;; SOS reads whole blocks, so a last partial block goes to the two pages at the top of the heap, and the bytes wanted
;; are copied from there. When there is no room for them, the read ends without its last bytes and reports no error:
;; <IO_NO_MEMORY> is put in X, but the end of the routine loads another result.
;; In:
;;   Stack = under the return address: the first block, the count of bytes, the buffer's address, the drive, a byte (the
;;     buffer's X-byte when ToBank is 1, or else not used), and, when ToBank is 0, the control word
;;   ReadBlocks::ToBank = 1 for a buffer in the banks its X-byte says, or 0 for one in the data's
;; Out: X = the SOS error, or two calls' errors together
.proc ReadBlocks

    ;; The bytes in the last page, or 0 for none.
    PartialBytes = $00

    ;; 1 when a page comes before them, so that the partial block has 256 bytes or more.
    HasExtraPage = $01

    ;; 1 for a buffer whose X-byte is given.
    ToBank = $02

    ;; The return address.
    Caller = $04

    ;; How many whole blocks.
    WholeBlocks = $06

    ;; The SOS error, and that from reading the partial block ORed into it.
    Error = $07

    ;; Where the bytes go.
    Destination = $08

    ;; The buffer SOS reads to.
    ReadBuffer = $FC

    ; Pull the return address, the block and the count, as blocks and what is left over.
    pla
    sta Caller
    pla
    sta Caller+1
    pla
    sta SosParameter+5
    pla
    sta SosParameter+6
    pla
    sta PartialBytes
    lda #0
    sta SosParameter+3
    sta HasExtraPage
    pla
    clc
    ror a
    sta WholeBlocks
    bcc Whole
    inc HasExtraPage
    Whole:
    asl a
    sta SosParameter+4

    ; Pull the buffer, which SOS finds through zero page, and the drive.
    pla
    sta ReadBuffer
    sta Destination
    pla
    sta ReadBuffer+1
    sta Destination+1
    lda #<ReadBuffer
    sta SosParameter+1
    lda #0
    sta SosParameter+2
    pla
    tax
    lda DiskDevices,x
    sta SosParameter

    ; The buffer's bank is the byte that comes next, or the data's.
    pla
    ldx ToBank
    beq InData
    sta XBytes+ReadBuffer+1
    sta XBytes+Destination+1
    bne ReadWhole
    InData:
    lda XBytes+DataBase+1
    sta XBytes+ReadBuffer+1
    sta XBytes+Destination+1
    pla
    pla

    ; Read the whole blocks. A changed disk is worth a second try.
    ReadWhole:
    lda #5
    sta SosParameters
    lda SosParameter+4
    beq WholeDone
    SosCall SOS_DEVICE_READ, SosParameters
    cmp #SOS_ERROR_DISK_SWITCHED
    bne WholeDone
    SosCall SOS_DEVICE_READ, SosParameters
    WholeDone:
    sta Error

    ; Is there a partial block, and room for it on the heap?
    lda ToBank
    beq CheckPartial
    lda XBytes+DataBase+1
    sta XBytes+ReadBuffer+1
    CheckPartial:
    lda PartialBytes
    bne ReadPartial
    lda HasExtraPage
    beq Done
    ReadPartial:
    lda #>BLOCK_SIZE
    sta SosParameter+4
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    cmp #>BLOCK_SIZE
    bcc NoRoom

    ; Read it there.
    lda HeapTop
    sta ReadBuffer
    lda HeapTop+1
    sta ReadBuffer+1
    lda SosParameter+5
    clc
    adc WholeBlocks
    sta SosParameter+5
    bcc BlockSet
    inc SosParameter+6
    BlockSet:
    SosCall SOS_DEVICE_READ, SosParameters
    ora Error
    sta Error

    ; Copy its whole page, if it has one, after the whole blocks.
    lda WholeBlocks
    asl a
    clc
    adc Destination+1
    sta Destination+1
    ldx HasExtraPage
    beq CopyPartial
    ldy #0
    CopyPage:
    lda (ReadBuffer),y
    sta (Destination),y
    iny
    bne CopyPage
    inc ReadBuffer+1
    inc Destination+1

    ; Copy the last bytes.
    CopyPartial:
    ldx PartialBytes
    beq Done
    ldy #0
    CopyByte:
    lda (ReadBuffer),y
    sta (Destination),y
    iny
    dex
    bne CopyByte

    Done:
    ldx Error
    lda Caller+1
    pha
    lda Caller
    pha
    rts

    NoRoom:
    ldx #IO_NO_MEMORY
    jmp Done
.endproc
