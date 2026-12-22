; retrocore: style=strict
;; The heap: <NEW at StandardProcedures::New>, MARK and RELEASE, which move <HeapTop>; and
;; <StandardProcedures::AllocateVariable>, which takes room on the program stack instead.

;; The standard procedures: the routine that runs each, as <CspTable> gives them for <Pcodes::CallStandardProcedure>.
;; Each is named for what it does; the names the documents give the standard procedure are its old names.
.scope StandardProcedures

;; Standard procedure 13: pops a size in words, then a pointer variable's address; takes the size off the program
;; stack, below <ProgramStackTop>, and points the variable at it. The room goes when the procedure returns.
.proc AllocateVariable

    ;; The size, in words and then in bytes.
    Size = Pointer

    ;; The pointer variable's address.
    Variable = Pointer2

    ; Pop the arguments.
    pla
    sta Size
    pla
    sta Size+1
    asl Size
    rol Size+1
    pla
    sta Variable
    pla
    sta Variable+1
    lda XBytes+DataBase+1
    sta XBytes+Variable+1

    ; Move ProgramStackTop down by the size. Overflow when it is below HeapTop.
    sec
    lda ProgramStackTop
    sbc Size
    sta ProgramStackTop
    lda ProgramStackTop+1
    sbc Size+1
    sta ProgramStackTop+1
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs SetVariable
    jmp ExecutionError::StackOverflow

    ; Point the variable at it.
    SetVariable:
    ldy #0
    lda ProgramStackTop
    sta (Variable),y
    iny
    lda ProgramStackTop+1
    sta (Variable),y
    jmp Fetch::Skip2
.endproc

;; <NEW at StandardProcedures::New>: pops a size in words, then a pointer variable's address; points the variable at
;; <HeapTop> and allocates the size there. Gives back the heap's directory first, and reports a stack overflow when
;; <HeapTop> passes <ProgramStackTop>.
;; Also: NEW (A3PTRM, UCSD20)
.proc New

    ;; The size, in words and then in bytes.
    Size = Pointer

    ;; The pointer variable's address.
    Variable = Pointer2

    ; Give back the directory, and pop the arguments.
    jsr FreeDirectory
    pla
    sta Size
    pla
    sta Size+1
    pla
    sta Variable
    pla
    sta Variable+1

    ; Point the variable at HeapTop.
    asl Size
    rol Size+1
    lda XBytes+DataBase+1
    sta XBytes+Pointer2+1
    ldy #0
    lda HeapTop
    sta (Variable),y
    iny
    lda HeapTop+1
    sta (Variable),y

    ; Move HeapTop up past the allocation.
    lda HeapTop
    clc
    adc Size
    sta HeapTop
    lda HeapTop+1
    adc Size+1
    sta HeapTop+1

    ; Overflow unless ProgramStackTop is still at or above HeapTop.
    sec
    lda ProgramStackTop
    sbc HeapTop
    lda ProgramStackTop+1
    sbc HeapTop+1
    bcs Done
    jmp ExecutionError::StackOverflow
    Done:
    jmp Fetch::Skip2
.endproc

;; MARK: pops a pointer variable's address, and stores <HeapTop> in it. Gives back the heap's directory first.
;; Also: MARK (UCSD20), MRK (A3PTRM)
.proc MarkHeap

    ;; The pointer variable's address.
    Variable = Pointer

    ; Give back the directory, and pop the address.
    jsr FreeDirectory
    pla
    sta Variable
    pla
    sta Variable+1
    lda XBytes+DataBase+1
    sta XBytes+Pointer+1

    ; Store HeapTop in it.
    ldy #0
    lda HeapTop
    sta (Variable),y
    iny
    lda HeapTop+1
    sta (Variable),y
    jmp Fetch::Skip2
.endproc

;; RELEASE: pops a pointer variable's address, and puts <HeapTop> back to what it holds, giving back everything
;; allocated since. Forgets the heap's directory.
;; Also: RELEASE (UCSD20), RLS (A3PTRM)
.proc ReleaseHeap

    ;; The pointer variable's address.
    Variable = Pointer

    ; Pop the address, and move HeapTop to the variable's value.
    pla
    sta Variable
    pla
    sta Variable+1
    lda XBytes+DataBase+1
    sta XBytes+Variable+1
    ldy #0
    lda (Variable),y
    sta HeapTop
    iny
    lda (Variable),y
    sta HeapTop+1

    ; Forget the directory.
    ldy #SyscomRecord::DIRECTORY
    lda #0
    sta (SyscomPointer),y
    iny
    lda #0
    sta (SyscomPointer),y
    jmp Fetch::Skip2
.endproc
.endscope

; Pcodes: ExitSystem.
.scope Pcodes continued

;; <XIT at Pcodes::ExitSystem>: leaves the system, by starting the interpreter again.
;; Also: XIT (A3PTRM, UCSD20)
.proc ExitSystem
    jmp Restart
.endproc
.endscope
