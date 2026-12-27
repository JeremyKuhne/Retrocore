; retrocore: style=strict

;; The text screens' function keys, and their lines, for the main ROM's screen output.

;; Shows the function keys' texts on the bottom line of a text screen. On the others it only notes that they are on.
.proc ShowFunctionKeys
    LD A,$FF
    CALL SetKeysShown
    RET NC
    PUSH HL

    ; If the cursor is on that line, scroll it up.
    LD A,[CursorRow]
    LD HL,ScreenLines
    CP [HL]
    LD A,CHAR_LINE_FEED
    JR NZ,ChooseHalf
    RST $18

    ; SHIFT shows keys 6 to 10.
    ChooseHalf:
    LD A,[NewKeys+6]
    RRCA
    LD HL,FunctionKeys
    LD A,1
    JR C,ShowKeys
    LD HL,FunctionKeys+5*16
    XOR A
    ShowKeys:
    LD [FunctionKeysHalf],A
    CALL ClearLineWork
    LD C,5
    LD A,[LineLength]
    CP 40 + 1
    JR NC,Wide
    CALL KeyWidth                       ; B has the characters for a key, and C counts the keys
    JR C,Write
    NextKey:
    PUSH BC
    LD C,0
    NextCharacter:
    CALL PutKeyCharacter
    DJNZ NextCharacter

    ; The next key's text is 16 bytes after this one's.
    LD A,$10
    SUB C
    LD C,A
    ADD HL,BC
    INC DE
    POP BC
    DEC C
    JR NZ,NextKey
    Write:
    LD HL,[ScreenLines]
    CALL WriteLine
    POP HL
    RET

    ; With more than 40 characters the line goes to the screen in two halves. A counts the first one's, and waits in A',
    ; or in a turbo R on the stack, while a character is put.
    Wide:
    PUSH AF
    CALL KeyWidth
    POP AF
    SUB 40
    NextWideKey:
    PUSH BC
    .if MODEL >= MODEL_FSA1ST
    PUSH HL
    .endif
    LD C,0
    NextWideCharacter:
    .if MODEL < MODEL_FSA1ST
    EX AF,AF'
    CALL PutKeyCharacter
    EX AF,AF'
    .else
    PUSH AF
    CALL PutKeyCharacter
    POP AF
    .endif
    DEC A
    CALL Z,WriteFirstHalf

    .if MODEL < MODEL_FSA1ST
    DJNZ NextWideCharacter
    DEC A
    JR NZ,KeyDone
    CALL WriteFirstHalf
    DEC DE
    KeyDone:
    EX AF,AF'
    LD A,$10
    SUB C
    LD C,A
    ADD HL,BC
    EX AF,AF'
    INC DE
    .else
    ; A key's text has 16 bytes, two for a graphic character. If it ends first, the columns it has left stay empty, but
    ; they and the space after the key still count for the line's half.
    BIT 4,C                             ; 16 are done
    JR NZ,PartShown
    DJNZ NextWideCharacter
    PartShown:
    DEC B
    JP P,NotNegative
    LD B,0
    NotNegative:
    INC B
    SkipColumn:
    INC DE
    DEC A
    CALL Z,WriteFirstHalf
    DJNZ SkipColumn
    POP HL
    LD C,$10
    ADD HL,BC
    .endif
    POP BC
    DEC C
    JR NZ,NextWideKey
    LD HL,[ScreenLines]
    CALL WriteSecondPart
    POP HL
    RET
.endproc

;; Writes the first part of a long bottom line, and starts the second.
;; Out: DE = <LineWork>, A = $FF
;; Keeps: BC, HL
.proc WriteFirstHalf
    PUSH BC
    PUSH HL
    LD HL,[ScreenLines]
    CALL WriteLine::FirstPart
    CALL ClearLineWork
    POP HL
    POP BC
    LD A,$FF
    RET
.endproc

;; Fills <LineWork> with 40 spaces.
;; Out: DE = <LineWork>
;; Keeps: HL
.proc ClearLineWork
    LD DE,LineWork
    PUSH DE
    LD B,$28
    LD A,$20
    NextByte:
    LD [DE],A
    INC DE
    DJNZ NextByte
    POP DE
    RET
.endproc

;; Finds how many characters of a function key's text fit in a line of five, with a space between them.
;; In: A = the line's length
;; Out: B = the characters, carry = set if there is no room for any; A is changed
;; Keeps: C, DE, HL
.proc KeyWidth
    SUB 4
    RET C
    LD B,$FF
    Divide:
    INC B
    SUB 5
    JR NC,Divide
    LD A,B
    SUB 1
    RET
.endproc

;; Puts a character of a function key's text in <LineWork>. A control character leaves a space.
;; In: HL = the text, DE = its place, C = the bytes of the text read
;; Out: HL, DE, C = moved on
;; Keeps: B
.proc PutKeyCharacter
    LD A,[HL]
    INC HL
    INC C
    CALL ConvertCharacter               ; a graphic character has two bytes in the text
    JR NC,PutKeyCharacter
    JR NZ,Store
    CP ' '
    JR C,Skip
    Store:
    LD [DE],A
    Skip:
    INC DE
    RET
.endproc

;; Deletes a line of a text screen: the lines below move up, and the last one is erased.
;; In: L = the row
.proc DeleteLine
    CALL LastTextLine
    SUB L
    RET C
    JP Z,InsertLine::EraseLine          ; the last row
    PUSH HL
    PUSH AF

    ; Move what <LineEnds> has of the lines.
    LD C,A
    LD B,0
    CALL LineEnd
    LD L,E
    LD H,D
    INC HL
    LDIR

    ; And the line that the typed text starts in.
    LD HL,InputStart
    DEC [HL]
    POP AF
    POP HL
    PUSH AF
    LD A,[LineLength]
    CP 40 + 1
    JR NC,Wide
    POP AF
    NextLine:
    PUSH AF
    INC L
    CALL ReadLine
    DEC L
    CALL WriteLine
    INC L
    POP AF
    DEC A
    JR NZ,NextLine
    JR Done
    Wide:
    POP AF
    NextWideLine:
    PUSH AF
    INC L
    CALL ReadLine::FirstPart
    DEC L
    CALL WriteLine::FirstPart
    INC L
    CALL ReadSecondPart
    DEC L
    CALL WriteSecondPart
    INC L
    POP AF
    DEC A
    JR NZ,NextWideLine
    Done:
    JP InsertLine::EraseLine
.endproc

;; Inserts an empty line in a text screen: the lines from it on move down, and the last one is lost.
;; In: L = the row
.proc InsertLine
    CALL LastTextLine
    LD H,A
    SUB L
    RET C
    JP Z,EraseLine
    LD L,H
    PUSH HL
    PUSH AF

    ; Move what <LineEnds> has of the lines.
    LD C,A
    LD B,0
    CALL LineEnd
    LD L,E
    LD H,D
    PUSH HL
    DEC HL
    LDDR
    POP HL
    LD [HL],H
    POP AF
    POP HL
    PUSH AF
    LD A,[LineLength]
    CP 40 + 1
    JR NC,Wide
    POP AF
    NextLine:
    PUSH AF
    DEC L
    CALL ReadLine
    INC L
    CALL WriteLine
    DEC L
    POP AF
    DEC A
    JR NZ,NextLine
    JR EraseLine
    Wide:
    POP AF
    NextWideLine:
    PUSH AF
    DEC L
    CALL ReadLine::FirstPart
    INC L
    CALL WriteLine::FirstPart
    DEC L
    CALL ReadSecondPart
    INC L
    CALL WriteSecondPart
    DEC L
    POP AF
    DEC A
    JR NZ,NextWideLine
    ;; Erases the line L, for <DeleteLine> too.
    EraseLine:
    LD H,1
    JP EraseToLineEnd
.endproc

;; Reads a line of the screen into <LineWork>.
;; In: L = the row
;; Keeps: HL
;; Entry: FirstPart = only what comes before the last 40 characters
.proc ReadLine
    .byte $F6                           ; OR takes the next byte, for a result that isn't 0
    FirstPart:
    XOR A
    PUSH HL
    PUSH AF
    LD H,1                              ; the first column
    CALL FindScreenAddress
    POP AF
    LD A,[LineLength]
    JR NZ,Read
    SUB 40
    Read:
    LD B,A
    ReadB:
    LD DE,LineWork
    CALL ReadVideoBytes
    POP HL
    RET
.endproc

;; Reads the last 40 characters of a line of the screen into <LineWork>.
;; In: L = the row
;; Keeps: HL
.proc ReadSecondPart
    PUSH HL
    LD A,[LineLength]
    SUB 40
    INC A
    LD H,A
    CALL FindScreenAddress
    LD B,40
    JR ReadLine::ReadB
.endproc

;; Writes a line of the screen from <LineWork>.
;; In: L = the row
;; Keeps: HL
;; Entry: FirstPart = only what comes before the last 40 characters
.proc WriteLine
    .byte $F6                           ; OR takes the next byte, for a result that isn't 0
    FirstPart:
    XOR A
    PUSH HL
    PUSH AF
    LD H,1
    CALL FindScreenAddress
    POP AF
    LD A,[LineLength]
    JR NZ,Write                         ; retrocore: ignore=never-taken -- the OR at the first entry gives zero clear
    SUB 40
    Write:
    LD B,A
    WriteB:
    EX DE,HL
    LD HL,LineWork
    CALL WriteVideoBytes
    POP HL
    RET
.endproc

;; Writes the last 40 characters of a line of the screen from <LineWork>.
;; In: L = the row
;; Keeps: HL
.proc WriteSecondPart
    PUSH HL
    LD A,[LineLength]
    SUB 40-1
    LD H,A
    CALL FindScreenAddress
    LD B,40
    JR WriteLine::WriteB
.endproc

;; Finds the last line that text uses, above the function keys if they are shown.
;; Out: A = its row
;; Keeps: BC, DE, HL
.proc LastTextLine
    LD A,[FunctionKeysShown]
    PUSH HL
    LD HL,ScreenLines
    ADD A,[HL]                          ; less 1 if they are shown
    POP HL
    RET
.endproc

;; Looks up whether a line goes on in the next one.
;; In: L = the row
;; Out: DE = its place in <LineEnds>, A = its byte, 0 if it goes on, zero = set if it goes on
;; Keeps: BC, HL
.proc LineEnd
    PUSH HL
    LD DE,LineEnds-1
    LD H,0
    ADD HL,DE
    LD A,[HL]
    EX DE,HL
    POP HL
    AND A
    RET
.endproc

;; Writes a character's code in the screen's name table.
;; In: H = the column, L = the row, C = the code
;; Keeps: HL
.proc WriteCharacter
    PUSH HL
    CALL FindScreenAddress
    CALL SetVramWrite
    LD A,C
    OUT [VdpData],A
    POP HL
    RET
.endproc

;; Copies up to 256 bytes of video RAM to memory.
;; In: HL = the address in video RAM, DE = the address in memory, B = the count, 0 for 256
;; Out: HL = the address in memory after them, DE = the address in video RAM as it was, B = 0
.proc ReadVideoBytes
    CALL SetVramRead
    EX DE,HL
    LD C,VdpData
    INIR
    RET
.endproc

;; Copies up to 256 bytes of memory to video RAM.
;; In: HL = the address in memory, DE = the address in video RAM, B = the count, 0 for 256
;; Out: HL = the address in memory after them, B = 0
;; Keeps: DE
.proc WriteVideoBytes
    EX DE,HL
    CALL SetVramWrite
    EX DE,HL
    LD C,VdpData
    OTIR
    RET
.endproc

;; Finds a character's place in the name table.
;;
;; The characters are in the middle of the screen's 40, 80 or 32 when a line is shorter.
;; In: H = the column, L = the row
;; Out: HL = the address
;; Keeps: BC
.proc FindScreenAddress
    PUSH BC
    DEC H
    DEC L
    LD E,H
    LD H,0
    LD D,H

    ; The row times 8 is in BC, and times 32 in HL.
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    LD C,L
    LD B,H
    ADD HL,HL
    ADD HL,HL
    LD A,[ScreenMode]
    AND A
    LD A,[LineLength]
    JR Z,Screen0
    SUB 32+2
    JR AddColumn
    Screen0:
    CP 40 + 1
    JR C,Narrow
    ADD HL,BC
    ADD HL,HL
    SUB 80+2
    JR AddColumn
    Narrow:
    ADD HL,BC
    SUB 40+2

    ; Half of the unused characters go before the line.
    AddColumn:
    ADD HL,DE
    CPL
    AND A
    RRA
    LD E,A
    ADD HL,DE
    EX DE,HL
    LD HL,[NameTable]
    ADD HL,DE
    POP BC
    RET
.endproc
