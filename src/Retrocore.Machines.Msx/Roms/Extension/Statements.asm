; retrocore: style=strict

;; Finds the handlers of BASIC's statements for the devices, clock and screen that come here from the main ROM's hooks.

;; Runs `CALL`'s statements that this ROM has, those of the memory disk.
;; In: StatementName = the name, ending in 0, HL = the text after it
;; Out: carry = set if this ROM doesn't have the statement, carry = clear if it ran
.proc CallStatement
    EI
    LD DE,CallStatements
    PUSH HL
    LD HL,StatementName
    CALL FindWord
    POP HL
    RET C
    SCF
    RET NZ
    CALL JumpToHandler
    EI
    AND A
    RET
    ;; Goes on at DE. A `CALL` here calls the routine there.
    JumpToHandler:
    PUSH DE
    RET
.endproc

;; Names, each ending in 0 and followed by its handler; $FF ends them.
CallStatements:
    .asciiz "MEMINI"
    .word MeminiStatement
    .asciiz "MKILL"
    .word MkillStatement
    .asciiz "MNAME"
    .word MnameStatement
    .asciiz "MFILES"
    .word MfilesStatement
    .byte $FF

;; Runs `GET` and `PUT` for a word that this ROM knows: `TIME`, `DATE` and `KANJI`.
;; In: HL = the text after `GET` or `PUT`, B = 0 for `GET`, 1 for `PUT`
;; Out: carry = set for another word, with A and HL as they were, carry = clear if the statement ran
.proc GetOrPutStatement
    PUSH AF
    PUSH HL
    LD DE,GetOrPutWords
    CALL FindWord
    JR C,NotFound

    ; The hook's registers aren't needed any more. HL is at the word's last character.
    POP AF
    POP AF
    DEC HL
    CALL CallStatement::JumpToHandler
    AND A
    RET
    NotFound:
    POP HL
    POP AF
    SCF
    RET
.endproc

;; As <CallStatements>, but a word may be a token.
GetOrPutWords:
    .byte TOKEN_TIME,0
    .word GetTime
    .asciiz "DATE"
    .word GetDate
    .asciiz "KANJI"
    .word PutKanjiStatement
    .byte $FF

;; Finds the word at HL in a list.
;; In: DE = the list, HL = the text
;; Out: carry = set if it isn't there, with HL as it was; otherwise DE = its handler, HL = the text after the word, A =
;;   the character there
.proc FindWord
    PUSH HL
    LD A,[DE]
    INC A
    JR Z,NotFound
    CALL Compare
    JR Z,Found

    ; Go past the 0 and the handler.
    INC DE
    INC DE
    INC DE
    POP HL
    JR FindWord
    Found:
    LD A,[HL]
    EX [SP],HL
    EX DE,HL
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    AND A
    .byte $38                           ; JR C,n, never taken: skips the next byte
    NotFound:
    SCF
    POP HL
    RET
    ;; Compares the text at HL with the word at DE, and goes to the word's 0 if they differ.
    ;; Out: zero = set if they're the same
    Compare:
    LD A,[DE]
    OR A
    RET Z
    CP [HL]
    JR NZ,SkipWord
    INC DE
    INC HL
    JR Compare
    SkipWord:
    LD A,[DE]
    AND A
    INC DE
    JR NZ,SkipWord
    DEC DE
    DEC A
    RET
.endproc
