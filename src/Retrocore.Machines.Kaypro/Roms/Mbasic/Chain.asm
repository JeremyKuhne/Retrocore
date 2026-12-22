; retrocore: style=strict
;; MBASIC 5.21: WHILE, WEND, CALL, CHAIN, COMMON AND WRITE (FIVEO)
;;
;; The BASIC-80 5.0 statements that GW-BASIC keeps in FIVEO.ASM, in the same order, with CALL between WEND and
;; CHAIN, and after WRITE the file-number routines of the 8080 disk code (DSKCOM):
;;
;; - WHILE and WEND share <EvaluateWhile>, which evaluates the condition and pushes or drops the 7-byte WHILE entry on
;;   the stack. <FindWhileEntry> finds an entry, skipping FOR entries.
;; - CALL (<CallStatement>, CALLS in Microsoft's source) calls a machine-language routine with up to 32 parameters'
;;   addresses, passed in HL, DE and BC.
;; - CHAIN loads and runs another program, keeping the variables COMMON names or all of them (ALL), and can MERGE it
;;   and DELETE lines first. It scans the program for COMMON statements and marks their variables
;;   (<MarkCommonVariables> to <MarkCommonVariables::CheckComma>), squeezes out the rest (<DeleteUnmarkedSimple> to
;;   <DeleteUnmarkedArrays::NextArray>), copies the strings in the program text into string space
;;   (<CopyProgramStrings> to <CopyProgramString>), moves the variables up out of the way (<LoadChainedProgram>) and
;;   loads the program through <LoadStatement::FromChain> or <MergeStatement::ReadProgram> in Disk1.asm, which come
;;   back to <FinishChain> to move the variables back and run it.
;; - WRITE prints values separated by commas, with strings in quotes.
;; - <ReadInputFileNumber>, <ReadFileNumber>, <EvaluateFileNumber> and their entries read a #file number and point
;;   <ActiveFile> at the file's block, and <FindFileBuffer> finds a file's data buffer.
;;
;; Runs at $4C58-$5160. The main entry points are the statement handlers, which <ExecuteStatement> reaches through
;; <StatementTable>; <FinishChain>, which the loader returns to; and <ReadInputFileNumber>, <ReadFileNumber>,
;; <SetCurrentFile>, <EvaluateFileNumber>, <FindFileFromAccumulator>, <FindFile> and <FindFileBuffer>, which the disk
;; statements and functions call.

;; Runs WHILE: loops through the body while the condition is true, or skips past its WEND.
;;
;; A WHILE entry on the stack is the WHILE token ($B4), the text after the matching WEND, the text after the
;; WHILE and the WHILE's line number: 7 bytes. A WHILE already on the stack for the same WEND, left by a GOTO out
;; of the loop, is dropped with everything above it.
;;
;; In:    HL = the text after WHILE, the condition
;; Errors: WHILE without WEND
;; Also: WHILE (GWBAS)
.proc WhileStatement
    LD [ForText],HL                 ; keep the WHILE's text
    CALL FindWend                   ; HL = the matching WEND, or the error
    CALL GetNextCharacter           ; the character after the WEND
    EX DE,HL                        ; DE = the text after the WEND
    CALL FindWhileEntry             ; an entry for this loop already?
    INC SP                          ; drop the return address to NextStatement
    INC SP
    JP NZ,NewEntry
    ADD HL,BC                       ; drop everything up to the old entry, and it
    LD SP,HL
    LD [StatementStack],HL
    ;; Builds the WHILE entry and goes on to evaluate the condition.
    ;; Also: WNOTOL (GWBAS)
    NewEntry:
    LD HL,[CurrentLine]             ; the WHILE's line
    PUSH HL
    LD HL,[ForText]                 ; the text after WHILE
    PUSH HL
    PUSH DE                         ; the text after WEND
    JP EvaluateWhile
.endproc

;; Runs WEND: evaluates the condition of its WHILE again, and loops or goes on past the WEND.
;;
;; In:    zero = set at the end of the statement, HL = the text after WEND
;; Errors: Syntax error if anything follows; WEND without WHILE
;; Also: WEND (GWBAS)
.proc WendStatement
    JP NZ,SyntaxError               ; WEND takes no argument
    EX DE,HL                        ; DE = the text after WEND
    CALL FindWhileEntry             ; HL = its WHILE entry
    JP NZ,WendWithoutWhileError
    LD SP,HL                        ; drop whatever is above the entry
    LD [StatementStack],HL
    EX DE,HL
    LD HL,[CurrentLine]
    EX DE,HL
    EX DE,HL
    LD [NextScanLine],HL            ; the WEND's line, if the loop ends
    EX DE,HL
    INC HL                          ; skip the WEND text pointer
    INC HL
    LD E,[HL]                       ; DE = the text after WHILE
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]                       ; HL = the WHILE's line
    INC HL
    LD H,[HL]
    LD L,A
    LD [CurrentLine],HL             ; back on the WHILE's line, for errors
    EX DE,HL
.endproc

;; Evaluates the WHILE condition: true runs the body with the WHILE token pushed, false continues after the WEND.
;;
;; In:    HL = the condition's text, the stack = the WHILE entry without its token
;; Also: FNWEND (GWBAS)
.proc EvaluateWhile
    CALL EvaluateExpression
    PUSH HL
    CALL GetSign                    ; zero = set for false
    POP HL
    JP Z,EndLoop
    LD BC,TOKEN_WHILE               ; the WHILE token
    LD B,C
    PUSH BC
    INC SP                          ; push just the one byte
    JP NextStatement
    ;; Ends the loop: drops the WHILE entry and continues after the WEND, on its line.
    ;; Also: FLSWHL (GWBAS)
    EndLoop:
    LD HL,[NextScanLine]            ; the WEND's line
    LD [CurrentLine],HL
    POP HL                          ; the text after WEND
    POP BC                          ; drop the text after WHILE
    POP BC                          ; and the line number
    JP NextStatement
.endproc

;; Searches the stack for the WHILE entry whose WEND text pointer is DE, skipping FOR entries.
;;
;; The search starts above the caller's two return addresses and stops at the first entry that is not a FOR or
;; a WHILE, such as a GOSUB.
;;
;; In:    DE = the text after the WEND
;; Out:   zero = set if found, HL = the entry's WEND text pointer, BC = the rest of the entry's length, 6
;; Also: FNDWND (GWBAS)
.proc FindWhileEntry
    LD HL,$0004                     ; past the return addresses
    ADD HL,SP
    ;; Looks at the entry at HL, skipping a FOR entry.
    ;; Also: FNDWN2 (GWBAS)
    CheckEntry:
    LD A,[HL]                       ; the entry's token
    INC HL
    LD BC,TOKEN_FOR                 ; the FOR token
    CP C
    JP NZ,CheckWhile
    LD BC,$0010                     ; the rest of a FOR entry
    ADD HL,BC
    JP CheckEntry
    ;; Checks a WHILE entry's WEND text pointer, and returns if it matches or is not a WHILE entry.
    ;; Also: FNDWN3 (GWBAS)
    CheckWhile:
    LD BC,TOKEN_WHILE               ; the WHILE token
    CP C
    RET NZ                          ; neither: not found
    PUSH HL
    LD A,[HL]                       ; HL = the entry's WEND text pointer
    INC HL
    LD H,[HL]
    LD L,A
    CALL CompareHlDe
    POP HL
    LD BC,$0006                     ; the rest of a WHILE entry
    RET Z                           ; this WEND's
    ADD HL,BC
    JP CheckEntry
.endproc

;; Gives a WEND without WHILE error.
;; Also: WEERR (GWBAS)
.proc WendWithoutWhileError
    LD DE,ERROR_WEND_WITHOUT_WHILE
    JP ReportError
.endproc

;; Runs CALL: calls the machine-language routine whose address is in a variable, passing its parameters.
;;
;; The syntax is CALL var[(param,...)], with up to 32 parameters, each a variable. CALL passes the addresses of their
;; values: the first in HL, the second in DE, the third in BC. With more than three, BC points to the third and the rest
;; follow it. Nothing refuses more than 32, whose addresses run over the stack above the block. The routine returns with
;; a RET to <CallStatement::AfterRoutine>, which goes on with the next statement.
;;
;; In:    HL = the text after CALL
;; Out:   HL = the text after the statement
;; Errors: Out of memory if the stack has no room for the parameters
;; Also: CALLS (GWBAS)
.proc CallStatement
    LD A,$80
    LD [SubscriptMode],A            ; FindVariable: no array
    CALL FindVariable               ; DE = the variable
    PUSH HL
    EX DE,HL
    CALL TestValueType
    CALL LoadNumber                 ; FAC = the variable's value
    CALL ConvertToAddress           ; HL = the routine's address
    LD [WorkA],HL                   ; kept for CallRoutine
    LD C,$20                        ; room for 32 words
    CALL CheckStackRoom
    POP DE                          ; DE = the text
    LD HL,$FFC0                     ; 64 bytes for the parameters' addresses
    ADD HL,SP
    LD SP,HL
    EX DE,HL                        ; HL = the text, DE = the parameter block
    LD C,$20                        ; up to 32 parameters
    DEC HL
    CALL GetNextCharacter
    LD [Work],HL                    ; the text to continue at, if there are none
    JP Z,CallRoutine                ; no parameters
    CALL CheckCharacter
    .byte '('
    ;; Stores the next parameter's address in the parameter block.
    ;;
    ;; In:    HL = the text, DE = the block's next word, C = 33 less its number
    ;; Also: GETPAR (GWBAS)
    NextParameter:
    PUSH BC
    PUSH DE
    CALL FindVariable               ; DE = the parameter's value
    EX [SP],HL                      ; HL = the block's next word
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    EX [SP],HL
    POP DE
    POP BC
    LD A,[HL]
    CP ','                          ; another parameter?
    JP NZ,EndParameters
    DEC C
    CALL GetNextCharacter
    JP NextParameter
    ;; Loads the first three parameters' addresses into HL, DE and BC, or points BC at the third and the rest.
    ;; Also: ENDPAR (GWBAS)
    EndParameters:
    CALL CheckCharacter
    .byte ')'
    LD [Work],HL                    ; the text to continue at
    LD A,$21
    SUB C                           ; A = the number of parameters
    POP HL                          ; the first
    DEC A
    JP Z,CallRoutine
    POP DE                          ; the second
    DEC A
    JP Z,CallRoutine
    POP BC                          ; the third
    DEC A
    JP Z,CallRoutine
    PUSH BC                         ; more: BC points at the third, with the rest after it
    PUSH HL
    LD HL,$0002
    ADD HL,SP
    LD B,H
    LD C,L
    POP HL
    ;; Calls the routine at <WorkA> with HL as it is, to return to <CallStatement::AfterRoutine>.
    ;; Also: CALLST (GWBAS)
    CallRoutine:
    PUSH HL
    LD HL,AfterRoutine
    EX [SP],HL                      ; the return address
    PUSH HL
    LD HL,[WorkA]                   ; the routine
    EX [SP],HL
    RET                             ; jump to it, with HL restored
    ;; Returns from a CALLed routine: restores the stack and goes on with the next statement.
    ;; Also: CALLRT (GWBAS)
    AfterRoutine:
    LD HL,[StatementStack]          ; drop the parameter block, whatever the routine left
    LD SP,HL
    LD HL,[Work]
    JP NextStatement
.endproc

;; Runs CHAIN: loads and runs another program, keeping the variables COMMON names.
;;
;; The syntax is CHAIN [MERGE] file[,[line][,ALL][,DELETE range]]. With ALL every variable is kept. MERGE
;; adds the file, which must be in ASCII, to the program instead of replacing it, after deleting the lines of the
;; DELETE range. The new program starts at the given line, or its first.
;;
;; In:    HL = the text after CHAIN
;; Errors: Illegal function call for a bad range, Undefined line number for a missing line, and the loader's
;;   file errors
;; Also: CHAIN (GWBAS)
.proc ChainStatement
    XOR A
    LD [Merging],A                  ; assume no MERGE
    LD [MergeDelete],A              ; and no DELETE
    LD A,[HL]
    LD DE,TOKEN_MERGE               ; the MERGE token
    CP E
    JP NZ,OpenProgram
    LD [Merging],A                  ; MERGE
    INC HL
    ;; Reads CHAIN's file name and opens the file, then the line number to start at.
    ;; Also: NTCHNM (GWBAS)
    OpenProgram:
    DEC HL
    CALL GetNextCharacter
    CALL OpenProgramFile            ; open the program file
    PUSH HL
    LD HL,$0000
    LD [ChainLine],HL               ; no line given
    POP HL
    DEC HL
    CALL GetNextCharacter
    JP Z,MarkCommonVariables        ; nothing more
    CALL CheckCharacter
    .byte ','
    CP ','
    JP Z,ReadOptions                ; no line number
    CALL EvaluateExpression
    PUSH HL
    CALL ConvertToAddress           ; HL = the line number
    LD [ChainLine],HL
    POP HL
    DEC HL
    CALL GetNextCharacter
    JP Z,MarkCommonVariables
    ;; Reads CHAIN's ALL and DELETE options.
    ;; Also: NTLINF (GWBAS)
    ReadOptions:
    CALL CheckCharacter
    .byte ','
    LD DE,TOKEN_DELETE              ; the DELETE token
    CP E
    JP Z,ReadDeleteRange
    CALL CheckCharacter
    .byte 'A'
    CALL CheckCharacter
    .byte 'L'
    CALL CheckCharacter
    .byte 'L'
    JP Z,CopyProgramStrings         ; ALL: keep every variable
    CALL CheckCharacter
    .byte ','
    CP E
    JP NZ,SyntaxError               ; only DELETE may follow ALL
    OR A                            ; nonzero: ALL was given
    ;; Reads the DELETE range, checking that its last line exists, and keeps it for <LoadChainedProgram>.
    ;;
    ;; In:    zero = clear if ALL was given
    ;; Also: CHMWDL (GWBAS)
    ReadDeleteRange:
    PUSH AF                         ; whether ALL was given
    LD [MergeDelete],A              ; DELETE
    CALL GetNextCharacter
    CALL ReadLineRange              ; BC = the first line, the stack = the last's number
    PUSH BC
    CALL RestoreLineNumbers         ; line pointers back to numbers
    POP BC
    POP DE                          ; DE = the last line's number
    PUSH BC
    LD H,B
    LD L,C
    LD [DeleteStart],HL             ; the range's first line
    CALL FindLine                   ; the last line, which must exist
    JP NC,CheckRange
    LD D,H
    LD E,L
    LD [DeleteEnd],HL               ; the line after the range
    POP HL
    CALL CompareHlDe                ; the start must come before the end
    ;; Gives an Illegal function call error for a bad DELETE range, else goes on.
    CheckRange:
    JP NC,IllegalFunctionCall
    POP AF
    JP NZ,CopyProgramStrings        ; ALL: keep every variable
.endproc

;; Scans the program for COMMON statements and marks their variables, setting bit 7 of each name's second byte.
;; Also: NTCHAL (GWBAS)
.proc MarkCommonVariables
    LD HL,[CurrentLine]
    PUSH HL                         ; kept for DeleteUnmarkedSimple
    LD HL,[ProgramStart]
    DEC HL
    ;; Starts scanning the next line.
    ;; Also: CLPSC1 (GWBAS)
    NextLine:
    INC HL
    LD A,[HL]                       ; a zero link ends the program
    INC HL
    OR [HL]
    JP Z,DeleteUnmarkedSimple
    INC HL
    LD E,[HL]                       ; DE = the line number
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [CurrentLine],HL             ; for errors
    EX DE,HL
    ;; Looks at the next statement's first token.
    ;; Also: CSTSCN (GWBAS)
    ScanStatement:
    CALL GetNextCharacter
    ;; Goes on scanning from the character in A, after a statement or a COMMON.
    ;; Also: AFTCOM (GWBAS)
    CheckStatement:
    OR A
    JP Z,NextLine                   ; the end of the line
    CP ':'
    JP Z,ScanStatement              ; the next statement
    LD DE,TOKEN_COMMON              ; the COMMON token
    CP E
    JP Z,ReadCommon
    CALL GetNextCharacter
    CALL DataStatement              ; skip the statement
    DEC HL
    JP ScanStatement
    ;; Starts reading a COMMON statement's variables.
    ;; Also: DOCOMM (GWBAS)
    ReadCommon:
    CALL GetNextCharacter
    JP Z,CheckStatement
    ;; Marks the next COMMON variable, an array if it is followed by a parenthesis.
    ;; Also: NXTCOM (GWBAS)
    NextName:
    PUSH HL
    LD A,$01
    LD [SubscriptMode],A            ; FindExistingVariable: look for an array
    CALL FindExistingVariable       ; zero = set if the array exists
    JP Z,MarkArray
    LD A,B
    OR $80                          ; marked already?
    LD B,A
    XOR A
    CALL FindArrayToErase           ; search the arrays for the marked name
    LD A,$00
    LD [SubscriptMode],A
    JP NZ,CheckMissingArray
    LD A,[HL]
    CP '('
    JP NZ,FindSimple                ; no parenthesis: a simple variable
    POP AF                          ; drop the saved text pointer
    JP SkipParentheses              ; already marked
    ;; Gives an Illegal function call for an array COMMON names but no DIM created, else tries a simple variable.
    ;; Also: NTFN2T (GWBAS)
    CheckMissingArray:
    LD A,[HL]
    CP '('
    JP Z,IllegalFunctionCall
    ;; Looks the name up as a simple variable, marked or not, and marks it.
    ;; Also: SCNSMP (GWBAS)
    FindSimple:
    POP HL                          ; the name again
    CALL FindExistingVariable       ; DE = the variable, or 0
    LD A,D
    OR E
    JP NZ,MarkFound
    LD A,B
    OR $80                          ; marked already?
    LD B,A
    LD DE,CheckFound
    PUSH DE
    LD DE,FindExistingVariable::AfterSearch ; FindSimpleVariable returns through it to CheckFound
    PUSH DE
    LD A,[ValueType]
    LD D,A
    JP FindSimpleVariable           ; search the simple variables
    ;; Gives an Illegal function call error for a COMMON variable that does not exist, else marks it.
    ;;
    ;; In:    DE = the variable's value, or 0
    ;; Also: COMPT2 (GWBAS)
    CheckFound:
    LD A,D
    OR E
    JP Z,IllegalFunctionCall
    ;; Marks the variable whose value DE points at, then goes on with <MarkCommonVariables::AfterName>.
    ;; Also: COMFNS (GWBAS)
    MarkFound:
    PUSH HL
    LD B,D
    LD C,E
    LD HL,AfterName
    PUSH HL
    ;; Marks the variable name before BC as COMMON, setting bit 7 of its second character.
    ;; Also: CBAKBL (GWBAS)
    MarkName:
    DEC BC
    ;; Backs BC up over the name's extra characters, which have bit 7 set.
    ;; Also: LPBKNC (GWBAS)
    SkipNameBack:
    LD A,[BC]
    DEC BC
    OR A
    JP M,SkipNameBack
    LD A,[BC]
    OR $80                          ; COMMON
    LD [BC],A
    RET
    ;; Marks an existing array named in COMMON.
    ;; Also: FNDAAY (GWBAS)
    MarkArray:
    LD [SubscriptMode],A            ; A = 0
    LD A,[HL]
    CP '('
    JP NZ,FindSimple                ; no parenthesis: a simple variable after all
    EX [SP],HL                      ; keep the text pointer, drop the saved one
    DEC BC                          ; back up over the length
    DEC BC
    CALL MarkName
    ;; Goes on after a marked variable: the end of the statement, a parenthesis or a comma.
    ;; Also: BCKUCM (GWBAS)
    AfterName:
    POP HL
    DEC HL
    CALL GetNextCharacter
    JP Z,CheckStatement
    CP '('
    JP NZ,CheckComma
    ;; Skips the parentheses after a COMMON array's name.
    ;; Also: COMADY (GWBAS)
    SkipParentheses:
    CALL GetNextCharacter
    CALL CheckCharacter
    .byte ')'
    JP Z,CheckStatement
    ;; Checks for the comma before the next COMMON variable.
    ;; Also: CHKCST (GWBAS)
    CheckComma:
    CALL CheckCharacter
    .byte ','
    JP NextName
.endproc

;; Deletes the simple variables not marked as COMMON, clearing the marks.
;; Also: CLPFIN (GWBAS)
.proc DeleteUnmarkedSimple
    POP HL
    LD [CurrentLine],HL             ; back to CHAIN's line
    EX DE,HL
    LD HL,[ArraysStart]
    EX DE,HL
    LD HL,[VariablesStart]
    ;; Checks the next simple variable, deleting it unless it is marked.
    ;; Also: CLPSLP (GWBAS)
    NextSimple:
    CALL CompareHlDe
    JP Z,DeleteUnmarkedArrays       ; the end of the simple variables
    PUSH HL
    LD C,[HL]                       ; C = the type, the value's length
    INC HL
    INC HL
    LD A,[HL]                       ; the mark
    OR A
    PUSH AF
    AND $7F                         ; clear it
    LD [HL],A
    INC HL
    CALL SkipCountedName            ; skip the rest of the name
    LD B,$00
    ADD HL,BC                       ; HL = the next variable
    POP AF
    POP BC                          ; BC = this one
    JP M,NextSimple                 ; marked: keep it
    PUSH BC
    CALL DeleteVariable
    LD HL,[ArraysStart]
    ADD HL,DE                       ; the arrays moved down
    LD [ArraysStart],HL
    EX DE,HL
    POP HL
    JP NextSimple
.endproc

;; Deletes the variable or array from BC to HL, moving everything up to <ArraysEnd> down over it.
;;
;; In:    BC = the start, HL = the end
;; Out:   DE = the change in size, negative, HL = BC = the new <ArraysEnd>
;; Also: VARDLS (GWBAS)
.proc DeleteVariable
    EX DE,HL
    LD HL,[ArraysEnd]
    ;; Moves the bytes from DE up to <ArraysEnd> down to BC.
    ;; Also: DLSVLP (GWBAS)
    MoveByte:
    CALL CompareHlDe
    LD A,[DE]
    LD [BC],A
    INC DE
    INC BC
    JP NZ,MoveByte
    LD A,C                          ; DE = BC-HL, the change
    SUB L
    LD E,A
    LD A,B
    SBC A,H
    LD D,A
    DEC DE
    DEC BC
    LD H,B
    LD L,C
    LD [ArraysEnd],HL
    RET
.endproc

;; Deletes the arrays not marked as COMMON, clearing the marks.
;; Also: DNCMDS (GWBAS)
.proc DeleteUnmarkedArrays
    EX DE,HL
    LD HL,[ArraysEnd]
    EX DE,HL
    ;; Checks the next array, deleting it unless it is marked.
    ;; Also: CLPAKP (GWBAS)
    NextArray:
    CALL CompareHlDe
    JP Z,CopyProgramStrings         ; the end of the arrays
    PUSH HL
    INC HL
    INC HL
    LD A,[HL]                       ; the mark
    OR A
    PUSH AF
    AND $7F                         ; clear it
    LD [HL],A
    INC HL
    CALL SkipCountedName            ; skip the rest of the name
    LD C,[HL]                       ; BC = the array's length
    INC HL
    LD B,[HL]
    INC HL
    ADD HL,BC                       ; HL = the next array
    POP AF
    POP BC                          ; BC = this one
    JP M,NextArray                  ; marked: keep it
    PUSH BC
    CALL DeleteVariable
    EX DE,HL                        ; DE = ArraysEnd
    POP HL
    JP NextArray
.endproc

;; Copies the strings of the kept string variables that are in the program text into string space.
;; Also: DNCMDA (GWBAS)
.proc CopyProgramStrings
    LD HL,[VariablesStart]
    ;; Checks the next simple variable, copying its string if it is a string variable.
    ;; Also: CSVAR (GWBAS)
    NextSimple:
    EX DE,HL
    LD HL,[ArraysStart]
    EX DE,HL
    CALL CompareHlDe
    JP Z,NextArray                  ; on to the arrays
    LD A,[HL]                       ; the type
    INC HL
    INC HL
    INC HL
    PUSH AF
    CALL SkipCountedName            ; skip the rest of the name
    POP AF
    CP $03                          ; a string?
    JP NZ,SkipValue
    CALL CopyProgramString
    XOR A                           ; CopyProgramString has skipped the descriptor
    ;; Skips the variable's value, A bytes.
    ;; Also: CSKPVA (GWBAS)
    SkipValue:
    LD E,A
    LD D,$00
    ADD HL,DE
    JP NextSimple
    ;; Drops the saved array pointer and checks the next array.
    ;; Also: CAYVA2 (GWBAS)
    SkipArray:
    POP BC
    ;; Checks the next array, copying the strings of a string array.
    ;; Also: CAYVAR (GWBAS)
    NextArray:
    EX DE,HL
    LD HL,[ArraysEnd]
    EX DE,HL
    CALL CompareHlDe
    JP Z,LoadChainedProgram         ; all done
    LD A,[HL]                       ; the type
    INC HL
    INC HL
    PUSH AF
    INC HL
    CALL SkipCountedName            ; skip the rest of the name
    LD C,[HL]                       ; BC = the array's length
    INC HL
    LD B,[HL]
    INC HL
    POP AF
    PUSH HL
    ADD HL,BC                       ; HL = the next array
    CP $03                          ; a string array?
    JP NZ,SkipArray
    LD [Work3],HL                   ; its end
    POP HL
    LD C,[HL]                       ; skip the number of dimensions and their sizes
    LD B,$00
    ADD HL,BC
    ADD HL,BC
    INC HL
    ;; Copies the next string of a string array, until <Work3>, its end.
    ;; Also: CAYSTR (GWBAS)
    NextElement:
    EX DE,HL
    LD HL,[Work3]
    EX DE,HL
    CALL CompareHlDe
    JP Z,NextArray
    LD BC,NextElement               ; come back for the next element
    PUSH BC
.endproc

;; Copies the string of the descriptor at HL into string space if it is in the program text.
;;
;; Strings above <VariablesStart> are in string space already, and strings below <ProgramStart> are in the file
;; buffers; those are left alone.
;;
;; In:    HL = the descriptor
;; Out:   HL = the byte after the descriptor
;; Also: CDVARS (GWBAS)
.proc CopyProgramString
    LD A,[HL]                       ; A = the length
    INC HL
    LD E,[HL]                       ; DE = the text
    INC HL
    LD D,[HL]
    INC HL
    OR A
    RET Z                           ; an empty string
    PUSH HL
    LD HL,[VariablesStart]
    CALL CompareHlDe
    POP HL
    RET C                           ; in string space
    PUSH HL
    LD HL,[ProgramStart]
    CALL CompareHlDe
    POP HL
    RET NC                          ; in a buffer
    PUSH HL
    DEC HL                          ; back to the descriptor
    DEC HL
    DEC HL
    PUSH HL
    CALL CopyString                 ; copy the string into NewDescriptor
    POP HL
    LD B,$03
    CALL CopyNumber::NextByte       ; the new descriptor over the old
    POP HL
    RET
.endproc

;; Moves the variables up into the top of string space, deletes the DELETE range, and loads the new program.
;; Also: DNCCLS (GWBAS)
.proc LoadChainedProgram
    CALL CollectGarbage             ; collect the unused strings
    LD HL,[ArraysEnd]
    LD B,H
    LD C,L                          ; BC = the end of the variables
    EX DE,HL
    LD HL,[VariablesStart]
    EX DE,HL
    LD HL,[ArraysStart]
    LD A,L                          ; HL = the simple variables' length
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    LD [Work9],HL                   ; kept for FinishChain
    LD HL,[StringsBottom]
    LD [SavedStringBottom],HL       ; StringsBottom, restored by FinishChain
    CALL CopyBlockUp                ; move the variables up below StringsBottom
    LD H,B
    LD L,C
    DEC HL
    LD [StringsBottom],HL           ; the strings end below them now
    LD A,[MergeDelete]              ; DELETE?
    OR A
    JP Z,Load
    LD HL,[DeleteStart]
    LD B,H
    LD C,L
    LD HL,[DeleteEnd]
    CALL RemoveText                 ; delete the range
    LD [ArraysStart],HL             ; no variables, in case loading fails
    LD [ArraysEnd],HL
    CALL LinkProgram                ; link the lines again
    ;; Loads the new program, by MERGE or by LOAD, which come back to <FinishChain>.
    ;; Also: NTMDLT (GWBAS)
    Load:
    LD A,$01
    LD [Chaining],A                 ; chaining
    LD A,[Merging]
    OR A
    JP NZ,MergeStatement::ReadProgram ; merge it
    LD A,[HighestFile]
    LD [SavedFileCount],A           ; kept while the loader closes the files
    JP LoadStatement::FromChain     ; load it
.endproc

;; Moves the kept variables back down after the new program and runs it, the end of CHAIN.
;;
;; The loader comes here after loading a program for CHAIN.
;;
;; Errors: Undefined line number if the line to start at does not exist
;; Also: CHNRET (GWBAS)
.proc FinishChain
    XOR A
    LD [Chaining],A                 ; no longer chaining
    LD [Merging],A
    LD HL,[VariablesStart]
    LD B,H
    LD C,L                          ; BC = where the variables go
    LD HL,[Work9]                   ; the simple variables' length
    ADD HL,BC
    LD [ArraysStart],HL
    LD HL,[StringsBottom]
    INC HL
    EX DE,HL                        ; DE = the variables, up in string space
    LD HL,[SavedStringBottom]
    LD [StringsBottom],HL
    ;; Moves the variables down, from DE up to HL, to BC.
    ;; Also: MVBKVR (GWBAS)
    MoveByte:
    CALL CompareHlDe
    LD A,[DE]
    LD [BC],A
    INC DE
    INC BC
    JP NZ,MoveByte
    DEC BC
    LD H,B
    LD L,C
    LD [ArraysEnd],HL               ; their new end
    EX DE,HL
    LD HL,[ChainLine]
    EX DE,HL
    LD HL,[ProgramStart]
    DEC HL
    LD A,D
    OR E
    JP Z,NextStatement              ; no line: run from the start
    CALL FindLine
    JP NC,UndefinedLine
    DEC BC                          ; just before the line
    LD H,B
    LD L,C
    JP NextStatement
    ; COMMON's own handler, which nothing uses: StatementTable sends COMMON straight to DataStatement, to skip it.
    JP DataStatement
.endproc

;; Runs WRITE: prints values separated by commas, strings in quotes, to the console or a #file.
;;
;; A number is printed without the space a positive number has before it. On a random file the rest of the record is
;; filled with spaces before the new line. When only the 2 bytes for the return and line feed are left, there is nothing
;; to fill, but it is filled all the same, and the statement ends in a FIELD overflow, a bug of Microsoft's.
;;
;; In:    HL = the text after WRITE
;; Errors: Bad file mode if the file is not open for output
;; Also: WRITE (GWBAS)
.proc WriteStatement
    LD C,FILE_MODE_SEQUENTIAL_OUTPUT ; sequential output
    CALL ReadFileNumber             ; a #file, if there is one
    DEC HL
    CALL GetNextCharacter
    JP Z,EndLine                    ; nothing to write: just a new line
    ;; Evaluates and prints the next value.
    ;; Also: WRTMLP (GWBAS)
    NextValue:
    CALL EvaluateExpression
    PUSH HL
    CALL TestValueType              ; zero = set for a string
    JP Z,PrintQuoted
    CALL FormatNumber               ; the number as text
    CALL ScanString                 ; and as a string
    LD HL,[AccumulatorLow]          ; its descriptor
    INC HL
    LD E,[HL]                       ; DE = its text
    INC HL
    LD D,[HL]
    LD A,[DE]
    CP Ascii::SP                    ; the space of a positive number?
    JP NZ,PrintNumber
    INC DE                          ; drop it
    LD [HL],D
    DEC HL
    LD [HL],E
    DEC HL
    DEC [HL]                        ; one character shorter
    ;; Prints the number.
    ;; Also: WRTNEG (GWBAS)
    PrintNumber:
    CALL PrintStringValue
    ;; Goes on after a value: the end of the statement, or a comma or semicolon and the next value.
    ;; Also: NXTWRV (GWBAS)
    AfterItem:
    POP HL
    DEC HL
    CALL GetNextCharacter
    JP Z,EndLine
    CP ';'                          ; a semicolon?
    JP Z,PrintComma
    CALL CheckCharacter
    .byte ','
    DEC HL                          ; for the GetNextCharacter that follows
    ;; Skips the separator and prints a comma before the next value.
    ;; Also: WASEMI (GWBAS)
    PrintComma:
    CALL GetNextCharacter
    LD A,','
    CALL PrintCharacter
    JP NextValue
    ;; Prints a string value in quotes.
    ;; Also: WRTSTR (GWBAS)
    PrintQuoted:
    LD A,'"'
    CALL PrintCharacter
    CALL PrintStringValue
    LD A,'"'
    CALL PrintCharacter
    JP AfterItem
    ;; Ends WRITE with a new line, first filling the rest of a random file's record with spaces.
    ;; Also: WRTFIN (GWBAS)
    EndLine:
    PUSH HL
    LD HL,[ActiveFile]
    LD A,H
    OR L
    JP Z,PrintLineEnd               ; the console
    LD A,[HL]                       ; the file's mode
    CP FILE_MODE_RANDOM             ; random?
    JP NZ,PrintLineEnd
    CALL CompareRecordPosition      ; DE = the bytes used
    LD A,L                          ; HL = the bytes left
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    LD DE,$FFFE                     ; less 2 for the return and line feed
    ADD HL,DE
    JP NC,PrintLineEnd              ; no room: the error comes with the new line
    ;; Prints HL spaces, 65536 for 0.
    ;; Also: NXTWSP (GWBAS)
    PrintSpace:
    LD A,' '
    CALL PrintCharacter
    DEC HL
    LD A,H
    OR L
    JP NZ,PrintSpace
    ;; Prints the new line and sends output back to the console.
    ;; Also: NTRNDW (GWBAS)
    PrintLineEnd:
    POP HL
    CALL PrintNewLine
    JP FinishPrint
.endproc

;; Reads a #file number, if there is one, for a statement that reads a sequential file, and points <ActiveFile> at it.
;;
;; In:    HL = the text, A = its character
;; See:   <ReadFileNumber>
;; Also: FILINP (GWBAS)
.proc ReadInputFileNumber
    LD C,FILE_MODE_SEQUENTIAL_INPUT ; sequential input
.endproc

;; Reads a #file number, if there is one, checks the file's mode and points <ActiveFile> at it.
;;
;; A random file is accepted for either mode.
;;
;; In:    HL = the text, A = its character, C = the mode wanted: 1 input, 2 output
;; Out:   HL = the text after the number and its comma, ActiveFile = the file, A unchanged if no # follows
;; Errors: Bad file number, Bad file mode
;; Also: FILGET (GWBAS)
.proc ReadFileNumber
    CP '#'                          ; #?
    RET NZ                          ; no: the console
    PUSH BC
    CALL EvaluateFileNumber         ; BC = the file's block, A = its mode
    POP DE
    CP E
    JP Z,SkipComma
    CP FILE_MODE_RANDOM             ; random files do for both
    JP NZ,BadFileModeError
    ;; Checks for the comma after the file number and sets <ActiveFile>.
    ;; Also: GDFILM (GWBAS)
    SkipComma:
    CALL CheckCharacter
    .byte ','
.endproc

;; Points <ActiveFile> at the file block in BC.
;;
;; In:    BC = the file's block
;; Out:   DE = BC
;; Keeps: AF, BC, HL
;; Also: FILSET (GWBAS)
.proc SetCurrentFile
    LD D,B
    LD E,C
    EX DE,HL
    LD [ActiveFile],HL
    EX DE,HL
    RET
.endproc

;; Reads a file number, with or without its #, and finds the file's block.
;;
;; In:    HL = the text, at the #
;; Out:   BC = the file's block, A = its mode, 0 if closed, zero = set if closed, HL = the text after the number
;; Errors: Bad file number
;; Also: FILSCN (GWBAS)
.proc EvaluateFileNumber
    DEC HL
    CALL GetNextCharacter
    CP '#'                          ; skip the #
    CALL Z,GetNextCharacter
    CALL EvaluateExpression
.endproc

;; Finds the block of the file whose number is in the FAC.
;; Also: FILFRM (GWBAS)
.proc FindFileFromAccumulator
    CALL ConvertToByte              ; A = the number
.endproc

;; Finds the block of the file whose number is in A.
;; Also: FILIDX (GWBAS)
.proc FindFile
    LD E,A
    ;; Finds the block of the file whose number is in E.
    ;;
    ;; In:    E = the file number
    ;; Out:   BC = the file's block, A = its mode, 0 if closed, zero = set if closed
    ;; Errors: Bad file number if E is above <HighestFile>
    ;; Keeps: HL
    ;; Also: FILID2 (GWBAS)
    ByE:
    LD A,[HighestFile]
    CP E
    JP C,BadFileNumberError
    LD D,$00
    PUSH HL
    LD HL,FileBlocks                ; the file blocks' addresses
    ADD HL,DE
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,[BC]                       ; the mode, the block's first byte
    OR A
    POP HL
    RET
.endproc

;; Finds the data buffer of the file whose number is in E.
;;
;; In:    E = the file number
;; Out:   DE = the buffer, BC = the file's block, A = its mode
;; Errors: Bad file number
;; Also: GETPTR (GWBAS)
.proc FindFileBuffer
    CALL FindFile::ByE
    LD HL,FileData::BUFFER          ; a sequential file's buffer
    CP FILE_MODE_RANDOM
    JP NZ,AddOffset
    LD HL,FileData::FIELD           ; a random file's
    ;; Adds the buffer's offset in HL to the block's address.
    AddOffset:
    ADD HL,BC
    EX DE,HL
    RET
.endproc
