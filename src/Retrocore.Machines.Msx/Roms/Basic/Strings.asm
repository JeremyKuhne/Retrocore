; retrocore: style=strict

;; Strings: comparing, the string functions, temporaries, and string space and its collection.

;; A string is a descriptor of 3 bytes, its length and its address. A result's descriptor is in one of the 10
;; <TemporaryDescriptors>, and <Accumulator>+2 points to it. Its text goes below <StringsBottom>, down towards the
;; stack; when there is no room, the strings still in use are moved up together.

;; Compares the string on the stack with the string in the <Accumulator>, for the relational operators.
;;
;; It frees both strings first. The evaluator stacks this routine's address, so it is entered by a return.
;;
;; In: Accumulator = the right string's descriptor, the stack = the left string's descriptor, then the return address
;; Out: A = 0 if equal, 1 if the left string is less, $FF if greater
;; Also: STRCMP (GWBAS)
.proc CompareStrings
    CALL FreeStringOperand              ; HL = the right string's descriptor
    LD A,[HL]                           ; A = its length
    INC HL
    LD C,[HL]                           ; BC = its text
    INC HL
    LD B,[HL]
    POP DE                              ; DE = the left string's descriptor
    PUSH BC
    PUSH AF
    CALL FreeString                     ; HL = the left string's descriptor
    POP AF
    LD D,A                              ; D = the right string's length
    LD E,[HL]                           ; E = the left string's length
    INC HL
    LD C,[HL]                           ; BC = the left string's text
    INC HL
    LD B,[HL]
    POP HL                              ; HL = the right string's text
.endproc

;; Compares two strings a character at a time, the shorter being less when one starts the other.
;;
;; In: BC, E = the left string's text and length, HL, D = the right string's
;; Out: A = 0 if equal, 1 if the left string is less, $FF if greater
;; Also: CSLOOP (GWBAS)
.proc CompareStringText
    LD A,E
    OR D
    RET Z                               ; both ended: equal
    LD A,D
    SUB 1
    RET C                               ; the right one ended first: A = $FF
    XOR A
    CP E
    INC A
    RET NC                              ; the left one ended first: A = 1
    DEC D
    DEC E
    LD A,[BC]
    INC BC
    CP [HL]
    INC HL
    JR Z,CompareStringText
    CCF                                 ; carry for the larger character
    JP GetFloatSign::OfCarry
.endproc

;; The OCT$ function: gives a number in octal.
.proc OctFunction
    CALL FormatOctal                    ; the digits, in <NumberBuffer>
    JR StrFunction::FromText
.endproc

;; The HEX$ function: gives a number in hexadecimal.
.proc HexFunction
    CALL FormatHex                      ; the digits, in <NumberBuffer>
    JR StrFunction::FromText
.endproc

;; The BIN$ function: gives a number in binary.
.proc BinFunction
    CALL FormatBinary                   ; the digits, in <NumberBuffer>
    JR StrFunction::FromText
.endproc

;; The STR$ function: gives a number as the text PRINT would show.
;;
;; The text is made a temporary by <ScanString>, freed again, and copied into string space by <CopyString>, which returns
;; to <StoreOneCharacter::Finish> to make the copy the result.
;;
;; In: Accumulator = the number
;; Out: Accumulator = the result's descriptor, ValueType = 3 (a string)
;; Entry: FromText = with the text at HL
.proc StrFunction
    CALL FormatNumber                   ; HL = the text, ending in a zero
    FromText:
    CALL ScanString
    CALL FreeAccumulatorString          ; HL = the literal's descriptor, freed
    LD BC,StoreOneCharacter::Finish     ; where CopyString returns: makes the copy the result
    PUSH BC
.endproc

;; Copies the string whose descriptor HL points at into new string space.
;;
;; In: HL = the descriptor
;; Out: DE = <NewDescriptor>, holding the copy's descriptor
;; Also: STRCPY (GWBAS)
.proc CopyString
    LD A,[HL]                           ; A = the length
    INC HL
    PUSH HL
    CALL ReserveSpace                   ; DE = space for the copy
    POP HL
    LD C,[HL]                           ; BC = the original's characters
    INC HL
    LD B,[HL]
    CALL SetNewDescriptor               ; NewDescriptor = the copy's descriptor
    PUSH HL
    LD L,A                              ; L = the count to move
    CALL CopyTextBytes
    POP DE                              ; DE = NewDescriptor
    RET
.endproc

;; Makes room for a one-character string, for `CHR$` and `INKEY$`.
;;
;; Out: A = 1, DE = the string's space, HL = <NewDescriptor>, which describes it
;; See: <ReserveString>
;; Also: STRIN1 (GWBAS)
.proc ReserveOneCharacter
    LD A,1
.endproc

;; Takes A bytes of string space and describes them in <NewDescriptor>.
;;
;; In: A = the length
;; Out: DE = the space, HL = <NewDescriptor>, which describes it
;; Errors: Out of string space
;; Also: STRINI (GWBAS)
.proc ReserveString
    CALL ReserveSpace
.endproc

;; Stores the length in A and the address in DE as the descriptor in <NewDescriptor>.
;;
;; In: A = the length, DE = the string's address
;; Out: HL = <NewDescriptor>
;; Keeps: A, BC, DE
;; Also: STRAD2 (GWBAS)
.proc SetNewDescriptor
    LD HL,NewDescriptor
    PUSH HL
    LD [HL],A                           ; the length
    INC HL
    LD [HL],E                           ; and the address
    INC HL
    LD [HL],D
    POP HL
    RET
.endproc

;; Makes the text at HL, up to a zero or a quotation mark, a temporary string.
;;
;; The text is described in <NewDescriptor> and <MakeTemporary> copies it to a temporary. A closing quotation mark is
;; skipped; an unquoted string that ends at a comma, as INPUT and `READ` scan them, drops its trailing spaces.
;;
;; In: HL = the text
;; Out: HL = the text after the string, A = the character there (flags not set from it), Accumulator = the
;;   temporary's descriptor, ValueType = 3 (a string)
;; Errors: String formula too complex
;; Entry: AfterCharacter = the text at HL+1, UntilB = the text at HL+1, ending at a zero or the character in B,
;;   UntilBOrD = the text at HL+1, ending at a zero or the characters in B and D
;; Also: STRLIT (GWBAS)
.proc ScanString
    DEC HL

    ;; Also: STRLTI (GWBAS)
    AfterCharacter:
    LD B,$22                            ; ends at a quotation mark

    ;; Also: STRLT3 (GWBAS)
    UntilB:
    LD D,B                              ; and only that

    ;; Also: STRLT2 (GWBAS)
    UntilBOrD:
    PUSH HL                             ; the start, less one
    LD C,$FF                            ; C counts the characters

    ;; Also: STRGET (GWBAS)
    NextCharacter:
    INC HL
    LD A,[HL]
    INC C
    OR A
    JR Z,Ended
    CP D
    JR Z,Ended
    CP B
    JR NZ,NextCharacter

    ;; Also: STRFIN (GWBAS)
    Ended:
    CP '"'                              ; skip a closing quotation mark
    CALL Z,GetNextCharacter
    EX [SP],HL                          ; the text pointer for MakeTemporary, HL = the start, less one
    INC HL
    EX DE,HL                            ; DE = the string's address
    LD A,C                              ; A = its length
    CALL SetNewDescriptor
.endproc

;; Copies the descriptor in <NewDescriptor> to the next free temporary and makes it the result, a string.
;;
;; It is jumped to, not called, with the text pointer pushed on the stack, which it pops into HL; it returns
;; to the address under that.
;;
;; In: SP = at the text pointer, then the return address
;; Out: HL = the text pointer, A = the character there, Accumulator = the temporary's descriptor, ValueType = 3
;;   (a string)
;; Errors: String formula too complex, when the ten temporaries are all in use
;; Entry: FromDe = copies the descriptor at DE instead, and returns DE in HL
;; Also: PUTNEW (GWBAS)
.proc MakeTemporary
    LD DE,NewDescriptor
    .byte $3E                           ; LD A,n: skips the next byte
    FromDe:
    PUSH DE
    LD HL,[TemporaryPointer]            ; HL = the next free temporary
    LD [Accumulator+2],HL               ; Accumulator+2 points at it
    LD A,3                              ; a string
    LD [ValueType],A
    CALL CopyNumber                     ; copy the descriptor there, HL = past it
    LD DE,NewDescriptor+3               ; past <NewDescriptor>, which follows the temporaries: none was free
    RST $20                             ; CompareHlDe
    LD [TemporaryPointer],HL
    POP HL
    LD A,[HL]
    RET NZ
    LD DE,16                            ; String formula too complex
    JP ReportError
.endproc

;; Prints the text at HL+1, up to a zero or a quotation mark.
;;
;; In: HL = the text, less one
;; See: <PrintText>
;; Also: STROUI (GWBAS)
.proc PrintTextAfter
    INC HL
.endproc

;; Prints the text at HL, up to a zero or a quotation mark.
;;
;; The text is made a temporary string by <ScanString> and printed by <PrintStringValue>.
;;
;; In: HL = the text
;; Errors: String formula too complex
;; Also: STROUT (GWBAS)
.proc PrintText
    CALL ScanString
.endproc

;; Prints the string in the <Accumulator>, freeing its temporary.
;;
;; In: Accumulator = the descriptor
;; Entry: NextCharacter = prints D-1 characters from BC
;; Also: STRPRT (GWBAS)
.proc PrintStringValue
    CALL FreeAccumulatorString
    CALL LoadBcde::LoadDcb              ; D = the length, BC = the characters
    INC D                               ; for the DEC that tests for none

    ;; Also: STRPR2 (GWBAS)
    NextCharacter:
    DEC D
    RET Z
    LD A,[BC]
    RST $18                             ; PrintCharacter
    CP $0D                              ; after a carriage return, the column is 0
    CALL Z,ResetColumn
    INC BC
    JR NextCharacter
.endproc

;; Takes A bytes of string space, below <StringsBottom>, collecting garbage if they don't fit.
;;
;; Remarks: the zero flag on the stack says whether it has collected yet. A failed first try calls <CollectOrFail> and
;; comes back to <ReserveSpace::Retry> with zero set; a second failure is the error.
;;
;; In: A = the length
;; Out: DE = the space, A = the length
;; Errors: Out of string space
;; Entry: Retry = the retry after collecting, with the length and zero on the stack
;; Also: GETSPA (GWBAS)
.proc ReserveSpace
    OR A                                ; zero clear: not collected yet (a length of 0 always fits)
        .byte $0E ; LD C,n: skips the next byte
    Retry:
        POP AF ; the length, and zero once it has collected
    PUSH AF                             ; the length and the collected flag
    LD HL,[StackTop]
    EX DE,HL
    LD HL,[StringsBottom]
    CPL                                 ; BC = -length-1
    LD C,A
    LD B,$FF
    ADD HL,BC
    INC HL                              ; HL = StringsBottom - length
    RST $20                             ; CompareHlDe
    JR C,CollectOrFail
    LD [StringsBottom],HL
    INC HL
    EX DE,HL                            ; DE = the space, just above the new StringsBottom
.endproc

;; Pops AF and returns.
;;
;; Out: AF = the word on the stack
;; Also: PPSWRT (GWBAS)
.proc PopAfAndReturn
    POP AF
    RET
.endproc

;; Collects garbage for <ReserveSpace>, or gives Out of string space if it already has.
;;
;; In: SP = at the length and <ReserveSpace>'s flag
;; Errors: Out of string space
;; Also: GARBAG (GWBAS)
.proc CollectOrFail
    POP AF
    LD DE,14                            ; Out of string space
    JP Z,ReportError                    ; collected already
    CP A                                ; zero = set: it has collected
    PUSH AF
    LD BC,ReserveSpace::Retry           ; then try again
    PUSH BC
.endproc

;; Compacts string space: moves every string in use up to <MemoryTop>, leaving the free space below <StringsBottom>.
;;
;; Remarks: each pass looks through the string temporaries, the simple variables, the DEF FN parameter blocks chained
;; from <ParameterPrevious> and the string arrays for the string highest below <StringsBottom>, keeping the best so far
;; and its descriptor on the stack (<CheckDescriptor>). <MoveHighestString> moves that string up to <StringsBottom>,
;; points its descriptor at it, and starts another pass with <StringsBottom> below it. Strings below <ArraysEnd>, in
;; the program's text, are left alone. The pass that finds none ends the collection.
;;
;; Out: StringsBottom = the bottom of the strings in use
;; Also: GARBA2 (GWBAS)
.proc CollectGarbage
    LD HL,[MemoryTop]                   ; nothing in use above the top yet

    ;; Also: FNDVAR (GWBAS)
    NextPass:
    LD [StringsBottom],HL
    LD HL,0                             ; no string found yet this pass
    PUSH HL
    LD HL,[ArraysEnd]                   ; only strings above the arrays move, not those in the program
    PUSH HL
    LD HL,TemporaryDescriptors
    CheckTemporary:
    LD DE,[TemporaryPointer]
    RST $20                             ; CompareHlDe
    LD BC,CheckTemporary                ; where <CheckDescriptor> returns
    JP NZ,CheckAndContinue
    LD HL,ParameterPrevious             ; the parameter blocks' chain starts there
    LD [Scratch9],HL
    LD HL,[ArraysStart]                 ; the simple variables end at the arrays
    LD [SearchEnd],HL
    LD HL,[VariablesStart]
    CheckVariable:
    LD DE,[SearchEnd]
    RST $20                             ; CompareHlDe
    JR Z,NextBlock
    LD A,[HL]                           ; A = the type, the value's length
    INC HL                              ; skip the type and the name's two characters
    INC HL
    INC HL
    CP 3
    JR NZ,SkipValue
    CALL CheckDescriptor
    XOR A                               ; CheckDescriptor has passed the descriptor already

    ;; Also: SKPVAR (GWBAS)
    SkipValue:
    LD E,A
    LD D,0
    ADD HL,DE
    JR CheckVariable

    ;; Also: ARYVAR (GWBAS)
    NextBlock:
    LD HL,[Scratch9]                    ; the next parameter block in the chain
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    LD HL,[ArraysStart]
    JR Z,NextArray
    EX DE,HL
    LD [Scratch9],HL
    INC HL                              ; skip the link
    INC HL
    LD E,[HL]                           ; DE = the block's length
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    ADD HL,DE                           ; its end
    LD [SearchEnd],HL
    EX DE,HL                            ; and its variables, like the simple ones
    JR CheckVariable

    ;; Also: ARYVA2 (GWBAS)
    SkipArray:
    POP BC                              ; drop the pointer to the dimensions
    NextArray:
    LD DE,[ArraysEnd]
    RST $20                             ; CompareHlDe
    JP Z,MoveHighestString
    LD A,[HL]                           ; A = the type
    INC HL
    CALL LoadBcde
    PUSH HL
    ADD HL,BC                           ; HL = the next array
    CP 3                                ; a string array?
    JR NZ,SkipArray
    LD [Scratch8],HL
    POP HL
    LD C,[HL]                           ; skip the number of dimensions and their sizes
    LD B,0
    ADD HL,BC
    ADD HL,BC
    INC HL

    ;; Copies the next string of a string array, until <Scratch3>, its end.
    ;; Also: CAYSTR (GWBAS)
    NextElement:
    EX DE,HL
    LD HL,[Scratch8]
    EX DE,HL
    RST $20                             ; the array's last element done?
    JR Z,NextArray
    LD BC,NextElement                   ; where <CheckDescriptor> returns

    ;; Also: DVAR2 (GWBAS)
    CheckAndContinue:
    PUSH BC
.endproc

;; Checks the string descriptor at HL during garbage collection: keeps it if its string is the highest yet.
;;
;; Remarks: called with two words under its return address, the highest string address so far and the
;; descriptor's end that goes with it. A string above <StringsBottom> has been moved already.
;;
;; In: HL = the descriptor
;; Out: HL = past the descriptor
;; Also: DVARS (GWBAS)
.proc CheckDescriptor
    XOR A
    OR [HL]                             ; A = the length
    INC HL
    LD E,[HL]                           ; DE = the string's address
    INC HL
    LD D,[HL]
    INC HL
    RET Z                               ; an empty string has no space
    LD B,H
    LD C,L
    LD HL,[StringsBottom]
    RST $20                             ; CompareHlDe
    LD H,B
    LD L,C
    RET C                               ; moved already
    POP HL                              ; the return address
    EX [SP],HL                          ; HL = the highest so far
    RST $20                             ; CompareHlDe
    EX [SP],HL
    PUSH HL
    LD H,B
    LD L,C
    RET NC                              ; not higher
    POP BC                              ; the return address
    POP AF                              ; drop the old best
    POP AF
    PUSH HL                             ; the descriptor's end
    PUSH DE                             ; and its string, the new best
    PUSH BC
    RET
.endproc

;; Ends a pass of garbage collection: moves the highest string found up to <StringsBottom>, then starts the next pass.
;;
;; In: SP = at the highest string's address, then the end of its descriptor (zero if none was found)
;; Also: GRBPAS (GWBAS)
.proc MoveHighestString
    POP DE
    POP HL
    LD A,H
    OR L
    RET Z                               ; none: the collection is done
    DEC HL
    LD B,[HL]                           ; BC = the string's address
    DEC HL
    LD C,[HL]
    PUSH HL                             ; where the address goes back
    DEC HL
    LD L,[HL]                           ; HL = the length
    LD H,0
    ADD HL,BC
    LD D,B                              ; DE = the string's start
    LD E,C
    DEC HL
    LD B,H                              ; BC = its last character
    LD C,L
    LD HL,[StringsBottom]
    CALL MoveBlockUp                    ; move it up to end at StringsBottom, BC = its new start
    POP HL
    LD [HL],C                           ; the descriptor's new address
    INC HL
    LD [HL],B
    LD H,B
    LD L,C
    DEC HL                              ; StringsBottom goes below it
    JP CollectGarbage::NextPass
.endproc

;; Joins the string in the <Accumulator> and the string operand after the + at HL, for the evaluator.
;;
;; The result is built in <NewDescriptor> and made a temporary by <MakeTemporary>, which returns into the evaluator at
;; <ContinueExpression>.
;;
;; In: Accumulator = the first string's descriptor, HL = the text at the +, B = the pending operator's precedence
;; Out: Accumulator = the joined string's descriptor
;; Errors: String too long, Type mismatch, String formula too complex, Out of string space
;; Also: CAT (GWBAS)
.proc JoinStrings
    PUSH BC                             ; keep the pending precedence
    PUSH HL
    LD HL,[Accumulator+2]
    EX [SP],HL                          ; stack the first string's descriptor
    CALL EvaluateOperand                ; the second operand
    EX [SP],HL                          ; stack the text pointer, HL = the first's descriptor
    CALL CheckString                    ; the second must be a string
    LD A,[HL]
    PUSH HL
    LD HL,[Accumulator+2]               ; the second's descriptor
    PUSH HL
    ADD A,[HL]                          ; A = the two lengths
    LD DE,15                            ; String too long
    JP C,ReportError
    CALL ReserveString
    POP DE
    CALL FreeString                     ; free the second
    EX [SP],HL
    CALL FreeStringAtHl                 ; and the first
    PUSH HL
    LD HL,[NewDescriptor+1]             ; DE = the new space
    EX DE,HL
    CALL CopyStackedString              ; the first string
    CALL CopyStackedString              ; and the second after it
    LD HL,ContinueExpression            ; where <MakeTemporary> returns
    EX [SP],HL
    PUSH HL
    JP MakeTemporary
.endproc

;; Copies the string whose descriptor is on the stack, under the return address, to DE.
;;
;; In: DE = where it goes, SP = at the descriptor
;; Out: DE = past the copy
;; Also: MOVINS (GWBAS)
.proc CopyStackedString
    POP HL
    EX [SP],HL                          ; HL = the descriptor
    LD A,[HL]
    INC HL
    LD C,[HL]                           ; BC = its characters
    INC HL
    LD B,[HL]
    LD L,A
.endproc

;; Copies L bytes from BC to DE.
;;
;; In: BC = from, DE = to, L = the count
;; Out: BC, DE = past the bytes, L = 0
;; Keeps: H
;; Also: MOVSTR (GWBAS)
.proc CopyTextBytes
    INC L                               ; for the DEC that tests for none

    ;; Also: MOVLP (GWBAS)
    NextByte:
    DEC L
    RET Z
    LD A,[BC]
    LD [DE],A
    INC BC
    INC DE
    JR NextByte
.endproc

;; Checks that the <Accumulator> holds a string and frees it if it is a temporary.
;;
;; In: Accumulator = the descriptor
;; Out: HL = the descriptor
;; Errors: Type mismatch
;; See: <FreeString>
;; Also: FRESTR (GWBAS)
.proc FreeStringOperand
    CALL CheckString
.endproc

;; Frees the string in the <Accumulator> if it is the last temporary.
;;
;; In: Accumulator = the descriptor
;; Out: HL = the descriptor
;; See: <FreeString>
;; Also: FREFAC (GWBAS)
.proc FreeAccumulatorString
    LD HL,[Accumulator+2]
.endproc

;; Frees the string whose descriptor HL points at, if it is the last temporary.
;;
;; In: HL = the descriptor
;; Out: HL = the descriptor
;; See: <FreeString>
;; Also: FRETM2 (GWBAS)
.proc FreeStringAtHl
    EX DE,HL
.endproc

;; Frees the string whose descriptor DE points at if it is the last temporary, and its space if it is lowest.
;;
;; The descriptor still describes the string, so the caller can use it until it takes more string space.
;;
;; In: DE = the descriptor
;; Out: HL = the descriptor
;; Also: FRETMP (GWBAS)
.proc FreeString
    CALL FreeTemporary
    EX DE,HL
    RET NZ                              ; not the last temporary
    PUSH DE
    LD D,B                              ; DE = the string's address, less one
    LD E,C
    DEC DE
    LD C,[HL]                           ; C = its length
    LD HL,[StringsBottom]
    RST $20                             ; the lowest string?
    JR NZ,NotLowest
    LD B,A                              ; A = 0 after the match: BC = the length
    ADD HL,BC
    LD [StringsBottom],HL               ; give its space back

    ;; Also: NOTLST (GWBAS)
    NotLowest:
    POP HL
    RET
.endproc

;; Gives the last temporary back if DE points at it.
;;
;; In: DE = the descriptor
;; Out: zero = set if it was the last temporary and is free, BC = the last temporary's string address,
;;   HL = the last temporary
;; Keeps: DE
;; Also: FRETMS (GWBAS)
.proc FreeTemporary
    CALL HookFreeTemporary
    LD HL,[TemporaryPointer]
    DEC HL
    LD B,[HL]                           ; BC = the last temporary's address
    DEC HL
    LD C,[HL]
    DEC HL
    RST $20                             ; CompareHlDe
    RET NZ
    LD [TemporaryPointer],HL
    RET
.endproc

;; Runs LEN, giving the length of the string argument.
;;
;; In: Accumulator = the argument's descriptor
;; Out: Accumulator = the length, an integer
;; Also: LEN (GWBAS)
.proc LenFunction
    LD BC,ReturnByte                    ; the result, from A
    PUSH BC                             ; give A as the result
.endproc

;; Frees the string argument and gets its length.
;;
;; In: Accumulator = the descriptor
;; Out: A = the length, zero = an empty string, D = 0, HL = the descriptor
;; Errors: Type mismatch
;; Also: LEN1 (GWBAS)
.proc FreeAndGetLength
    CALL FreeStringOperand
    XOR A
    LD D,A                              ; D = 0, for VAL's DE = the length
    LD A,[HL]
    OR A
    RET
.endproc

;; Runs ASC, giving the code of the string argument's first character.
;;
;; In: Accumulator = the argument's descriptor
;; Out: Accumulator = the code, an integer
;; Errors: Illegal function call, for an empty string
;; Also: ASC (GWBAS)
.proc AscFunction
    LD BC,ReturnByte                    ; the result, from A
    PUSH BC                             ; give A as the result
.endproc

;; Gets the first character of the string argument, freeing it.
;;
;; In: Accumulator = the descriptor
;; Out: A = the character, DE = the string's characters, HL = the descriptor's address field + 1
;; Errors: Illegal function call, for an empty string
;; Also: ASC2 (GWBAS)
.proc GetFirstCharacter
    CALL FreeAndGetLength
    JP Z,IllegalFunctionCall            ; an empty string
    INC HL
    LD E,[HL]                           ; DE = the characters
    INC HL
    LD D,[HL]
    LD A,[DE]
    RET
.endproc

;; Runs `CHR$`, giving the one-character string of the code in the <Accumulator>.
;;
;; In: Accumulator = the code, 0 to 255
;; Out: Accumulator = the result's temporary descriptor, ValueType = 3 (a string)
;; Errors: Illegal function call
.proc ChrFunction
    CALL ReserveOneCharacter
    CALL ConvertToByte                  ; E = the code
.endproc

;; Stores the character in E as the one-character string described in <NewDescriptor> and makes that the result.
;;
;; In: E = the character, NewDescriptor = the string, SP = at a word to drop, then the text pointer
;; Out: Accumulator = the result's temporary descriptor, ValueType = 3 (a string)
;; Entry: Finish = only drops the word and makes <NewDescriptor> the result
;; Also: SETSTR (GWBAS)
.proc StoreOneCharacter
    LD HL,[NewDescriptor+1]             ; the string's space
    LD [HL],E

    ;; Also: FINBCK (GWBAS)
    Finish:
    POP BC                              ; drop the return address: MakeTemporary pops the text
    JP MakeTemporary
.endproc

;; The STRING$ function: gives a character, by its code or as a string's first, a number of times.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the result's descriptor, ValueType = 3 (a string), HL = the text after the ")"
;; Errors: Syntax error, Illegal function call, Out of string space
.proc StringFunction
    RST $10                             ; skip the token
    RST $08                             ; CheckNextCharacter
    .byte '('
    CALL EvaluateByte                   ; E = the count
    PUSH DE
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateExpression             ; the character
    RST $08                             ; CheckNextCharacter
    .byte ')'
    EX [SP],HL                          ; stack the text pointer, HL = the count
    PUSH HL
    RST $28                             ; zero = a string
    JR Z,FromString
    CALL ConvertToByte                  ; A = the code
    JR Fill

    ;; Also: STRSTR (GWBAS)
    FromString:
    CALL GetFirstCharacter              ; A = the string's first character

    ;; Also: CALSPA (GWBAS)
    Fill:
    POP DE                              ; E = the count
    CALL SpaceFunction::Fill            ; the return address is dropped, so this doesn't come back
.endproc

;; The SPACE$ function: gives a string of spaces.
;;
;; In: Accumulator = the count, 0 to 255
;; Out: Accumulator = the result's descriptor, ValueType = 3 (a string)
;; Errors: Illegal function call, Out of string space
;; Entry: Fill = E copies of the character in A, for STRING$
.proc SpaceFunction
    CALL ConvertToByte                  ; E = the count
    LD A,' '

    ;; Also: SPACE2 (GWBAS)
    Fill:
    PUSH AF
    LD A,E
    CALL ReserveString                  ; a string of E characters
    LD B,A                              ; B = the count
    POP AF
    INC B                               ; none?
    DEC B
    JR Z,StoreOneCharacter::Finish
    LD HL,[NewDescriptor+1]             ; the string's space
    NextCharacter:
    LD [HL],A
    INC HL
    DJNZ NextCharacter
    JR StoreOneCharacter::Finish
.endproc

;; The LEFT$ function: gives a string's first characters.
;;
;; In: DE = the text, at the ")", the stack = the count (in E), the string's descriptor, then the return address
;; Out: Accumulator = the result's descriptor, ValueType = 3 (a string)
;; Entry: FromOffset = for RIGHT$, with the offset of the first character in A, FromDescriptor = for PRINT USING, with
;;   the descriptor in HL, the count in B and the offset in C, HaveText = for MID$, with the text already on the stack
.proc LeftFunction
    CALL ReadLeftRightArguments
    XOR A                               ; from the first character

    ;; Also: LEFT3 (GWBAS)
    FromOffset:
    EX [SP],HL                          ; stack the text pointer, HL = the descriptor
    LD C,A                              ; C = the offset
    .byte $3E                           ; LD A,n: skips the next byte
    FromDescriptor:
    PUSH HL

    ;; Also: LEFT2 (GWBAS)
    HaveText:
    PUSH HL                             ; the descriptor, for FreeString
    LD A,[HL]                           ; A = the length
    CP B
    JR C,AllOfIt
    LD A,B
    .byte $11                           ; LD DE,nn: skips the next two bytes
    AllOfIt:
    LD C,0                              ; no more than the string has: from its start
    PUSH BC
    CALL ReserveSpace                   ; DE = the space for A characters
    POP BC
    POP HL
    PUSH HL
    INC HL
    LD B,[HL]                           ; HL = the string's characters
    INC HL
    LD H,[HL]
    LD L,B
    LD B,0
    ADD HL,BC                           ; from the offset
    LD B,H
    LD C,L
    CALL SetNewDescriptor               ; NewDescriptor = the result
    LD L,A
    CALL CopyTextBytes
    POP DE                              ; free the argument
    CALL FreeString
    JP MakeTemporary
.endproc

;; The RIGHT$ function: gives a string's last characters.
;;
;; In: DE = the text, at the ")", the stack = the count (in E), the string's descriptor, then the return address
;; Out: Accumulator = the result's descriptor, ValueType = 3 (a string)
.proc RightFunction
    CALL ReadLeftRightArguments
    POP DE                              ; DE = the descriptor
    PUSH DE
    LD A,[DE]
    SUB B                               ; the offset: the length less the count
    JR LeftFunction::FromOffset
.endproc

;; The MID$ function: gives characters from the middle of a string.
;;
;; Without a count, or with one past the end, it gives the rest of the string; with a start past the end, an empty string.
;; It returns to <LeftFunction::HaveText> with the count and offset in B and C.
;;
;; In: DE = the text, after the start, the stack = the start (in E), the string's descriptor, then the return address
;; Out: Accumulator = the result's descriptor, ValueType = 3 (a string)
;; Errors: Illegal function call for a start of 0
.proc MidFunction
    EX DE,HL                            ; HL = the text
    LD A,[HL]
    CALL ReadLeftRightArguments::TakeCount ; B = the start
    INC B
    DEC B
    JP Z,IllegalFunctionCall            ; a start of 0
    PUSH BC
    CALL ReadMidCount                   ; E = the count
    POP AF                              ; A = the start
    EX [SP],HL                          ; stack the text pointer, HL = the descriptor
    LD BC,LeftFunction::HaveText
    PUSH BC
    DEC A                               ; the offset
    CP [HL]
    LD B,0
    RET NC                              ; past the end: none
    LD C,A
    LD A,[HL]
    SUB C                               ; A = the characters from the offset
    CP E
    LD B,A
    RET C                               ; fewer than the count: those
    LD B,E
    RET
.endproc

;; Runs VAL, giving the number the string argument starts with.
;;
;; A zero is put after the string for the number reader, and the byte it replaces put back.
;;
;; In: Accumulator = the argument's descriptor
;; Out: Accumulator = the number, 0 for an empty string
;; Also: VAL (GWBAS)
.proc ValFunction
    CALL FreeAndGetLength
    JP Z,ReturnByte                     ; an empty string is 0
    LD E,A                              ; DE = the length
    INC HL
    LD A,[HL]                           ; HL = the characters
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    ADD HL,DE                           ; the byte after them
    LD B,[HL]
    LD [ValAddress],HL
    LD A,B
    LD [ValCharacter],A
    LD [HL],D                           ; ends them with a zero
    EX [SP],HL
    PUSH BC
    DEC HL
    RST $10                             ; skip leading spaces
    CALL ParseNumber
    LD HL,0
    LD [ValAddress],HL
    POP BC
    POP HL
    LD [HL],B                           ; the byte back
    RET
.endproc

;; Checks the ")" of LEFT$ and RIGHT$ and takes their count and descriptor from the stack.
;;
;; In: DE = the text, the stack = the return address, the count (in E) and the string's descriptor
;; Out: HL = the text after the ")", B = the count, DE = the word the count was in
;; Errors: Syntax error
;; Entry: TakeCount = for MID$, without the check
;; Also: PREAM (GWBAS)
.proc ReadLeftRightArguments
    EX DE,HL
    RST $08                             ; CheckNextCharacter
    .byte ')'

    ;; Also: PREAM2 (GWBAS)
    TakeCount:
    POP BC                              ; the return address
    POP DE                              ; E = the count
    PUSH BC
    LD B,E
    RET
.endproc

;; The INSTR function: gives the position of a string in another.
;;
;; It gives 0 when the string isn't found or the start is past the other's end, and the start for an empty string.
;;
;; In: HL = the text, at the token
;; Out: Accumulator = the position, an integer, HL = the text after the ")"
;; Errors: Syntax error, Type mismatch, Illegal function call for a start of 0
.proc InstrFunction
    RST $10                             ; skip the token
    CALL EvaluateAfterParenthesis
    RST $28                             ; zero = a string
    LD A,1                              ; then the search starts at the first character
    PUSH AF
    JR Z,HaveString
    POP AF
    CALL ConvertToByte                  ; A = the start
    OR A
    JP Z,IllegalFunctionCall            ; a start of 0
    PUSH AF
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateExpression             ; the string
    CALL CheckString

    ;; Also: WUZSTR (GWBAS)
    HaveString:
    RST $08                             ; CheckNextCharacter
    .byte ','
    PUSH HL
    LD HL,[Accumulator+2]
    EX [SP],HL                          ; stack the string's descriptor
    CALL EvaluateExpression             ; the substring
    RST $08                             ; CheckNextCharacter
    .byte ')'
    PUSH HL
    CALL FreeStringOperand
    EX DE,HL                            ; DE = the substring's descriptor
    POP BC                              ; BC = the text pointer
    POP HL                              ; HL = the string's descriptor
    POP AF                              ; A = the start
    PUSH BC
    LD BC,PopHlAndReturn                ; restores the text pointer
    PUSH BC
    LD BC,ReturnByte                    ; the result, from A
    PUSH BC
    PUSH AF
    PUSH DE
    CALL FreeStringAtHl                 ; free the string
    POP DE
    POP AF
    LD B,A                              ; B = the start
    DEC A
    LD C,A                              ; C = the offset
    CP [HL]
    LD A,0
    RET NC                              ; past the string's end: 0
    LD A,[DE]
    OR A
    LD A,B
    RET Z                               ; an empty substring: the start
    LD A,[HL]
    INC HL
    LD B,[HL]                           ; HL = the string's characters
    INC HL
    LD H,[HL]
    LD L,B
    LD B,0
    ADD HL,BC                           ; from the offset
    SUB C
    LD B,A                              ; B = the characters left to search
    PUSH BC
    PUSH DE
    EX [SP],HL                          ; HL = the substring's descriptor
    LD C,[HL]                           ; C = its length
    INC HL
    LD E,[HL]                           ; DE = its characters
    INC HL
    LD D,[HL]
    POP HL

    ;; Also: CHK1 (GWBAS)
    NextPosition:
    PUSH HL                             ; this position in the string
    PUSH DE
    PUSH BC

    ;; Also: CHK (GWBAS)
    NextCharacter:
    LD A,[DE]
    CP [HL]
    JR NZ,Mismatch
    INC DE
    DEC C
    JR Z,Found
    INC HL
    DJNZ NextCharacter
    POP DE                              ; the string ended first
    POP DE
    POP BC

    ;; Also: RETZR1 (GWBAS)
    NotFound:
    POP DE
    XOR A                               ; not found: 0
    RET

    ;; Also: GOTSTR (GWBAS)
    Found:
    POP HL                              ; H = the characters left where the match started
    POP DE
    POP DE
    POP BC
    LD A,B                              ; the position: the count to search less those left, plus the offset, plus 1
    SUB H
    ADD A,C
    INC A
    RET

    ;; Also: OHWELL (GWBAS)
    Mismatch:
    POP BC
    POP DE
    POP HL
    INC HL                              ; try the next position
    DJNZ NextPosition
    JR NotFound
.endproc

;; The MID$ statement: replaces characters of a string variable.
;;
;; A variable whose text is in the program is copied to string space first. The length never changes: the characters
;; replaced are the fewest of the count, the replacement's length and the characters from the start to the end.
;;
;; In: HL = the text after the token
;; Out: HL = the text after the statement
;; Errors: Syntax error, Type mismatch, Illegal function call for a start of 0 or past the end
;; Also: LHSMID (GWBAS)
.proc AssignMid
    RST $08                             ; CheckNextCharacter
    .byte '('
    CALL FindVariable                   ; DE = the variable
    CALL CheckString
    PUSH HL
    PUSH DE
    EX DE,HL
    INC HL
    LD E,[HL]                           ; DE = its characters
    INC HL
    LD D,[HL]

    ; Copy the text unless it is in string space or, by its address, not in the program either.
    LD HL,[ArraysEnd]
    RST $20                             ; CompareHlDe
    JR C,NoCopy
    LD HL,[ProgramStart]
    RST $20                             ; CompareHlDe
    JR NC,NoCopy
    POP HL
    PUSH HL
    CALL CopyString                     ; copy it into string space
    POP HL
    PUSH HL
    CALL CopyNumber                     ; and point the variable at the copy

    ;; Also: NCPMID (GWBAS)
    NoCopy:
    POP HL
    EX [SP],HL                          ; stack the descriptor, HL = the text
    RST $08                             ; CheckNextCharacter
    .byte ','
    CALL EvaluateByte                   ; the start
    OR A
    JP Z,IllegalFunctionCall            ; a start of 0
    PUSH AF
    LD A,[HL]
    CALL ReadMidCount                   ; E = the count
    PUSH DE
    CALL EvaluateAfterEqual             ; "=" and the replacement
    PUSH HL
    CALL FreeStringOperand
    EX DE,HL                            ; DE = the replacement's descriptor
    POP HL
    POP BC                              ; C = the count
    POP AF
    LD B,A                              ; B = the start
    EX [SP],HL                          ; stack the text pointer, HL = the variable's descriptor
    PUSH HL
    LD HL,PopHlAndReturn                ; restores the text pointer
    EX [SP],HL
    LD A,C
    OR A
    RET Z                               ; a count of 0: nothing
    LD A,[HL]
    SUB B                               ; the characters after the start
    JP C,IllegalFunctionCall            ; a start past the end
    INC A
    CP C
    JR C,HaveLength
    LD A,C                              ; no more than the count

    ;; Also: BIGLEN (GWBAS)
    HaveLength:
    LD C,B                              ; BC = the offset
    DEC C
    LD B,0
    PUSH DE
    INC HL
    LD E,[HL]                           ; HL = the variable's characters
    INC HL
    LD H,[HL]
    LD L,E
    ADD HL,BC                           ; from the offset
    LD B,A                              ; B = the characters there
    POP DE
    EX DE,HL
    LD C,[HL]                           ; C = the replacement's length
    INC HL
    LD A,[HL]                           ; DE = its characters
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    LD A,C
    OR A
    RET Z                               ; an empty replacement: nothing
    NextCharacter:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC C
    RET Z                               ; the replacement is used up
    DJNZ NextCharacter
    RET
.endproc

;; Reads MID$'s optional count and its ")".
;;
;; In: HL = the text, A = the character there
;; Out: E = the count, 255 if there is none, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call
.proc ReadMidCount
    LD E,$FF                            ; all the characters
    CP ')'                              ; ")": no count
    JR Z,Close
    RST $08                             ; CheckNextCharacter
    .byte ','                           ; CheckCharacter
    CALL EvaluateByte                   ; E = the count
    Close:
    RST $08                             ; CheckNextCharacter
    .byte ')'                           ; CheckCharacter
    RET
.endproc

;; The FRE function: gives the free memory for a number, or the free string space for a string.
;;
;; The memory is between the end of the arrays and the stack. The string space is what is left after the strings are
;; collected.
;;
;; In: Accumulator = the argument
;; Out: Accumulator = the number of bytes
.proc FreFunction
    LD HL,[ArraysEnd]
    EX DE,HL
    LD HL,0
    ADD HL,SP                           ; HL = the stack pointer
    RST $28                             ; TestValueType
    JP NZ,ReturnDifference              ; a number: the memory free
    CALL FreeAccumulatorString
    CALL CollectGarbage
    LD DE,[StackTop]
    LD HL,[StringsBottom]
    JP ReturnDifference
.endproc
