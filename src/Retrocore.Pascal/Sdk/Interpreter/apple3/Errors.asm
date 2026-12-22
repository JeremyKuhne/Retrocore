; retrocore: style=strict
;; Execution errors: an entry for each error the interpreter raises, which loads its number and goes to
;; <ExecutionError::Report>. Report records the error in SYSCOM and calls SYSTEM.PASCAL's execution error handler,
;; EXECERROR (UCSD20). A stack overflow, which leaves no room for that call, puts up its own message instead from 1.0.

;; The address of <InterpTable>, which <LoadSegment> relocates an assembled procedure's .INTERP words by.
InterpAddress:
    .word InterpTable

;; The interpreter's table for assembled procedures, nine words, which the manual mentions but does not list (A3PTRM):
;; where the interpreter keeps what a procedure may need. A procedure reaches word n as .INTERP plus 2 times n.
InterpTable:
    .word ExecutionError::Report
    .word BiosConsoleRead
    .word SyscomPointer
    .word XBytes+SyscomPointer+1
    .word GlobalFrame
    .word XBytes+GlobalFrame+1
    .word Pointer
    .word SegmentAddresses
    .word SegmentXBytes

;; The execution errors' entries, and what they share.
.scope ExecutionError

;; Records an execution error in SYSCOM, and calls SYSTEM.PASCAL's procedure 2, its execution error handler, which
;; prints the message.
;; In: A = the error's number
.proc Report

    ;; The address of the current procedure's enter word.
    EnterWord = $B9

    ;; Where the current procedure starts.
    ProcedureStart = $BB

    ; Record the error's number, the frame, the procedure and the segment.
    ldy #SyscomRecord::ERROR_NUMBER
    sta (SyscomPointer),y
    lda #0
    iny
    sta (SyscomPointer),y
    ldy #SyscomRecord::ERROR_FRAME
    lda LocalFrame
    sta (SyscomPointer),y
    iny
    lda LocalFrame+1
    sta (SyscomPointer),y
    ldx #0
    ldy #ATTR_PROCEDURE_NUMBER
    lda (JumpTable),y
    ldy #SyscomRecord::ERROR_PROCEDURE
    sta (SyscomPointer),y
    txa
    iny
    sta (SyscomPointer),y
    ldy #SEG_SEGMENT_NUMBER
    lda (ProcedureDictionary),y
    ldy #SyscomRecord::ERROR_SEGMENT
    sta (SyscomPointer),y
    txa
    iny
    sta (SyscomPointer),y

    ; Find where the procedure starts, from its enter word.
    lda XBytes+JumpTable+1
    sta XBytes+EnterWord+1
    lda JumpTable
    sec
    sbc #ATTR_PROCEDURE_NUMBER - ATTR_ENTER
    sta EnterWord
    lda JumpTable+1
    sbc #0
    sta EnterWord+1
    ldy #0
    sec
    lda EnterWord
    sbc (EnterWord),y
    sta ProcedureStart
    lda EnterWord+1
    iny
    sbc (EnterWord),y
    sta ProcedureStart+1

    ; Record how far into it InstructionPointer is.
    ldy #SyscomRecord::ERROR_INSTRUCTION
    sec
    lda InstructionPointer
    sbc ProcedureStart
    sta (SyscomPointer),y
    lda InstructionPointer+1
    iny
    sbc ProcedureStart+1
    sta (SyscomPointer),y

    ; An assembled procedure can have come here: switch the interpreter's bank back in.
    lda InterpreterBank
    sta BANK_REGISTER

    ; Call segment 0's procedure 2.
    lda #0
    sta FindProcedure::Segment
    lda #2
    sta ProcedureNumber
.if VERSION >= 120
    jsr EnableReset
.endif
    jmp Pcodes::CallExternalProcedure::Find
.endproc

.if VERSION >= 120
;; Lets the RESET key interrupt again.
;; Keeps: X, Y
.proc EnableReset
    php
    sei
    lda ENVIRONMENT_REGISTER
    ora #RESET_KEY_ON
    sta ENVIRONMENT_REGISTER
    plp
    rts
.endproc
.endif

;; Reports <ERROR_VALUE_RANGE>.
ValueRange:
    lda #ERROR_VALUE_RANGE
    jmp Report

;; Reports <ERROR_NO_PROC_IN_SEG_TABLE>. Nothing in the interpreter jumps here.
NoProcInSegTable:
    lda #ERROR_NO_PROC_IN_SEG_TABLE
    jmp Report

;; Reports <ERROR_EXIT_FROM_UNCALLED_PROC>.
ExitFromUncalledProc:
    lda #ERROR_EXIT_FROM_UNCALLED_PROC
    jmp Report

.if VERSION >= 100
;; What <StackOverflow> writes at the bottom of the screen.
OverflowMessage:
    .byte OverflowMessageEnd - * - 1
    .byte SCREEN_MOVE_CURSOR, 0, 23, ASCII_LF, "Stack overflow", SCREEN_CLEAR_LINE_END
    .byte ASCII_CR, ASCII_LF, "Type <RETURN> to continue", SCREEN_CLEAR_LINE_END

;; The end of <OverflowMessage>.
OverflowMessageEnd:

;; The address of <OverflowMessage>.
OverflowMessageAddress:
    .word OverflowMessage

;; Says that the stack has overflowed, waits for Return, and starts the system again.
StackOverflow:
.if VERSION >= 120
    jsr EnableReset
.endif
    lda OverflowMessageAddress+1
    pha
    lda OverflowMessageAddress
    pha
    jsr ShowMessage
    jmp Restart
.else
;; Reports <ERROR_STACK_OVERFLOW>, after it gives back the heap's directory and moves <HeapTop> down by
;; <OVERFLOW_ROOM>, to make room for the error's own call.
StackOverflow:
    jsr FreeDirectory
    lda HeapTop
    sec
    sbc #OVERFLOW_ROOM
    sta HeapTop
    bcs ReportOverflow
    dec HeapTop+1
ReportOverflow:
    lda #ERROR_STACK_OVERFLOW
    jmp Report

;; How many bytes of the heap <StackOverflow> takes.
OVERFLOW_ROOM = 100
.endif

;; Reports <ERROR_INTEGER_OVERFLOW>. Nothing in the interpreter jumps here.
IntegerOverflow:
    lda #ERROR_INTEGER_OVERFLOW
    jmp Report

;; Reports <ERROR_DIVIDE_BY_ZERO>.
DivideByZero:
    lda #ERROR_DIVIDE_BY_ZERO
    jmp Report

;; Reports <ERROR_INTERRUPTED>, for the break key and for <HLT at StandardProcedures::Halt>. From 1.1 it steps
;; <InstructionPointer> back over 2 bytes first: over the <CSP at Pcodes::CallStandardProcedure> that called HALT, which
;; has stepped past itself. After the break key it was not past anything.
Interrupted:
    lda #0
    sta BreakFlag
.if VERSION >= 110
    lda InstructionPointer
    sec
    sbc #2
    sta InstructionPointer
    bcs ReportInterrupted
    dec InstructionPointer+1
.endif
ReportInterrupted:
    lda #ERROR_INTERRUPTED
    jmp Report

;; Reports <ERROR_SYSTEM_IO>.
SystemIo:
    lda #ERROR_SYSTEM_IO
    jmp Report

;; Reports <ERROR_USER_IO>.
UserIo:
    lda #ERROR_USER_IO
    jmp Report

;; Reports <ERROR_UNIMPLEMENTED>: for the standard procedures SIN to SQT (before 1.0, COS to SQT), before 1.2 for <EFJ>
;; and <NFJ>, and for what the later System Utilities' interpreter leaves out.
Unimplemented:
    lda #ERROR_UNIMPLEMENTED
    jmp Report

;; Reports <ERROR_FLOATING_POINT>.
FloatingPoint:
    lda #ERROR_FLOATING_POINT
    jmp Report

;; Reports <ERROR_STRING_OVERFLOW>.
StringOverflow:
    lda #ERROR_STRING_OVERFLOW
.if VERSION >= 120
    jmp Report

;; What <StandardProcedures::LanguageError> writes at the bottom of the screen.
LanguageMessage:
    .byte LanguageMessageEnd - * - 1
    .byte SCREEN_MOVE_CURSOR, 0, 23, ASCII_LF, "Source language error", SCREEN_CLEAR_LINE_END
    .byte ASCII_CR, ASCII_LF, "Type <RETURN> to continue", SCREEN_CLEAR_LINE_END

;; The end of <LanguageMessage>.
LanguageMessageEnd:

;; The address of <LanguageMessage>.
LanguageMessageAddress:
    .word LanguageMessage

.endif

.if VERSION >= 120
.endscope

; StandardProcedures: LanguageError.
.scope StandardProcedures continued

;; Standard procedure 14: pops an error's number, steps <InstructionPointer> past the call, and reports the error when
;; it is $11 or more. For a lower one it writes "Source language error", waits for Return, and starts the system again.
;; It came with 1.2.
.proc LanguageError

    ;; The lowest number that is reported.
    FIRST_REPORTED = $11

    pla
    tax
    pla
    lda InstructionPointer
    clc
    adc #2
    sta InstructionPointer
    bcc CheckNumber
    inc InstructionPointer+1
    CheckNumber:
    txa
    cmp #FIRST_REPORTED
    bcs ReportNumber
    jsr ExecutionError::EnableReset
    lda ExecutionError::LanguageMessageAddress+1
    pha
    lda ExecutionError::LanguageMessageAddress
    pha
    jsr ShowMessage
    jmp Restart

    ReportNumber:
    jmp ExecutionError::Report
.endproc
.endscope
.else
    jmp Report
.endscope
.endif
