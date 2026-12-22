; retrocore: style=strict
; Writing a record back and reading one.

.scope Files continued

; ---------------------------------------------------------------------------------------------------------------------
; Records
; ---------------------------------------------------------------------------------------------------------------------

.if VERSION >= 110

;; Writes the file's record back if it changed, ending the statement on an error.
;; Out: A = 0, zero = set
;; Entry:
;;   NoError = returns with A = 0 and zero set; <WriteRecord> branches here for a record unchanged
;; See: <WriteRecord>
;; Also: WRTRCD2 (BB13)
.proc WriteRecordOrFail
    jsr WriteRecord
    bne Failed

    ;; Returns with A = 0 and zero set: no error.
    ;; Also: IDNUMR (BB13)
    NoError:
    lda #0
    rts
    Failed:
    jmp ReportSosError
.endproc
.endif

;; Writes the file's buffer back to its record when it has changed: the items, and the end-of-record mark when the
;; record has room for it.
;;
;; The write goes to the record's start (<SeekRecord>) and covers the buffer up to its offset, plus the 0 after. With
;; nothing in the buffer the positioning is skipped, and the `WRITE` goes out with a count of 0, or 1 from the carry it
;; came in with, and whatever else <SosCalls::Parameters> holds.
;;
;; 1.0 always positions the file and writes the 0, even when the record has no room for it, and ends the statement on
;; an error.
;; Out: A = the SOS error code, zero = set for none
;; See: <MarkChanged>, <SetRecordTransfer>
;; Also: WRTRCD (BB13)
.proc WriteRecord
    ldy FileControlBlockIndex
    lda FileControlBlocks+FileControlBlock::FLAGS,Y
    .if VERSION = 100
    bpl Directory::WriteNumber::Done        ; unchanged
    .else
    bpl WriteRecordOrFail::NoError          ; unchanged
    .endif
    lda FileControlBlocks+FileControlBlock::BUFFER_OFFSET+1,Y
    pha
    lda FileControlBlocks+FileControlBlock::BUFFER_OFFSET,Y
    pha
    .if VERSION = 100
    jsr SeekRecord
    jsr SetRecordTransfer
    .else
    ora FileControlBlocks+FileControlBlock::BUFFER_OFFSET+1,Y
    beq SetCount                            ; nothing in it
    jsr EndMarkFits                         ; carry = set when the end mark is there
    php
    jsr SeekRecord
    jsr SetRecordTransfer
    plp
    .endif

    ;; Sets the count: the offset, and one more for the end mark.
    ;; Also: IDNUM2 (BB13)
    SetCount:
    pla
    .if VERSION = 100
    clc
    adc #1                                  ; one more for the end mark
    .else
    adc #0                                  ; one more for the end mark
    .endif
    sta SosCalls::Request
    pla
    adc #0
    sta SosCalls::Request+1
    ldy #SosCalls::CALL_WRITE
    .if VERSION = 100
    jmp SosCalls::MakeFileCall
    .else
    jsr SosCalls::SetUp
    jmp SosCalls::Call
    .endif
.endproc

;; Moves to the file's next record: writes the current one back if it changed, then positions to the next and reads
;; it in.
;; See: <LoadRecord>
;; Also: NXRCD (BB13)
.proc NextRecord
    .if VERSION = 100
    jsr WriteRecord
    .else
    jsr WriteRecordOrFail
    .endif
    ldx FileControlBlockIndex
    inc FileControlBlocks+FileControlBlock::RECORD_NUMBER,X
    bne Load
    inc FileControlBlocks+FileControlBlock::RECORD_NUMBER+1,X

    ;; Moves to the record and reads it.
    ;; Also: NXR2 (BB13)
    Load:
    jmp LoadRecord
.endproc

;; Sets <SosCalls::Parameters> up to read or write the file's whole record through its buffer, with the buffer's offset
;; at 0.
;;
;; The buffer address SOS gets is <DataBufferPointer>'s own, a zero-page pointer with its bank in
;; <DataBufferPointerXByte>.
;; In: FileControlBlockIndex = the file's index in <FileControlBlocks>
;; Out: Y = FileControlBlockIndex, SosCalls::Request = the record length, SosCalls::Reference = the file's reference
;;   number
;; See: <PointAtItem>
;; Also: SETPARMS (BB13)
.proc SetRecordTransfer
    lda #0
    ldy FileControlBlockIndex
    sta FileControlBlocks+FileControlBlock::BUFFER_OFFSET,Y
    sta FileControlBlocks+FileControlBlock::BUFFER_OFFSET+1,Y
    jsr PointAtItem
    lda #<(DataBufferPointer)
    sta SosCalls::Buffer
    lda #>(DataBufferPointer)
    sta SosCalls::Buffer+1
    ldy FileControlBlockIndex
    lda FileControlBlocks+FileControlBlock::RECORD_LENGTH,Y
    sta SosCalls::Request
    lda FileControlBlocks+FileControlBlock::RECORD_LENGTH+1,Y
    sta SosCalls::Request+1
    lda FileControlBlocks+FileControlBlock::REFERENCE_NUMBER,Y
    sta SosCalls::Reference
    rts
.endproc

.endscope
