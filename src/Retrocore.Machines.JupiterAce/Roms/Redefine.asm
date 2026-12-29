; retrocore: style=strict

;; `REDEFINE` and `FORGET`, and the addresses in the dictionary that change when words move.
;;
;; <Moved> says what moved where, for <TranslateAddress>.

    Header "REDEFINE", ExitWord

;; `REDEFINE` ( -- ). Puts the newest word in the place of the one whose name follows, and corrects the addresses in the
;; dictionary's words.
.proc Redefine
    .word Code
    Code:
    CALL FinishWord
    LD HL,[CurrentVocabulary]
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL                            ; the length of the newest word's name
    INC HL                              ; its code field
    LD [Moved+Movement::CODE_CHANGE],HL ; for now
    PUSH HL
    CALL GetExtent
    LD [Moved+Movement::NEW_START],HL
    LD [Moved+Movement::NEW_ACTION],BC
    LD [Moved+Movement::GROWTH],DE      ; for now, its end
    LD HL,[DictionaryEnd]
    SBC HL,DE
    JP NZ,Error                         ; the vocabulary's newest word isn't the dictionary's last

    ; Take it out of the vocabulary, and find the old one.
    POP DE
    RST $10
    CALL Next
    .word Unlink, FindWord, MachineCode
    RST $18
    LD HL,$10000-FirstWord
    ADD HL,DE
    JP NC,Undo                          ; it is in the ROM, or isn't found
    EX DE,HL
    LD [Moved+Movement::OLD_CODE],HL
    CALL GetExtent
    LD [Moved+Movement::OLD_START],HL
    PUSH HL
    LD [Moved+Movement::OLD_END],DE
    LD A,B
    OR C
    LD DE,[Moved+Movement::NEW_ACTION]
    JR Z,Allowed
    LD A,D                              ; the old word makes words or compiles, so the new one has to, too
    OR E
    JR Z,Undo
    Allowed:
    POP HL
    LD BC,[Moved+Movement::NEW_START]
    SBC HL,BC                           ; how far the new word goes
    EX DE,HL
    ADD HL,DE
    LD [Moved+Movement::NEW_ACTION],HL
    LD HL,[Moved+Movement::GROWTH]
    ADD HL,DE
    LD BC,[Moved+Movement::OLD_END]
    AND A
    SBC HL,BC
    LD [Moved+Movement::GROWTH],HL      ; how much longer the new word is

    ; Is there room for another copy of the new word?
    LD BC,46
    ADD HL,BC
    BIT 7,H
    JR NZ,Enough
    LD BC,[StackEnd]
    ADD HL,BC
    JR C,Undo
    SBC HL,SP
    JR NC,Undo

    ; The new word gets the old one's link.
    Enough:
    LD HL,[Moved+Movement::OLD_CODE]
    PUSH HL
    DEC HL
    DEC HL
    LD B,[HL]
    DEC HL
    LD C,[HL]
    LD HL,[Moved+Movement::CODE_CHANGE]
    PUSH HL
    DEC HL
    DEC HL
    LD [HL],B
    DEC HL
    LD [HL],C
    POP HL
    ADD HL,DE
    POP BC
    AND A
    SBC HL,BC
    LD [Moved+Movement::CODE_CHANGE],HL

    ; Take the old word out, make room for the new one, and move it there.
    LD DE,[Moved+Movement::OLD_START]
    LD HL,[Moved+Movement::OLD_END]
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    PUSH DE
    PUSH BC
    CALL RemoveBytes
    LD HL,[Moved+Movement::GROWTH]
    POP BC
    ADD HL,BC                           ; the new word's length
    LD B,H
    LD C,L
    POP HL
    PUSH BC
    CALL MakeRoom
    EX DE,HL                            ; DE = the place for it
    LD HL,[Moved+Movement::NEW_START]
    LD BC,[Moved+Movement::GROWTH]
    ADD HL,BC                           ; where the new word is now
    POP BC
    PUSH BC
    PUSH HL
    LDIR
    POP DE
    POP BC
    CALL RemoveBytes
    CALL CorrectAddresses
    JP [IY]

    ; The new word goes back into the vocabulary.
    Undo:
    LD HL,[CurrentVocabulary]
    LD DE,[Moved+Movement::CODE_CHANGE] ; its code field, still
    DEC DE
    LD [HL],E
    INC HL
    LD [HL],D
    Error:
    RST $20
    .byte ErrorCode::CANNOT_REDEFINE
.endproc

;; Takes bytes out of the dictionary. What comes after them, the data stack too, moves down.
;; In: DE = the address; BC = how many
.proc RemoveBytes
    LD HL,[DictionaryEnd]
    AND A
    SBC HL,BC
    LD [DictionaryEnd],HL
    LD HL,[StackEnd]
    SBC HL,BC
    LD [StackEnd],HL
    SBC HL,DE                           ; what comes after them
    RET Z
    PUSH BC
    LD B,H
    LD C,L
    POP HL
    ADD HL,DE
    LDIR
    RET
.endproc

;; Corrects the addresses in <CurrentVocabulary> and <ContextVocabulary>, and those that the ROM knows of in the
;; dictionary, after words moved.
.proc CorrectAddresses
    LD BC,CurrentVocabulary
    CALL CorrectAddress
    CALL CorrectAddress                 ; <ContextVocabulary>
    LD BC,DictionaryStart
    ;; Corrects the addresses in the dictionary's words from one of them on.
    ;; In: BC = the start of the word's name
    CorrectWords:
    LD HL,[DictionaryEnd]
    SCF
    SBC HL,BC
    RET C                               ; that was the last
    SkipName:
    LD A,[BC]
    RLA
    INC BC
    JR NC,SkipName
    INC BC                              ; the length field
    INC BC
    CALL CorrectAddress                 ; the link
    INC BC                              ; the length of the name
    CALL CorrectAddress                 ; the code field
    CALL Dispatch::ByCode
    Case ListCode, List
    Case DefiningCode, WordWithAction
    Case CompilingCode, WordWithAction
    Case SetContext, VocabularyWord
    .word 0

    ; Another word's parameter field has no addresses that the ROM knows of, so skip it.
    LD HL,$10000-7                      ; the length field
    ADD HL,BC
    LD C,[HL]
    INC HL
    LD B,[HL]
    DEC HL
    ADD HL,BC
    LD B,H
    LD C,L
    JR CorrectWords
    WordWithAction:
    CALL CorrectAddress                 ; the code's or the word's address in the first cell
    List:
    CALL CorrectList
    JR CorrectWords
    VocabularyWord:
    CALL CorrectAddress                 ; the newest word
    INC BC                              ; the word with no name
    CALL CorrectAddress                 ; the way to the vocabulary before
    JR CorrectWords
    ;; Corrects the addresses in a list of words, up to its <Exit>.
    ;; In: BC = the list
    ;; Out: BC = after it
    CorrectList:
    CALL CorrectAddress
    LD HL,Exit
    AND A
    SBC HL,DE
    RET Z
    CALL SkipOperands
    JR CorrectList
.endproc

;; Corrects one address.
;; In: BC = where it is
;; Out: BC = after it; DE = the corrected address
.proc CorrectAddress
    LD A,[BC]
    LD E,A
    INC BC
    LD A,[BC]
    LD D,A
    DEC BC
    CALL TranslateAddress
    EX DE,HL
    LD A,E
    LD [BC],A
    INC BC
    LD A,D
    LD [BC],A
    INC BC
    RET
.endproc

;; Finds where something is after words moved.
;; In: DE = its address before
;; Out: HL = its address now
;; Keeps: BC
.proc TranslateAddress
    LD HL,[Moved+Movement::OLD_START]
    AND A
    SBC HL,DE
    LD H,D
    LD L,E
    RET NC                              ; it is before the word that changed
    LD HL,[Moved+Movement::OLD_END]
    SBC HL,DE
    JR NC,InOldWord
    LD HL,[Moved+Movement::NEW_START]
    SBC HL,DE
    JR C,InNewWord
    LD HL,[Moved+Movement::GROWTH]      ; it moved when the word grew
    ADD HL,DE
    RET
    InOldWord:
    LD HL,[Moved+Movement::OLD_CODE]
    SBC HL,DE
    LD HL,[Moved+Movement::NEW_ACTION]
    RET C                               ; in its parameter field: only the code or word of its first cell
    LD HL,[Moved+Movement::CODE_CHANGE]
    ADD HL,DE
    RET
    InNewWord:
    LD HL,[Moved+Movement::OLD_START]
    ADD HL,DE
    LD DE,[Moved+Movement::NEW_START]
    AND A
    SBC HL,DE
    RET
.endproc

;; Skips the operands of a word in a list.
;; In: DE = the word; BC = the place in the list after it
;; Out: BC = after the operands
.proc SkipOperands
    DEC DE

    ; Only a word that a compiling word puts there has bit 7 set here, in the high byte of the way to its name.
    LD A,[DE]
    RLA
    RET NC
    WithOperands:
    DEC DE
    DEC DE
    LD A,[DE]
    LD L,A
    LD H,0
    INC A                               ; $FF: the length is in the first two bytes
    JR NZ,Add
    LD A,[BC]
    LD L,A
    INC BC
    LD A,[BC]
    LD H,A
    INC BC
    Add:
    ADD HL,BC
    LD B,H
    LD C,L
    RET
.endproc

;; ( word -- address ). The address of a word's name.
.proc NameStart
    .word Code
    Code:
    RST $18
    EX DE,HL
    CALL GetExtent::ToName
    EX DE,HL
    RST $10
    JP [IY]
.endproc

;; Finds where a word begins and ends.
;; In: HL = the word
;; Out: HL = its start; DE = its end; BC = the first cell of its parameter field if that is the address of an action, or
;; 0
.proc GetExtent
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    CALL Dispatch::ByCode
    Case CompilingCode, WithAction
    Case DefiningCode, WithAction
    .word 0
    LD BC,0
    JR HaveAction
    WithAction:
    POP HL
    PUSH HL
    INC HL
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    HaveAction:
    POP HL
    PUSH HL
    DEC HL                              ; past the length of the name and the link
    DEC HL
    DEC HL
    DEC HL
    LD D,[HL]                           ; the length field, whose address and contents give the end
    DEC HL
    LD E,[HL]
    ADD HL,DE
    EX DE,HL
    POP HL
    ToName:
    DEC HL
    ;; Finds the start of a word's name.
    ;; In: HL = the address of the name's length
    ;; Out: HL = the name
    ;; Keeps: BC, DE
    FindName:
    LD A,H
    CP >SystemVariables
    LD A,[HL]
    RES RUNS_AT_ONCE_BIT,A
    JR C,SkipFields
    ADD A,2                             ; the RAM's words have a length field
    SkipFields:
    DEC HL
    DEC HL
    NextCharacter:
    DEC HL
    DEC A
    JR NZ,NextCharacter
    RET
.endproc

;; Goes to a routine by a table: <Dispatch::ByCode> is its entry.
.proc Dispatch
    INC HL
    PUSH HL
    ;; Goes to the entry for a word or code in the table after the `CALL`. A word 0 ends the table, and the program goes
    ;; on after it if there is no entry.
    ;; In: DE = the word
    ;; Keeps: BC, DE
    ByCode:
    POP HL
    LD A,[HL]
    INC HL
    PUSH HL
    LD H,[HL]
    LD L,A
    OR H
    RET Z                               ; the end: this returns to the 0's high byte, a `NOP` before what follows
    SBC HL,DE
    POP HL
    INC HL                              ; the distance to the entry's routine
    JR NZ,Dispatch
    PUSH DE
    LD D,0
    LD E,[HL]
    ADD HL,DE
    POP DE
    JP [HL]
.endproc

;; ( word -- ). Takes the vocabulary's newest word out of it, by making the one before it the newest.
.proc Unlink
    .word ListCode
    .word SubtractOne                   ; the length of the name
    .word SubtractTwo                   ; the link
    .word Fetch, Current, Fetch, Store, Exit
.endproc

;; Finds the word whose name follows in the typed line. It has to be in the RAM and not be `FORTH`.
;; Out: DE = the word
.proc FindInRam
    CALL Next
    .word FindWord, MachineCode
    RST $18
    LD HL,$10000-FirstWord
    ADD HL,DE
    RET C
    RST $20
    .byte ErrorCode::NOT_FOUND
.endproc

    Header "FORGET", Redefine

;; `FORGET` ( -- ). Drops the word whose name follows and all words after it.
.proc Forget
    .word Code
    Code:
    LD HL,[CurrentVocabulary]
    LD DE,[ContextVocabulary]
    AND A
    SBC HL,DE
    JP NZ,Redefine::Error
    CALL FindInRam
    LD HL,$10000-LENGTH_TO_CODE
    ADD HL,DE

    ; <Abort> drops it as a word that isn't finished.
    LD [NewestWord],HL
    SET INCOMPLETE,[IX+Flags-SystemVariables]
    RST $20
    .byte ErrorCode::NONE
.endproc
