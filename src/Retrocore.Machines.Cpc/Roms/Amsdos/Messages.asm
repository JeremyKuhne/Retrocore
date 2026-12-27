; retrocore: style=strict

;; Small routines for addresses in the <Area>, and the messages.

.scope Messages

;; Gives the address of a place in the <Area>.
;; In: BC = the place
;; Out: BC = the address
;; Changes: F
.proc AddBcToArea
    PUSH IY
    EX [SP],HL
    ADD HL,BC
    LD B,H
    LD C,L
    POP HL
    RET
.endproc

;; Gives the address of a place in the <Area>.
;; In: DE = the place
;; Out: DE = the address
;; Changes: F
.proc AddDeToArea
    PUSH IY
    EX [SP],HL
    ADD HL,DE
    EX DE,HL
    POP HL
    RET
.endproc

;; Gives the address of a place in the <Area>.
;; In: HL = the place
;; Out: HL = the address
;; Changes: F
.proc AddHlToArea
    PUSH DE
    PUSH IY
    POP DE
    ADD HL,DE
    POP DE
    RET
.endproc

;; Makes a small letter a capital one.
;; In: A = the character
;; Out: A = the capital letter, or the character
;; Changes: F
.proc ToUpperCase
    CP 'a'
    RET C
    CP 'z'+1
    RET NC
    ADD A,'A'-'a' & $FF
    RET
.endproc

;; Fills memory with zeros.
;; In: DE = the address; BC = the number of bytes
;; Out: DE = the byte after them; BC = 0; A = 0
;; Keeps: HL
.proc Clear
    XOR A
    LD [DE],A
    INC DE
    DEC BC
    LD A,B
    OR C
    JR NZ,Clear
    RET
.endproc

;; Shows a message, and asks if the operation is to be retried, ignored or canceled.
;; In: A = the <Message>; C = the drive
;; Out: zero = clear, carry = clear: R; zero = set, carry = set: I; zero = set, carry = clear: C; A = 0
;; Keeps: BC, DE
.proc AskRetry
    CALL Show
    LD A,Message::RETRY
    CALL Show
    Flush:
    CALL Keyboard::ReadCharacter
    JR C,Flush                          ; forgets what was typed before
    CALL Text::TurnCursorOn
    Read:
    CALL Keyboard::WaitCharacter
    CALL ToUpperCase
    CP 'C'
    JR Z,Done
    CP 'I'
    SCF                                 ; the zero flag stays
    JR Z,Done
    CP 'R'
    JR Z,Retry
    LD A,Ascii::BEL
    CALL Text::Output
    JR Read
    Retry:
    OR A
    Done:
    CALL Text::Output
    CALL Text::TurnCursorOff
    ; Falls into ShowNewLine.
.endproc

;; Goes to the start of the next line.
;; Keeps: F, BC, HL
.proc ShowNewLine
    LD A,Message::NEW_LINE
    ; Falls into Show.
.endproc

;; Shows a message.
;; In: A = the <Message>, bit 7 is ignored; C = the drive, DE = the number or the directory entry, if the message has
;;   them
;; Keeps: A, F, BC, HL
.proc Show
    PUSH HL
    PUSH BC
    PUSH AF
    AND $7F
    LD HL,Texts
    LD B,A
    INC B
    JR Next
    Skip:
    LD A,[HL]
    INC HL
    INC A
    JR NZ,Skip
    Next:
    DJNZ Skip
    Loop:
    LD A,[HL]
    INC HL
    CP $FF
    JR Z,Done
    PUSH HL
    PUSH DE
    PUSH BC
    CALL ShowPart
    POP BC
    POP DE
    POP HL
    JR Loop
    Done:
    POP AF
    POP BC
    POP HL
    RET
.endproc

;; Shows a character of a message, or what a code in it stands for.
;; In: A = the character or code; C = the drive; DE = the number or directory entry
;; Changes: A, F, BC, DE, HL
.proc ShowPart
    OR A
    JP P,ShowCharacter
    CP INSERT_DRIVE
    JR Z,ShowDrive
    CP INSERT_NUMBER
    JR Z,ShowNumber
    CP INSERT_NAME
    JR NZ,Show                          ; the message with this number
    LD B,DirectoryEntry::TYPE-DirectoryEntry::NAME
    CALL ShowCharacters
    LD A,'.'
    CALL OutputCharacter
    LD B,DirectoryEntry::EXTENT-DirectoryEntry::TYPE
    ; Falls into ShowCharacters.
.endproc

;; Shows characters of a name.
;; In: DE = the byte before them; B = how many
;; Out: DE = the last one
;; Changes: A, F, B
.proc ShowCharacters
    INC DE
    LD A,[DE]
    AND $7F
    CALL OutputCharacter
    DJNZ ShowCharacters
    RET
.endproc

;; Shows a number with three places, with blanks before it.
;; In: DE = the number, up to 999
.proc ShowNumber
    EX DE,HL
    LD D,' '                            ; for places before the number
    LD BC,-100 & $FFFF
    CALL ShowDigit
    LD BC,-10 & $FFFF
    CALL ShowDigit
    LD A,L
    ADD A,'0'
    JR OutputCharacter
.endproc

;; Shows a digit.
;; In: HL = the number; BC = the digit's place, negative; D = blank before the first digit, or `0`
;; Out: HL = the rest; D = `0` after a digit that isn't 0
.proc ShowDigit
    LD A,$FF
    Next:
    PUSH HL
    INC A
    ADD HL,BC
    JR NC,Show
    EX [SP],HL                          ; the number before goes, and the POP gives the reduced one
    POP HL
    JR Next
    Show:
    POP HL
    OR A
    JR Z,Add
    LD D,'0'
    Add:
    ADD A,D
    JR OutputCharacter
.endproc

;; Shows the letter of a drive.
;; In: C = the drive
.proc ShowDrive
    LD A,C
    ADD A,'A'
    JR OutputCharacter
.endproc

;; Shows a character. A blank at the right side of the window becomes a new line.
;; In: A = the character
;; Keeps: DE, HL
.proc ShowCharacter
    PUSH AF
    CP ' '
    JR NZ,Output
    PUSH HL
    PUSH DE
    CALL Text::GetWindow
    CALL Text::GetCursor                ; H = the column
    LD A,D
    SUB 4                               ; the last five columns: H counts from 1, D from 0. Never if D is 0 to 3
    CCF
    JR NC,Test
    CP H
    Test:
    POP DE
    POP HL
    JR NC,Output
    POP AF
    JP ShowNewLine
    Output:
    POP AF
    ; Falls into OutputCharacter.
.endproc

;; Shows a character or obeys a control code.
;; In: A = the character
;; Keeps: A, F, BC, DE, HL
.proc OutputCharacter
    JP Text::Output
.endproc

;; The messages, in the order of <Message>, each with <END_OF_MESSAGE>. A byte from <INSERT> on stands for the message
;; with this number or for <INSERT_NUMBER>, <INSERT_NAME> or <INSERT_DRIVE>.
Texts:
    .byte Ascii::CR, Ascii::LF, END_OF_MESSAGE
    .byte "   ", END_OF_MESSAGE
    .byte INSERT_NUMBER, "K", END_OF_MESSAGE
    .byte INSERT|Message::BLANK_LINE, INSERT|Message::SIZE, " free", INSERT|Message::BLANK_LINE, END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE, "Bad command", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE_AND_NAME, "already exists", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE_AND_NAME, "not found", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::DRIVE, "directory ", INSERT|Message::FULL, END_OF_MESSAGE
    .byte INSERT|Message::DISC, INSERT|Message::FULL, END_OF_MESSAGE
    .byte INSERT|Message::DISC, "changed, closing ", INSERT_NAME, INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE_AND_NAME, "is ", INSERT|Message::READ, " only"
    .byte INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT_NAME, END_OF_MESSAGE
    .byte INSERT|Message::DRIVE, "user", INSERT_NUMBER, INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte "...^C", END_OF_MESSAGE
    .byte INSERT|Message::FAILED_TO_LOAD, "CP/M", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::FAILED_TO_LOAD, "boot sector", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::DRIVE, INSERT|Message::READ, INSERT|Message::FAIL, END_OF_MESSAGE
    .byte INSERT|Message::DRIVE, INSERT|Message::WRITE, INSERT|Message::FAIL, END_OF_MESSAGE
    .byte INSERT|Message::DISC, "is ", INSERT|Message::WRITE, " protected", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::DISC, "missing", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE, "Retry, Ignore or Cancel? ", END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE, "Drive ", INSERT_DRIVE, ": ", END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE, "Failed to load ", END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE, INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::DRIVE, "disc ", END_OF_MESSAGE
    .byte " fail", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte "full", INSERT|Message::NEW_LINE, END_OF_MESSAGE
    .byte INSERT|Message::NEW_LINE, INSERT_NAME, " ", END_OF_MESSAGE
    .byte "write", END_OF_MESSAGE
    .byte "read", END_OF_MESSAGE

    .res 6, $FF                         ; not used

.endscope
