; retrocore: style=strict

;; Reads the program's lines as text for the rows: the number, the words, and the characters. The words are in the other
;; ROM, which routines in page 7 read.

;; Finds the program's line before one, and starts to read it.
;; In: HL = the number
;; Out: HL = the new one, or 0 for none; carry = clear for none
.proc GetLineBefore
    CALL StartLineBefore
    RET C
    LD HL,0
    RET
.endproc

;; Finds the program's line after one, and starts to read it.
;; In: HL = the number, or 0 for the first line
;; Out: HL = the new one, or 0 for none; carry = clear for none
.proc GetLineAfter
    CALL StartLineAfter
    RET C
    LD HL,0
    RET
.endproc

;; Skips the operand of a color's control character.
;; Out: carry = clear, or set at the line's end, and then no line is read any more
.proc SkipColor
    CALL GetListedCharacter
    CCF
    RET NC
.endproc

;; Prepares to read a line, and copies the routines to page 7.
.proc ResetProgramText
    LD HL,0
    LD [ListedPlace],HL
    LD [WordPlace],HL
    LD HL,CopyWord
    LD DE,CopyWordInRam
    LD BC,StartLineAfter - CopyWord
    LDIR
    RET
.endproc

;; Copies a word to <WordBuffer>. This runs in page 7, as <CopyWordInRam>.
;; In: A = the word's number, from <Token::RND> on
.proc CopyWord
    DI
    .if MODEL = MODEL_PLUS3
    PUSH AF
    LD BC,BankPort
    LD A,ROM_LOW|EDITOR_PAGE            ; ROM 3
    OUT [C],A
    LD BC,PlusPort
    LD A,[PlusSwitch]
    SET ROM_HIGH_BIT,A
    OUT [C],A
    POP AF
    .else
    LD BC,BankPort
    LD D,ROM_LOW|EDITOR_PAGE            ; the other ROM
    OUT [C],D
    .endif

    ; Starts near the word: every 16th one's address is here.
    CP 80
    JR NC,From80
    CP 64
    JR NC,From64
    CP 48
    JR NC,From48
    CP 32
    JR NC,From32
    CP 16
    JR NC,From16
    LD HL,BASIC_WORDS                   ; RND
    JR HaveStart
    From16:
    SUB 16
    LD HL,BASIC_WORDS+$39               ; ASN
    JR HaveStart
    From32:
    SUB 32
    LD HL,BASIC_WORDS+$6A               ; OR
    JR HaveStart
    From48:
    SUB 48
    LD HL,BASIC_WORDS+$A8               ; MERGE
    JR HaveStart
    From64:
    SUB 64
    LD HL,BASIC_WORDS+$F5               ; RESTORE
    JR HaveStart
    From80:
    SUB 80
    LD HL,BASIC_WORDS+$13E              ; PRINT
    HaveStart:
    LD B,A
    OR A
    NextWord:
    JR Z,HaveWord
    Skip:
    LD A,[HL]
    INC HL
    AND LAST_CHARACTER
    JR Z,Skip
    DEC B
    JR NextWord
    ;; Copies the word at HL, with a space before it if <SpaceBeforeWord> is 0, and one after it. <CopyTextInRam> is the
    ;; copy.
    HaveWord:
    LD DE,WordBuffer
    LD [WordPlace],DE
    LD A,[SpaceBeforeWord]
    OR A
    LD A,0
    LD [SpaceBeforeWord],A
    JR NZ,Copy
    LD A,' '
    LD [DE],A
    INC DE
    Copy:
    LD A,[HL]
    LD B,A
    INC HL
    LD [DE],A
    INC DE
    AND LAST_CHARACTER
    JR Z,Copy
    LD A,B
    AND ~LAST_CHARACTER & $FF
    DEC DE
    LD [DE],A
    INC DE
    LD A,' '|LAST_CHARACTER
    LD [DE],A
    .if MODEL = MODEL_PLUS3
    LD BC,BankPort
    LD A,[BankSwitch]                   ; this ROM again
    OUT [C],A
    LD BC,PlusPort
    LD A,[PlusSwitch]
    OUT [C],A
    .else
    LD A,EDITOR_PAGE                    ; this ROM again
    LD BC,BankPort
    OUT [C],A
    .endif
    EI
    RET
.endproc

;; Finds which word of BASIC <LetterBuffer> has. This runs in page 7, as <FindWordInRam>.
;; Out: carry = set, A = the token; or carry = clear for none
.proc FindWord
    DI
    .if MODEL = MODEL_PLUS3
    PUSH AF
    LD BC,BankPort
    LD A,ROM_LOW|EDITOR_PAGE            ; ROM 3
    OUT [C],A
    LD BC,PlusPort
    LD A,[PlusSwitch]
    SET ROM_HIGH_BIT,A
    OUT [C],A
    POP AF
    .else
    LD BC,BankPort
    LD D,ROM_LOW|EDITOR_PAGE            ; the other ROM
    OUT [C],D
    .endif
    LD HL,BASIC_WORDS
    LD B,Token::RND
    ;; Finds a word in a table, up to 256 less the first number words. <FindOtherWordInRam> is the copy.
    ;; In: HL = the table, B = the first word's number, LetterBuffer = the text
    NextWord:
    LD DE,LetterBuffer
    NextCharacter:
    LD A,[DE]
    AND $7F
    CP 'a'
    LD A,[DE]
    JR C,Compare
    AND ~$20 & $FF                      ; as a capital
    Compare:
    CP [HL]
    JR NZ,Different
    INC HL
    INC DE
    AND LAST_CHARACTER
    JR Z,NextCharacter
    SCF
    JR Done
    Different:
    INC B
    JR Z,NotFound
    Skip:
    LD A,[HL]
    AND LAST_CHARACTER
    INC HL
    JR Z,Skip
    JR NextWord
    NotFound:
    OR A
    Done:
    LD A,B
    .if MODEL = MODEL_PLUS3
    LD D,A
    LD BC,BankPort
    LD A,[BankSwitch]                   ; this ROM again
    OUT [C],A
    LD BC,PlusPort
    LD A,[PlusSwitch]
    OUT [C],A
    LD A,D
    .else
    LD D,EDITOR_PAGE                    ; this ROM again
    LD BC,BankPort
    OUT [C],D
    .endif
    EI
    RET
.endproc

;; Finds the line after one, and puts its number in <WordBuffer>.
;; In: HL = the number, or 0 for the first line
;; Out: HL = the new one; carry = clear for none
.proc StartLineAfter
    CALL StopReading
    OR A
    LD [SpaceBeforeWord],A
    CALL UseBasicStack
    CALL FindLineOrFirst
    JR NC,None
    JR NZ,Start
    LD A,B                              ; for 0 this is the line
    OR C
    JR Z,Start
    CALL GoToNextLine
    CALL IsLine
    JR NC,None
    ;; Puts a line's number in <WordBuffer>, and starts at its text.
    ;; In: HL = the line's address
    ;; Out: HL = its number; carry = set
    Start:
    LD D,[HL]
    INC HL
    LD E,[HL]
    CALL UseEditorStack
    PUSH DE
    PUSH HL
    PUSH IX
    LD IX,WordBuffer
    LD [WordPlace],IX
    EX DE,HL
    LD B,0                              ; no digits yet
    LD DE,-1000 & $FFFF
    CALL PutDigit
    LD DE,-100 & $FFFF
    CALL PutDigit
    LD DE,-10 & $FFFF
    CALL PutDigit
    LD DE,-1 & $FFFF
    CALL PutDigit
    DEC IX
    LD A,[IX]
    OR LAST_CHARACTER
    LD [IX],A
    POP IX
    POP HL
    POP DE
    INC HL
    INC HL
    INC HL
    LD [ListedPlace],HL
    EX DE,HL
    SCF
    RET
    None:
    CALL UseEditorStack
    RET
.endproc

;; Puts a digit of a number in the buffer, but no 0 at the start.
;; In: HL = the number; DE = the digit's value, less than 0; IX = its place; B = 0 if there was no digit yet
;; Out: HL = the rest; IX = the next place; B = 1 after a digit
.proc PutDigit
    XOR A
    Subtract:
    ADD HL,DE
    INC A
    JR C,Subtract
    SBC HL,DE
    DEC A
    ADD A,'0'
    LD [IX],A
    CP '0'
    JR NZ,HaveDigit
    LD A,B
    OR A
    JR NZ,Done
    LD A,0                              ; nothing shows
    LD [IX],A
    JR Done
    HaveDigit:
    LD B,1
    Done:
    INC IX
    RET
.endproc

;; Finds the line before one, and puts its number in <WordBuffer>.
;; In: HL = the number, or 0 for the first line
;; Out: HL = the new one; carry = clear for none
.proc StartLineBefore
    CALL StopReading
    OR A
    LD [SpaceBeforeWord],A
    CALL UseBasicStack
    CALL FindLineOrFirst
    JR NC,StartLineAfter::None
    EX DE,HL                            ; HL = the line before, or 0
    LD A,L
    OR H
    SCF
    JP NZ,StartLineAfter::Start
    CCF
    JR StartLineAfter::None
.endproc

;; Goes to the program's next line.
;; In: HL = a line
;; Out: HL = the next one; DE = the first
.proc GoToNextLine
    PUSH HL
    INC HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    ADD HL,DE
    POP DE
    RET
.endproc

;; Tests whether there is a line, or the program ends.
;; In: HL = the address
;; Out: carry = set for a line
.proc IsLine
    LD A,[HL]
    AND %11000000
    SCF
    RET Z
    CCF
    RET
.endproc

;; Compares a line's number.
;; In: HL = the line; BC = the number
;; Out: carry = set if the line has this number or a higher one, zero = set if it has this one
.proc IsLineNumber
    LD A,B
    CP [HL]
    RET NZ
    LD A,C
    INC HL
    CP [HL]
    DEC HL
    RET NZ
    SCF
    RET
.endproc

;; Leaves the line that is read.
;; Keeps: HL
.proc StopReading
    PUSH HL
    LD HL,0
    LD [WordPlace],HL
    LD [ListedPlace],HL
    POP HL
    RET
.endproc

;; Finds a line of the program.
;; In: HL = its number, or 0 for the first one
;; Out: HL = its address, or that of the first one with a higher number; DE = that of the line before it, or 0; carry =
;; clear if there is neither; zero = set if it has the number, so for 0 only if there is a line 0
.proc FindLineOrFirst
    PUSH HL
    POP BC
    LD DE,0
    LD HL,[ProgramStart]
    CALL IsLine
    RET NC
    CALL IsLineNumber
    RET C
    LD A,B
    OR C
    SCF
    RET Z
    Next:
    CALL GoToNextLine
    CALL IsLine
    RET NC
    CALL IsLineNumber
    JR NC,Next
    RET
.endproc

;; Gets the next character of the line, as it is listed: its number, its words, and what is between them.
;; Out: A = the character; carry = clear at the end
.proc GetListedCharacter
    LD HL,[WordPlace]
    LD A,L
    OR H
    JR Z,FromProgram
    LD A,[HL]
    INC HL
    CP ' '|LAST_CHARACTER
    LD B,A
    LD A,0
    JR NZ,SpaceKnown
    LD A,$FF
    SpaceKnown:
    LD [SpaceBeforeWord],A
    LD A,B
    BIT 7,A
    JR Z,StorePlace
    LD HL,0                             ; the buffer's last one
    StorePlace:
    LD [WordPlace],HL
    AND ~LAST_CHARACTER & $FF
    JP Given
    FromProgram:
    LD HL,[ListedPlace]
    LD A,L
    OR H
    JP Z,AtEnd
    CALL UseBasicStack
    TestNumber:
    LD A,[HL]
    CP Control::NUMBER
    JR NZ,HaveCharacter
    INC HL                              ; the five bytes of a number don't show
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    JR TestNumber
    HaveCharacter:
    CALL UseEditorStack
    INC HL
    LD [ListedPlace],HL
    CP Token::RND
    JR C,NotWord
    SUB Token::RND
    CALL CopyWordInRam
    JP GetListedCharacter
    NotWord:
    CP Token::SPECTRUM
    JR C,Character
    JR NZ,Play
    LD HL,SpectrumWord
    JR OwnWord
    Play:
    LD HL,PlayWord
    OwnWord:
    CALL CopyTextInRam
    JP GetListedCharacter
    Character:
    PUSH AF
    LD A,0
    LD [SpaceBeforeWord],A
    POP AF
    CP Control::ENTER
    JR NZ,Given
    LD HL,0                             ; there is nothing after it
    LD [WordPlace],HL
    LD [ListedPlace],HL
    Given:
    SCF
    RET
    AtEnd:
    SCF
    CCF
    RET
.endproc

;; The words that this ROM has besides those of the other one. <FindOtherWordInRam> looks for all of them, with 249 for
;; the first.
SpectrumWord:
    Word "SPECTRUM"

;; PLAY, and then words that may be typed without their spaces.
PlayWord:
    Word "PLAY"
    Word "GOTO"
    Word "GOSUB"
    Word "DEFFN"
    Word "OPEN#"
    Word "CLOSE#"

;; The values of <RowFlags> and <RowIndent>, after their count.
RowStart:
    .byte 2
    .byte 1<<ROW_IN_LINE
    .byte 5

;; Sets <RowFlags> and <RowIndent>.
.proc SetRowStart
    LD HL,RowStart
    LD DE,RowFlags
    JP CopyCounted
.endproc

;; Puts a character in a row.
;; In: A = the character; DE = the row; B = the column
;; Out: B = the next one
.proc StoreInRow
    LD L,B
    LD H,0
    ADD HL,DE
    LD [HL],A
    INC B
    RET
.endproc

;; ENTER: ends a line's last row.
;; In: DE = the row; B = the column after its last character
;; Out: carry = set
.proc EndRows
    CALL ClearRowEnd
    LD A,[HL]
    OR 1<<HAS_LINE|1<<LAST_ROW
    LD [HL],A
    LD HL,RowFlags
    SET ROW_IN_LINE,[HL]
    SCF
    RET
.endproc

;; Ends the row where there is no line.
;; In: DE = the row; B = the column after its last character
;; Out: carry = set
.proc EndEmptyRow
    CALL ClearRowEnd
    SET LAST_ROW,[HL]
    LD HL,RowFlags
    SET ROW_IN_LINE,[HL]
    SCF
    RET
.endproc

;; Clears the rest of a row.
;; In: DE = the row; B = the first column to clear
;; Out: HL = its <TextRow::FLAGS>
.proc ClearRowEnd
    LD L,B
    LD H,0
    ADD HL,DE
    LD A,COLUMNS
    Next:
    CP B
    RET Z
    LD [HL],0
    INC HL
    INC B
    JR Next
.endproc

;; Clears the first columns of a row that isn't the line's first.
;; In: DE = the row
;; Out: B = the column after them
.proc IndentRow
    LD A,[RowIndent]
    LD B,0
    Next:
    LD H,0
    LD L,B
    ADD HL,DE
    LD [HL],0
    INC B
    DEC A
    JR NZ,Next
    RET
.endproc
