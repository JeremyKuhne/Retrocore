; retrocore: style=strict

;; Saving and loading programs in tokens.

;; Saves the program in tokens, for <HookSaveTokens>.
.proc SaveTokensHook
    CALL SkipBasic
    PUSH HL
    LD IX,Basic::ToNumbers
    CALL CallBasicIx
    LD A,PROGRAM_BYTE
    CALL WriteByte                      ; file 0 has the file
    LD DE,[ProgramStart]
    LD HL,[VariablesStart]
    AND A
    SBC HL,DE
    CALL WriteFile0
    LD [LoadFlags],A
    POP HL                              ; the text
    LD IX,Basic::CloseFile
    JP CallBasicIx
.endproc

;; Loads a program in tokens, for <HookLoadTokens>.
;; Errors: Out of memory
.proc LoadTokensHook
    LD IX,Basic::EndLoad
    LD IY,2 * $100
    CALL TakeBasicStack
    POP AF
    JP Z,BadFileModeError               ; the file must have been opened for reading
    LD IX,Basic::CloseAllFiles
    CALL CallBasicIx

    ; It must fit, with 199 bytes left.
    LD HL,$10000 - 199
    ADD HL,SP
    LD DE,[ProgramStart]
    SBC HL,DE
    JP C,OutOfMemoryError
    PUSH HL
    CALL GetFile0

    ; Read it from its second byte on: the first says that it is in tokens.
    PUSH BC
    XOR A
    LD DE,0
    LD HL,1
    LD C,DOS_SEEK
    CALL CallOrReport
    POP BC
    LD DE,[ProgramStart]
    POP HL
    PUSH HL
    LD C,DOS_READ
    CALL CallOrReport
    POP DE
    PUSH HL
    AND A
    SBC HL,DE
    POP HL
    JP NC,OutOfMemoryError              ; it would have filled all the memory
    LD DE,[ProgramStart]
    ADD HL,DE
    LD [VariablesStart],HL
    LD IX,Basic::LinkProgram
    CALL CallBasicIx

    ; That is all for `LOAD`, but for `RUN` a `CLEAR` empties the variables and the program goes on.
    LD A,[FileName]
    AND A
    RET NZ

    ; `RUN` with a name goes on with a `CLEAR`, which empties the variables, and the program.
    LD [LoadFlags],A
    LD HL,RunLine
    LD DE,StatementBlock
    LD BC,RUN_LINE_BYTES
    PUSH DE
    LDIR
    POP HL
    LD IX,Basic::NextStatement
    JP CallBasicIx
.endproc

;; `:CLEAR` in tokens.
RunLine:
    .byte ':', TOKEN_CLEAR, 0, 0, 0

;; The bytes of that.
RUN_LINE_BYTES = * - RunLine
