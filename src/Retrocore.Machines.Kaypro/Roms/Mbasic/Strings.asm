; retrocore: style=strict
;; MBASIC 5.21: STRINGS (BISTRS)
;;
;; BASIC's string package, GW-BASIC's BISTRS.ASM in the same order.
;; Level2.asm has the same code for the TRS-80. In order:
;;
;; - <CompareStrings> and <CompareStringText> compare two strings for the relational operators.
;; - `OCT$`, `HEX$` and `STR$` (<OctFunction>, <HexFunction>, <StrFunction>) convert a number to text, with
;;   <FormatOctal>, <FormatHex> and <FormatNumber> in turn, and make it a string.
;; - The string temporaries: <ScanString> scans a literal into a descriptor in <NewDescriptor>, and <MakeTemporary>
;;   copies <NewDescriptor> into the next of the ten temporary descriptors at <TemporaryDescriptors>, leaving
;;   <AccumulatorLow> pointing at it and <ValueType> 3. <FreeString>, and <FreeStringOperand>, <FreeAccumulatorString>
;;   and <FreeStringAtHl> in front of it, give the last temporary back, and its string space too when that is the
;;   lowest string.
;; - <PrintText> prints a message: text ending in a zero or a quotation mark, made a temporary and printed by
;;   <PrintStringValue>. Other modules call it for their messages.
;; - String space: <ReserveSpace> takes space below <StringsBottom>, down towards <ArraysEnd>. When there is none it
;;   calls <CollectOrFail>, which moves every string still referred to by the temporaries, the simple variables (and
;;   the DEF FN parameter blocks chained from <ParameterChain>), and the string arrays up against <MemoryTop>, the
;;   highest first, one string per pass.
;; - <JoinStrings> joins two strings for +. The functions follow: LEN, ASC, `CHR$`, `STRING$`, `SPACE$`, `LEFT$`,
;;   `RIGHT$`, `MID$`, VAL and INSTR; then the `MID$` statement (<AssignMid>) and FRE.
;;
;; Runs at $465C-$4B0C. A string is a descriptor of three bytes, its length and its address; string functions find
;; their arguments' descriptors through <AccumulatorLow> and on the stack, and return through <MakeTemporary>.

;; Compares the string on the stack with the string in the FAC, for the relational operators.
;;
;; It frees both strings first. <FinishRelation> stacks this routine's address, so it is entered by a return.
;;
;; In:    AccumulatorLow = the right string's descriptor, SP = at the left string's descriptor, then the return
;;   address
;; Out:   A = 0 if equal, 1 if the left string is less, $FF if greater
;; Also: STRCMP (GWBAS)
.proc CompareStrings
    CALL FreeStringOperand          ; HL = the right string's descriptor
    LD A,[HL]                       ; A = its length
    INC HL
    LD C,[HL]                       ; BC = its text
    INC HL
    LD B,[HL]
    POP DE                          ; DE = the left string's descriptor
    PUSH BC
    PUSH AF
    CALL FreeString                 ; HL = the left string's descriptor
    POP AF
    LD D,A                          ; D = the right string's length
    LD E,[HL]                       ; E = the left string's length
    INC HL
    LD C,[HL]                       ; BC = the left string's text
    INC HL
    LD B,[HL]
    POP HL                          ; HL = the right string's text
.endproc

;; Compares two strings a character at a time, the shorter being less when one starts the other.
;;
;; In:    BC, E = the left string's text and length, HL, D = the right string's
;; Out:   A = 0 if equal, 1 if the left string is less, $FF if greater
;; Also: CSLOOP (GWBAS)
.proc CompareStringText
    LD A,E
    OR D
    RET Z                           ; both ended: equal
    LD A,D
    SUB $01
    RET C                           ; the right one ended first: A = $FF
    XOR A
    CP E
    INC A
    RET NC                          ; the left one ended first: A = 1
    DEC D
    DEC E
    LD A,[BC]
    INC BC
    CP [HL]
    INC HL
    JP Z,CompareStringText
    CCF                             ; carry for the larger character
    JP GetSingleSign::OfCarry       ; A = 1 or $FF by the carry
.endproc

;; Runs `OCT$`, giving the octal digits of the number in the FAC as a string.
;;
;; In:    AccumulatorLow = the FAC, the number
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; See:   <StrFunction>
.proc OctFunction
    CALL FormatOctal                ; the digits to NumberBuffer
    JP StrFunction::FromText
.endproc

;; Runs `HEX$`, giving the hexadecimal digits of the number in the FAC as a string.
;;
;; In:    AccumulatorLow = the FAC, the number
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; See:   <StrFunction>
.proc HexFunction
    CALL FormatHex                  ; the digits to NumberBuffer
    JP StrFunction::FromText
.endproc

;; Runs `STR$`, giving the text `PRINT` would show for the number in the FAC as a string.
;;
;; The text <FormatNumber> leaves in its buffer is made a temporary by <ScanString>, freed again, and copied into
;; string space by <CopyString>, which returns into <StoreOneCharacter::Finish> to make the copy the result.
;;
;; In:    AccumulatorLow = the FAC, the number
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Entry: FromText = <OctFunction> and <HexFunction>, with the text at HL
;; Also: FN_STR (L2BAS)
.proc StrFunction
    CALL FormatNumber               ; HL = the text, ending in a zero
    FromText:
    CALL ScanString
    CALL FreeAccumulatorString      ; HL = the literal's descriptor, freed
    LD BC,StoreOneCharacter::Finish ; where CopyString returns: makes the copy the result
    PUSH BC
.endproc

;; Copies the string whose descriptor HL points at into new string space.
;;
;; In:    HL = the descriptor
;; Out:   DE = <NewDescriptor>, holding the copy's descriptor
;; Uses:  A, BC, HL
;; Also: STRCPY (GWBAS)
.proc CopyString
    LD A,[HL]                       ; A = the length
    INC HL
    PUSH HL
    CALL ReserveSpace               ; DE = space for the copy
    POP HL
    LD C,[HL]                       ; BC = the original's characters
    INC HL
    LD B,[HL]
    CALL SetNewDescriptor           ; NewDescriptor = the copy's descriptor
    PUSH HL
    LD L,A                          ; L = the count to move
    CALL CopyTextBytes
    POP DE                          ; DE = NewDescriptor
    RET
.endproc

;; Makes room for a one-character string, for `CHR$` and `INKEY$`.
;;
;; Out:   A = 1, DE = the string's space, HL = <NewDescriptor>, which describes it
;; See:   <ReserveString>
;; Also: STRIN1 (GWBAS)
.proc ReserveOneCharacter
    LD A,$01
.endproc

;; Takes A bytes of string space and describes them in <NewDescriptor>.
;;
;; In:    A = the length
;; Out:   DE = the space, HL = <NewDescriptor>, which describes it
;; Errors: Out of string space (14)
;; Also: STRINI (GWBAS)
.proc ReserveString
    CALL ReserveSpace
.endproc

;; Stores the length in A and the address in DE as the descriptor in <NewDescriptor>.
;;
;; In:    A = the length, DE = the string's address
;; Out:   HL = <NewDescriptor>
;; Keeps: A, BC, DE
;; Also: STRAD2 (GWBAS)
.proc SetNewDescriptor
    LD HL,NewDescriptor
    PUSH HL
    LD [HL],A                       ; the length
    INC HL
    LD [HL],E                       ; and the address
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
;; In:    HL = the text
;; Out:   HL = the text after the string, A = the character there (flags not set from it), AccumulatorLow = the
;;   temporary's descriptor, ValueType = 3 (a string)
;; Errors: String formula too complex (16)
;; Entry: AfterCharacter = the text at HL+1, UntilB = the text at HL+1, ending at a zero or the character in B,
;;   UntilBOrD = the text at HL+1, ending at a zero or the characters in B and D
;; Also: STRLIT (GWBAS)
.proc ScanString
    DEC HL
    ;; Also: STRLTI (GWBAS)
    AfterCharacter:
    LD B,$22                        ; ends at a quotation mark
    ;; Also: STRLT3 (GWBAS)
    UntilB:
    LD D,B                          ; and only that
    ;; Also: STRLT2 (GWBAS)
    UntilBOrD:
    PUSH HL                         ; the start, less one
    LD C,$FF                        ; C counts the characters
    ;; Also: STRGET (GWBAS)
    NextCharacter:
    INC HL
    LD A,[HL]
    INC C
    OR A
    JP Z,Ended                      ; the end of the line ends the string
    CP D
    JP Z,Ended
    CP B
    JP NZ,NextCharacter
    ;; Also: STRFIN (GWBAS)
    Ended:
    CP $22                          ; skip a closing quotation mark
    CALL Z,GetNextCharacter
    PUSH HL                         ; the text after the string
    LD A,B
    CP $2C                          ; an unquoted string, ending at a comma?
    JP NZ,HaveLength
    INC C
    ;; Also: LPTRLS (GWBAS)
    DropSpace:
    DEC C                           ; drop its trailing spaces
    JP Z,HaveLength                 ; but not past its start
    DEC HL
    LD A,[HL]
    CP $20
    JP Z,DropSpace
    ;; Also: NTTRLS (GWBAS)
    HaveLength:
    POP HL
    EX [SP],HL                      ; the text pointer for MakeTemporary, HL = the start, less one
    INC HL
    EX DE,HL                        ; DE = the string's address
    LD A,C                          ; A = its length
    CALL SetNewDescriptor
.endproc

;; Copies the descriptor in <NewDescriptor> to the next free temporary and makes it the result, a string.
;;
;; It is jumped to, not called, with the text pointer pushed on the stack, which it pops into HL; it returns
;; to the address under that.
;;
;; In:    SP = at the text pointer, then the return address
;; Out:   HL = the text pointer, A = the character there, AccumulatorLow = the temporary's descriptor, ValueType = 3
;;   (a string)
;; Errors: String formula too complex (16), when the ten temporaries are all in use
;; Entry: FromDe = copies the descriptor at DE instead, and returns DE in HL
;; Also: PUTNEW (GWBAS)
.proc MakeTemporary
    LD DE,NewDescriptor
    .byte $3E                       ; LD A,n: skips the PUSH DE
    ;; Also: PUTTMP (GWBAS)
    FromDe:
    PUSH DE
    LD HL,[NextTemporary]           ; HL = the next free temporary
    LD [AccumulatorLow],HL          ; AccumulatorLow points at it
    LD A,$03                        ; a string
    LD [ValueType],A
    CALL CopyNumber                 ; copy the descriptor there, HL = past it
    LD DE,NewDescriptor+3           ; NewDescriptor follows the temporaries: past it, none was free
    CALL CompareHlDe
    LD [NextTemporary],HL
    POP HL
    LD A,[HL]
    RET NZ
    LD DE,ERROR_STRING_FORMULA_TOO_COMPLEX ; String formula too complex
    JP ReportError
.endproc

;; Prints the text at HL+1, up to a zero or a quotation mark.
;;
;; In:    HL = the text, less one
;; See:   <PrintText>
;; Also: STROUI (GWBAS)
.proc PrintTextAfter
    INC HL
.endproc

;; Prints the text at HL, up to a zero or a quotation mark: MBASIC's messages.
;;
;; The text is made a temporary string by <ScanString> and printed by <PrintStringValue>.
;;
;; In:    HL = the text
;; Errors: String formula too complex (16)
;; Also: STROUT (GWBAS)
.proc PrintText
    CALL ScanString
.endproc

;; Prints the string in the FAC, freeing its temporary.
;;
;; In:    AccumulatorLow = the descriptor
;; Entry: NextCharacter = prints D-1 characters from BC
;; Also: STRPRT (GWBAS)
.proc PrintStringValue
    CALL FreeAccumulatorString
    CALL LoadBcde::LoadDcb          ; D = the length, BC = the characters
    INC D                           ; for the DEC that tests for none
    ;; Also: STRPR2 (GWBAS)
    NextCharacter:
    DEC D
    RET Z
    LD A,[BC]
    CALL PrintCharacter
    CP Ascii::CR                    ; after a carriage return, the column is 0
    CALL Z,ResetColumn
    INC BC
    JP NextCharacter
.endproc

;; Takes A bytes of string space, below <StringsBottom>, collecting garbage if they don't fit.
;;
;; Remarks: the zero flag on the stack says whether it has collected yet. A failed first try calls <CollectOrFail> and
;; comes back to <ReserveSpace::Retry> with zero set; a second failure is the error.
;;
;; In:    A = the length
;; Out:   DE = the space, A = the length
;; Errors: Out of string space (14)
;; Uses:  BC, HL
;; Entry: Retry = the retry after collecting, with the length and zero on the stack
;; Also: GETSPA (GWBAS)
.proc ReserveSpace
    OR A                            ; zero clear: not collected yet (a length of 0 always fits)
    .byte $0E                       ; LD C,n: skips the POP AF
    ;; Also: TRYGI2 (GWBAS)
    Retry:
    POP AF
    PUSH AF                         ; the length and the collected flag
    LD HL,[ArraysEnd]               ; DE = the end of the arrays, the floor
    EX DE,HL
    LD HL,[StringsBottom]
    CPL                             ; BC = -length-1
    LD C,A
    LD B,$FF
    ADD HL,BC
    INC HL                          ; HL = StringsBottom - length
    CALL CompareHlDe
    JP C,CollectOrFail              ; below ArraysEnd: no room
    LD [StringsBottom],HL
    INC HL
    EX DE,HL                        ; DE = the space, just above the new StringsBottom
.endproc

;; Pops AF and returns.
;;
;; Out:   AF = the word on the stack
;; Also: PPSWRT (GWBAS)
.proc PopAfAndReturn
    POP AF
    RET
.endproc

;; Collects garbage for <ReserveSpace>, or gives Out of string space if it already has.
;;
;; In:    SP = at the length and <ReserveSpace>'s flag
;; Errors: Out of string space (14)
;; Also: GARBAG (GWBAS)
.proc CollectOrFail
    POP AF
    LD DE,ERROR_OUT_OF_STRING_SPACE ; Out of string space
    JP Z,ReportError                ; collected already
    CP A                            ; zero: collected
    PUSH AF
    LD BC,ReserveSpace::Retry       ; then try again
    PUSH BC
.endproc

;; Compacts string space: moves every string in use up to <MemoryTop>, leaving the free space below <StringsBottom>.
;;
;; Remarks: each pass looks through the string temporaries, the simple variables, the DEF FN parameter blocks chained
;; from <ParameterChain> and the string arrays for the string highest below <StringsBottom>, keeping the best so far
;; and its descriptor on the stack (<CheckDescriptor>). <MoveHighestString> moves that string up to <StringsBottom>,
;; points its descriptor at it, and starts another pass with <StringsBottom> below it. Strings below <ArraysEnd>, in
;; the program's text, are left alone. The pass that finds none ends the collection.
;;
;; Out:   StringsBottom = the bottom of the strings in use
;; Uses:  A, BC, DE, HL, Work8, SearchLimit, Work9
;; Also: GARBA2 (GWBAS)
.proc CollectGarbage
    LD HL,[MemoryTop]               ; nothing in use above the top yet
    ;; Also: FNDVAR (GWBAS)
    NextPass:
    LD [StringsBottom],HL
    LD HL,$0000                     ; no string found yet this pass
    PUSH HL
    LD HL,[ArraysEnd]               ; the highest so far: ArraysEnd, so strings in the program are ignored
    PUSH HL
    LD HL,TemporaryDescriptors
    ;; Also: TVAR (GWBAS)
    CheckTemporary:
    EX DE,HL
    LD HL,[NextTemporary]           ; DE = the end of the temporaries in use
    EX DE,HL
    CALL CompareHlDe
    LD BC,CheckTemporary            ; CheckDescriptor returns to CollectGarbage::CheckTemporary for the next
    JP NZ,CheckAndContinue
    LD HL,ParameterChain            ; the parameter blocks' chain starts there
    LD [Work9],HL
    LD HL,[ArraysStart]             ; the simple variables end at the arrays
    LD [SearchLimit],HL
    LD HL,[VariablesStart]
    ;; Also: SVAR (GWBAS)
    CheckVariable:
    EX DE,HL
    LD HL,[SearchLimit]             ; DE = where this block of simple variables ends
    EX DE,HL
    CALL CompareHlDe
    JP Z,NextBlock
    LD A,[HL]                       ; A = the type, the value's length
    INC HL                          ; skip the type and the name's two characters
    INC HL
    INC HL
    PUSH AF
    CALL SkipCountedName            ; skip the name's further characters
    POP AF
    CP $03
    JP NZ,SkipValue                 ; not a string: skip the value
    CALL CheckDescriptor
    XOR A                           ; CheckDescriptor has passed the descriptor already
    ;; Also: SKPVAR (GWBAS)
    SkipValue:
    LD E,A
    LD D,$00
    ADD HL,DE
    JP CheckVariable
    ;; Also: ARYVAR (GWBAS)
    NextBlock:
    LD HL,[Work9]                   ; the next parameter block in the chain
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    LD HL,[ArraysStart]
    JP Z,NextArray                  ; the end of the chain: the arrays
    EX DE,HL
    LD [Work9],HL
    INC HL                          ; skip the link
    INC HL
    LD E,[HL]                       ; DE = the block's length
    INC HL
    LD D,[HL]
    INC HL
    EX DE,HL
    ADD HL,DE                       ; its end
    LD [SearchLimit],HL
    EX DE,HL                        ; and its variables, like the simple ones
    JP CheckVariable
    ;; Also: ARYVA2 (GWBAS)
    SkipArray:
    POP BC                          ; drop the pointer to the dimensions
    ;; Also: ARYVA4 (GWBAS)
    NextArray:
    EX DE,HL
    LD HL,[ArraysEnd]               ; the end of the arrays?
    EX DE,HL
    CALL CompareHlDe
    JP Z,MoveHighestString
    LD A,[HL]                       ; A = the type
    INC HL
    PUSH AF
    INC HL                          ; skip the name
    INC HL
    CALL SkipCountedName            ; and its further characters
    LD C,[HL]                       ; BC = the array's length
    INC HL
    LD B,[HL]
    INC HL
    POP AF
    PUSH HL                         ; the dimensions
    ADD HL,BC                       ; HL = the next array
    CP $03
    JP NZ,SkipArray                 ; not strings: skip it
    LD [Work8],HL                   ; the array's end
    POP HL
    LD C,[HL]                       ; skip the count of dimensions and two bytes each
    LD B,$00
    ADD HL,BC
    ADD HL,BC
    INC HL
    ;; Also: ARYSTR (GWBAS)
    NextElement:
    EX DE,HL
    LD HL,[Work8]
    EX DE,HL
    CALL CompareHlDe                ; the array's last element done?
    JP Z,NextArray
    LD BC,NextElement               ; CheckDescriptor returns to CollectGarbage::NextElement for the next
    ;; Also: DVAR2 (GWBAS)
    CheckAndContinue:
    PUSH BC
.endproc

;; Checks the string descriptor at HL during garbage collection: keeps it if its string is the highest yet.
;;
;; Remarks: called with two words under its return address, the highest string address so far and the
;; descriptor's end that goes with it. A string above <StringsBottom> has been moved already.
;;
;; In:    HL = the descriptor
;; Out:   HL = past the descriptor
;; Also: DVARS (GWBAS)
.proc CheckDescriptor
    XOR A
    OR [HL]                         ; A = the length
    INC HL
    LD E,[HL]                       ; DE = the string's address
    INC HL
    LD D,[HL]
    INC HL
    RET Z                           ; an empty string has no space
    LD B,H
    LD C,L
    LD HL,[StringsBottom]
    CALL CompareHlDe
    LD H,B
    LD L,C
    RET C                           ; moved already
    POP HL                          ; the return address
    EX [SP],HL                      ; HL = the highest so far
    CALL CompareHlDe
    EX [SP],HL
    PUSH HL
    LD H,B
    LD L,C
    RET NC                          ; not higher
    POP BC                          ; the return address
    POP AF                          ; drop the old best
    POP AF
    PUSH HL                         ; the descriptor's end
    PUSH DE                         ; and its string, the new best
    PUSH BC
    RET
.endproc

;; Ends a pass of garbage collection: moves the highest string found up to <StringsBottom>, then starts the next pass.
;;
;; In:    SP = at the highest string's address, then the end of its descriptor (zero if none was found)
;; Also: GRBPAS (GWBAS)
.proc MoveHighestString
    POP DE
    POP HL
    LD A,H
    OR L
    RET Z                           ; none: the collection is done
    DEC HL
    LD B,[HL]                       ; BC = the string's address
    DEC HL
    LD C,[HL]
    PUSH HL                         ; where the address goes back
    DEC HL
    LD L,[HL]                       ; HL = the length
    LD H,$00
    ADD HL,BC
    LD D,B                          ; DE = the string's start
    LD E,C
    DEC HL
    LD B,H                          ; BC = its last character
    LD C,L
    LD HL,[StringsBottom]
    CALL CopyBlockUp                ; move it up to end at StringsBottom, BC = its new start
    POP HL
    LD [HL],C                       ; the descriptor's new address
    INC HL
    LD [HL],B
    LD H,B
    LD L,C
    DEC HL                          ; StringsBottom goes below it
    JP CollectGarbage::NextPass
.endproc

;; Joins the string in the FAC and the string operand after the + at HL, for the evaluator.
;;
;; The result is built in <NewDescriptor> and made a temporary by <MakeTemporary>, which returns into the evaluator at
;; <ContinueExpression>.
;;
;; In:    AccumulatorLow = the first string's descriptor, HL = the text at the +, B = the pending operator's precedence
;; Out:   AccumulatorLow = the joined string's descriptor
;; Errors: String too long (15), Type mismatch, String formula too complex (16), Out of string space (14)
;; Also: CAT (GWBAS)
.proc JoinStrings
    PUSH BC                         ; the pending precedence, back on the stack
    PUSH HL
    LD HL,[AccumulatorLow]
    EX [SP],HL                      ; stack the first string's descriptor
    CALL EvaluateOperand            ; the second operand
    EX [SP],HL                      ; stack the text pointer, HL = the first's descriptor
    CALL CheckString                ; the second must be a string
    LD A,[HL]
    PUSH HL
    LD HL,[AccumulatorLow]          ; the second's descriptor
    PUSH HL
    ADD A,[HL]                      ; A = the two lengths
    LD DE,ERROR_STRING_TOO_LONG     ; String too long
    JP C,ReportError
    CALL ReserveString
    POP DE
    CALL FreeString                 ; free the second
    EX [SP],HL
    CALL FreeStringAtHl             ; and the first
    PUSH HL
    LD HL,[DescriptorText]          ; DE = the new space
    EX DE,HL
    CALL CopyStackedString          ; the first string
    CALL CopyStackedString          ; and the second after it
    LD HL,ContinueExpression        ; MakeTemporary returns into the evaluator
    EX [SP],HL
    PUSH HL
    JP MakeTemporary
.endproc

;; Copies the string whose descriptor is on the stack, under the return address, to DE.
;;
;; In:    DE = where it goes, SP = at the descriptor
;; Out:   DE = past the copy
;; Uses:  A, BC, HL
;; Also: MOVINS (GWBAS)
.proc CopyStackedString
    POP HL
    EX [SP],HL                      ; HL = the descriptor
    LD A,[HL]
    INC HL
    LD C,[HL]                       ; BC = its characters
    INC HL
    LD B,[HL]
    LD L,A
.endproc

;; Copies L bytes from BC to DE.
;;
;; In:    BC = from, DE = to, L = the count
;; Out:   BC, DE = past the bytes, L = 0
;; Uses:  A
;; Keeps: H
;; Also: MOVSTR (GWBAS)
.proc CopyTextBytes
    INC L                           ; for the DEC that tests for none
    ;; Also: MOVLP (GWBAS)
    NextByte:
    DEC L
    RET Z
    LD A,[BC]
    LD [DE],A
    INC BC
    INC DE
    JP NextByte
.endproc

;; Checks that the FAC holds a string and frees it if it is a temporary.
;;
;; In:    AccumulatorLow = the descriptor
;; Out:   HL = the descriptor
;; Errors: Type mismatch
;; See:   <FreeString>
;; Also: FRESTR (GWBAS)
.proc FreeStringOperand
    CALL CheckString
.endproc

;; Frees the string in the FAC if it is the last temporary.
;;
;; In:    AccumulatorLow = the descriptor
;; Out:   HL = the descriptor
;; See:   <FreeString>
;; Also: FREFAC (GWBAS)
.proc FreeAccumulatorString
    LD HL,[AccumulatorLow]
.endproc

;; Frees the string whose descriptor HL points at, if it is the last temporary.
;;
;; In:    HL = the descriptor
;; Out:   HL = the descriptor
;; See:   <FreeString>
;; Also: FRETM2 (GWBAS)
.proc FreeStringAtHl
    EX DE,HL
.endproc

;; Frees the string whose descriptor DE points at if it is the last temporary, and its space if it is lowest.
;;
;; The descriptor still describes the string, so the caller can use it until it takes more string space.
;;
;; In:    DE = the descriptor
;; Out:   HL = the descriptor
;; Also: FRETMP (GWBAS)
.proc FreeString
    CALL FreeTemporary
    EX DE,HL
    RET NZ                          ; not the last temporary
    PUSH DE
    LD D,B                          ; DE = the string's address, less one
    LD E,C
    DEC DE
    LD C,[HL]                       ; C = its length
    LD HL,[StringsBottom]
    CALL CompareHlDe                ; the lowest string?
    JP NZ,NotLowest
    LD B,A                          ; A = 0 after the match: BC = the length
    ADD HL,BC
    LD [StringsBottom],HL           ; give its space back
    ;; Also: NOTLST (GWBAS)
    NotLowest:
    POP HL
    RET
.endproc

;; Gives the last temporary descriptor back if DE points at it.
;;
;; In:    DE = the descriptor
;; Out:   zero = it was the last temporary and is free, BC = the last temporary's string address,
;;   HL = the last temporary
;; Uses:  A
;; Keeps: DE
;; Also: FRETMS (GWBAS)
.proc FreeTemporary
    LD HL,[NextTemporary]
    DEC HL
    LD B,[HL]                       ; BC = the last temporary's address
    DEC HL
    LD C,[HL]
    DEC HL
    CALL CompareHlDe
    RET NZ
    LD [NextTemporary],HL
    RET
.endproc

;; Runs LEN, giving the length of the string argument.
;;
;; In:    AccumulatorLow = the argument's descriptor
;; Out:   AccumulatorLow = the FAC, the length, an integer
;; Also: FN_LEN (L2BAS), LEN (GWBAS)
.proc LenFunction
    LD BC,ReturnByte                ; the result, from A
    PUSH BC
.endproc

;; Frees the string argument and gets its length.
;;
;; In:    AccumulatorLow = the descriptor
;; Out:   A = the length, zero = an empty string, D = 0, HL = the descriptor
;; Errors: Type mismatch
;; Also: LEN1 (GWBAS)
.proc FreeAndGetLength
    CALL FreeStringOperand
    XOR A
    LD D,A                          ; D = 0, for VAL's DE = the length
    LD A,[HL]
    OR A
    RET
.endproc

;; Runs ASC, giving the code of the string argument's first character.
;;
;; In:    AccumulatorLow = the argument's descriptor
;; Out:   AccumulatorLow = the FAC, the code, an integer
;; Errors: Illegal function call (5), for an empty string
;; Also: FN_ASC (L2BAS), ASC (GWBAS)
.proc AscFunction
    LD BC,ReturnByte                ; the result, from A
    PUSH BC
.endproc

;; Gets the first character of the string argument, freeing it.
;;
;; In:    AccumulatorLow = the descriptor
;; Out:   A = the character, DE = the string's characters, HL = the descriptor's address field + 1
;; Errors: Illegal function call (5), for an empty string
;; Also: ASC2 (GWBAS)
.proc GetFirstCharacter
    CALL FreeAndGetLength
    JP Z,IllegalFunctionCall        ; an empty string
    INC HL
    LD E,[HL]                       ; DE = the characters
    INC HL
    LD D,[HL]
    LD A,[DE]
    RET
.endproc

;; Runs `CHR$`, giving the one-character string of the code in the FAC.
;;
;; In:    AccumulatorLow = the FAC, the code, 0 to 255
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Errors: Illegal function call (5)
;; Also: FN_CHR (L2BAS)
.proc ChrFunction
    CALL ReserveOneCharacter
    CALL ConvertToByte              ; E = the code
.endproc

;; Stores the character in E as the one-character string described in <NewDescriptor> and makes that the result.
;;
;; In:    E = the character, NewDescriptor = the string, SP = at a word to drop, then the text pointer
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Entry: Finish = only drops the word and makes <NewDescriptor> the result
;; Also: SETSTR (GWBAS)
.proc StoreOneCharacter
    LD HL,[DescriptorText]          ; the string's space
    LD [HL],E
    ;; Also: FINBCK (GWBAS)
    Finish:
    POP BC                          ; drop the return address: MakeTemporary pops the text
    JP MakeTemporary
.endproc

;; Runs `STRING$`(count, character), the character given by its code or as a string's first character.
;;
;; The evaluator jumps here at the `STRING$` token. The repeat count stays on the stack, and the call to
;; <SpaceFunction::Fill> pushes the word <StoreOneCharacter::Finish> drops.
;;
;; In:    HL = the text, at the `STRING$` token
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string), HL = the text after the ")"
;; Errors: Syntax error, Illegal function call (5), Out of string space (14)
.proc StringFunction
    CALL GetNextCharacter           ; skip the token
    CALL CheckCharacter
    .byte '('
    CALL EvaluateByte               ; E = the count
    PUSH DE
    CALL CheckCharacter
    .byte ','
    CALL EvaluateExpression         ; the character
    CALL CheckCharacter
    .byte ')'
    EX [SP],HL                      ; stack the text pointer, HL = the count
    PUSH HL
    CALL TestValueType              ; zero = a string
    JP Z,FromString
    CALL ConvertToByte              ; A = the code
    JP Fill
    ;; Also: STRSTR (GWBAS)
    FromString:
    CALL GetFirstCharacter          ; A = the string's first character
    ;; Also: CALSPA (GWBAS)
    Fill:
    POP DE                          ; E = the count
    CALL SpaceFunction::Fill
.endproc

;; Runs `SPACE$`, giving a string of as many spaces as the number in the FAC.
;;
;; In:    AccumulatorLow = the FAC, the count, 0 to 255
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Errors: Illegal function call (5), Out of string space (14)
;; Entry: Fill = E copies of the character in A, for `STRING$`
.proc SpaceFunction
    CALL ConvertToByte              ; E = the count
    LD A,$20
    ;; Also: SPACE2 (GWBAS)
    Fill:
    PUSH AF
    LD A,E
    CALL ReserveString              ; a string of E characters
    LD B,A                          ; B = the count
    POP AF
    INC B                           ; none?
    DEC B
    JP Z,StoreOneCharacter::Finish
    LD HL,[DescriptorText]          ; the string's space
    ;; Also: SPLP (L2BAS)
    NextCharacter:
    LD [HL],A
    INC HL
    DEC B
    JP NZ,NextCharacter
    JP StoreOneCharacter::Finish
.endproc

;; Runs `LEFT$`(string, count), giving the string's first characters.
;;
;; In:    DE = the text, at the ")", SP = at the count (in E), the string's descriptor, then the return address
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Entry: FromOffset = `RIGHT$`, with the offset of the first character in A
;; Also: FN_LEFT (L2BAS)
.proc LeftFunction
    CALL ReadLeftRightArguments
    XOR A                           ; from the first character
    ;; Also: LEFT3 (GWBAS)
    FromOffset:
    EX [SP],HL                      ; stack the text pointer, HL = the descriptor
    LD C,A                          ; C = the offset
    .byte $3E                       ; LD A,n: skips TakeSubstring's PUSH HL
.endproc

;; Makes a temporary of B characters, or fewer, from offset C of the string whose descriptor HL points at.
;;
;; Remarks: `PRINT USING` enters at <TakeSubstring>, which pushes a word for <MakeTemporary> to pop; `MID$` returns into
;;   <TakeSubstring::HaveText>.
;;
;; In:    HL = the descriptor, B = the count, C = the offset of the first character
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Entry: HaveText = with the text pointer on the stack
;; Also: LEFTUS (GWBAS)
.proc TakeSubstring
    PUSH HL                         ; a stand-in for the text pointer
    ;; Also: LEFT2 (GWBAS)
    HaveText:
    PUSH HL                         ; the descriptor, for FreeString
    LD A,[HL]                       ; A = the length
    CP B
    JP C,WholeString                ; shorter than the count: all of it
    LD A,B
    .byte $11                       ; LD DE,nn: skips the LD C,$00
    ;; Also: ALLSTR (GWBAS)
    WholeString:
    LD C,$00                        ; all of it, from the start
    PUSH BC
    CALL ReserveSpace               ; DE = the space for A characters
    POP BC
    POP HL
    PUSH HL
    INC HL
    LD B,[HL]                       ; HL = the string's characters
    INC HL
    LD H,[HL]
    LD L,B
    LD B,$00
    ADD HL,BC                       ; from the offset
    LD B,H
    LD C,L
    CALL SetNewDescriptor           ; NewDescriptor = the result
    LD L,A
    CALL CopyTextBytes
    POP DE                          ; free the argument
    CALL FreeString
    JP MakeTemporary
.endproc

;; Runs `RIGHT$`(string, count), giving the string's last characters.
;;
;; In:    DE = the text, at the ")", SP = at the count (in E), the string's descriptor, then the return address
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Also: FN_RIGHT (L2BAS)
.proc RightFunction
    CALL ReadLeftRightArguments
    POP DE                          ; DE = the descriptor
    PUSH DE
    LD A,[DE]
    SUB B                           ; the offset: the length less the count
    JP LeftFunction::FromOffset
.endproc

;; Runs the `MID$` function, `MID$`(string, start[, count]).
;;
;; Without a count, or with one past the end, it gives the rest of the string; with a start past the end,
;; an empty string. It returns into <TakeSubstring::HaveText> with the count and offset in B and C.
;;
;; In:    DE = the text, after the start, SP = at the start (in E), the string's descriptor, then the return address
;; Out:   AccumulatorLow = the result's temporary descriptor, ValueType = 3 (a string)
;; Errors: Illegal function call (5), for a start of 0
;; Also: FN_MID (L2BAS)
.proc MidFunction
    EX DE,HL                        ; HL = the text
    LD A,[HL]
    CALL ReadLeftRightArguments::TakeCount ; B = the start
    INC B
    DEC B
    JP Z,IllegalFunctionCall        ; a start of 0
    PUSH BC
    CALL ReadMidCount               ; E = the count
    POP AF                          ; A = the start
    EX [SP],HL                      ; stack the text pointer, HL = the descriptor
    LD BC,TakeSubstring::HaveText
    PUSH BC
    DEC A                           ; the offset
    CP [HL]
    LD B,$00
    RET NC                          ; past the end: none
    LD C,A
    LD A,[HL]
    SUB C                           ; A = the characters from the offset
    CP E
    LD B,A
    RET C                           ; fewer than the count: those
    LD B,E
    RET
.endproc

;; Runs VAL, giving the number the string argument starts with.
;;
;; A zero is put after the string for the number reader, and the byte it replaces put back.
;;
;; In:    AccumulatorLow = the argument's descriptor
;; Out:   AccumulatorLow = the FAC, the number, 0 for an empty string
;; Also: FN_VAL (L2BAS), VAL (GWBAS)
.proc ValFunction
    CALL FreeAndGetLength
    JP Z,ReturnByte                 ; an empty string is 0
    LD E,A                          ; DE = the length
    INC HL
    LD A,[HL]                       ; HL = the characters
    INC HL
    LD H,[HL]
    LD L,A
    PUSH HL
    ADD HL,DE                       ; the byte after them
    LD B,[HL]
    LD [HL],D                       ; ends them with a zero
    EX [SP],HL
    PUSH BC
    DEC HL
    CALL GetNextCharacter           ; skip leading spaces
    CALL ParseDouble                ; read the number
    POP BC
    POP HL
    LD [HL],B                       ; the byte back
    RET
.endproc

;; Checks the ")" of `LEFT$` and `RIGHT$` and takes their count and descriptor from the stack.
;;
;; In:    DE = the text, SP = at the return address, then the count (in E) and the string's descriptor
;; Out:   HL = the text after the ")", B = the count, DE = the word the count was in
;; Errors: Syntax error
;; Entry: TakeCount = for `MID$`, without the ")" check
;; Also: PREAM (GWBAS)
.proc ReadLeftRightArguments
    EX DE,HL
    CALL CheckCharacter
    .byte ')'
    ;; Also: PREAM2 (GWBAS)
    TakeCount:
    POP BC                          ; the return address
    POP DE                          ; E = the count
    PUSH BC
    LD B,E
    RET
.endproc

;; Runs INSTR([start,] string, substring), giving the position of the substring in the string.
;;
;; It gives 0 when the substring is not found or the start is past the string's end, and the start for an empty
;; substring. The evaluator jumps here at the INSTR token; the result returns through <ReturnByte> and
;; <PopHlAndReturn>.
;;
;; In:    HL = the text, at the INSTR token
;; Out:   AccumulatorLow = the FAC, the position, an integer, HL = the text after the ")"
;; Errors: Syntax error, Type mismatch, Illegal function call (5), for a start of 0
;; Also: INSTR (GWBAS)
.proc InstrFunction
    CALL GetNextCharacter           ; skip the token
    CALL EvaluateAfterParenthesis   ; "(" and the first argument
    CALL TestValueType              ; zero = a string
    LD A,$01                        ; then the search starts at the first character
    PUSH AF
    JP Z,HaveString
    POP AF
    CALL ConvertToByte              ; A = the start
    OR A
    JP Z,IllegalFunctionCall        ; a start of 0
    PUSH AF
    CALL CheckCharacter
    .byte ','
    CALL EvaluateExpression         ; the string
    CALL CheckString
    ;; Also: WUZSTR (GWBAS)
    HaveString:
    CALL CheckCharacter
    .byte ','
    PUSH HL
    LD HL,[AccumulatorLow]
    EX [SP],HL                      ; stack the string's descriptor
    CALL EvaluateExpression         ; the substring
    CALL CheckCharacter
    .byte ')'
    PUSH HL
    CALL FreeStringOperand
    EX DE,HL                        ; DE = the substring's descriptor
    POP BC                          ; BC = the text pointer
    POP HL                          ; HL = the string's descriptor
    POP AF                          ; A = the start
    PUSH BC
    LD BC,PopHlAndReturn            ; restores the text pointer
    PUSH BC
    LD BC,ReturnByte                ; the result, from A
    PUSH BC
    PUSH AF
    PUSH DE
    CALL FreeStringAtHl             ; free the string
    POP DE
    POP AF
    LD B,A                          ; B = the start
    DEC A
    LD C,A                          ; C = the offset
    CP [HL]
    LD A,$00
    RET NC                          ; past the string's end: 0
    LD A,[DE]
    OR A
    LD A,B
    RET Z                           ; an empty substring: the start
    LD A,[HL]
    INC HL
    LD B,[HL]                       ; HL = the string's characters
    INC HL
    LD H,[HL]
    LD L,B
    LD B,$00
    ADD HL,BC                       ; from the offset
    SUB C
    LD B,A                          ; B = the characters left to search
    PUSH BC
    PUSH DE
    EX [SP],HL                      ; HL = the substring's descriptor
    LD C,[HL]                       ; C = its length
    INC HL
    LD E,[HL]                       ; DE = its characters
    INC HL
    LD D,[HL]
    POP HL
    ;; Also: CHK1 (GWBAS)
    NextPosition:
    PUSH HL                         ; this position in the string
    PUSH DE
    PUSH BC
    ;; Also: CHK (GWBAS)
    NextCharacter:
    LD A,[DE]
    CP [HL]
    JP NZ,Mismatch
    INC DE
    DEC C
    JP Z,Found                      ; all the substring matches
    INC HL
    DEC B
    JP NZ,NextCharacter
    POP DE                          ; the string ended first
    POP DE
    POP BC
    ;; Also: RETZR1 (GWBAS)
    NotFound:
    POP DE
    XOR A                           ; not found: 0
    RET
    ;; Also: GOTSTR (GWBAS)
    Found:
    POP HL                          ; H = the characters left where the match started
    POP DE
    POP DE
    POP BC
    LD A,B                          ; the position: the count to search less those left, plus the offset, plus 1
    SUB H
    ADD A,C
    INC A
    RET
    ;; Also: OHWELL (GWBAS)
    Mismatch:
    POP BC
    POP DE
    POP HL
    INC HL                          ; try the next position
    DEC B
    JP NZ,NextPosition
    JP NotFound
.endproc

;; Runs the `MID$` statement, `MID$`(variable, start[, count]) = string, replacing characters in place.
;;
;; A variable whose string is not in string space, a literal in the program, is copied there first, but not a
;; field of a random file's buffer (below <ProgramStart>). The length never changes: the characters replaced are the
;; fewest of the count, the replacement's length and the characters from the start to the end.
;;
;; In:    HL = the text, after the `MID$` token
;; Out:   HL = the text after the statement
;; Errors: Syntax error, Type mismatch, Illegal function call (5), for a start of 0 or past the end
;; Also: LHSMID (GWBAS)
.proc AssignMid
    CALL CheckCharacter
    .byte '('
    CALL FindVariable               ; DE = the variable
    CALL CheckString
    PUSH HL
    PUSH DE
    EX DE,HL
    INC HL
    LD E,[HL]                       ; DE = its characters
    INC HL
    LD D,[HL]
    LD HL,[ArraysEnd]
    CALL CompareHlDe
    JP C,NoCopy                     ; in string space already
    LD HL,[ProgramStart]
    CALL CompareHlDe
    JP NC,NoCopy                    ; a field in a file buffer: not copied
    POP HL
    PUSH HL
    CALL CopyString                 ; copy it into string space
    POP HL
    PUSH HL
    CALL CopyNumber                 ; and point the variable at the copy
    ;; Also: NCPMID (GWBAS)
    NoCopy:
    POP HL
    EX [SP],HL                      ; stack the descriptor, HL = the text
    CALL CheckCharacter
    .byte ','
    CALL EvaluateByte               ; the start
    OR A
    JP Z,IllegalFunctionCall        ; a start of 0
    PUSH AF
    LD A,[HL]
    CALL ReadMidCount               ; E = the count
    PUSH DE
    CALL EvaluateAfterEqual         ; "=" and the replacement
    PUSH HL
    CALL FreeStringOperand
    EX DE,HL                        ; DE = the replacement's descriptor
    POP HL
    POP BC                          ; C = the count
    POP AF
    LD B,A                          ; B = the start
    EX [SP],HL                      ; stack the text pointer, HL = the variable's descriptor
    PUSH HL
    LD HL,PopHlAndReturn            ; restores the text pointer
    EX [SP],HL
    LD A,C
    OR A
    RET Z                           ; a count of 0: nothing
    LD A,[HL]
    SUB B                           ; the characters after the start
    JP C,IllegalFunctionCall        ; a start past the end
    INC A
    CP C
    JP C,HaveLength
    LD A,C                          ; no more than the count
    ;; Also: BIGLEN (GWBAS)
    HaveLength:
    LD C,B                          ; BC = the offset
    DEC C
    LD B,$00
    PUSH DE
    INC HL
    LD E,[HL]                       ; HL = the variable's characters
    INC HL
    LD H,[HL]
    LD L,E
    ADD HL,BC                       ; from the offset
    LD B,A                          ; B = the characters there
    POP DE
    EX DE,HL
    LD C,[HL]                       ; C = the replacement's length
    INC HL
    LD A,[HL]                       ; DE = its characters
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL
    LD A,C
    OR A
    RET Z                           ; an empty replacement: nothing
    NextCharacter:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC C
    RET Z                           ; the replacement is used up
    DEC B
    JP NZ,NextCharacter             ; or the variable's characters
    RET
.endproc

;; Reads `MID$`'s optional count and its ")".
;;
;; In:    HL = the text, A = the character there
;; Out:   E = the count, 255 if there is none, HL = the text after the ")"
;; Errors: Syntax error, Illegal function call (5)
;; Also: MIDRST (GWBAS)
.proc ReadMidCount
    LD E,$FF                        ; all the characters
    CP $29                          ; ")": no count
    JP Z,Close
    CALL CheckCharacter
    .byte ','
    CALL EvaluateByte               ; E = the count
    ;; Also: MID2 (GWBAS)
    Close:
    CALL CheckCharacter
    .byte ')'
    RET
.endproc

;; Runs FRE, giving the free bytes between the arrays and the strings, after collecting garbage for a string
;; argument.
;;
;; In:    AccumulatorLow = the FAC: the argument
;; Out:   AccumulatorLow = the free bytes, a single
;; Also: FN_FRE (L2BAS), FRE (GWBAS)
.proc FreFunction
    CALL TestValueType              ; zero = a string
    JP NZ,Difference
    CALL FreeAccumulatorString
    CALL CollectGarbage
    ;; Also: CLCDIF (GWBAS)
    Difference:
    EX DE,HL
    LD HL,[ArraysEnd]
    EX DE,HL
    LD HL,[StringsBottom]
    JP ReturnDifference             ; HL - DE as the result
.endproc
