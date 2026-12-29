; retrocore: style=strict

;; The Z80's restarts, the start, `QUIT` and `ABORT`.

;; The Z80 starts here.
.proc Restart00
    DI
    LD HL,SystemVariables
    LD A,RAM_BLOCK_MASK
    JR FindMemoryEnd                    ; the rest is after the restarts
.endproc

;; Prints a character, for `RST $08`. It works in the other set of BC, DE and HL, so the caller's stay as they are. A
;; program's own <OutputRoutine> runs in that set too, and ends with `EXX` and `RET`.
;; In: A = the character
.proc Restart08
    EXX
    BIT TO_INPUT,[IX+Flags-SystemVariables]
    JP PrintCharacter
.endproc

;; Puts a number on the data stack, for `RST $10`.
;; In: DE = the number
;; Out: HL = <StackEnd>, after it
.proc Restart10
    LD HL,[StackEnd]
    LD [HL],E
    INC HL
    JP PushFromDE
.endproc

;; Takes a number off the data stack, for `RST $18`.
;; Out: DE = the number; HL = <StackEnd>, where it was
.proc Restart18
    LD HL,[StackEnd]
    DEC HL
    LD D,[HL]
    JP PopToDE
.endproc

;; Stops with an error, for `RST $20`. The code follows, an <ErrorCode>.
.proc Restart20
    POP HL
    LD A,[HL]
    LD [ErrorNumber],A
    JP Abort::Code
.endproc

;; Goes on with the start: looks for the end of RAM.
;; In: HL = <SystemVariables>; A = <RAM_BLOCK_MASK>
;; Out: HL = <InitialVariables>
.proc FindMemoryEnd
    INC H
    LD [HL],A                           ; what A is doesn't matter, only whether it stays there
    CP [HL]
    JR Z,FindMemoryEnd
    AND H                               ; RAM comes in blocks of 1 KB
    LD H,A
    LD [MemoryEnd],HL
    LD SP,HL
    LD HL,InitialVariables
    JR Start
.endproc

;; The interrupt, 50 times a second.
.proc Restart38
    JP Interrupt
.endproc

;; Fills the variables and the characters, and goes to <Quit>.
;; In: HL = <InitialVariables>
.proc Start
    LD DE,InputBuffer
    LD BC,INITIAL_SIZE
    LDIR
    LD IX,SystemVariables
    LD IY,CheckStack::CheckedNext
    CALL ClearPrinted
    XOR A

    ; Below <INPUT_END> is the line that is typed. The byte there always is a 0, which ends it.
    LD [INPUT_END],A

    ; The mosaic characters: bits 0 to 2 of a code are the quarters at the top right, the top left and the bottom right.
    LD HL,CharacterShapes
    NextMosaicRow:
    LD A,L
    AND $BF                             ; the same 8 again from $40 on, and so on
    RRCA
    RRCA
    RRCA
    JR NC,HaveQuarters                  ; the upper four rows
    RRCA
    RRCA
    HaveQuarters:
    RRCA
    LD B,A
    SBC A,A                             ; the right quarter, and then the left
    RR B
    LD B,A
    SBC A,A
    XOR B
    AND LEFT_HALF
    XOR B
    LD [HL],A
    INC L
    JR NZ,NextMosaicRow

    ; The others, from the last one down. Their top rows are 0 and not in the ROM, and neither are some bottom rows.
    LD DE,CharacterShapes+$3FF
    LD HL,Unused-1
    LD BC,CHARACTER_ROWS
    LDDR                                ; the copyright sign has all 8
    EX DE,HL
    LD A,COPYRIGHT-' '
    NextCharacter:
    LD C,CHARACTER_ROWS-1
    BIT 5,A                             ; bit 5 is 0 for $20 to $3E and for $5F to $7E
    JR Z,CopyRows
    LD [HL],B                           ; a bottom row
    DEC HL
    DEC C
    CopyRows:
    EX DE,HL
    LDDR
    EX DE,HL
    LD [HL],B                           ; the top row
    DEC HL
    DEC A
    JR NZ,NextCharacter
    IM 1
    JR Quit::Code
.endproc

    Header "QUIT"

;; `QUIT` ( -- ). Clears the return stack, and takes lines from the keyboard for good.
.proc Quit
    .word Code
    Code:
    LD SP,[MemoryEnd]
    EI
    JP MainLoop
.endproc

    Header "ABORT", Quit

;; `ABORT` ( -- ). Clears the stacks and what isn't finished, prints the error that <ErrorNumber> has, and goes to
;; <Quit>.
.proc Abort
    .word Code
    Code:
    PUSH IY
    LD IY,Next
    LD HL,[DictionaryEnd]               ; the data stack is empty
    LD [StackEnd],HL
    LD HL,Flags
    LD A,[HL]
    AND ~((1<<INCOMPLETE)|(1<<TO_INPUT)|(1<<COMPILING)) & $FF
    BIT INCOMPLETE,[HL]
    LD [HL],A
    JR Z,PrintError

    ; Take the word that isn't finished out of the vocabulary and the dictionary.
    CALL Next
    .word Newest, Fetch
    Byte LENGTH_TO_CODE                 ; from the length field to the code field
    .word Add, Dup, Unlink, NameStart
    Number DictionaryEnd
    .word Store, MachineCode
    PrintError:
    BIT NO_ERROR,[IX+ErrorNumber-SystemVariables]
    JR NZ,ClearStack
    CALL PrintInline
    Text "ERROR"
    CALL Next
    Number ErrorNumber
    .word FetchByte, PrintInteger, NewLine, MachineCode
    LD [IX+ErrorNumber-SystemVariables],ErrorCode::NONE
    ClearStack:
    LD HL,[DictionaryEnd]
    LD BC,STACK_GAP
    ADD HL,BC
    LD [StackEnd],HL
    POP IY
    JR Quit::Code
.endproc

;; What the variables from <InputBuffer> on have at the start, with the word `FORTH`, which is the vocabulary.
InitialVariables:
    .word INPUT_LINE                    ; <InputBuffer>
    .byte 0, 0                          ; <LastKey>, <KeyDelay>
    .byte 0                             ; <InputState>
    .word 0                             ; <OutputRoutine>
    .word 0, 0                          ; <FrameCounter>
    .byte 0, 0                          ; <PlotX>, <PlotY>
    .word ForthVocabulary               ; <CurrentVocabulary>
    .word ForthVocabulary               ; <ContextVocabulary>
    .word ForthVocabulary + 3           ; <VocabularyLink>
    .word FirstWord                     ; <DictionaryEnd>
    .word ForthVocabulary - 7           ; <NewestWord>
    .word FirstWord + STACK_GAP         ; <StackEnd>
    .byte ErrorCode::NONE               ; <ErrorNumber>
    .byte 0                             ; <Flags>
    .byte 10                            ; <NumberBase>

    ; `FORTH`, whose length field is empty. The word before it is the ROM's last.
    Text "FORTH"
    .word 0
    .word LastWord
    .byte .strlen("FORTH")
    .word SetContext
    .word ForthVocabulary - 3           ; the newest word: this one
    .byte 0
    .word 0                             ; there is no other vocabulary
