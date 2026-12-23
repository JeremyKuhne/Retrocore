; retrocore: style=strict
;; The FIF firmware's sectors: finding, writing, deleting and reading one, for Fifware.asm.

;; Finds the sector: waits for its ID field, and passes 10 of the zeros after it.
;;
;; An ID field that doesn't check, or no field in three index pulses, is tried again until <CountTry> gives up. One with
;; another track's number has the head find track 0 and come back. The interrupt is left on, so a drive that stops being
;; ready ends the command, unless a field with another track's number came first, as <Interrupt> says.
;;
;; A try after an ID field that didn't check fails too, but for luck: the CRC it is compared with is gone, as the call
;; of <CountTry> put its return address there.
;; Also: SYNC (FDS77)
.proc FindSector
    call IdCrc
    push h

    ;; Starts a try.
    ;; Also: SYN2 (FDS77)
    Try:
    sub a
    sta ControlLatch

    ; Waits for another mark, with all it must be compared with in registers and the CRC next on the stack, unless a
    ; failed ID field lost it. The routine's return address is still under it.
    NextMark:
    lxi d,DiskData
    lda IdTrack
    mov c,a
    lda Sector
    mov b,a
    lxi sp,StackTop - 4

    ; Counts an index pulse.
    lda DriveStatus
    ani AT_INDEX
    jz Synchronize
    mvi a,CLEAR_INDEX
    sta DiskControl
    lda ControlLatch
    inr a
    sta ControlLatch
    cpi 3
    jnz Synchronize
    mvi c,NO_SECTOR

    ;; Tries again, if there are tries left.
    ;; In: C = the error's code if not
    ;; Also: SYN4 (FDS77)
    TryAgain:
    call CountTry
    jmp Try

    ;; Synchronizes for 30 us, and waits for a mark.
    ;; Also: SYN1 (FDS77)
    Synchronize:
    mvi a,SYNCHRONIZE
    sta DiskControl
    sub a
    xthl
    xthl
    adi 0
    sta DiskControl
    ei
    mvi a,MARK_CLOCKS
    lhld MarkData
    cmp h
    jnz NextMark

    ; Reads the ID field: the track, a zero, the sector, a zero and the CRC. L goes from ID_MARK to 0 in two steps.
    inr l
    ldax d
    sub c
    jnz OtherTrack
    inr l
    xchg
    mov c,m
    jnz NextMark
    pop d
    mov a,m
    sub b
    jnz NextMark
    mov a,c
    ora m
    mvi c,ID_FORMAT
    jnz TryAgain
    mov a,m
    sub d
    jnz CrcDone
    mov a,e
    sub m

    ; Ends the try if the CRC was wrong.
    CrcDone:
    mvi c,ID_CRC
    jnz TryAgain

    ; Passes 10 bytes.
    mov a,m
    mvi c,9

    ; Passes a byte.
    NextZero:
    mov a,m
    dcr c
    jnz NextZero
    ret

    ;; Goes back to find track 0, if that was an ID mark.
    ;; Also: SYN3 (FDS77)
    OtherTrack:
    inr l
    jnz NextMark
    di
    lda CurrentDrive
    mov b,a
    lxi sp,StackTop
    call Drives::Next
    mvi a,PROTECTED
    ana m
    adi TRACK_UNKNOWN
    mov m,a
    mvi c,WRONG_TRACK
    call CountTry
    call Drives::Test
    jz Seek
    mvi c,DRIVE_FAILED
    jmp Fail
.endproc

;; Runs <WRITE_SECTOR>.
;; Also: WRIT (FDS77)
.proc WriteSector
    ; Fills the buffer upward with the mark, the data, the CRC and a zero.
    lhld Buffer
    call OpenWindow
    lxi d,DataTop - 132
    push d
    xchg
    mvi m,DATA_MARK
    inx h
    mvi c,SECTOR_BYTES
    call Copy
    pop d
    mvi c,SECTOR_BYTES + 1
    call ComputeCrc
    mov a,h
    stax d
    inx d
    mov a,l
    stax d
    inx d
    sub a
    stax d

    ; Writes 5 zeros and the mark.
    call FindSector
    lxi h,WriteData
    lxi b,5 << 8 | (SECTOR_BYTES + 4) / 2
    lxi sp,DataTop - 131
    pop d
    mvi a,WRITE_ENABLE
    sta DiskControl
    sub a

    ; Writes a zero.
    NextZero:
    dcr b
    mov m,a
    jnz NextZero
    mvi a,DATA_MARK
    sta WriteMark
    jmp FirstOfPair

    ;; Writes two bytes. The last pair is the zero and a byte that isn't written.
    ;; Also: WRT2 (FDS77)
    NextPair:
    mov m,d
    pop d

    ; Writes the first of them.
    FirstOfPair:
    dcr c
    mov m,e
    jnz NextPair

    ; Waits until the zero is written, and stops.
    mov m,e
    sub a
    sta DiskControl
    jmp Succeed
.endproc

;; Runs <DELETE_SECTOR>: writes 5 zeros, a deleted mark and the start of a zero where the data field starts.
;; Also: WDSC (FDS77)
.proc DeleteSector
    call FindSector
    lxi h,WriteData
    lxi b,5 << 8 | 1                ; C isn't used

    ; Takes as long as WriteSector does.
    inr a
    inr a
    inr a
    inr a
    mvi a,WRITE_ENABLE
    sta DiskControl
    sub a

    ; Writes a zero.
    NextZero:
    dcr b
    mov m,a
    jnz NextZero
    mvi a,DELETED_MARK
    sta WriteMark
    sub a
    mov m,a
    sta DiskControl
    jmp Succeed
.endproc

;; Computes the CRC of the sector's ID field, from <IdTrack> and <Sector>.
;; Out: HL = the CRC
;; Keeps: B, C, D, E
;; Also: HDRC (FDS77)
.proc IdCrc
    lxi h,CRC_PRESET
    mvi a,ID_MARK
    call AddToCrc
    lda IdTrack
    call AddToCrc
    sub a
    call AddToCrc
    lda Sector
    call AddToCrc
    sub a
    call AddToCrc
    ret
.endproc

;; Runs <READ_SECTOR> and <VERIFY_SECTOR>.
;; Also: READ (FDS77)
.proc ReadSector
    call FindSector
    lxi d,DiskData
    lxi b,6 << 8 | SECTOR_BYTES / 2 + 1
    lxi sp,DataTop + 1

    ; Lets the place where a write starts go by.
    WaitWriteStart:
    dcr b
    jnz WaitWriteStart

    ; Synchronizes for 44.5 us on the zeros before the mark.
    mvi a,SYNCHRONIZE
    sta DiskControl
    sub a
    xthl
    xthl
    xthl
    xthl
    sta DiskControl

    mvi a,MARK_CLOCKS
    mvi b,DATA_MARK
    lhld MarkData
    sub h
    jnz BadData
    xchg
    mov d,m
    mov a,e
    sub b
    jnz NotData

    ;; Reads two bytes, the first of the next pair being the second here: 128 of data, the CRC, and two more.
    ;; Also: RED2 (FDS77)
    NextPair:
    mov e,m
    push d
    dcr c
    mov d,m
    jnz NextPair
    mov e,m
    push d

    ; The CRC of everything with its own CRC is 0.
    di
    lxi sp,StackTop
    lxi h,CRC_PRESET
    lxi d,DataTop
    mvi c,SECTOR_BYTES + 2
    mvi a,DATA_MARK
    call AddToCrc

    ;; Adds a byte.
    ;; Also: RED3 (FDS77)
    NextCrcByte:
    ldax d
    call AddToCrc
    dcx d
    dcr c
    jnz NextCrcByte
    mov a,h
    ora l
    jnz BadData

    lda Function
    ani $F0
    cpi READ_SECTOR
    jz SendBuffer
    jmp Succeed

    ;; Ends the command if the sector is deleted.
    ;; In: A = the mark less <DATA_MARK>
    ;; Also: RED4 (FDS77)
    NotData:
    adi DATA_MARK - DELETED_MARK
    jnz BadData
    mvi c,DELETED
    jmp Fail

    ;; Tries again.
    ;; Also: RED1 (FDS77)
    BadData:
    mvi c,DATA_CRC
    di
    call CountTry
    jmp ReadSector
.endproc

;; Counts a try that failed, and returns if another is left. If not, the command ends.
;; In: C = the error's code
;; Keeps: B, C, D, E, H, L
;; Also: RTRY (FDS77)
.proc CountTry
    lda Tries
    inr a
    sta Tries
    cpi MOST_TRIES
    rnz
    jmp Fail
.endproc
