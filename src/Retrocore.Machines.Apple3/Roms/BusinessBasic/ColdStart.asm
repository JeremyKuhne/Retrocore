; retrocore: style=strict
; BASIC's cold start, where SOS starts the interpreter.

; ---------------------------------------------------------------------------------------------------------------------
; The cold start
; ---------------------------------------------------------------------------------------------------------------------

;; BASIC's cold start, where SOS starts the interpreter: sets up memory, zero page and the console, then runs the
;; program `HELLO` or, when there is none, waits at the prompt (the run-time build reports the error instead).
;;
;; In order, it:
;; - records the bank BASIC runs in, from <ColdStart::BankRegister>, in <BasicBank> and in the console events'
;;   <Console::AnyKeyBank> and <Console::AttentionBank>;
;; - reserves bank 0's $2000-$21FF with REQUEST_SEG (<Segments::ReserveList>), as BASIC's bank-pair pointers can't reach
;;   it;
;; - pushes a zero, the byte at the bottom of the stack that stops <FindForFrame>;
;; - clears zero page from $01 up, and the X-bytes of its pointers at <X_BYTE_OFFSET>;
;; - asks SOS for the program's memory with <Segments::FindForBasic>, which sets <SegmentStart> to its start and
;;   <MemoryTop> to its end;
;; - copies <CharacterReaderTemplate> and the seed to <GetNextCharacter> and <RandomValue>, with their X-bytes zero;
;; - clears <TerminalPosition>, <TraceMode> (trace off) and <ExecFile> (no `EXEC` file);
;; - sets <StringsBottom>, the bottom of the strings, to <MemoryTop>, and <ProgramStart>, the program's start, to
;;   <SegmentStart>;
;; - seeds two bytes of <RandomValue> from timers;
;; - calls <ResetInterpreter>, <Console::Initialize> (which opens the console and prints the sign-on) and
;;   <EraseProgram> (which leaves an empty program, no variables and the stack pointer at <STACK_END>);
;; - in 1.0 and 1.1, has the `RESET` key call `Console::ResetKeyPressed`;
;; - points the <ModuleCallJump> jump at <Modules::CallBasic>, for invokable modules;
;; - runs `HELLO` as the direct command `RUN HELLO`, through <Statements::Run>, when
;; <GET_FILE_INFO at SOS_GET_FILE_INFO> finds it, and
;;   otherwise goes to <CommandLoop> without a message (the run-time build reports the SOS error).
;;
;; 1.3 first takes a program name the program selector left in zero page and runs that program instead.
;;
;; 1.0 leaves zero page as SOS gives it, pushes the zero after <ResetInterpreter>, above where its stack starts, and
;; leaves the seed and the copying of the character reader to that.
;; See: <ResetInterpreter>, <Console::Initialize>, <EraseProgram>, <SosCalls::HelloInformation>
;; Also: INIT (BB13)
.proc ColdStart

    ;; The Apple III's bank register, which says the bank $2000-$9FFF shows.
    BankRegister = $FFEF

    ;; The high byte of a timer of the 6522 at $FFD0.
    FirstTimerHigh = $FFD9

    ;; The high byte of a timer of the 6522 at $FFE0.
    SecondTimerHigh = $FFE9

    .if VERSION = 100
    cli
    stx StatementStack
    .endif
    lda BankRegister
    sta a:Console::AnyKeyBank
    sta BasicBank
    sta a:Console::AttentionBank
    brk                                     ; REQUEST_SEG bank 0's $2000-$21FF
    .byte SOS_REQUEST_SEGMENT
    .word Segments::ReserveList
    .if VERSION = 100
    jsr Segments::FindForBasic              ; The program's memory
    .else
    pha                                     ; The zero that stops FindForFrame
    .if VERSION >= 130

    ;; Where 1.3's program selector leaves <SELECTOR_SIGNATURE> twice, to say it started BASIC.
    SelectorMark = 0

    ;; Where 1.3's program selector leaves the address of the program's pathname, an extended pointer.
    SelectorPathname = 2

    ; 1.3: when the program selector started BASIC, it left $EE in locations 0 and 1 and a pointer to the program's
    ; pathname in 2 and 3. Copy the pathname to ProgramPath and set StartedBySelector.
    lda #SELECTOR_SIGNATURE
    cmp SelectorMark
    bne ClearZeroPage
    cmp SelectorMark+1
    bne ClearZeroPage
    ldy #0
    lda (SelectorPathname),Y                ; The pathname's length
    tay

    ;; Copies the pathname, with its length, last byte first.
    CopyPathname:
    lda (SelectorPathname),Y
    sta ProgramPath,Y
    dey
    bpl CopyPathname
    sty StartedBySelector                   ; $FF: the selector started BASIC
    .endif

    ;; Clears zero page and its X-bytes, then carries on with the start.
    ;; Also: NOTSEL (BB13)
    ClearZeroPage:
    ldx #0
    txa
    inx

    ;; Clears a zero-page byte and its X-byte.
    ClearNext:
    sta 0,X                                 ; $01-$FF
    sta X_BYTE_OFFSET-1,X                   ; and their X-bytes
    inx
    bne ClearNext
    jsr Segments::FindForBasic              ; The program's memory
    ldx #.sizeof(CharacterReaderTemplate)

    ;; Copies <CharacterReaderTemplate> and the seed to <GetNextCharacter> and <RandomValue>, last byte first, clearing
    ;; their X-bytes.
    ;; Also: MOVCHG (BB13)
    CopyCharacterReader:
    lda CharacterReaderTemplate-1,X
    sta GetNextCharacter-1,X
    lda #0
    sta X_BYTE_OFFSET+GetNextCharacter-1,X
    dex
    bne CopyCharacterReader
    stx TerminalPosition
    stx TraceMode                           ; Trace off
    stx ExecFile                            ; No EXEC file
    ldy MemoryTop
    lda MemoryTop+1                         ; The strings start at the top of memory
    ldx MemoryTopXByte
    sty StringsBottom
    sta StringsBottom+1
    stx StringsBottomXByte
    ldx SegmentStart
    ldy SegmentStart+1                      ; The program starts at the bottom
    lda SegmentStartXByte
    stx ProgramStart
    sty ProgramStart+1
    sta ProgramStartXByte
    lda FirstTimerHigh
    and #$7F
    sta RandomValue+4
    lda SecondTimerHigh
    sta RandomValue+5
    .endif
    jsr ResetInterpreter
    .if VERSION = 100
    lda #0
    pha                                     ; Meant to stop FindForFrame, but 1.0's stack starts below it
    .endif
    jsr Console::Initialize
    jsr EraseProgram
    .if VERSION >= 130
    jsr ProgramPrefix::SaveSos              ; 1.3: keep SOS's prefix in SosPrefix
    .endif
    .if VERSION < 120

    ;; The address SOS calls for the RESET key's interrupt (NMI): the operand of a JMP in SOS's global page.
    ResetKeyHandler = $1911

    lda #<(Console::ResetKeyPressed)        ; 1.0 and 1.1: the RESET key stops the program
    ldy #>(Console::ResetKeyPressed)
    sta ResetKeyHandler
    sty ResetKeyHandler+1
    .endif
    lda #<(Modules::CallBasic)
    sta ModuleCallJump+1
    lda #>(Modules::CallBasic)
    sta ModuleCallJump+2
    .if VERSION >= 130
    ; 1.3: with the selector, run the program it named, or, with no name, carry on as without it. The run-time
    ; version reports FILE NOT FOUND for no name.
    lda StartedBySelector
    beq RunHello
    lda ProgramPath
    beq NoProgramName
    lda #<(ProgramPath)                     ; GET_FILE_INFO on ProgramPath
    sta a:SosCalls::HelloInformation+SosCalls::FileInfoList::PATHNAME
    lda #>(ProgramPath)
    sta a:SosCalls::HelloInformation+SosCalls::FileInfoList::PATHNAME+1
    brk
    .byte SOS_GET_FILE_INFO
    .word SosCalls::HelloInformation
    beq RunSelected

    ;; Reports the SOS error in A as a direct command's, for 1.3's selector.
    ;; Also: nopgm1 (BB13)
    ReportDirect:
    ldx #DIRECT_LINE
    stx CurrentLine+1
    jmp ReportSosError

    ;; Runs the program the selector named, as <ColdStart::RunHello> runs `HELLO`.
    ;; Also: SELLO (BB13)
    RunSelected:
    sta LineNumber                          ; RUN the program, as RunHello runs HELLO
    sta LineNumber+1
    sta TextPointerXByte
    dec CurrentLine+1
    lda #<(ProgramPath+1)
    sta TextPointer
    lda #>(ProgramPath+1)
    sta TextPointer+1
    jsr GetCurrentCharacter
    jmp Statements::Run
    .if RUNTIME

    ;; The selector named no program: the run-time version reports `FILE NOT FOUND`.
    ;; Also: nopgm (BB13)
    NoProgramName:
    lda #SOS_ERROR_FILE_NOT_FOUND
    bne ReportDirect
    .else

    ;; The selector named no program: carries on as without the selector.
    ;; Also: nopgm (BB13)
    NoProgramName:
    .endif
    .endif

    ;; Runs `HELLO` if it is there; otherwise goes to the prompt, or, in the run-time version, reports the error.
    ;;
    ;; The run is the direct command `RUN HELLO`: <TextPointer> points at <SosCalls::HelloName>, and <CurrentLine> is
    ;; direct ($FF in its high byte, one less than the zero <EraseProgram> left).
    ;; Also: BOOTRUN (BB13)
    RunHello:
    .if VERSION >= 130
    jsr ProgramPrefix::CopySosToProgram     ; 1.3: the program's prefix is SOS's
    .endif
    brk                                     ; GET_FILE_INFO on HELLO
    .byte SOS_GET_FILE_INFO
    .word SosCalls::HelloInformation
    beq Found
    .if RUNTIME
    ldx #DIRECT_LINE
    stx CurrentLine+1
    jmp ReportSosError
    .else
    .if VERSION >= 123
    ldx CurrentLine+1                       ; Does nothing
    stx CurrentLine+1
    .endif
    jmp CommandLoop
    .endif

    ;; Runs `HELLO`, found: line 0 of the direct command at <SosCalls::HelloName>.
    Found:
    sta LineNumber                          ; A = 0: line 0
    sta LineNumber+1
    sta TextPointerXByte
    dec CurrentLine+1
    lda #<(SosCalls::HelloName)
    sta TextPointer
    lda #>(SosCalls::HelloName)
    sta TextPointer+1
    jsr GetCurrentCharacter                 ; Reads the H
    jmp Statements::Run
.endproc
.if VERSION < 120

.scope Console continued

;; 1.0's and 1.1's handler for the RESET key's interrupt, which SOS calls with its own zero page in place: reports a
;; `CONTROL-C` and a key, both waiting, as BASIC's own zero page keeps them.
;;
;; The program stops before its next statement. <HandleBreak> takes the key's bit, still set, as the sign to stop even
;; with `ON ERR` on, which a `CONTROL-C` alone doesn't; the `ON KBD` line isn't run.
;; See: <PendingEvents>, <ColdStart::ResetKeyHandler>
.proc ResetKeyPressed

    ;; BASIC's zero page as memory: SOS gives an interpreter page $1A.
    BasicZeroPage = $1A00

    lda #Console::KEY_SEEN | Console::CONTROL_C_SEEN
    sta BasicZeroPage+PendingEvents
    rts
.endproc

.endscope
.endif
