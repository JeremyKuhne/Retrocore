; retrocore: style=strict

;; The restarts, which a program calls with a byte, the interrupt, and the reading of a line's characters.

;; Starts the computer, when it is switched on or by a `RANDOMIZE USR 0`.
;; Also: START (SPECROM)
.proc Start
    DI
    XOR A                               ; A = 0 is for a start, and not for NEW
    LD DE,TOP_OF_MEMORY                 ; where to look for the end of RAM from
    JP StartOrNew
.endproc

;; Reports an error, whose code follows the `RST $08`. It doesn't return.
;;
;; <ErrorPosition> becomes the place that BASIC is at, where the editor shows a `?` if the line has the error.
;; Also: ERROR_1 (SPECROM)
.proc Restart08
    LD HL,[TextPointer]
    LD [ErrorPosition],HL               ; the editor shows a ? here
    JR ReportError
.endproc

;; Prints a character through the current channel.
;; In: A = the character
;; See: <PrintCharacter>
;; Also: PRINT_A_1 (SPECROM)
.proc Restart10
    JP PrintDigit::PrintInA
    .if MODEL = MODEL_PLUS3
    .byte $A7
    .res 4,$FF                          ; not used
    .else
    .res 5,$FF                          ; not used
    .endif
.endproc

;; Gets BASIC's current character, going past spaces and color codes.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: GET_CHAR (SPECROM)
.proc Restart18
    LD HL,[TextPointer]
    LD A,[HL]
    ;; Also: TEST_CHAR (SPECROM)
    Test:
    CALL SkipOver
    RET NC                              ; it is one that counts
.endproc

;; Goes to BASIC's next character, going past spaces and color codes.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: NEXT_CHAR (SPECROM)
.proc Restart20
    CALL AdvanceText
    JR Restart18::Test
    .res 3,$FF                          ; not used
.endproc

;; Runs the calculator's program that follows the `RST $28`, up to its <CalcOp::END>.
;; See: <Restart28>
;; Also: FP_CALC (SPECROM)
.proc Restart28
    JP RunCalculator
    .res 5,$FF                          ; not used
.endproc

;; Makes room at the end of the workspace.
;; In: BC = the count of bytes
;; Out: DE = the first of them; HL = the last
;; Also: BC_SPACES (SPECROM)
.proc Restart30
    PUSH BC
    LD HL,[WorkspaceStart]
    PUSH HL
    JP MakeWorkspace
.endproc

;; The interrupt, 50 times a second: counts the frames and reads the keyboard.
;; Keeps: AF, BC, DE, HL
;; Also: MASK_INT (SPECROM)
.proc Interrupt
    PUSH AF
    PUSH HL
    LD HL,[FrameCounter]
    INC HL
    LD [FrameCounter],HL
    LD A,H
    OR L
    JR NZ,ReadKeys                      ; the count has three bytes
    INC [IY+FrameCounter+2-ErrorNumber]
    ;; Also: KEY_INT (SPECROM)
    ReadKeys:
    PUSH BC
    PUSH DE
    .if MODEL = MODEL_48K
    CALL ReadKeyboard
    .else
    CALL InterruptWork                  ; reads the keyboard, and what else the model has to do
    .endif
    POP DE
    POP BC
    POP HL
    POP AF
    EI
    RET
.endproc

;; Goes on with an error, with the address of its code on the stack.
;; Also: ERROR_2 (SPECROM)
.proc ReportError
    POP HL
    LD L,[HL]                           ; L = the code after the RST $08
.endproc

;; Reports an error, by going to what <ErrorStack> points to, with an empty calculator's stack.
;; In: L = the error's code
;; Also: ERROR_3 (SPECROM)
.proc ReportErrorInL
    LD [IY],L
    LD SP,[ErrorStack]
    JP ClearCalculator
    .res 7,$FF                          ; not used
.endproc

;; The interrupt that nothing in a Spectrum makes.
;;
;; It is meant to go to the routine that <NmiRoutine> has the address of. The +3's ROM does, if that isn't 0. In the
;; others the test is the wrong way around: they go there only if it is 0, which starts the computer again.
;; Also: RESET (SPECROM)
.proc NonMaskableInterrupt
    PUSH AF
    PUSH HL
    LD HL,[NmiRoutine]
    LD A,H
    OR L
    .if MODEL = MODEL_PLUS3
    JR Z,Done
    .else
    JR NZ,Done                          ; this should be JR Z
    .endif
    JP [HL]
    ;; Also: NO_RESET (SPECROM)
    Done:
    POP HL
    POP AF
    RETN
.endproc

;; Goes to BASIC's next character, whatever it is.
;; Out: A = the character; HL = <TextPointer>, its address
;; Also: CH_ADD_1 (SPECROM)
.proc AdvanceText
    LD HL,[TextPointer]
    ;; Goes on from the character at HL.
    ;; Also: TEMP_PTR1 (SPECROM)
    FromHl:
    INC HL
    ;; Goes to the character at HL.
    ;; Also: TEMP_PTR2 (SPECROM)
    ToHl:
    LD [TextPointer],HL
    LD A,[HL]
    RET
.endproc

;; Goes past a character that BASIC takes no notice of: a space, or a color code with what follows it.
;;
;; The codes from <Control::INK> to <Control::OVER> have one byte after them, and <Control::AT> and <Control::TAB> two.
;;
;; In: A = the character; HL = its address
;; Out: carry = set to get the next character too, with <TextPointer> and HL at the last byte that was passed
;; Also: SKIP_OVER (SPECROM)
.proc SkipOver
    CP ' '+1
    RET NC
    CP Control::ENTER
    RET Z
    CP Control::INK
    RET C                               ; one below them is skipped alone
    CP Control::TAB+1
    CCF
    RET C                               ; and so is one above
    INC HL
    CP Control::AT
    JR C,Skip
    INC HL
    ;; Also: SKIPS (SPECROM)
    Skip:
    SCF
    LD [TextPointer],HL
    RET
.endproc
