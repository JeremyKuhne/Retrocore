; retrocore: style=strict

;; MSX-DOS's console: the line editor and the functions for single characters ($50E0-$5495).

;; Function $0A: lets the user type a line.
;;
;; The last line in the buffer, if a return ends it, is a template: keys copy its characters to the new line or skip
;; them. <EditKeys> has the keys. The new line is built in <ConsoleWork> and copied to the buffer at the end.
;;
;; In the editor HL = the template's next character and D its number, E = the template's length, IX = the next place in
;; the new line and B its number, and C = the most characters. The buffer's address is on the stack.
;;
;; A line of 127 characters, a line feed and a backspace show <HiddenMessage>, the authors' names. The new line is in
;; the buffer, with a return after it if it isn't full.
;; In: DE = the buffer: the most characters a line can have, the number of characters it has, and the characters
.proc ReadConsoleLine
    PUSH DE
    LD A,[ConsoleColumn]
    LD [LineColumn],A
    XOR A
    LD [ConsoleInsertMode],A
    LD H,D
    LD L,E
    LD B,A
    LD C,[HL]
    INC HL
    LD D,A
    LD E,[HL]
    INC HL
    LD IX,ConsoleWork
    LD A,E

    .if DRIVER = DRIVER_FSCF351
    ; Without a return at its end it is no template.
    .else
    ; Without a return at its end it is no template, unless it is full.
    .endif
    CheckTemplate:
    CP C
    .if DRIVER = DRIVER_FSCF351
    JR NC,DropTemplate
    .else
    JR NC,UseTemplate
    .endif
    PUSH HL
    ADD HL,DE
    LD A,[HL]
    POP HL
    CP $0D
    UseTemplate:
    JR Z,NextKey
    DropTemplate:
    LD E,D
    NextKey:
    CALL HookReadLine
    CALL ReadQuietly
    FindKey:
    PUSH HL
    PUSH BC
    LD HL,EditKeys
    LD BC,EDIT_KEYS
    CPIR

    ; The table of routines runs the other way around, so what is left of the count is their distance.
    ADD HL,BC
    ADD HL,BC
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD H,[HL]
    LD L,C
    POP BC
    EX [SP],HL
    RET

    ; A graphic character is two bytes: <CHAR_GRAPHIC_HEADER> and the one that is typed now.
    GraphicKey:
    CALL ReadQuietly
    CP '@'
    JR C,FindKey
    CP '`'
    JR NC,FindKey
    PUSH AF
    LD A,B
    INC A
    CP C
    JR NC,LineFull
    LD A,1
    LD [IX],A
    INC IX
    INC B                               ; a header
    CALL ShowTyped
    POP AF

    ; Add the character, if there is room, and pass over one of the template unless characters are inserted.
    PutKey:
    PUSH AF
    LD A,B
    CP C
    JR NC,LineFull
    POP AF
    LD [IX],A
    INC IX
    INC B
    CALL ShowTyped
    LD A,[ConsoleInsertMode]
    OR A
    JR NZ,NextKey
    INC D
    LD A,E
    CP D
    JR C,NextKey

    ; One of two bytes there counts as one character.
    LD A,[HL]
    DEC A
    INC HL
    JR NZ,NextKey
    INC D
    INC HL
    JR NextKey
    LineFull:
    POP AF
    LD A,CHAR_BELL
    CALL ShowFunction::ConsoleOut
    JR NextKey

    ; Erase the line and start again.
    StartAgain:
    POP DE
    LD A,[LineColumn]
    LD B,A
    LD A,[ConsoleColumn]
    SUB B
    JR Z,Restart
    LD B,A
    EraseNext:
    CALL EraseCharacter
    DJNZ EraseNext
    Restart:
    JP ReadConsoleLine
    NewScreenLine:
    LD A,B
    LD [ForgottenLength],A
    CALL NextLine
    GoToNextKey:
    JR NextKey
.endproc

;; Goes to the start of the console's next line.
.proc NextLine
    LD A,CHAR_RETURN
    CALL ShowFunction::ConsoleOut
    LD A,CHAR_LINE_FEED
    JP ShowFunction::ConsoleOut
.endproc

;; Ends the line for a return.
.proc EndLine
    POP DE
    ;; Shows the character in A, and copies the new line to the buffer at DE.
    PutLine:
    CALL ShowFunction::ConsoleOut
    PUSH DE
    INC DE
    LD A,B
    LD [DE],A
    CP C
    PUSH AF
    INC DE
    LD C,B
    XOR A
    LD B,A
    OR C
    JR Z,PutReturn
    LD HL,ConsoleWork
    LDIR
    PutReturn:
    POP AF
    JR Z,Done
    LD A,CHAR_RETURN
    LD [DE],A
    Done:
    POP DE
    RET
.endproc

;; Takes back the line's last character, and the template's too unless characters are inserted.
.proc Backspace
    LD A,[ForgottenLength]
    AND B
    CP 127
    JP Z,ShowAuthors

    ; Is there one?
    INC B
    DEC B
    JR Z,BackInTemplate
    DEC B
    DEC IX
    CALL EraseCharacter
    INC B
    DEC B
    JR Z,CheckControl
    DEC B
    DEC IX
    LD A,[IX]
    DEC A
    JR Z,BackInTemplate
    INC B                               ; not a graphic character's header
    INC IX

    ; A control character took two places on the screen, and a tab several.
    CheckControl:
    LD A,[IX]
    CP ' '
    JR NC,BackInTemplate
    CP CHAR_TAB
    JR Z,EraseTab
    CALL EraseCharacter
    BackInTemplate:
    LD A,[ConsoleInsertMode]
    OR A
    JR NZ,ReadConsoleLine::GoToNextKey
    INC D
    DEC D
    JR Z,ReadConsoleLine::GoToNextKey
    DEC D
    LD A,D
    CP E
    JR NC,ReadConsoleLine::GoToNextKey
    DEC HL
    LD A,D
    CP 1
    JR C,ReadConsoleLine::GoToNextKey
    DEC HL
    LD A,[HL]
    DEC A
    INC HL
    JR NZ,ReadConsoleLine::GoToNextKey
    DEC D
    DEC HL
    JR ReadConsoleLine::GoToNextKey

    ; Find the column where the tab started from all characters before it.
    EraseTab:
    PUSH HL
    PUSH BC
    LD A,[LineColumn]
    LD C,A
    INC B
    DEC B
    JR Z,EraseColumns
    LD HL,ConsoleWork
    AddCharacter:
    LD A,[HL]
    INC HL
    CP CHAR_GRAPHIC_HEADER
    JR Z,CountCharacter
    INC C
    CP ' '
    JR NC,CountCharacter
    CP CHAR_TAB
    JR Z,AddTab
    INC C                               ; it shows as two
    CountCharacter:
    DJNZ AddCharacter
    EraseColumns:
    LD A,[ConsoleColumn]
    SUB C
    JR Z,Erased
    LD B,A
    EraseNext:
    CALL EraseCharacter
    DJNZ EraseNext
    Erased:
    POP BC
    POP HL
    JR BackInTemplate
    AddTab:
    LD A,C
    ADD A,7
    AND $F8
    LD C,A
    JR CountCharacter
.endproc

;; Changes between inserting characters and typing over the template's.
.proc ToggleInsert
    LD A,[ConsoleInsertMode]
    XOR 1
    JR PutMode
    ;; Nothing uses this and the next one.
    InsertOff:
    XOR A
    JR PutMode
    InsertOn:
    LD A,1
    PutMode:
    LD [ConsoleInsertMode],A
    JP ReadConsoleLine::NextKey
.endproc

;; Shows <HiddenMessage>, and starts the line again with what was typed as the template.
.proc ShowAuthors
    XOR A
    LD [ForgottenLength],A
    PUSH BC
    LD B,HIDDEN_MESSAGE_BYTES * 2 / 3
    LD DE,HiddenMessage
    LD HL,0
    NextPair:
    PUSH HL
    CALL ReadHiddenLetters
    ADD A,' '
    CALL ShowFunction::ConsoleOut
    LD A,H
    ADD A,' '
    CALL ShowFunction::ConsoleOut
    POP HL
    INC HL
    DJNZ NextPair
    POP BC
    ;; Ends the line and lets the user type it again, with what was typed as the template.
    KeepAsTemplate:
    LD A,'@'
    POP DE
    CALL EndLine::PutLine
    CALL NextLine

    ; Go to the column where the line started.
    LD A,[LineColumn]
    OR A
    JP Z,ReadConsoleLine
    LD B,A
    LD A,' '
    NextSpace:
    CALL ShowFunction::ConsoleOut
    DJNZ NextSpace
    JP ReadConsoleLine
.endproc

;; Copies the template's rest.
.proc CopyRest
    LD A,$FF
    JR CopyCharacter::CopyNext
.endproc

;; Passes over the template up to the character of the next key.
.proc SkipToKey
    CALL FindTyped
    JP C,ReadConsoleLine::NextKey
    PUSH BC
    LD C,A
    LD B,0
    ADD HL,BC
    POP BC
    ADD A,D
    LD D,A
    JP ReadConsoleLine::NextKey
.endproc

;; Copies the template up to the character of the next key.
.proc CopyToKey
    CALL FindTyped
    JP C,ReadConsoleLine::NextKey
    JR CopyCharacter::CopyNext
.endproc

;; Passes over a character of the template.
.proc SkipCharacter
    LD A,D
    CP E
    JP NC,ReadConsoleLine::NextKey
    INC D
    LD A,[HL]
    DEC A
    INC HL
    JP NZ,ReadConsoleLine::NextKey      ; a graphic character has two bytes
    INC D
    INC HL
    JP ReadConsoleLine::NextKey
.endproc

;; Copies a character of the template.
.proc CopyCharacter
    LD A,[HL]
    DEC A
    LD A,1
    JR NZ,CopyNext
    INC A
    ;; Copies A characters.
    CopyNext:
    PUSH AF
    XOR A
    LD [ConsoleInsertMode],A
    LD A,B
    CP C
    JR NC,StopCopy
    LD A,D
    CP E
    JR NC,StopCopy

    ; A graphic character needs room for both bytes.
    LD A,[HL]
    CP 1
    JR NZ,PutCharacter
    LD A,B
    INC A
    CP C
    JR NC,StopCopy
    LD A,[HL]
    PutCharacter:
    INC HL
    LD [IX],A
    INC IX
    CALL ShowTyped
    INC B
    INC D
    POP AF
    DEC A
    JR NZ,CopyNext
    JP ReadConsoleLine::NextKey
    StopCopy:
    POP AF
    JP ReadConsoleLine::NextKey
.endproc

;; Finds the next character with the next key's code in the template.
;; Out: carry = set if there is none, A = the number of characters before it
;; Keeps: BC, DE, HL, IX
.proc FindTyped
    CALL ReadQuietly
    CP 1
    JR NZ,FindInTemplate
    CALL ReadQuietly
    CP $40
    JR C,FindInTemplate
    CP $60
    JR NC,FindInTemplate

    ; For a graphic character, find a header and look at the byte after it.
    PUSH HL
    PUSH DE
    PUSH BC
    LD IY,0
    NextHeader:
    SCF
    PUSH AF
    LD A,1
    CALL FindInTemplate
    JR C,DropCount
    LD C,A
    LD B,0
    ADD HL,BC
    ADD A,D
    LD D,A
    PUSH IY
    POP AF
    ADD A,C
    PUSH AF
    POP IY
    INC HL
    POP AF
    CP [HL]
    DEC HL
    JR NZ,NextHeader
    PUSH IY
    DropCount:
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Finds a character in the template, from the second one from here on.
;; In: A = the character
;; Out: carry = set if it isn't there, A = its distance
;; Keeps: BC, DE, HL
.proc FindInTemplate
    PUSH BC
    PUSH AF
    LD A,E
    SUB D
    JR C,NotFound
    JR Z,NotFound
    DEC A
    JR Z,NotFound
    LD C,A
    LD B,0
    POP AF
    PUSH HL
    PUSH AF
    LD A,[HL]
    DEC A
    JR NZ,CheckCount
    INC HL
    DEC C
    CheckCount:
    POP AF
    INC C
    DEC C
    JR NZ,Search
    POP HL
    POP BC
    SCF
    RET
    Search:
    INC HL
    CPIR
    POP HL
    JR NZ,NotFoundHere
    LD A,E
    SUB D
    DEC A
    SUB C
    POP BC
    RET
    NotFound:
    POP AF
    NotFoundHere:
    POP BC
    SCF
    RET
.endproc

;; Erases the character left of the cursor.
;; Keeps: BC, DE, HL
.proc EraseCharacter
    LD A,8
    CALL ShowFunction::ConsoleOut
    LD A,$20
    CALL ShowFunction::ConsoleOut
    LD A,8
    JR ShowFunction::ConsoleOut
.endproc

;; Shows a character as typed: a control character as `^` and a letter.
;; In: A = the character
;; Keeps: BC, DE, HL
.proc ShowTyped
    CP ' '
    JR NC,ShowFunction::ConsoleOut
    CP CHAR_TAB
    JR Z,ShowFunction::ConsoleOut
    CP CHAR_GRAPHIC_HEADER
    JR Z,ShowFunction::ConsoleOut
    PUSH AF
    LD A,'^'
    CALL ShowFunction::ConsoleOut
    POP AF
    OR '@'
    JR ShowFunction::ConsoleOut
.endproc

;; The line editor's keys. <EditRoutines> has their routines, in the opposite order.
EditKeys:
    .byte CHAR_CTRL_F                   ; ignored
    .byte CHAR_RUBOUT                   ; delete: <SkipCharacter>
    .byte CHAR_BACKSPACE                ; <Backspace>
    .byte CHAR_RETURN                   ; <EndLine>
    .byte CHAR_LINE_FEED                ; control J: a new line on the screen only
    .byte CHAR_CTRL_U                   ; <ReadConsoleLine::StartAgain>
    .byte CHAR_HOME                     ; <ShowAuthors::KeepAsTemplate>
    .byte CHAR_CLEAR_SCREEN             ; shift and home: <SkipToKey>
    .byte CHAR_ESCAPE                   ; <ReadConsoleLine::StartAgain>
    .byte CHAR_INSERT                   ; <ToggleInsert>
    .byte CHAR_SELECT                   ; <CopyToKey>
    .byte CHAR_RIGHT                    ; <CopyCharacter>
    .byte CHAR_LEFT                     ; <Backspace>
    .byte CHAR_UP                       ; <ReadConsoleLine::StartAgain>
    .byte CHAR_DOWN                     ; <CopyRest>
    .byte CHAR_GRAPHIC_HEADER
    .byte CHAR_BACKSPACE                ; never found: the first one is

;; The number of the <EditKeys>.
EDIT_KEYS = * - EditKeys

;; The routines for <EditKeys> from the last to the first. The first one is for all other keys too.
EditRoutines:
    .word ReadConsoleLine::PutKey
    .word ReadConsoleLine::GraphicKey
    .word CopyRest
    .word ReadConsoleLine::StartAgain
    .word Backspace
    .word CopyCharacter
    .word CopyToKey
    .word ToggleInsert
    .word ReadConsoleLine::StartAgain
    .word SkipToKey
    .word ShowAuthors::KeepAsTemplate
    .word ReadConsoleLine::StartAgain
    .word ReadConsoleLine::NewScreenLine
    .word EndLine
    .word Backspace
    .word SkipCharacter
    .word ReadConsoleLine::NextKey

;; Function $02: shows a character.
;; In: E = the character
.proc ShowFunction
    LD A,E
    ;; Shows the character in A, and prints it too if <PrinterEcho> is on. Keeps BC, DE and HL.
    ConsoleOut:
    CALL HookConsoleOut

    ; Count the columns.
    CP CHAR_HOME
    JR Z,FirstColumn
    CP CHAR_CLEAR_SCREEN
    JR Z,FirstColumn
    CP CHAR_RIGHT
    JR Z,Show
    CP CHAR_LEFT
    JR Z,PreviousColumn
    CP CHAR_RETURN
    JR Z,FirstColumn
    CP CHAR_BACKSPACE
    JR Z,PreviousColumn
    CP CHAR_TAB
    JR Z,Tab
    CP CHAR_RUBOUT
    JR Z,PreviousColumn
    CP ' '
    JR C,Show
    PUSH HL
    LD HL,ConsoleColumn
    INC [HL]
    POP HL
    Show:
    PUSH BC
    LD B,A
    CALL CheckConsole
    LD A,B
    CALL ShowCharacter
    LD A,[PrinterEcho]
    OR A
    LD A,B
    POP BC
    RET Z
    JP PrintCharacter
    FirstColumn:
    PUSH AF
    XOR A
    LD [ConsoleColumn],A
    ShowIt:
    POP AF
    JR Show
    PreviousColumn:
    PUSH HL
    LD HL,ConsoleColumn
    DEC [HL]
    POP HL
    JR Show

    ; A tab is spaces up to the next column that 8 divides.
    Tab:
    LD A,' '
    CALL ConsoleOut
    LD A,[ConsoleColumn]
    AND 7
    JR NZ,Tab
    RET
.endproc

;; Takes the waiting key if it is control P, N or C.
;; In: A = the waiting key
.proc CheckControlKey
    CP CHAR_CTRL_P
    JR Z,TakeProgramKey
    CP CHAR_CTRL_N
    JR Z,TakeProgramKey
    CP CHAR_CTRL_C
    JR Z,TakeProgramKey
    RET
.endproc

;; Handles a waiting control key: S stops what is shown until the next key, P and N turn <PrinterEcho> on and off, and C
;; ends the program.
;; Out: zero = set for no key, or one of those, but after S as from <TakeProgramKey>
;; Keeps: BC, DE, HL
.proc CheckConsole
    CALL CheckKey
    RET Z
    CP CHAR_CTRL_S
    JR NZ,CheckControlKey
    CALL TakeKey
.endproc

;; Takes the next key, or waits for it, and handles control P, N and C.
;; Out: zero = set if it was control P or N, and otherwise A = the key
;; Keeps: BC, DE, HL
.proc TakeProgramKey
    CALL TakeKey
    CP CHAR_CTRL_P
    JR Z,EchoOn
    CP CHAR_CTRL_N
    JR Z,EchoOff
    CP CHAR_CTRL_C
    RET NZ
    LD HL,[BreakEntry]
    JP JumpThroughInRam
    EchoOn:
    LD A,1
    LD [PrinterEcho],A
    RET
    EchoOff:
    XOR A
    LD [PrinterEcho],A
    RET
.endproc

;; Function $0B: tells if a key waits.
;; Out: A = $FF for a key, 0 for none
.proc GetConsoleStatus
    CALL CheckConsole
    LD A,0
    RET Z
    OR $FF
    RET
.endproc

;; Function $01: reads a character from the keyboard and shows it.
;; Out: A = the character
.proc ReadAndShow
    CALL ReadQuietly
    PUSH AF
    CALL ShowFunction::ConsoleOut
    POP AF
    RET
.endproc

;; Function $08: reads a character from the keyboard without showing it.
;; Out: A = the character
;; Keeps: BC, DE, HL
.proc ReadQuietly
    CALL TakeProgramKey
    JR Z,ReadQuietly
    RET
.endproc

;; Function $06: reads or shows a character without any handling of control keys.
;; In: E = the character, or $FF to read
;; Out: A = the key, 0 for none, zero = set for none
.proc DirectConsole
    LD A,E
    CP DIRECT_READ
    JP NZ,ShowCharacter
    CALL CheckKey
    JP NZ,TakeKey
    XOR A
    RET
.endproc

;; Function $07: reads a character, as function $08 but without any handling of control keys.
;; Out: A = the character
.proc ReadDirectly
    JP TakeKey
.endproc

;; Function $05: prints a character.
;; In: E = the character
.proc PrintFunction
    LD A,E
    ;; Prints the character in A.
    Print:
    PUSH AF
    CALL CheckConsole
    POP AF
    JP PrintCharacter
.endproc

;; Function $03: reads a character from the auxiliary device.
;; Out: A = the character
.proc ReadAuxiliary
    CALL CheckConsole
    JP AuxiliaryIn
.endproc

;; Function $04: writes a character to the auxiliary device.
;; In: E = the character
.proc WriteAuxiliary
    LD A,E
    ;; Writes the character in A.
    Write:
    PUSH AF
    CALL CheckConsole
    POP AF
    JP AuxiliaryOut
.endproc

;; "MSXDOS BY T PATERSON J SUZUKI", with six bits to a character, for <ShowAuthors>. Tim Paterson wrote MSX-DOS, and Jay
;; Suzuki its drivers.
HiddenMessage:
    .byte $ED, $8C, $93
    .byte $EF, $0C, $88
    .byte $39, $40, $03
    .byte $70, $48, $97
    .byte $F2, $FC, $BA
    .byte $80, $0A, $CC
    .byte $B5, $5E, $AF
    .byte $29, $00, $00

;; The bytes of the <HiddenMessage>.
HIDDEN_MESSAGE_BYTES = * - HiddenMessage

;; A return that nothing uses.
.proc UnusedReturn
    RET
.endproc
