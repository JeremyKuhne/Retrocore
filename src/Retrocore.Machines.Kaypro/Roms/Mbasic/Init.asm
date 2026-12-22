; retrocore: style=strict
;; MBASIC 5.21: STARTUP (GWINIT)
;;
;; Starts BASIC when CP/M runs MBASIC.COM, from the JP at $0100, as GW-BASIC's GWINIT.ASM does, step for step.
;; Runs at $5D6F-$5FFF, the top of the image. In order, <Initialize>:
;;
;; - sets up a stack, the console hooks that call CP/M's BIOS directly (its CONST, CONIN, CONOUT and LIST
;;   entries, found through the warm-start vector at $0001), and the record functions for the CP/M version
;;   (<Initialize::SetRecordFunctions>), and clears BASIC's flags;
;; - takes the top of memory from the BDOS address at $0006 and reads the command line in <DefaultDma>, MBASIC [file]
;;   [/F:files] [/M:memory] [/S:record size], where a number may be decimal or &H or &O (<ReadSwitchNumber>). The file
;;   name gets a quote before it, for RUN, and <Work8> points at it. /F: sets <HighestFile> (3 by default, at most
;;   15), /M: the highest address BASIC may use, /S: the largest random record (128 by default);
;; - lays out the file data blocks from <FirstFileBlock> up: file 0's, of <FileData::RECORD_LENGTH> bytes, then
;;   <HighestFile> blocks of <FileData::FIELD> bytes and a FIELD buffer of the record size each, filling <FileBlocks>.
;;   The program's text starts after them;
;; - gives the stack an eighth of the free memory, at most 512 bytes, at the top, with string space under it
;;   (<LayOutMemory>, <LayOutMemory::PlaceStack>), and prints <SignOnText>, the free bytes and <BytesFreeText>;
;; - goes to <FinishStartup>, which closes the files and runs the file named on the command line (<RunFile>), or goes
;;   to <ReadyForCommand>.
;;
;; <Initialize>, its messages and its command-line scan sit above <FinishStartup> so that they can be reclaimed once
;; BASIC has started: file 0's block starts at <FirstFileBlock>, just below <Initialize>, and the blocks and then the
;; program's text cover the rest. The variables <FieldTotalOrRecord>, <FieldPointer>, <RecordPointer> and <IsPut>, of
;; FIELD and the random GET and PUT (Disk2.asm), and <FinishStartup> itself, stay below <FirstFileBlock>.

;; FIELD: the total width of the fields so far; GET and PUT: the CP/M record (sector) being read or written.
;; Also: TEMPB (GWBAS), RECRD (GWBAS)
FieldTotalOrRecord:
    .byte $00, $00

;; GET and PUT: where the record's next byte is in the FIELD buffer.
;; Also: LBUFF (GWBAS)
FieldPointer:
    .byte $00, $00

;; GET and PUT: where the record's next byte is in the sector buffer.
;; Also: PBUFF (GWBAS)
RecordPointer:
    .byte $00, $00

;; GET and PUT: nonzero for PUT, zero for GET.
;; Also: PGTFLG (GWBAS)
IsPut:
    .byte $00

;; Finishes start-up: clears every file's data block and runs the program named on the command line, if any.
;;
;; <InitializeFiles> clears each data block's mode and closes the files. The zero before the program's text is set;
;; <Work8> points at the command line's file name, at the quote that <Initialize> put before it, or at a zero when there
;; is none.
;;
;; It ends at <RunFile>, with HL at the quote before the name, or at <ReadyForCommand>.
;;
;; In:    Work8 = the quote before the command line's file name, or a zero
;; Also: INITSA (GWBAS)
.proc FinishStartup
    CALL InitializeFiles            ; clear and close the data blocks
    LD HL,[ProgramStart]
    DEC HL
    LD [HL],$00                     ; the zero before the program
    LD HL,[Work8]
    LD A,[HL]
    OR A
    JP NZ,RunFile                   ; RUN "file
    JP ReadyForCommand
.endproc

;; The start of file 0's data block, which goes on over <Initialize> once BASIC has started.
FirstFileBlock:
    .byte $00, $00

;; Starts BASIC: reads the command line, lays out memory and the file blocks, and prints the sign-on banner.
;;
;; <CurrentLine> is $FFFE while starting up. LOAD makes it $FFFF, a direct line, when it opens the command line's file
;; (<LoadStatement::ReadHeader>, Disk1.asm), so that a Control-C while that program loads does not leave BASIC. The
;; BIOS's jump table is found from the warm-start vector at $0001; BASIC calls its console routines directly, through
;; the CALL operands it patches here (<NextStatement::StatusCall>, <CheckForKey::ConstCall> and
;; <InkeyFunction::ConstCall> for the status, <ReadKey::ConinCall> for input, <PrintOnConsole::ConoutCall> for output,
;; <SendToPrinter::ListCall> for the printer). Before CP/M 2 (<BDOS_VERSION> returns 0), random files are read and
;; written with the sequential functions.
;;
;; It ends at <FinishStartup>.
;;
;; Errors: Syntax error for an unknown switch, Illegal function call (<IllegalFunctionCall>) for /F: above 15, Out of
;;   memory (<OutOfMemoryError>) if the blocks or the stack do not fit
;; Also: INIT (GWBAS)
.proc Initialize
    LD HL,$603F                     ; a stack above the image, until memory is laid out
    LD SP,HL
    XOR A
    LD [ProtectedProgram],A         ; not protected
    LD [StackTop],HL
    LD SP,HL
    LD HL,CrunchBuffer-1
    LD [HL],':'                     ; a colon before CrunchBuffer, so direct statements restart
    CALL ResetStack                 ; A = 0
    LD [CursorColumn],A
    LD [StatementStack],HL
    LD HL,[BiosWarmBoot]            ; the BIOS's warm-start entry, at its jump table's +3
    LD BC,$0004
    ADD HL,BC                       ; HL = the address in JP CONST
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [InkeyFunction::ConstCall],HL ; the console status calls
    LD [CheckForKey::ConstCall],HL
    LD [NextStatement::StatusCall],HL
    EX DE,HL
    INC HL
    INC HL                          ; JP CONIN
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [ReadKey::ConinCall],HL      ; the console input call
    EX DE,HL
    INC HL
    INC HL                          ; JP CONOUT
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [PrintOnConsole::ConoutCall],HL ; the console output call
    EX DE,HL
    INC HL
    INC HL                          ; JP LIST
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [SendToPrinter::ListCall],HL ; the printer call
    LD C,BDOS_VERSION
    CALL Bdos                       ; BDOS: the version
    LD [CpmVersion],A
    OR A
    LD HL,(BDOS_WRITE << 8) | BDOS_READ ; CP/M 1: sequential records
    JP Z,SetRecordFunctions
    LD HL,(BDOS_WRITE_RANDOM << 8) | BDOS_READ_RANDOM ; CP/M 2: random records
    ;; Also: CPMVR1 (GWBAS)
    SetRecordFunctions:
    LD [ReadFunction],HL            ; the read function, then the write function (WriteFunction)
    LD HL,$FFFE
    LD [CurrentLine],HL             ; starting up
    XOR A
    LD [OutputSuppressed],A
    LD [InputEnd],A
    LD [Chaining],A                 ; no CHAIN
    LD [Merging],A                  ; no CHAIN MERGE
    LD [LastError],A                ; no EDIT after an error
    LD HL,$0000
    LD [PrinterColumn],HL
    LD HL,RECORD_SIZE
    LD [LongestRecord],HL           ; the largest record: 128 bytes
    LD HL,TemporaryDescriptors
    LD [NextTemporary],HL           ; no string temporaries
    LD HL,PreviousParameters
    LD [ParameterChain],HL          ; ParameterChain = PreviousParameters: no parameter blocks
    LD HL,[TopOfTpa]                ; the BDOS's address: the top of the memory programs may use
    LD [MemoryTop],HL
    LD A,$03
    LD [HighestFile],A              ; 3 files
    LD HL,EmptyFileName
    LD [Work8],HL                   ; no file to run
    LD A,[CommandLineRead]
    OR A
    JP NZ,LayOutMemory              ; started again: the command line is gone
    INC A
    LD [CommandLineRead],A
    LD HL,DefaultDma
    LD A,[HL]                       ; the command line's length
    OR A
    LD [Work8],HL
    JP Z,LayOutMemory               ; none
    LD B,[HL]
    INC HL
    ;; Also: TBFLP (GWBAS)
    MoveByte:
    LD A,[HL]                       ; move the line down over its length
    DEC HL
    LD [HL],A
    INC HL
    INC HL
    DEC B
    JP NZ,MoveByte
    DEC HL
    LD [HL],$00                     ; and end it, for GetNextCharacter
    LD [Work8],HL                   ; no file yet: this zero
    LD HL,DefaultDma-1
    CALL GetNextCharacter           ; the first character, past spaces
    OR A
    JP Z,LayOutMemory               ; only spaces
    CP '/'
    JP Z,EndFileName                ; a switch, no file
    DEC HL
    LD [HL],'"'                     ; a quote before the name, for RUN
    LD [Work8],HL
    INC HL
    ;; Also: ISSLH (GWBAS)
    SkipFileName:
    CP '/'
    JP Z,EndFileName
    CALL GetNextCharacter           ; through the file name
    OR A
    JP NZ,SkipFileName
    JP LayOutMemory
    ;; Also: FNDSLH (GWBAS)
    EndFileName:
    LD [HL],$00                     ; end the name at the slash
    CALL GetNextCharacter
    ;; Also: SCANS1 (GWBAS)
    ReadSwitch:
    CALL ReadUppercase              ; the switch in capitals
    CP 'S'
    JP Z,SetRecordSize
    CP 'M'
    PUSH AF                         ; zero for /M:
    JP Z,ReadNumber
    CP 'F'
    JP NZ,SyntaxError
    ReadNumber:
    CALL GetNextCharacter
    CALL CheckCharacter
    .byte ':'
    CALL ReadSwitchNumber           ; DE = the number
    POP AF
    JP Z,SetMemory
    LD A,D                          ; /F:
    OR A
    JP NZ,IllegalFunctionCall
    LD A,E
    CP 16
    JP NC,IllegalFunctionCall       ; at most 15 files
    LD [HighestFile],A
    JP NextSwitch
    SetMemory:
    EX DE,HL
    LD [MemoryTop],HL               ; the top of memory to use
    EX DE,HL
    ;; Also: FOK (GWBAS)
    NextSwitch:
    DEC HL
    CALL GetNextCharacter
    JP Z,LayOutMemory               ; the end of the line
    CALL CheckCharacter
    .byte '/'
    JP ReadSwitch                   ; the next switch
    ;; Also: WASS (GWBAS)
    SetRecordSize:
    CALL GetNextCharacter
    CALL CheckCharacter
    .byte ':'
    CALL ReadSwitchNumber           ; DE = the record size
    EX DE,HL
    LD [LongestRecord],HL           ; the largest record
    EX DE,HL
    JP NextSwitch
.endproc

;; A zero for <Work8> to point at when there is no file to run.
;; Also: DSEGZ (GWBAS)
EmptyFileName:
    .byte $00

;; Nonzero once <Initialize> has read the command line, so that starting again does not read what is left of it.
CommandLineRead:
    .byte $00

;; Lays out memory once the command line is read: the file data blocks, the program, strings and the stack.
;;
;; The top byte of memory is left unused, since <ValFunction> puts a zero after its string. The blocks are laid from
;; <FirstFileBlock> up: file 0's <FileData::RECORD_LENGTH> bytes, then <FileData::FIELD> bytes and the record size for
;; each of files 1 to <HighestFile>. The stack takes an eighth of what is left, but no more than 512 bytes
;; (<LayOutMemory::PlaceStack>), at the top, with string space below it, from <MemoryTop> down. <CheckMemoryRoom> checks
;; <MemoryTop> against <StringsBottom>. The free bytes are <MemoryTop> - <ProgramStart> - 2.
;;
;; It sets <ProgramStart>, <MemoryTop>, <StackTop>, <StringsBottom> and SP, and ends at <FinishStartup>.
;;
;; In:    MemoryTop = the top of memory, HighestFile = the number of files, LongestRecord = the largest record
;; Errors: Out of memory (<OutOfMemoryError>)
;; Also: DONCMD (GWBAS)
.proc LayOutMemory
    DEC HL                          ; no effect: HL is loaded next
    LD HL,[MemoryTop]
    DEC HL                          ; leave the top byte unused
    LD [MemoryTop],HL
    DEC HL                          ; the stack's top
    PUSH HL
    LD A,[HighestFile]
    LD HL,FirstFileBlock
    LD [ProgramFile],HL             ; file 0's block
    LD DE,FileBlocks
    LD [HighestFile],A
    INC A                           ; files 0 to HighestFile
    LD BC,FileData::RECORD_LENGTH   ; file 0's block is the shortest
    NextFile:
    EX DE,HL
    LD [HL],E                       ; the block's address into FileBlocks
    INC HL
    LD [HL],D
    INC HL
    EX DE,HL
    ADD HL,BC                       ; past the block
    PUSH HL
    LD HL,[LongestRecord]
    LD BC,FileData::FIELD
    ADD HL,BC
    LD B,H                          ; the rest: a FIELD buffer each
    LD C,L
    POP HL
    DEC A
    JP NZ,NextFile
    INC HL
    LD [ProgramStart],HL            ; the program after the blocks
    LD [StatementStack],HL
    POP DE                          ; the stack's top
    LD A,E
    SUB L
    LD L,A
    LD A,D
    SBC A,H
    LD H,A                          ; HL = the memory left
    JP C,OutOfMemoryError           ; none: OutOfMemoryError
    LD B,$03
    HalveSize:
    OR A
    LD A,H
    RRA
    LD H,A
    LD A,L
    RRA
    LD L,A
    DEC B
    JP NZ,HalveSize                 ; HL = an eighth of it
    LD A,H
    CP $02
    JP C,PlaceStack                 ; under 512 bytes
    LD HL,$0200                     ; at most 512
    ;; Also: SMLSTK (GWBAS)
    PlaceStack:
    LD A,E
    SUB L
    LD L,A
    LD A,D
    SBC A,H
    LD H,A                          ; HL = the stack's top less its size
    JP C,OutOfMemoryError
    LD [MemoryTop],HL               ; strings below the stack
    EX DE,HL
    LD [StackTop],HL
    LD [StringsBottom],HL
    LD SP,HL
    LD [StatementStack],HL
    LD HL,[ProgramStart]
    EX DE,HL
    CALL CheckMemoryRoom
    LD A,L
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    DEC HL
    DEC HL                          ; HL = the bytes free
    PUSH HL
    LD HL,SignOnText
    CALL PrintText                  ; the banner
    POP HL
    CALL PrintInteger
    LD HL,BytesFreeText
    CALL PrintText
    LD HL,PrintText
    LD [ReadyForCommand::PrintOkCall],HL ; ReadyForCommand prints "Ok" from now on
    CALL PrintNewLine
    LD HL,ResetStackAndPrompt       ; unused: FinishStartup loads HL itself
    JP FinishStartup
.endproc

    ; A message nothing prints, perhaps for an OEM's or owner's name to be patched in.
    .byte Ascii::CR, Ascii::LF, Ascii::LF, "Owned by Microsoft", Ascii::CR, Ascii::LF, 0

;; The message after the free bytes count.
;; Also: WORDS (GWBAS)
BytesFreeText:
    .byte " Bytes free", 0

;; The sign-on banner.
;; Also: HEDING (GWBAS)
SignOnText:
    .byte "BASIC-80 Rev. 5.21", Ascii::CR, Ascii::LF
    .byte "[CP/M Version]", Ascii::CR, Ascii::LF
    .byte "Copyright 1977-1981 (C) by Microsoft", Ascii::CR, Ascii::LF
    .byte "Created: 28-Jul-81", Ascii::CR, Ascii::LF, 0

    ; The rest of the image's last record.
    .byte $00, $00, $00, $00, $00, $00, $00
