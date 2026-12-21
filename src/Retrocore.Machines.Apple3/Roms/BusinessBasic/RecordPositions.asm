; retrocore: style=strict
; The file information call, and records' positions.

; Files: the file information call, and records' positions.
.scope Files continued

;; Sets <SosCalls::Parameters> up for `GET_FILE_INFO` into <SosCalls::FileAccess>, all 11 bytes of it; the caller makes
;; the call.
;; Out: Y = the call's index, <SosCalls::CALL_GET_FILE_INFO>
;; Keeps: X
;; See: <SosCalls::GetFileInfo>, <SosCalls::SetUp>
;; Also: GETFISET (BB13)
.proc PrepareGetFileInfo
    ;; The length of `GET_FILE_INFO`'s list.
    FILE_INFO_LENGTH = $B

    lda #<(SosCalls::FileAccess)
    sta SosCalls::InformationAddress
    lda #>(SosCalls::FileAccess)
    sta SosCalls::InformationAddress+1
    lda #FILE_INFO_LENGTH
    sta SosCalls::CreateOptionsLength
    ldy #SosCalls::CALL_GET_FILE_INFO
    rts
.endproc

;; Works out the start of the file's current record, the record number times the record length, as the displacement
;; from the start of the file for `SET_MARK` or `SET_EOF`, and sets the buffer's offset to 0.
;; In: FileControlBlockIndex = the file's index in <FileControlBlocks>
;; Out: SosCalls::Displacement..SosCalls::Displacement+3 = the position, SosCalls::MarkBase = 0, Y = 0
;; Uses: A, X
;; Entry:
;;   Return = returns; <SeekRecord> branches here
;; See: <Multiply>, <SeekRecord>
;; Also: SETDSP (BB13)
.proc RecordPosition
    ldy FileControlBlockIndex
    lda #0
    sta FileControlBlocks+FileControlBlock::BUFFER_OFFSET,Y
    sta FileControlBlocks+FileControlBlock::BUFFER_OFFSET+1,Y
    lda FileControlBlocks+FileControlBlock::RECORD_NUMBER,Y
    sta Multiplier
    lda FileControlBlocks+FileControlBlock::RECORD_NUMBER+1,Y
    sta Multiplier+1
    lda FileControlBlocks+FileControlBlock::RECORD_LENGTH,Y
    sta Multiplicand
    lda FileControlBlocks+FileControlBlock::RECORD_LENGTH+1,Y
    sta Multiplicand+1
    jsr Multiply
    ldy #POSITION_SIZE

    ;; Copies the product's next byte.
    ;; Also: QTIP (BB13)
    CopyPosition:
    lda Product-1,Y
    sta SosCalls::Displacement-1,Y
    dey
    bne CopyPosition
    sty SosCalls::MarkBase                  ; base 0: from the start of the file

    ;; Returns; <SeekRecord> branches here.
    ;; Also: PPRTS (BB13)
    Return:
    rts
.endproc

;; Moves the file's mark to the start of its current record.
;;
;; A character device, which has no mark, is let be. Past the end of file, reading ends the data: a 0 goes at the
;; buffer's start and <Handlers::EndOfFile> takes over. Writing moves the end of file to the end of that record, then
;; sets the mark again.
;; See: <RecordPosition>, <LoadRecord>
;; Also: POSREC (BB13)
.proc SeekRecord
    jsr RecordPosition
    ldy #SosCalls::CALL_SET_MARK
    jsr SosCalls::SetUp
    jsr SosCalls::Call
    beq RecordPosition::Return
    cmp #SOS_ERROR_NOT_BLOCK_DEVICE         ; not a block device
    beq RecordPosition::Return
    cmp #SOS_ERROR_POSITION_OUT_OF_RANGE    ; a position past the end of file
    beq PastEnd
    jmp ReportSosError
    PastEnd:
    bit FileAccessMode
    bmi EndOfData                           ; reading
    jsr CheckWriteAccess
    ldx FileControlBlockIndex               ; the end of file at the next record's start
    inc FileControlBlocks+FileControlBlock::RECORD_NUMBER,X
    bne SetEnd
    inc FileControlBlocks+FileControlBlock::RECORD_NUMBER+1,X
    SetEnd:
    jsr RecordPosition
    ldy #SosCalls::CALL_SET_EOF
    jsr SosCalls::MakeFileCall
    ldx FileControlBlockIndex               ; and the record number back
    lda FileControlBlocks+FileControlBlock::RECORD_NUMBER,X
    bne Back
    dec FileControlBlocks+FileControlBlock::RECORD_NUMBER+1,X
    Back:
    dec FileControlBlocks+FileControlBlock::RECORD_NUMBER,X
    jmp SeekRecord

    ;; Leaves an empty record and goes to the end-of-file handling.
    ;; Also: PSRERR (BB13)
    EndOfData:
    jsr PointAtItem
    tya                                     ; A = 0, an empty record
    sta (DataBufferPointer),Y
    jmp Handlers::EndOfFile
.endproc

.endscope
