; retrocore: style=strict

;; The restarts, which a program calls with a byte, the interrupt that ends a line of the picture, and the errors.

;; Starts the computer when it is switched on.
;; See: <NewStatement>
;; Also: START (ZX81ROM)
.proc Start
    OUT [FastPort],A                    ; stops the ULA's NMIs
    .if VERSION != VERSION_TS1500
    LD BC,TOP_OF_MEMORY                 ; where to look for the end of RAM from
    JP NewStatement::TestRam
    .else
    LD HL,TOP_OF_MEMORY + 1             ; this machine always has 16K
    JP NewStatement::ClearRam
    .endif
.endproc

;; Reports an error, whose code follows the `RST $08`. It doesn't return.
;;
;; <ErrorPosition> becomes the place that BASIC is at, where the editor shows an S if the line has the error.
;; Also: ERROR_1 (ZX81ROM)
.proc Restart08
    LD HL,[TextPointer]
    LD [ErrorPosition],HL               ; the editor shows the S here
    JR ReportError
.endproc

;; Prints a character on the screen or the printer.
;; In: A = the character
;; See: <PrintCharacter>
;; Also: PRINT_A (ZX81ROM)
.proc Restart10
    AND A
    JP NZ,PrintCharacter
    JP PrintCharacter::Space
    .res 1,$FF                          ; not used
.endproc

;; Gets BASIC's current character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: GET_CHAR (ZX81ROM)
.proc Restart18
    LD HL,[TextPointer]
    LD A,[HL]
    ;; Also: TEST_SP (ZX81ROM)
    Test:
    AND A
    RET NZ                              ; it is no space
    NOP
    NOP
.endproc

;; Goes to BASIC's next character, going past the cursor and spaces.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: NEXT_CHAR (ZX81ROM)
.proc Restart20
    CALL AdvanceText
    JR Restart18::Test
    .res 3,$FF                          ; not used
.endproc

;; Runs the calculator's program that follows the `RST $28`, up to its <CalcOp::END>.
;; Also: FP_CALC (ZX81ROM)
.proc Restart28
    JP RunCalculator
.endproc

;; The calculator's operation that ends its program: goes on with the machine code after it.
;; Also: END_CALC (ZX81ROM)
.proc EndCalculation
    POP AF                              ; drops the return to <RunCalculator>
    EXX
    EX [SP],HL                          ; the address after the program is the return address
    EXX
    RET
.endproc

;; Makes room at the end of the workspace.
;; In: BC = the count of bytes
;; Out: DE = the first of them; HL = the last
;; Also: BC_SPACES (ZX81ROM)
.proc Restart30
    PUSH BC
    LD HL,[EditLine]
    PUSH HL
    JP MakeWorkspace
.endproc

;; The interrupt, at the end of each line of the picture's dots.
;;
;; The Z80 runs the copy of <DisplayFile> from $C000 as the ULA shows it, a <NEWLINE> being a `HALT`, and bit 6 of its
;; refresh address, once it is 0, interrupts. C counts the 8 lines of a character and B the lines of text.
;; In: B = the lines of text left; C = the lines of dots left in this one; HL = the line's text; A = the
;; refresh address that a line starts with; the return address = the text after the <NEWLINE>
;; Also: INTERRUPT (ZX81ROM)
.proc Interrupt
    DEC C
    JP NZ,SameText                      ; the same text again
    POP HL                              ; the return address is the next line of text
    DEC B
    RET Z                               ; the picture is done
    SET 3,C                             ; C = 8 again, as it is 0
    ;; Also: WAIT_INT (ZX81ROM)
    Show:
    LD R,A                              ; R counts up from A to the next interrupt
    EI
    JP [HL]
    ;; Also: SCAN_LINE (ZX81ROM)
    SameText:
    POP DE                              ; drops the next line's address, as HL still has this one's
    RET Z                               ; it isn't 0 here: this only takes the time that `RET Z` would
    JR Show
.endproc

;; Goes to the next character, going past the cursor only.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: CH_ADD_1 (ZX81ROM)
.proc AdvanceText
    LD HL,[TextPointer]
    ;; Also: CURSOR_SO (ZX81ROM)
    SkipCursor:
    INC HL
    ;; Makes HL the place that BASIC is at.
    ;; Also: TEMP_PTR (ZX81ROM)
    SetPointer:
    LD [TextPointer],HL
    LD A,[HL]
    CP CURSOR_CODE
    RET NZ
    JR SkipCursor
.endproc

;; Goes on with an error, with the address of its code on the stack.
;; Also: ERROR_2 (ZX81ROM)
.proc ReportError
    POP HL
    LD L,[HL]                           ; L = the code after the RST $08
.endproc

;; Reports an error, by going to what <ErrorStack> points to, with an empty calculator's stack.
;; In: L = the error's code
;; Also: ERROR_3 (ZX81ROM)
.proc ReportErrorInL
    LD [IY],L
    LD SP,[ErrorStack]
    CALL RestoreSpeed
    JP ClearCalculator
    .res 1,$FF                          ; not used
.endproc
