; retrocore: style=strict

;; What the +2A's and +3's menu runs in BASIC, and the statement SPECTRUM.

;; The menu's Loader: starts the disk's program, or loads the tape's.
;;
;; On a +3 it tries the disk's first sector, then `LOAD "disk"`, and then `LOAD ""` from the tape. On a +2A it does only
;; the last one.
;; Errors: those of the statement and the program
.proc RunTapeLoader
    CALL UseEditorStack
    LD HL,EditorMode
    LD [HL],TAPE_LOADER_MODE
    LD HL,MachineFlags
    BIT HAS_DISK,[HL]
    JP Z,OnlyTape

    ; +3DOS is to ask nothing meanwhile.
    XOR A
    CALL UseDosStack
    CallDos Dos::SetMessage
    CALL LeaveDosStack
    PUSH HL                             ; the routine that asked before
    CALL UseDosStack                    ; it comes back only if the disk can't start
    CallDos Dos::StartDisk
    CALL LeaveDosStack
    CALL UseBasicStack
    CallBasic Basic48::ClearAfterProgram
    LD HL,[EditLine]
    LD BC,LlistStatement-DiskCommand
    CallBasic Basic48::MakeRoom
    LD HL,DiskCommand
    LD DE,[EditLine]
    LD BC,LlistStatement-DiskCommand
    LDIR
    LD HL,[EditLine]
    LD [TextPointer],HL
    CALL ClearUsedScreen
    BIT KEEP_LOWER,[IY+ScreenFlags-ErrorNumber]
    JR NZ,LowerCleared
    CallBasic Basic48::ClearLowerScreen
    LowerCleared:
    RES KEEP_LOWER,[IY+ScreenFlags-ErrorNumber]
    CALL UseEditorStack
    LD HL,EditorFlags
    BIT EDIT_LOWER,[HL]
    JR NZ,BannerCleared
    INC HL
    LD A,[HL]
    CP BASIC_MODE
    JR NZ,BannerCleared
    CallEditor EditorRom::ClearBanner
    BannerCleared:
    CALL UseBasicStack
    LD HL,ScreenFlags
    RES MODE_CHANGED,[HL]
    LD A,25
    SUB [IY+PrintColumn+1-ErrorNumber]
    LD [ScrollCount],A
    SET RUNNING,[IY+Flags-ErrorNumber]
    LD [IY+NewStatement-ErrorNumber],1
    LD HL,GOSUB_END<<8
    PUSH HL
    LD HL,HandleError
    PUSH HL
    LD [ErrorStack],SP
    LD HL,DiskDone
    LD [ErrorRoutine],HL
    JP RunLine

    ; The end of `LOAD "disk"`, or of its program.
    DiskDone:
    CALL UseEditorStack
    POP HL                              ; the routine that asks
    LD A,$FF
    CALL UseDosStack
    CallDos Dos::SetMessage
    AskingAgain:
    CALL LeaveDosStack
    CALL UseBasicStack
    LD A,[ErrorNumber]
    BIT NO_ERROR,A
    JP NZ,Report                        ; it has ended well
    LD HL,[LineNumber]
    LD DE,EDITED_LINE_NUMBER
    XOR A
    SBC HL,DE
    LD A,H
    OR L
    JP NZ,Report                        ; a line of the program made the error

    ; There was nothing to load on the disk.
    LD A,'T'
    LD [LoadDrive],A
    LD HL,ScreenFlags
    SET LOWER_SCREEN,[HL]
    LD HL,InsertTapeText
    CALL PrintUntilTextEnd
    LD HL,ScreenFlags
    RES LOWER_SCREEN,[HL]
    SET KEEP_LOWER,[HL]
    JR LoadFromTape
    OnlyTape:
    CALL UseBasicStack
    LoadFromTape:
    CallBasic Basic48::ClearAfterProgram
    LD HL,[EditLine]
    LD BC,InsertTapeText-TapeCommand
    CallBasic Basic48::MakeRoom
    LD HL,TapeCommand
    LD DE,[EditLine]
    LD BC,InsertTapeText-TapeCommand
    LDIR
    LD HL,[EditLine]
    LD [TextPointer],HL
    CALL ClearUsedScreen
    BIT KEEP_LOWER,[IY+ScreenFlags-ErrorNumber]
    JR NZ,LowerClearedAgain
    CallBasic Basic48::ClearLowerScreen
    LowerClearedAgain:
    RES KEEP_LOWER,[IY+ScreenFlags-ErrorNumber]
    CALL UseEditorStack
    LD HL,EditorFlags
    BIT EDIT_LOWER,[HL]
    JR NZ,BannerClearedAgain
    INC HL
    LD A,[HL]
    CP BASIC_MODE
    JR NZ,BannerClearedAgain
    CallEditor EditorRom::ClearBanner
    BannerClearedAgain:
    CALL UseBasicStack
    LD HL,ScreenFlags
    RES MODE_CHANGED,[HL]
    LD A,25
    SUB [IY+PrintColumn+1-ErrorNumber]
    LD [ScrollCount],A
    SET RUNNING,[IY+Flags-ErrorNumber]
    LD [IY+NewStatement-ErrorNumber],1
    LD HL,GOSUB_END<<8
    PUSH HL
    LD HL,HandleError
    PUSH HL
    LD [ErrorStack],SP
    LD HL,TapeDone
    LD [ErrorRoutine],HL
    JP RunLine
    TapeDone:
    LD A,[ErrorNumber]
    BIT NO_ERROR,A
    JP NZ,Report
    LD HL,MachineFlags
    BIT HAS_DISK,[HL]
    JP Z,Report
    LD A,'A'                            ; the next one can be from the disk again
    LD [LoadDrive],A
    JP Report
.endproc

;; The menu's Print: runs LLIST.
.proc RunListOnPrinter
    CallBasic Basic48::ClearAfterProgram
    LD HL,[EditLine]
    LD BC,1
    CallBasic Basic48::MakeRoom
    LD HL,[EditLine]
    LD [HL],Token::LLIST
    CALL RunEditedLine                  ; it comes back only for an error in the syntax
.endproc

;; The statement SPECTRUM: goes to 48 BASIC, with the program, and stays there.
.proc SpectrumStatement
    CALL Prepare48
    LD SP,[ErrorStack]
    POP HL                              ; <HandleError>
    LD HL,BASIC_REPORT                  ; where an error goes there
    PUSH HL
    LD HL,$0013                         ; the address after an error's restart: the byte there is $FF, <ErrorCode::OK>
    PUSH HL
    LD HL,$0008                         ; the error's restart
    PUSH HL
    LD A,PAGING_OFF
    LD [BankSwitch],A
    PUSH AF
    PUSH BC
    DI                                  ; as <SwapSyntaxRom> wants it
    RES IN_128_BASIC,[IY+Flags-ErrorNumber]
    JP SwapSyntaxRom
.endproc

;; The menu's 48 BASIC: starts ROM 3 as a 48K Spectrum does.
.proc Start48Basic
    LD HL,BASIC_48_START                ; where <SwapSyntaxRom> returns to
    PUSH HL
    LD DE,BASIC_48_START
    LD HL,Start48BasicCode
    LD BC,Prepare48-Start48BasicCode
    LDIR
    LD A,[PlusSwitch]
    RES MOTOR_ON_BIT,A                  ; the disk drives' motor stops
    LD BC,PlusPort
    DI
    LD [PlusSwitch],A
    OUT [C],A
    EI
    LD A,PAGING_OFF|ROM_LOW
    DI                                  ; as <SwapSyntaxRom> wants it
    RES IN_128_BASIC,[IY+Flags-ErrorNumber]
    LD [BankSwitch],A
    PUSH AF
    PUSH BC
    JP SwapSyntaxRom
.endproc

;; Turns the paging off, and starts ROM 3, whose number's high bit is set already. It runs at <BASIC_48_START>.
.proc Start48BasicCode
    LD A,PAGING_OFF|ROM_LOW
    LD BC,BankPort
    DI
    OUT [C],A
    EI
    JP $0000
.endproc

;; Three letters that nothing uses. <Start48Basic> copies them too.
Initials:
    .byte "CJL"

;; Gives channel P the routines of channel S, which are those of the ZX Printer there too, and ends +3 BASIC.
.proc Prepare48
    LD HL,[ChannelsStart]
    LD DE,5
    ADD HL,DE
    LD DE,10
    EX DE,HL
    ADD HL,DE
    EX DE,HL
    LD BC,4
    LDIR
    RES CAPS_LOCK,[IY+MoreFlags-ErrorNumber]
    RES IN_128_BASIC,[IY+Flags-ErrorNumber]
    RET
.endproc

;; What <RunTapeLoader> runs for the tape.
TapeCommand:
    .byte Token::LOAD, '"', '"'

;; What <RunTapeLoader> shows as it goes on with the tape.
InsertTapeText:
    .byte Control::AT,0,0,Control::INK,0,Control::PAPER,7,Control::BRIGHT,0,"Insert tape and press PLAY"
    .byte Control::ENTER
    .byte "To cancel - press BREAK twice",TEXT_END

;; Prints a text up to <TEXT_END>.
;; In: HL = the text
;; Out: HL = the end
.proc PrintUntilTextEnd
    LD A,[HL]
    CP TEXT_END
    RET Z
    CallBasic Basic48::Restart10
    INC HL
    JR PrintUntilTextEnd
.endproc

;; What <RunTapeLoader> runs for the disk.
DiskCommand:
    .byte Token::LOAD, '"', "disk", '"'
