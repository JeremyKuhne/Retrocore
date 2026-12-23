; retrocore: style=strict
;; The FIF firmware's <FORMAT_TRACK>, for Fifware.asm.

;; The first byte of the CRC of a data field of zeros.
;; Also: CRCU (FDS77)
ZEROS_CRC_HIGH = $48

;; The second.
;; Also: CRCL (FDS77)
ZEROS_CRC_LOW = $29

;; Runs <FORMAT_TRACK>, in one turn of the disk: the index mark, 26 sectors of zeros, and zeros up to the index again.
;; Also: FRMT (FDS77)
.proc FormatTrack
    ; Computes the ID fields' CRCs, from the last sector's at the buffer's end down.
    mvi a,SECTORS
    sta Sector
    lxi d,DataTop

    ;; Computes one.
    ;; Also: FRM1 (FDS77)
    NextCrc:
    call IdCrc
    mov a,l
    stax d
    dcx d
    mov a,h
    stax d
    dcx d
    lda Sector
    dcr a
    sta Sector
    jnz NextCrc
    inx d

    lxi h,WriteData
    lxi b,1 << 8 | 44               ; sector 1, and a gap of 45
    mvi a,CLEAR_INDEX
    sta DiskControl
    ei

    ; Waits for the index.
    WaitIndex:
    lda DriveStatus
    ani AT_INDEX
    jz WaitIndex
    mvi a,CLEAR_INDEX | WRITE_ENABLE
    sta DiskControl
    sub a

    ; Writes a zero of the gap.
    NextGap4:
    mov m,a
    dcr c
    jnz NextGap4
    mov m,a
    mvi a,INDEX_MARK
    sta WriteIndexMark

    ;; Writes a sector: 31 zeros, the ID field, 16 zeros and the data field.
    ;; Also: FRM2 (FDS77)
    NextSector:
    sub a
    mvi c,30

    ; Writes a zero of the gap.
    NextGap1:
    mov m,a
    dcr c
    jnz NextGap1
    mov m,a

    mvi a,ID_MARK
    sta WriteMark
    lda IdTrack
    mov m,a
    sub a
    mov m,a
    mvi c,16
    mov m,b
    mov m,a
    ldax d
    inx d
    mov m,a
    ldax d
    inx d

    ; Writes the CRC's low byte, and then a zero of the gap each time.
    NextGap2:
    mov m,a
    sub a
    dcr c
    jnz NextGap2
    mov m,a

    mvi a,DATA_MARK
    sta WriteMark
    sub a
    mvi c,SECTOR_BYTES - 1

    ; Writes a zero of the data.
    NextData:
    mov m,a
    dcr c
    jnz NextData
    mov m,a
    mvi a,ZEROS_CRC_HIGH
    mov m,a
    mvi a,ZEROS_CRC_LOW
    mov m,a

    ; Another zero, C, for the next gap.
    inr b
    mvi a,SECTORS + 1
    sub b
    mov m,c
    jnz NextSector

    ;; Writes zeros until the index.
    ;; Also: FRM4 (FDS77)
    WriteToIndex:
    lda DriveStatus
    mov m,c
    ani AT_INDEX
    jnz Finish
    mov m,c
    jmp WriteToIndex

    ;; Stops writing.
    ;; Also: FRM3 (FDS77)
    Finish:
    sub a
    sta DiskControl
    jmp Succeed
.endproc
