; retrocore: style=strict

;; `CAT "T:"`, which lists the files on a tape.

;; Shows the name of every file on the tape, its kind, and where it goes, until BREAK. SPACE alone stops it with an
;; error while it reads the tape; between two blocks SPACE with CAPS SHIFT ends it without one.
;; Errors: BREAK - CONT repeats
.proc CatalogTape
    LD BC,.sizeof(TapeHeader)
    CallBasic Basic48::Restart30
    PUSH DE
    POP IX
    NextFile:
    LD A,Control::ENTER
    CallBasic Basic48::Restart10
    NextBlock:
    LD A,SPACE_ROW
    IN A,[UlaPort]
    RRA
    JR C,TryBlock
    LD A,CAPS_SHIFT_ROW
    IN A,[UlaPort]
    RRA
    JR C,TryBlock
    RET
    TryBlock:
    LD A,0                              ; <HEADER_BLOCK>
    LD DE,.sizeof(TapeHeader)
    SCF                                 ; carry = set to read
    PUSH IX
    CallBasic Basic48::LoadBlock
    POP IX
    JR NC,NextBlock
    PUSH IX
    LD A,'"'
    CallBasic Basic48::Restart10
    LD B,TAPE_NAME_LENGTH
    NextCharacter:
    LD A,[IX+TapeHeader::NAME]
    CallBasic Basic48::Restart10
    INC IX
    DJNZ NextCharacter
    POP IX
    LD HL,QuoteText
    CALL PrintTapeText
    LD A,[IX+TapeHeader::TYPE]
    CP TapeType::PROGRAM
    JR NZ,NotProgram
    LD A,[IX+TapeHeader::START+1]
    CP NO_LINE
    JR Z,ShowBasic                      ; it doesn't run by itself
    LD HL,LineText
    CALL PrintTapeText
    LD C,[IX+TapeHeader::START]
    LD B,[IX+TapeHeader::START+1]
    CALL PrintBC
    LD A,' '
    CallBasic Basic48::Restart10
    ShowBasic:
    LD HL,BasicText
    CALL PrintTapeText
    JR NextFile
    NotProgram:
    CP TapeType::NUMBERS
    JR NZ,NotNumbers
    LD HL,DataText
    CALL PrintTapeText
    LD A,[IX+TapeHeader::START+1]       ; the array's name, from its letter's low five bits and its kind
    AND $7F
    OR 'A'-1
    CallBasic Basic48::Restart10
    LD HL,NumberArrayText
    CALL PrintTapeText
    JP NextFile
    NotNumbers:
    CP TapeType::STRINGS
    JR NZ,Bytes
    LD HL,DataText
    CALL PrintTapeText
    LD A,[IX+TapeHeader::START+1]
    AND $7F
    OR 'A'-1
    CallBasic Basic48::Restart10
    LD HL,StringArrayText
    CALL PrintTapeText
    JP NextFile
    Bytes:
    LD HL,CodeText
    CALL PrintTapeText
    LD C,[IX+TapeHeader::START]
    LD B,[IX+TapeHeader::START+1]
    CALL PrintBC
    LD A,','
    CallBasic Basic48::Restart10
    LD C,[IX+TapeHeader::LENGTH]
    LD B,[IX+TapeHeader::LENGTH+1]
    CALL PrintBC
    JP NextFile
.endproc

;; Prints a text up to a 0.
;; In: HL = the text
;; Out: HL = the 0
.proc PrintTapeText
    LD A,[HL]
    OR A
    RET Z
    CallBasic Basic48::Restart10
    INC HL
    JR PrintTapeText
.endproc

;; Prints a number.
;; In: BC = the number
.proc PrintBC
    CallBasic Basic48::PushDigitPushBc
    CallBasic Basic48::PrintNumber
    RET
.endproc

;; What comes after a name.
QuoteText:
    .byte '"'," ",0

;; For a program.
BasicText:
    .byte "(BASIC) ",0

;; For an array.
DataText:
    .byte "DATA ",0

;; For bytes.
CodeText:
    .byte "CODE ",0

;; For an array of characters, after its letter. <NumberArrayText> goes on.
StringArrayText:
    .byte '$'

;; For an array of numbers, after its letter.
NumberArrayText:
    .byte "() ",0

;; For a program that runs by itself.
LineText:
    .byte "LINE ",0
