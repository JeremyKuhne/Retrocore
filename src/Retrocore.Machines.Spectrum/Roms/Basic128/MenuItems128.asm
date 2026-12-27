; retrocore: style=strict

;; What the 128's menu runs in BASIC, and the statement SPECTRUM.

;; The menu's Tape Loader: runs `LOAD ""`.
.proc RunTapeLoader
    LD HL,EditorMode
    LD [HL],TAPE_LOADER_MODE
    CALL UseBasicStack
    CallBasic Basic48::ClearAfterProgram
    LD HL,[EditLine]
    LD BC,LlistStatement - LoadCommand
    CallBasic Basic48::MakeRoom
    LD HL,LoadCommand
    LD DE,[EditLine]
    LD BC,LlistStatement - LoadCommand
    LDIR
    CALL RunEditedLine                  ; it comes back only for an error in the syntax
    ;; The menu's Print: runs LLIST.
    RunListOnPrinter:
    CALL UseBasicStack
    CallBasic Basic48::ClearAfterProgram
    LD HL,[EditLine]
    LD BC,1
    CallBasic Basic48::MakeRoom
    LD HL,[EditLine]
    LD [HL],Token::LLIST
    CALL RunEditedLine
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
    JP SwapRom
.endproc

;; The menu's 48 BASIC: starts the other ROM as a 48K Spectrum does.
.proc Start48
    LD HL,0
    PUSH HL
    LD A,PAGING_OFF
    LD [BankSwitch],A
    JP SwapRom
.endproc

;; Gives channel P the routines of channel S, which are those of the ZX Printer there too, and ends 128 BASIC.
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

;; The line that the menu's Tape Loader runs.
LoadCommand:
    .byte Token::LOAD, '"', '"'
