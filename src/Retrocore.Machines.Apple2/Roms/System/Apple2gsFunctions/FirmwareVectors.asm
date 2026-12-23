; retrocore: style=strict
;; ROM 03's first routine of the functions, $7600-$7628.

;; Sets the stack pointers kept for the firmware at <EmulationStack>, and two jumps in bank $E1: <FunctionJump> to
;; <DispatchFunction> and <Bank0Jump> to <CallBank0>, past its own jump to there.
;; In: A = the low bytes of the stack pointers
.proc PrepareFirmwareVectors
    sta EmulationStack
    sta EmulationStack + 1
    rep #%00100000
    .a16
    lda #(FIRMWARE_BANK >> 8) | >DispatchFunction
    sta FunctionJump + 2
    lda #JML_OPCODE | (<DispatchFunction << 8)
    sta FunctionJump
    lda #(FIRMWARE_BANK >> 8) | >CallBank0::Call
    sta Bank0Jump + 2
    lda #JML_OPCODE | (<CallBank0::Call << 8)
    sta Bank0Jump
    sep #%00100000
    .a8
    rtl
.endproc
