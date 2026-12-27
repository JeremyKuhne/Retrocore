; retrocore: style=strict

;; Makes a program line's text from the rows that were typed: words become tokens, and a space next to a word goes.
;;
;; Letters go in <LetterBuffer> until something else ends the word. For words such as GO TO, a space that follows a word
;; that isn't known goes in too, with the word after it. If the two aren't known either, the first is only text.

;; Goes through the rows as <EnterRows> does, but only counts up to <ErrorPosition>.
;; Out: BC = how many characters of the rows there are up to the error, with the one that is there; carry = set
.proc FindErrorPlace
    LD A,1
    JR EnterRows::Start
.endproc

;; Puts the text of the rows in <EditLine>.
;; Out: carry = clear
.proc EnterRows
    LD A,0
    Start:
    LD [CountOnly],A
    LD HL,0
    LD [CharactersRead],HL
    LD [BytesWritten],HL
    ADD HL,SP
    LD [EnterStack],HL
    CALL StopReading
    LD A,0
    LD [SpaceFlags],A
    LD HL,LetterBuffer
    LD [LetterNext],HL
    CALL UseBasicStack
    CallBasic Basic48::ClearAfterProgram
    CALL UseEditorStack
    LD A,STATE_TEXT
    LD [EnterState],A
    LD HL,[EditLine]
    LD [EnterPlace],HL
    LD HL,0
    LD [LetterStart],HL
    Next:
    LD HL,[CharactersRead]
    INC HL
    LD [CharactersRead],HL
    CALL ReadAndClassify                ; A = the class of the character in B
    LD C,A
    LD A,[EnterState]
    CP STATE_TEXT
    JR NZ,NotText
    InText:
    LD A,C
    AND IS_LETTER
    JR Z,Write
    Letter:
    CALL PutLetter
    JR NC,BufferFull
    LD A,STATE_WORD
    LD [EnterState],A
    JR Next
    BufferFull:
    LD HL,[LetterStart]
    LD A,L
    OR H
    JP NZ,FirstIsText
    NotWord:
    PUSH BC
    CALL WriteLetters
    POP BC
    LD A,STATE_TEXT
    LD [EnterState],A
    ;; Writes the rest of the word as it is: letters, `#` and `$`.
    RestOfWord:
    LD A,C
    AND ENDS_WORD
    JR NZ,InText
    LD A,B
    CALL WriteCharacter
    RET NC
    LD HL,[CharactersRead]
    INC HL
    LD [CharactersRead],HL
    CALL ReadAndClassify
    LD C,A
    JR RestOfWord
    Write:
    LD A,B
    CALL WriteCharacter
    RET NC
    JR Next
    NotText:
    CP STATE_WORD
    JR NZ,Write
    LD A,C
    AND ENDS_WORD
    JR Z,Letter
    PUSH BC
    EndOfWord:
    CALL FindToken
    POP BC
    JR C,IsWord
    LD HL,[LetterStart]
    LD A,H
    OR L
    JR NZ,FirstIsText
    LD A,C
    AND IS_SPACE
    JR Z,NotWord
    CALL PutLetter
    JR NC,BufferFull
    LD HL,[LetterNext]
    DEC HL                              ; where the space is
    LD [LetterStart],HL
    JR Next

    ; Two words aren't known together: the first is text, and the second may still be a word.
    FirstIsText:
    PUSH BC
    LD HL,LetterBuffer
    LD DE,[LetterStart]
    LD A,D
    CP H
    JR NZ,BeforeSpace
    LD A,E
    CP L
    JR NZ,BeforeSpace
    INC DE
    BeforeSpace:
    DEC DE
    JR WriteLetter
    NextLetter:
    INC HL
    WriteLetter:
    LD A,[HL]
    AND ~LAST_CHARACTER & $FF
    PUSH HL
    PUSH DE
    CALL WriteCharacter
    POP DE
    POP HL
    LD A,H
    CP D
    JR NZ,NextLetter
    LD A,L
    CP E
    JR NZ,NextLetter
    LD DE,[LetterStart]
    LD HL,LetterBuffer
    LD [LetterStart],HL
    LD BC,[LetterNext]
    DEC BC
    LD A,D
    CP H
    JR NZ,Move
    LD A,E
    CP L
    JR NZ,Move
    INC DE
    PUSH HL
    LD HL,0
    LD [LetterStart],HL
    POP HL
    LD A,B
    CP H
    JR NZ,Move
    LD A,C
    CP L
    JR NZ,Move
    POP BC                              ; there is no second word
    JR WordDone
    Move:
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    AND LAST_CHARACTER
    JR Z,Move
    LD [LetterNext],HL
    JR EndOfWord
    IsWord:
    PUSH BC
    CALL WriteCharacter
    POP BC
    LD HL,0
    LD [LetterStart],HL
    LD A,[EnterState]
    CP STATE_REM
    JR Z,ClearBuffer
    WordDone:
    LD A,STATE_TEXT
    LD [EnterState],A
    ClearBuffer:
    LD HL,LetterBuffer
    LD [LetterNext],HL
    JP InText
.endproc

;; Reads a character of the rows, and says what it is.
;; Out: B = the character; A = <IS_LETTER>, <IS_SPACE> and <ENDS_WORD>, for `#` and `$` only <IS_SPACE>
.proc ReadAndClassify
    CALL ReadLineCharacter
    LD B,A
    CP '?'
    JR C,BelowLetters
    OR $20
    CALL IsSmallLetter
    JR C,Letter
    Other:
    LD A,ENDS_WORD
    RET
    BelowLetters:
    CP ' '
    JR Z,Space
    CP '#'
    JR Z,Sign
    JR C,Other
    CP '$'
    JR NZ,Other
    Sign:
    LD A,IS_SPACE
    RET
    Space:
    LD A,IS_SPACE|ENDS_WORD
    RET
    Letter:
    LD A,IS_LETTER|IS_SPACE
    RET
.endproc

;; Tests whether a character is a small letter.
;; In: A = the character
;; Out: carry = set if it is
;; Keeps: A
.proc IsSmallLetter
    CP '{'
    RET NC
    CP 'a'
    CCF
    RET
.endproc

;; Writes <LetterBuffer> as text, and empties it.
.proc WriteLetters
    LD HL,LetterBuffer
    LD [LetterNext],HL
    SUB A
    LD [LetterStart],A
    LD [LetterStart+1],A
    Next:
    LD A,[HL]
    AND ~LAST_CHARACTER & $FF
    PUSH HL
    CALL WriteSpaced
    POP HL
    LD A,[HL]
    AND LAST_CHARACTER
    RET NZ
    INC HL
    JR Next
.endproc

;; Puts a character in <LetterBuffer>, with <LAST_CHARACTER>.
;; In: B = the character
;; Out: carry = clear if there is no room
.proc PutLetter
    LD HL,[LetterNext]
    LD DE,LetterNext                    ; its address is the buffer's end
    LD A,D
    CP H
    JR NZ,HasRoom
    LD A,E
    CP L
    JP Z,Full
    HasRoom:
    LD DE,LetterBuffer
    LD A,D
    CP H
    JR NZ,NotFirst
    LD A,E
    TestStart:
    CP L
    JR Z,Put
    NotFirst:
    DEC HL
    LD A,[HL]
    AND ~LAST_CHARACTER & $FF           ; the one before isn't the last now
    LD [HL],A
    INC HL
    Put:
    LD A,B
    OR LAST_CHARACTER
    LD [HL],A
    INC HL
    LD [LetterNext],HL
    SCF
    RET
    Full:
    SCF
    CCF
    RET
.endproc

;; Writes a character, and makes one token of `<=`, `>=` or `<>`.
;; In: A = the character
;; Out: carry = clear after the line's end
.proc WriteCharacter
    PUSH AF
    LD A,[WaitingSign]
    OR A
    JR NZ,AfterSign
    POP AF
    CP '>'
    JR Z,Wait
    CP '<'
    JR Z,Wait
    Write:
    CALL WriteOne
    RET
    Wait:
    LD [WaitingSign],A
    SCF
    RET
    AfterSign:
    CP '<'
    LD A,0
    LD [WaitingSign],A
    JR NZ,AfterMore
    POP AF
    CP '>'
    JR NZ,NotUnequal
    LD A,Token::NOT_EQUAL
    JR Write
    NotUnequal:
    CP '='
    JR NZ,OnlyLess
    LD A,Token::LESS_EQUAL
    JR Write
    OnlyLess:
    PUSH AF
    LD A,'<'
    CALL WriteOne
    POP AF
    JR Write
    AfterMore:
    POP AF
    CP '='
    JR NZ,OnlyMore
    LD A,Token::GREATER_EQUAL
    JR Write
    OnlyMore:
    PUSH AF
    LD A,'>'
    CALL WriteOne
    POP AF
    JR Write
.endproc

;; Writes a character, unless it ends the line. In quotes and after REM words are text.
;; In: A = the character
;; Out: carry = clear after the line's end; if the bytes only are counted, that doesn't come back, but goes to who
;; called <FindErrorPlace>
.proc WriteOne
    CP Control::ENTER
    JR Z,LineEnd
    CP Token::REM
    LD B,A
    JR NZ,NotRem
    LD A,STATE_REM
    LD [EnterState],A
    JR Write
    NotRem:
    CP '"'
    JR NZ,Write
    LD A,[EnterState]
    AND ~STATE_WORD & $FF
    XOR STATE_QUOTES
    LD [EnterState],A
    Write:
    LD A,B
    CALL WriteSpaced
    SCF
    RET
    LineEnd:
    LD A,[CountOnly]
    CP 0
    JR Z,Entered
    LD BC,[CharactersRead]
    LD HL,[EnterStack]
    LD SP,HL
    SCF
    RET
    Entered:
    SCF
    CCF
    RET
.endproc

;; Writes a character, but leaves out a space after a word, and one before a word.
;; In: A = the character
.proc WriteSpaced
    LD E,A
    LD A,[SpaceFlags]
    LD D,A
    LD A,E
    CP ' '
    JR NZ,NotSpace
    LD A,D
    AND AFTER_WORD
    JR NZ,SpaceAfterWord
    LD A,D
    AND SPACE_WAITS
    JR NZ,SecondSpace
    LD A,D
    OR SPACE_WAITS
    LD [SpaceFlags],A
    RET
    SecondSpace:
    LD A,E
    CALL WriteByte
    LD A,[SpaceFlags]
    RET
    SpaceAfterWord:
    LD A,D
    AND ~AFTER_WORD & $FF
    LD [SpaceFlags],A
    RET
    NotSpace:
    CP Token::SPECTRUM
    JR NC,Word
    LD A,D
    AND SPACE_WAITS
    JR NZ,WithSpace
    LD A,D
    AND ~AFTER_WORD & $FF
    LD [SpaceFlags],A
    LD A,E
    CALL WriteByte
    RET
    WithSpace:
    PUSH DE
    LD A,' '
    CALL WriteByte
    POP DE
    LD A,D
    AND ~AFTER_WORD & $FF
    AND ~SPACE_WAITS & $FF
    LD [SpaceFlags],A
    LD A,E
    CALL WriteByte
    RET
    Word:
    LD A,D
    AND ~SPACE_WAITS & $FF
    OR AFTER_WORD
    LD [SpaceFlags],A
    LD A,E
    CALL WriteByte
    RET
.endproc

;; Writes a byte of the line, or if the bytes only are counted, goes past it until <ErrorPosition>. There this doesn't
;; come back, but goes to who called <FindErrorPlace>.
;; In: A = the byte
.proc WriteByte
    LD HL,[BytesWritten]
    INC HL
    LD [BytesWritten],HL
    LD HL,[EnterPlace]
    LD B,A
    LD A,[CountOnly]
    CP 0
    LD A,B
    JR Z,Insert
    LD DE,[ErrorPosition]
    LD A,H
    CP D
    JR NZ,Past
    LD A,L
    CP E
    JR NZ,Past

    ; This is the place: BC = the characters read or the bytes written, whichever is less.
    LD BC,[CharactersRead]
    LD HL,[BytesWritten]
    AND A
    SBC HL,BC
    JR NC,AtError
    LD BC,[BytesWritten]
    AtError:
    LD HL,[EnterStack]
    LD SP,HL
    SCF
    RET
    Past:
    SCF
    JR InEditLine
    Insert:
    SCF
    CCF
    InEditLine:
    CALL UseBasicStack                  ; page 0 at $C000, as the line may be there
    JR NC,MakeByte
    LD A,[HL]
    EX DE,HL
    CP Control::NUMBER
    JR NZ,Done
    INC DE
    INC DE
    INC DE
    INC DE
    INC DE
    JR Done
    MakeByte:
    PUSH AF
    LD BC,1
    PUSH HL
    PUSH DE
    CALL TestRoomForLine
    POP DE
    POP HL
    CallBasic Basic48::MovePointers
    LD HL,[CalculatorTop]
    EX DE,HL
    LDDR
    POP AF
    LD [DE],A
    Done:
    INC DE
    CALL UseEditorStack
    LD [EnterPlace],DE
    RET
.endproc

;; Tests whether there is room for more bytes, with 130 to spare.
;; In: BC = how many
;; Errors: Out of memory, by going to `Report`
.proc TestRoomForLine
    LD HL,[CalculatorTop]
    ADD HL,BC
    JR C,NoRoom
    EX DE,HL
    LD HL,ROOM_LEFT
    ADD HL,DE
    JR C,NoRoom
    SBC HL,SP
    RET C
    NoRoom:
    LD A,ErrorCode::OUT_OF_MEMORY
    LD [ErrorNumber],A
    .if MODEL = MODEL_PLUS3
    CallSyntax SyntaxRom::Report
    .else
    JP Report
    .endif
.endproc

;; Finds the token of the word in <LetterBuffer>.
;; Out: A = the token; carry = clear if there is none
.proc FindToken
    .if MODEL = MODEL_PLUS3
    CALL ResetProgramText
    .endif
    CALL FindWordInRam
    RET C
    LD B,FIRST_OWN_WORD
    LD DE,LetterBuffer
    LD HL,SpectrumWord
    CALL FindOtherWordInRam
    RET NC
    CP FIRST_OWN_WORD+6
    JR NZ,NotClose
    LD A,Token::CLOSE
    JR Found
    NotClose:
    CP FIRST_OWN_WORD+5
    JR NZ,NotOpen
    LD A,Token::OPEN
    JR Found
    NotOpen:
    CP FIRST_OWN_WORD+4
    JR NZ,NotDefFn
    LD A,Token::DEF_FN
    JR Found
    NotDefFn:
    CP FIRST_OWN_WORD+3
    JR NZ,NotGoSub
    LD A,Token::GO_SUB
    JR Found
    NotGoSub:
    CP FIRST_OWN_WORD+2
    JR NZ,NotGoTo
    LD A,Token::GO_TO
    JR Found
    NotGoTo:
    SUB FIRST_OWN_WORD-Token::SPECTRUM
    Found:
    SCF
    RET
.endproc

;; Copies bytes that have their count before them.
;; In: HL = the count; DE = where they go
;; Out: HL, DE = after the last ones; B = 0
.proc CopyCounted
    LD B,[HL]
    INC HL
    Next:
    LD A,[HL]
    LD [DE],A
    INC DE
    INC HL
    DJNZ Next
    RET
.endproc

;; Gets a digit's value. It isn't used.
;; In: A = the character
;; Out: A = the value; carry = clear if it isn't a digit
.proc GetDigit
    CP '0'
    CCF
    RET NC
    CP ':'
    RET NC
    SUB '0'
    SCF
    RET
.endproc

;; Finds what to do with a key or another number in a table, and does it.
;; In: A = the key; HL = the table: how many entries it has, and then those, with <KeyRoutine>; BC, DE = what the
;; routine gets
;; Out: zero = clear if the key isn't there, and else as the routine leaves carry, A and the other registers
.proc FindKeyRoutine
    PUSH BC
    PUSH DE
    LD B,[HL]
    INC HL
    Next:
    CP [HL]
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    JR Z,Found
    INC HL
    DJNZ Next
    SCF
    CCF
    POP DE
    POP BC
    RET
    Found:
    EX DE,HL
    POP DE
    POP BC
    CALL JumpToHl
    JR C,CarrySet
    CP A
    RET
    CarrySet:
    CP A
    SCF
    RET
.endproc

;; Jumps to the address in HL.
.proc JumpToHl
    JP [HL]
.endproc

.if MODEL != MODEL_PLUS3

;; The ROM's last bytes.
Initials:
    .byte 0,"MB"
    .byte 0,"SB"
    .byte 0,"AC"
    .byte 0,"RG"
    .byte 0,"KM"
    .res $3FFF-*
    .byte 1

.endif
