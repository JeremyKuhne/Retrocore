; retrocore: style=strict

;; The questions of +3DOS on the lower screen.

;; Shows a text on the lower screen, waits for a key, and clears it again. +3DOS comes here through <DosMessageEntry>.
;;
;; The text is broken into lines of up to 31 characters, and up to 30 after the first: if the text doesn't end within 32
;; bytes, the last space among them becomes an ENTER in the text.
;; In: zero = set if DE has a list of keys, else any key does; DE = the list, with <TEXT_END> after it; HL = the text,
;; the same
;; Out: A = the key if there is a list, else 0
.proc AskOnLowerScreen
    JR Z,HasList
    LD DE,0
    HasList:
    PUSH DE
    PUSH HL
    LD A,LOWER_STREAM
    CallBasic Basic48::OpenChannel
    POP HL
    PUSH HL
    NextLine:
    LD B,COLUMNS
    NextCharacter:
    LD A,[HL]
    CP ' '
    JR NZ,NoSpace
    LD D,H                              ; DE = the last space
    LD E,L
    NoSpace:
    CP TEXT_END
    JR Z,Broken
    INC HL
    DJNZ NextCharacter
    EX DE,HL                            ; DE = the end of this line, and HL = the space
    LD A,Control::ENTER
    LD [HL],A
    JR NextLine
    Broken:
    LD A,Control::AT
    RST $10
    LD A,0
    RST $10
    LD A,0
    RST $10
    POP HL
    Print:
    LD A,[HL]
    CP TEXT_END
    JR Z,WaitForKey
    RST $10
    INC HL
    JR Print
    WaitForKey:
    CALL GetKey
    LD B,A
    POP HL
    LD A,H
    OR L
    PUSH HL
    JR Z,Done                           ; any key does
    NextKey:
    LD A,[HL]
    CP B
    JR Z,Done
    INC HL
    CP TEXT_END
    JR NZ,NextKey
    JR WaitForKey
    Done:
    PUSH AF
    CallBasic Basic48::ClearLowerScreen
    LD A,UPPER_STREAM
    CallBasic Basic48::OpenChannel
    POP AF
    POP HL
    RET
.endproc
