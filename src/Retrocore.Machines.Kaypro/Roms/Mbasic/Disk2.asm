; retrocore: style=strict
;; MBASIC 5.21: DISK FILES, PART 2 (THE CP/M FILE LAYER)
;;
;; The half of BASIC's disk I/O that talks to CP/M: the file statements and functions that name files
;; (OPEN, NAME, KILL, FILES, SYSTEM, RESET, PUT, GET, LOC, LOF), the byte-level reading and writing of a file's
;; buffer, and the calls to CP/M's BDOS at $0005 underneath them. Part 1 (Disk1.asm) holds the statements built on
;; top: LOAD, SAVE, MERGE, CLOSE, FIELD, LSET and RSET, INPUT# and EOF.
;;
;; Each file number has a file data block (FDB, the <FileData> layout in Equates.asm) that holds its mode, CP/M's
;; file control block, a 128-byte (<RECORD_SIZE>) record buffer and, for a random file, the record length and the record
;; buffer FIELD's variables point into. <ActiveFile> points at the FDB of the file being printed to or read from.
;;
;; - <ParseFileName> parses a file name string ("B:NAME.EXT") into <FileControlBlock>, an FCB that OPEN, NAME, KILL
;;   and FILES pass to the BDOS. <OpenFile>, behind OPEN, LOAD, SAVE, RUN and MERGE, opens a file into its FDB and
;;   points <ActiveFile> at it.
;; - <PrintToFile> (from <PrintCharacter>) and <WriteFileByte> write a byte to <ActiveFile>'s file:
;;   <WriteSequentialByte> into a sequential file's buffer, flushed a record at a time, or <WriteRecordByte> into a
;;   random file's record buffer. <ReadFileCharacter> and <ReadFileByte> read one back: from the buffer, refilled by
;;   <ReadFileRecord>, or from a random file's record buffer by <ReadRecordByte>. <ReadFileCharacter> stops at a
;;   Control-Z.
;; - PUT and GET move a random file's record buffer to or from the file, split across 128-byte CP/M records by
;;   <ReadCpmRecord> and <WriteCpmRecord>, which position the file with <TransferRecord>.
;; - <CallRecordFunction> makes every read and write call, through the function numbers <Initialize> stores in
;;   <ReadFunction> and <WriteFunction>: random read and write (33, 34) on CP/M 2, which has them, and sequential (20,
;;   21) on CP/M 1.4. Either way, it advances the FCB's random record as a sequential call would, and maps a random
;;   write's errors to the sequential ones. <TransferRecord> moves CP/M 1.4 between extents itself.
;; - <SaveProtectedProgram> saves a program protected (SAVE "NAME",P), encoding it with <EncodeProgram>; LOAD decodes
;;   it with <DecodeProgram>, and <CheckDirectProtection> and <CheckProtection> refuse to LIST or change it.
;;
;; GW-BASIC's source names this file DCPM.MAC (DSKCOM.ASM calls `FSTLOD`, "FAST LOAD CODE IN DCPM.MAC") but does not
;; include it, since GW-BASIC replaced it with MS-DOS code. GIO86.ASM and GIODSK.ASM keep many of its routines, whose
;; names the `Also:` lines give; the names of the rest are only descriptive. Runs at $5640-$5D6E.

;; Returns LOC(n): the current record of random file n, or the records read or written so far of a sequential one.
;;
;; In:    AccumulatorLow = the file number in the FAC
;; Out:   AccumulatorLow = the record number as an integer in the FAC
;; Errors: <BadFileNumberError> if the file is not open
;; Also: LOC (GWBAS)
.proc LocFunction
    CALL FindFileFromAccumulator    ; BC = the file's FDB, A = its mode
    JP Z,BadFileNumberError         ; not open
    CP FILE_MODE_RANDOM
    LD HL,FileData::RECORDS+1       ; sequential: the records so far
    JP NZ,ReturnCount
    LD HL,FileData::LOGICAL_RECORD+1 ; random: the current record
    ReturnCount:
    ADD HL,BC
    LD A,[HL]                       ; A = the high byte
    DEC HL
    LD L,[HL]                       ; L = the low byte
    JP ReturnByte::ReturnWord       ; return A:L as an integer
.endproc

;; Returns LOF(n): the number of 128-byte records in file n's current extent, from its FCB's record count.
;;
;; In:    AccumulatorLow = the file number in the FAC
;; Out:   AccumulatorLow = the record count as an integer in the FAC
;; Errors: <BadFileNumberError> if the file is not open
;; Also: LOF (GWBAS)
.proc LofFunction
    CALL FindFileFromAccumulator    ; BC = the file's FDB
    JP Z,BadFileNumberError
    LD HL,FileData::RECORD_COUNT
    ADD HL,BC
    LD A,[HL]
    JP ReturnByte                   ; return A as an integer
.endproc

;; Writes the character <PrintCharacter> is printing to the current file instead of the screen.
;;
;; <PrintCharacter> jumps here, rather than calling, when <ActiveFile> is set, with the character and its HL still
;; pushed.
;;
;; In:    ActiveFile = the file's FDB, the stack = the HL and AF that <PrintCharacter> pushed
;; See:   <WriteFileByte>
.proc PrintToFile
    POP HL
    POP AF
.endproc

;; Writes a byte to the current file, the one <ActiveFile> points at.
;;
;; A random file's byte goes into its record buffer (<WriteRecordByte>), a sequential output file's into its buffer
;; (<WriteSequentialByte>). A byte written to a file open for input is dropped.
;;
;; In:    A = the byte, ActiveFile = the file's FDB
;; Errors: <FieldOverflowError> when a random file's record buffer is full, and the errors of writing the buffer out
;; Keeps: AF, BC, DE, HL
;; Also: FILOU3 (GWBAS)
.proc WriteFileByte
    PUSH HL
    PUSH AF
    LD HL,[ActiveFile]              ; HL = ActiveFile, the FDB
    LD A,[HL]                       ; A = the mode
    CP FILE_MODE_SEQUENTIAL_INPUT
    JP Z,PopAfHl                    ; an input file: restore AF and HL, and return
    CP FILE_MODE_RANDOM
    JP Z,WriteRecordByte
    POP AF
.endproc

;; Writes a byte into a sequential output file's buffer, first writing the buffer out to the file if it is full.
;;
;; It also keeps the file's column in <FileData::BYTES_LEFT>, as `PRINT`'s commas and TAB need it: a return sets it to
;; 0, and each character from a space up adds 1.
;;
;; In:    A = the byte, HL = the file's FDB, the stack = the HL to return with
;; Out:   HL = the word popped from the stack
;; Errors: those of writing the buffer out (<DiskFullError> when the disk is full, <TooManyFilesError>, <DiskIoError>)
;; Keeps: AF, BC, DE
;; Also: FILOU4 (GWBAS)
.proc WriteSequentialByte
    PUSH DE
    PUSH BC
    LD B,H                          ; BC = the FDB
    LD C,L
    PUSH AF
    LD DE,FileData::BYTE_COUNT
    ADD HL,DE
    LD A,[HL]                       ; A = the bytes in the buffer
    CP RECORD_SIZE
    PUSH HL
    CALL Z,WriteFileBuffer          ; full: write it to the file and empty it
    POP HL
    INC [HL]                        ; one more byte in the buffer
    LD C,[HL]                       ; BC = its position, from 1
    LD B,$00
    INC HL                          ; HL = FileData::BYTES_LEFT, the column
    POP AF
    PUSH AF
    LD D,[HL]                       ; D = the column
    CP Ascii::CR
    LD [HL],B                       ; a return: back to column 0
    JP Z,StoreByte
    ADD A,$E0                       ; carry = a printing character, from a space up
    LD A,D
    ADC A,B                         ; the column plus 1 for a printing character
    LD [HL],A
    StoreByte:
    ADD HL,BC                       ; HL = the byte's place in FileData::BUFFER
    POP AF
    POP BC
    POP DE
    LD [HL],A
    POP HL
    RET
.endproc

;; Positions a random file at a 128-byte record and reads it into the buffer, or writes the buffer to it.
;;
;; <ReadCpmRecord> and <WriteCpmRecord> jump here; <RandomWrite> says which (nonzero to write). CP/M 2 is positioned
;; by the FCB's random record field. CP/M 1.4 has no random calls, so the record's extent is opened (or made) if it is
;; not the FCB's current one, and the current record set within it, for the sequential call <CallRecordFunction>
;; makes.
;;
;; When a write finds the FCB's current record at 127, an extent's last, the buffer is copied to <DirectoryBuffer>
;; before the write and back after it. On CP/M 1.4 that is the record being written. On CP/M 2, which sets the current
;; record in its random calls, it is the record of the last call. A write resets <ActiveFile> and the printer flag
;; through <FinishPrint> before returning.
;;
;; In:    HL = <FileData::RECORDS>+1 in the file's FDB, DE = the record + 1, the stack = a word to discard, the FDB,
;;          then the return address
;; Errors: <TooManyFilesError> if CP/M 1.4 cannot make the extent, and the errors of writing the buffer
;; Also: NTREDS (GWBAS)
.proc TransferRecord
    DEC DE                          ; DE = the record, from 0
    DEC HL
    LD [HL],E                       ; the records so far = this one; ReadFileRecord counts it
    INC HL
    LD [HL],D
    INC HL
    LD [HL],RECORD_SIZE             ; FileData::BYTE_COUNT: a full buffer
    INC HL
    LD [HL],RECORD_SIZE             ; FileData::BYTES_LEFT
    POP HL
    EX [SP],HL                      ; HL = the FDB
    LD B,H
    LD C,L
    PUSH HL
    LD A,[CpmVersion]               ; nonzero on CP/M 2
    OR A
    JP Z,CheckExtent
    LD HL,FileData::RANDOM_RECORD   ; CP/M 2: the FCB's random record = DE
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],$00
    JP ReadOrWrite
    CheckExtent:
    LD HL,FileData::EXTENT          ; CP/M 1.4: the record's extent is the record / 128
    ADD HL,BC
    LD A,E
    RLA                             ; carry = bit 7 of the record
    LD A,D
    RLA                             ; A = the record's extent
    LD D,[HL]                       ; D = the FCB's extent
    CP D
    JP Z,SetCurrentRecord           ; already in that extent
    PUSH DE
    PUSH AF
    PUSH HL
    PUSH BC
    LD DE,DirectoryBuffer
    LD C,BDOS_SET_DMA
    CALL Bdos
    POP DE
    PUSH DE
    INC DE                          ; DE = the FCB
    LD C,BDOS_CLOSE                 ; close the current extent
    CALL Bdos
    POP DE
    POP HL
    POP AF
    LD [HL],A                       ; the FCB's extent = the record's
    PUSH DE
    INC DE
    LD C,BDOS_OPEN
    PUSH DE
    CALL Bdos
    POP DE
    INC A
    JP NZ,ExtentReady               ; opened
    LD C,BDOS_MAKE                  ; a new extent
    CALL Bdos
    INC A
    JP Z,TooManyFilesError          ; the directory is full
    ExtentReady:
    POP BC
    POP DE
    SetCurrentRecord:
    LD HL,FileData::CURRENT_RECORD  ; the FCB's current record = the record within its extent
    ADD HL,BC
    LD A,E
    AND $7F
    LD [HL],A
    ReadOrWrite:
    POP HL                          ; HL = the FDB
    LD A,[RandomWrite]
    OR A
    JP NZ,Write
    CALL ReadFileRecord             ; read
    POP HL
    RET
    Write:
    LD HL,FileData::CURRENT_RECORD  ; write
    ADD HL,BC
    LD A,[HL]
    CP $7F                          ; zero = current record 127
    PUSH AF
    LD DE,DirectoryBuffer
    LD HL,FileData::BUFFER
    ADD HL,BC
    PUSH DE
    PUSH HL
    CALL Z,CopyRecord               ; keep a copy of the buffer at DirectoryBuffer
    CALL WriteFileBuffer            ; write the buffer
    POP DE
    POP HL
    POP AF
    CALL Z,CopyRecord               ; and copy it back
    POP HL
    JP FinishPrint                  ; clear ActiveFile, and return
.endproc

;; Copies 128 bytes from HL to DE.
;;
;; In:    HL = the source, DE = the destination
;; Out:   HL, DE = past the bytes, A = the last byte
;; Keeps: BC
.proc CopyRecord
    PUSH BC
    LD B,RECORD_SIZE
    NextByte:
    LD A,[HL]
    INC HL
    LD [DE],A
    INC DE
    DEC B
    JP NZ,NextByte
    POP BC
    RET
.endproc

;; Reads the next byte of the current file, refilling the buffer from the file when it is empty.
;;
;; A random file's byte comes from its record buffer (<ReadRecordByte>). LOAD reads a binary program with it;
;; <ReadFileCharacter> is the same for text, stopping at a Control-Z.
;;
;; In:    ActiveFile = the file's FDB
;; Out:   A = the byte, carry = set at the end of the file (A = Control-Z)
;; Errors: <FieldOverflowError> reading past the end of a random file's record
;; Keeps: BC, DE, HL
;; Also: DSKINP (GWBAS)
.proc ReadFileByte
    PUSH BC
    PUSH HL
    TakeByte:
    LD HL,[ActiveFile]              ; HL = ActiveFile, the FDB
    LD A,[HL]
    CP FILE_MODE_RANDOM
    JP Z,ReadRecordByte
    LD BC,FileData::BYTES_LEFT
    ADD HL,BC
    LD A,[HL]                       ; A = the bytes left in the buffer
    OR A
    JP Z,Refill                     ; none
    DEC HL
    LD A,[HL]                       ; A = the bytes in the buffer
    INC HL
    DEC [HL]                        ; one fewer left
    SUB [HL]                        ; A = the next byte's position, from 1
    LD C,A
    ADD HL,BC
    LD A,[HL]                       ; A = the byte
    OR A                            ; carry clear
    POP HL
    POP BC
    RET
    ;; Also: FILLSQ (GWBAS)
    Refill:
    DEC HL
    LD A,[HL]                       ; FileData::BYTE_COUNT: 0 once the file has ended
    OR A
    JP Z,EndOfFile
    CALL ReadCurrentFileRecord      ; read the next record
    JP NZ,TakeByte                  ; and take its first byte
    ;; Also: FILLS1 (GWBAS)
    EndOfFile:
    SCF                             ; the end of the file
    POP HL
    POP BC
    LD A,$1A                        ; Control-Z
    RET
.endproc

;; Reads the next record of the current file into its buffer.
;;
;; In:    ActiveFile = the file's FDB
;; See:   <ReadFileRecord>
.proc ReadCurrentFileRecord
    LD HL,[ActiveFile]
.endproc

;; Reads the next record of a file into its buffer, counting it in <FileData::RECORDS>.
;;
;; The buffer is cleared first. A read that fails, which is how CP/M reports the end of the file, leaves the
;; buffer empty (<FileData::BYTE_COUNT> and <FileData::BYTES_LEFT> 0).
;;
;; In:    HL = the file's FDB
;; Out:   A = the bytes read (<RECORD_SIZE>, or 0 at the end of the file), zero = set at the end of the file
;; Keeps: DE
.proc ReadFileRecord
    PUSH DE
    LD D,H
    LD E,L
    INC DE                          ; DE = the FCB
    LD BC,FileData::RECORDS
    ADD HL,BC
    LD C,[HL]                       ; count the record
    INC HL
    LD B,[HL]
    INC BC
    DEC HL
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    INC HL
    PUSH HL                         ; FileData::BYTES_LEFT
    LD C,RECORD_SIZE
    ClearByte:
    INC HL                          ; clear the buffer
    LD [HL],$00
    DEC C
    JP NZ,ClearByte
    CALL SetFileDma
    LD A,[ReadFunction]             ; BDOS_READ or BDOS_READ_RANDOM
    CALL CallRecordFunction
    OR A
    LD A,$00                        ; failed: nothing read
    JP NZ,SetCounts
    LD A,RECORD_SIZE
    ;; Also: READ1 (GWBAS)
    SetCounts:
    POP HL
    LD [HL],A                       ; FileData::BYTES_LEFT = FileData::BYTE_COUNT = the bytes read
    DEC HL
    LD [HL],A
    OR A
    POP DE
    RET
.endproc

;; Points CP/M's DMA at a file's buffer.
;;
;; In:    DE = the file's FCB (<FileData::CONTROL_BLOCK> in its FDB)
;; Keeps: BC, DE, HL
;; Also: SETBUF (GWBAS)
.proc SetFileDma
    PUSH BC
    PUSH DE
    PUSH HL
    LD HL,FileData::BUFFER-FileData::CONTROL_BLOCK
    ADD HL,DE
    EX DE,HL                        ; DE = FileData::BUFFER
    LD C,BDOS_SET_DMA
    CALL Bdos
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Reads the next character of the current file, ending the file at a Control-Z.
;;
;; A Control-Z empties a sequential file's buffer for good, so every read after it ends the file too. A random file's
;; next read goes on past it.
;;
;; In:    ActiveFile = the file's FDB
;; Out:   A = the character, carry = set at the end of the file
;; Errors: <FieldOverflowError> reading past the end of a random file's record
;; Keeps: BC, DE, HL
;; Also: INDSKC (GWBAS)
.proc ReadFileCharacter
    CALL ReadFileByte
    RET C
    CP $1A
    SCF
    CCF                             ; carry clear
    RET NZ                          ; not a Control-Z
    PUSH BC
    PUSH HL
    LD HL,[ActiveFile]
    LD BC,FileData::BYTE_COUNT
    ADD HL,BC
    LD [HL],$00                     ; FileData::BYTE_COUNT = FileData::BYTES_LEFT = 0: ended
    INC HL
    LD [HL],$00
    SCF
    POP HL
    POP BC
    RET
.endproc

;; Evaluates a file name string and parses it into <FileControlBlock>, an FCB for the BDOS: "D:NAME.EXT".
;;
;; The drive letter is optional (<FileControlBlock>'s drive byte is 0 for the current drive), and so is the extension.
;; The name and the extension are padded with spaces to 8 and 3 characters; characters past the 11th are ignored. (More
;; than 128 characters after the drive look like none, and the name comes out blank.) Letters are not raised to
;; capitals, except the drive's.
;;
;; In:    HL = the text, at the file name's expression
;; Out:   HL = the text after it, FileControlBlock = the drive, name and extension, extent (<FileControlBlock>+12) 0,
;;          A = the string's length, carry = set if the name has a period
;; Errors: <BadFileNameError> for an empty string, a bad drive letter, a period with no name before it, or a period
;;   after the extension's first character
;; Also: NAMFIL (GWBAS)
.proc ParseFileName
    CALL EvaluateExpression         ; evaluate the string
    PUSH HL
    CALL FreeStringOperand          ; HL = its descriptor
    LD A,[HL]                       ; A = its length
    OR A
    JP Z,BadFileNameError
    PUSH AF                         ; keep the length, with carry clear: no period yet
    INC HL
    LD E,[HL]
    INC HL
    LD H,[HL]
    LD L,E                          ; HL = the characters
    LD E,A                          ; E = the characters left
    CP $02
    JP C,NoDrive                    ; too short for a drive
    LD C,[HL]                       ; C = the first character
    INC HL
    LD A,[HL]
    DEC E
    CP ':'
    JP Z,SetDrive                   ; a drive letter in C
    DEC HL                          ; none: back to the first character
    INC E
    NoDrive:
    DEC HL
    INC E
    LD C,'@'                        ; the current drive, 0 after the subtraction
    SetDrive:
    DEC E
    JP Z,InvalidFileName            ; nothing after the drive
    LD A,C
    AND $DF                         ; a capital letter
    SUB '@'                         ; A = the drive: 0 current, 1 for A: on
    JP C,InvalidFileName
    CP 27
    JP NC,InvalidFileName
    LD BC,FileControlBlock
    LD [BC],A                       ; FileControlBlock's drive
    INC BC
    LD D,11                         ; D = the places left in the name and extension
    NextCharacter:
    INC HL
    CheckEnd:
    DEC E
    JP M,PadFileName                ; the end of the string
    LD A,[HL]
    CP '.'
    JP NZ,StoreCharacter
    CALL PadNameToExtension         ; pad the name to the extension
    POP AF
    SCF                             ; carry = it has a period
    PUSH AF
    JP NextCharacter
    StoreCharacter:
    LD [BC],A
    INC BC
    INC HL
    DEC D
    JP NZ,CheckEnd
    Finish:
    XOR A
    LD [FileControlBlock+12],A      ; FileControlBlock's extent = 0
    POP AF                          ; A = the length, carry = a period
    POP HL
    RET
.endproc

;; Pads a file name being parsed into <FileControlBlock> with spaces up to its extension, at a period.
;;
;; In:    BC = the next place in <FileControlBlock>, D = the places left of 11
;; Out:   BC = <FileControlBlock>'s extension, D = 3
;; Errors: <BadFileNameError> if no name came before the period, or it comes after the extension's first character
.proc PadNameToExtension
    LD A,D
    CP 11
    JP Z,InvalidFileName            ; no name
    CP $03
    JP C,InvalidFileName            ; already in the extension
    RET Z                           ; at the extension
    LD A,' '
    LD [BC],A
    INC BC
    DEC D
    JP PadNameToExtension
.endproc

;; Pads <FileControlBlock> with spaces to the end of the extension, and goes back to finish <ParseFileName>.
;;
;; In:    BC = the next place in <FileControlBlock>, D = the places left of 11
.proc PadFileName
    INC D
    DEC D
    JP Z,ParseFileName::Finish      ; all 11 places filled
    NextPlace:
    LD A,' '                        ; pad the rest with spaces
    LD [BC],A
    INC BC
    DEC D
    JP NZ,NextPlace
    JP ParseFileName::Finish
.endproc

;; Gives a Bad file name error.
;; Also: ER_NMF (GWBAS)
.proc InvalidFileName
    JP BadFileNameError
.endproc

;; Runs NAME old AS new: renames a file, on the same drive.
;;
;; In:    HL = the text after NAME
;; Out:   HL = the text after the statement
;; Errors: <FileNotFoundError> if the old file does not exist, <FileAlreadyExistsError> if the new one does,
;;   <IllegalFunctionCall> for different drives, and <ParseFileName>'s errors
;; Also: NAME (GWBAS)
.proc NameStatement
    CALL ParseFileName              ; the old name
    PUSH HL
    LD DE,DirectoryBuffer
    LD C,BDOS_SET_DMA
    CALL Bdos
    LD DE,FileControlBlock
    LD C,BDOS_OPEN                  ; does it exist?
    CALL Bdos
    INC A
    JP Z,FileNotFoundError
    LD HL,OldFileName               ; move it to OldFileName, 16 bytes before FileControlBlock
    LD DE,FileControlBlock
    LD B,12
    CopyByte:
    LD A,[DE]
    LD [HL],A
    INC HL
    INC DE
    DEC B
    JP NZ,CopyByte
    POP HL
    CALL CheckCharacter             ; "AS"
    .byte 'A'
    CALL CheckCharacter
    .byte 'S'
    CALL ParseFileName              ; the new name, in FileControlBlock
    PUSH HL
    LD A,[FileControlBlock]
    LD HL,OldFileName
    CP [HL]
    JP NZ,IllegalFunctionCall       ; another drive
    LD DE,FileControlBlock
    LD C,BDOS_OPEN                  ; does the new name exist?
    CALL Bdos
    INC A
    JP NZ,FileAlreadyExistsError
    LD C,BDOS_RENAME                ; rename OldFileName to FileControlBlock, 16 bytes on
    LD DE,OldFileName
    CALL Bdos
    POP HL
    RET
.endproc

;; Runs OPEN mode, [#]n, name [, record length]: opens a file for input ("I"), output ("O") or random access ("R").
;;
;; Only the mode string's first letter counts. It returns through <FinishPrint>, leaving <ActiveFile> clear.
;;
;; In:    HL = the text after OPEN
;; Out:   HL = the text after the statement
;; Errors: <BadFileModeError> for a bad mode, <BadFileNumberError> for file number 0, and <OpenFile>'s errors
;; Also: OPEN (GWBAS)
.proc OpenStatement
    LD BC,FinishPrint               ; return through it, clearing ActiveFile
    PUSH BC
    CALL EvaluateExpression         ; evaluate the mode
    PUSH HL
    CALL FreeStringOperand
    LD A,[HL]
    OR A
    JP Z,BadFileModeError           ; an empty mode
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    LD A,[BC]                       ; A = its first letter
    AND $DF                         ; a capital
    LD D,FILE_MODE_SEQUENTIAL_OUTPUT
    CP 'O'
    JP Z,ReadNumber
    LD D,FILE_MODE_SEQUENTIAL_INPUT
    CP 'I'
    JP Z,ReadNumber
    LD D,FILE_MODE_RANDOM
    CP 'R'
    JP NZ,BadFileModeError
    ReadNumber:
    POP HL
    CALL CheckCharacter
    .byte ','
    PUSH DE                         ; D = the mode
    CP '#'
    CALL Z,GetNextCharacter         ; skip an optional #
    CALL EvaluateByte               ; E = the file number
    CALL CheckCharacter
    .byte ','
    LD A,E
    OR A
    JP Z,BadFileNumberError         ; file 0 is BASIC's own
    POP DE
.endproc

;; Opens a file into the FDB of a file number and points <ActiveFile> at it.
;;
;; Output (<FILE_MODE_SEQUENTIAL_OUTPUT>) deletes any file of the name and makes a new one. Input
;; (<FILE_MODE_SEQUENTIAL_INPUT>) needs the file to exist, and reads its first record. Random (<FILE_MODE_RANDOM>) makes
;; the file if it does not exist, and takes the optional record length after the name. File 0, which LOAD, SAVE, RUN and
;; MERGE use (through <OpenProgramFile::WithMode> in Disk1.asm), gets the extension BAS when the name has none and no
;; period.
;;
;; In:    A = the file number, D = the mode, HL = the text, at the file name
;; Out:   ActiveFile = the FDB, HL = the text after the name (and record length), from <Work>
;; Errors: <FileAlreadyOpenError> if the file number is already open, <FileNotFoundError> if an input file does not
;;   exist, <TooManyFilesError> if the directory is full, and <ParseFileName>'s and <SetRecordLength>'s errors
;; Also: PRGFIL (GWBAS)
.proc OpenFile
    LD E,A
    PUSH DE
    CALL FindFile                   ; BC = the file number's FDB
    JP NZ,FileAlreadyOpenError      ; already open
    POP DE
    PUSH BC
    PUSH DE
    CALL ParseFileName              ; FileControlBlock = the name, carry = it has a period
    POP DE
    POP BC
    PUSH BC
    PUSH AF
    LD A,D
    CALL SetRecordLength            ; a random file's record length
    POP AF
    LD [Work],HL                    ; keep the text pointer
    JP C,SetControlBlock            ; a period: keep the extension as given
    LD A,E
    OR A
    JP NZ,SetControlBlock           ; only file 0 gets BAS
    LD HL,FileControlBlock+9        ; FileControlBlock's extension
    LD A,[HL]
    CP ' '
    JP NZ,SetControlBlock
    LD [HL],'B'
    INC HL
    LD [HL],'A'
    INC HL
    LD [HL],'S'
    SetControlBlock:
    POP HL                          ; HL = the FDB
    LD A,D
    PUSH AF                         ; A = the mode
    LD [ActiveFile],HL
    PUSH HL
    INC HL                          ; copy FileControlBlock to the FDB's FCB
    LD DE,FileControlBlock
    LD C,12
    CopyByte:
    LD A,[DE]
    LD [HL],A
    INC DE
    INC HL
    DEC C
    JP NZ,CopyByte
    XOR A
    LD [HL],A                       ; FileData::EXTENT = 0
    LD DE,FileData::CURRENT_RECORD-FileData::EXTENT
    ADD HL,DE
    LD [HL],A                       ; FileData::CURRENT_RECORD = 0
    POP DE
    PUSH DE
    INC DE                          ; DE = the FCB
    CALL SetFileDma
    POP HL
    POP AF
    PUSH AF
    PUSH HL
    CP FILE_MODE_SEQUENTIAL_OUTPUT
    JP NZ,OpenExisting
    PUSH DE                         ; output: delete any old file
    LD C,BDOS_DELETE
    CALL Bdos
    POP DE
    MakeFile:
    LD C,BDOS_MAKE
    CALL Bdos
    INC A
    JP Z,TooManyFilesError          ; the directory is full
    JP SetMode
    OpenExisting:
    LD C,BDOS_OPEN
    CALL Bdos
    INC A
    JP NZ,SetMode                   ; opened
    POP DE                          ; not found
    POP AF
    PUSH AF
    PUSH DE
    CP FILE_MODE_RANDOM
    JP NZ,FileNotFoundError         ; an input file must exist
    INC DE
    JP MakeFile                     ; a random file is made
    SetMode:
    POP DE                          ; DE = the FDB
    POP AF
    LD [DE],A                       ; FileData::MODE: the file is open
    PUSH DE
    LD HL,FileData::RECORDS         ; FileData::RECORDS, FileData::BYTE_COUNT and FileData::BYTES_LEFT = 0
    ADD HL,DE
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    INC HL
    LD [HL],A
    POP HL
    LD A,[HL]
    CP FILE_MODE_RANDOM
    JP Z,ClearBuffer
    CP FILE_MODE_SEQUENTIAL_INPUT
    JP NZ,LoadWorkAndReturn         ; output: done, HL = Work
    CALL ReadCurrentFileRecord      ; input: read the first record
    LD HL,[Work]
    RET
    ClearBuffer:
    LD BC,FileData::BUFFER          ; random: clear the buffer (B = 0)
    ADD HL,BC
    LD C,RECORD_SIZE
    ClearByte:
    LD [HL],B
    INC HL
    DEC C
    JP NZ,ClearByte
    JP LoadWorkAndReturn            ; HL = Work
.endproc

;; Runs SYSTEM: closes every file and returns to CP/M.
;;
;; In:    HL = the text after SYSTEM, zero = set at the end of the statement
;; Also: SYSTEM (GWBAS)
.proc SystemStatement
    RET NZ                          ; anything after it is a syntax error
    CALL CloseAllFiles              ; close all files
.endproc

;; Leaves BASIC for CP/M, through its warm start at $0000. An error while <Initialize> reads the command line or opens
;; its program leaves here too.
;; Also: CPMEXT (GWBAS)
.proc ExitToCpm
    JP WarmBoot
.endproc

;; Runs RESET: closes every file and resets CP/M's disk system, so disks can be changed, keeping the current
;; drive.
;;
;; In:    HL = the text after RESET, zero = set at the end of the statement
;; Out:   HL = the text
;; Also: RESET (GWBAS)
.proc ResetStatement
    RET NZ
    PUSH HL
    CALL CloseAllFiles              ; close all files
    LD C,BDOS_CURRENT_DRIVE
    CALL Bdos
    PUSH AF                         ; A = the current drive
    LD C,BDOS_RESET_DISKS
    CALL Bdos
    POP AF
    LD E,A
    LD C,BDOS_SELECT_DRIVE          ; select it again
    CALL Bdos
    POP HL
    RET
.endproc

;; Runs KILL name: deletes a file.
;;
;; In:    HL = the text after KILL
;; Out:   HL = the text after the statement
;; Errors: <FileNotFoundError> if the file does not exist, and <ParseFileName>'s errors
;; Also: KILL (GWBAS)
.proc KillStatement
    CALL ParseFileName
    PUSH HL
    LD DE,DirectoryBuffer
    LD C,BDOS_SET_DMA
    CALL Bdos
    LD DE,FileControlBlock
    PUSH DE
    LD C,BDOS_OPEN                  ; does it exist?
    CALL Bdos
    INC A
    POP DE
    PUSH DE
    PUSH AF                         ; zero = not found
    LD C,BDOS_CLOSE
    JP Z,CheckFound
    CALL Bdos                       ; close it again
    CheckFound:
    POP AF
    POP DE
    JP Z,FileNotFoundError
    LD C,BDOS_DELETE
    CALL Bdos
    POP HL
    RET
.endproc

;; Runs FILES [name]: lists the directory entries matching a name, all of them without one.
;;
;; A * as the first character of the name or the extension matches anything there. Each entry is printed as NAME.EXT
;; in 12 columns and 2 spaces, as many to a line as the width allows.
;;
;; In:    HL = the text after FILES, zero = set at the end of the statement
;; Out:   HL = the text after the statement
;; Errors: <FileNotFoundError> if nothing matches, and <ParseFileName>'s errors
;; Also: FILES (GWBAS)
.proc FilesStatement
    JP NZ,Search                    ; a name given
    PUSH HL
    LD HL,FileControlBlock
    LD [HL],$00                     ; the current drive
    INC HL
    LD C,11
    CALL FillWithQuestionMarks      ; ????????.???, leaving zero set
    POP HL
    Search:
    CALL NZ,ParseFileName
    XOR A
    LD [FileControlBlock+12],A      ; FileControlBlock's extent = 0
    PUSH HL
    LD HL,FileControlBlock+1        ; a * in the name
    LD C,8
    CALL ExpandStar
    LD HL,FileControlBlock+9        ; and in the extension
    LD C,3
    CALL ExpandStar
    LD DE,DirectoryBuffer
    LD C,BDOS_SET_DMA
    CALL Bdos
    LD DE,FileControlBlock
    LD C,BDOS_SEARCH_FIRST
    CALL Bdos
    CP $FF
    JP Z,FileNotFoundError          ; nothing matches
    NextEntry:
    AND $03                         ; A = the entry's place in the record
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A
    ADD A,A                         ; times 32, the size of an entry
    LD C,A
    LD B,$00
    LD HL,DirectoryBuffer+1         ; HL = the entry's name
    ADD HL,BC
    LD C,11
    NextCharacter:
    LD A,[HL]
    INC HL
    CALL PrintCharacter
    LD A,C
    CP $04
    JP NZ,CountCharacter            ; not the end of the name
    LD A,[HL]
    CP ' '
    JP Z,PrintDot                   ; no extension: a space
    LD A,'.'
    PrintDot:
    CALL PrintCharacter
    CountCharacter:
    DEC C
    JP NZ,NextCharacter
    LD A,[CursorColumn]             ; CursorColumn, the column
    ADD A,13                        ; room for another entry?
    LD D,A
    LD A,[TerminalWidth]            ; the width
    CP D
    JP C,EndEntry
    LD A,' '                        ; yes: two spaces
    CALL PrintCharacter
    CALL PrintCharacter
    EndEntry:
    CALL C,PrintNewLine             ; no: a new line
    LD DE,FileControlBlock
    LD C,BDOS_SEARCH_NEXT
    CALL Bdos
    CP $FF
    JP NZ,NextEntry
    POP HL
    RET
.endproc

;; Fills a field of <FileControlBlock> with ? if it starts with *, for FILES.
;;
;; In:    HL = the field, C = its length
;; Out:   HL = past the field if filled
;; See:   <FillWithQuestionMarks>
.proc ExpandStar
    LD A,[HL]
    CP '*'
    RET NZ
.endproc

;; Fills a field of <FileControlBlock> with ?, which matches any character in a directory search.
;;
;; In:    HL = the field, C = its length
;; Out:   HL = past the field, C = 0, zero = set
.proc FillWithQuestionMarks
    LD [HL],'?'
    INC HL
    DEC C
    JP NZ,FillWithQuestionMarks
    RET
.endproc

;; Reads or writes a file's next record with the BDOS, advancing the FCB's random record as CP/M's sequential
;; calls advance their position.
;;
;; A is <ReadFunction> or <WriteFunction>, which <Initialize> sets to the random calls on CP/M 2 and the sequential ones
;; on CP/M 1.4; counting the random record makes the random calls step through a file as the sequential ones do. A
;; random write's result is changed to a sequential write's, as <WriteFileBuffer> expects: 5 (no directory space) is
;; <TooManyFilesError>, 3 (an extent could not be closed) becomes 1, an I/O error, and any other 2, a full disk.
;;
;; In:    A = the BDOS function, DE = the file's FCB
;; Out:   A = the result, 0 when it worked, C = the function
;; Errors: <TooManyFilesError> if a random write runs out of directory space
;; Keeps: B, DE
;; Also: ACCFIL (GWBAS)
.proc CallRecordFunction
    PUSH DE
    LD C,A
    PUSH BC
    CALL Bdos
    POP BC
    POP DE
    PUSH AF
    LD HL,FileData::RANDOM_RECORD-FileData::CONTROL_BLOCK ; add 1 to the 3-byte random record
    ADD HL,DE
    INC [HL]
    JP NZ,MapResult
    INC HL
    INC [HL]
    JP NZ,MapResult
    INC HL
    INC [HL]
    ;; Also: ACCFL1 (GWBAS)
    MapResult:
    LD A,C
    CP BDOS_WRITE_RANDOM
    JP NZ,ReturnResult              ; not a random write: as it came
    POP AF
    OR A
    RET Z                           ; written
    CP $05
    JP Z,TooManyFilesError          ; no directory space
    CP $03
    LD A,$01
    RET Z
    INC A
    RET
    ReturnResult:
    POP AF
    RET
.endproc

;; Sets a random file's record length from OPEN's optional last argument, 128 if none, and clears its positions.
;;
;; The character after the name is taken to be the comma, without checking it.
;;
;; In:    A = the mode, HL = the text after the file name, BC = the FDB
;; Out:   HL = the text after the record length
;; Errors: <IllegalFunctionCall> if the length is over the most the /S: switch allows (<LongestRecord>)
;; Keeps: BC, DE
;; Also: PORLEN (GWBAS)
.proc SetRecordLength
    CP FILE_MODE_RANDOM
    RET NZ                          ; not a random file
    DEC HL
    CALL GetNextCharacter
    PUSH DE
    LD DE,RECORD_SIZE               ; the default length
    JP Z,CheckLength                ; none given
    PUSH BC
    CALL ReadIndex                  ; DE = the length
    POP BC
    CheckLength:
    PUSH HL
    LD HL,[LongestRecord]           ; the longest record allowed
    CALL CompareHlDe
    JP C,IllegalFunctionCall        ; too long
    LD HL,FileData::RECORD_LENGTH
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    XOR A
    LD E,FileData::FIELD-FileData::PHYSICAL_RECORD ; clear FileData::PHYSICAL_RECORD to FileData::POSITION
    ClearByte:
    INC HL
    LD [HL],A
    DEC E
    JP NZ,ClearByte
    POP HL
    POP DE
    RET
.endproc

;; Runs PUT [#]n [, record]: writes a random file's record buffer to the file as a record.
;;
;; In:    HL = the text after PUT
;; See:   <GetStatement>
;; Also: PUT (GWBAS)
.proc PutStatement
    .byte $F6                       ; OR $AF: skips the XOR A, leaving A nonzero
.endproc

;; Runs GET [#]n [, record]: reads a record of a random file into its record buffer.
;;
;; Without a record number, it is the one after the current one. A record of <FileData::RECORD_LENGTH> bytes starts
;; (record - 1) * <FileData::RECORD_LENGTH> bytes into the file, so it may straddle 128-byte CP/M records: each pass of
;; the loop moves the part in one of them, between the record buffer (at <FieldPointer>) and the file's buffer (at
;; <RecordPointer>), with <FieldTotalOrRecord> counting the CP/M records. A PUT of less than a whole CP/M record reads
;; it first.
;;
;; In:    HL = the text after GET
;; Out:   HL = the text after the statement
;; Errors: <BadFileModeError> if the file is not random, <BadRecordNumberError> for record 0, <IllegalFunctionCall>
;;   for a record too far into the file, <SyntaxError> for anything after the statement
;; Also: GET (GWBAS)
.proc GetStatement
    XOR A
    LD [IsPut],A                    ; nonzero for PUT
    CALL EvaluateFileNumber         ; BC = the file's FDB, A = its mode
    CP FILE_MODE_RANDOM
    JP NZ,BadFileModeError
    PUSH BC
    PUSH HL
    LD HL,FileData::LOGICAL_RECORD
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC DE                          ; DE = the next record, the default
    EX [SP],HL
    LD A,[HL]
    CP ','
    CALL Z,ReadIndex                ; DE = the record given
    DEC HL
    CALL GetNextCharacter
    JP NZ,SyntaxError               ; must end there
    EX [SP],HL
    LD A,D
    OR E
    JP Z,BadRecordNumberError       ; there is no record 0
    DEC HL
    LD [HL],E                       ; the current record
    INC HL
    LD [HL],D
    DEC DE                          ; DE = the record, from 0
    POP HL
    POP BC
    PUSH HL
    PUSH BC
    LD HL,FileData::POSITION        ; back to the start of the record buffer
    ADD HL,BC
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    LD HL,FileData::RECORD_LENGTH
    ADD HL,BC
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    EX DE,HL                        ; DE = the record length, HL = the record
    PUSH DE
    PUSH HL
    LD HL,RECORD_SIZE
    CALL CompareHlDe
    POP HL
    JP NZ,MultiplyRecord
    LD DE,$0000                     ; a 128-byte record is a CP/M record
    JP SetRecord
    MultiplyRecord:
    LD B,D                          ; the record times its length, a 32-bit product
    LD C,E                          ; BC = the length
    LD A,16
    EX DE,HL                        ; DE = the record
    LD HL,$0000                     ; HL = the product's low word
    PUSH HL                         ; and its high word, on the stack
    NextBit:
    ADD HL,HL                       ; shift the product left
    EX [SP],HL
    JP NC,ShiftHighWord
    ADD HL,HL
    INC HL
    JP CheckBit
    ShiftHighWord:
    ADD HL,HL
    CheckBit:
    EX [SP],HL
    EX DE,HL
    ADD HL,HL                       ; the record's next bit
    EX DE,HL
    JP NC,CountBit
    ADD HL,BC                       ; set: add the length
    EX [SP],HL
    JP NC,KeepHighWord
    INC HL
    KeepHighWord:
    EX [SP],HL
    CountBit:
    DEC A
    JP NZ,NextBit
    LD A,L
    AND $7F
    LD E,A                          ; DE = the offset into the CP/M record
    LD D,$00
    POP BC                          ; BC = the high word
    LD A,L
    LD L,H
    LD H,C
    ADD HL,HL                       ; HL = the product / 128, the CP/M record
    JP C,IllegalFunctionCall        ; past 65535 CP/M records
    RLA
    JP NC,CheckHighWord
    INC HL
    CheckHighWord:
    LD A,B
    OR A
    JP NZ,IllegalFunctionCall
    ;; Also: RAND4 (GWBAS)
    SetRecord:
    LD [FieldTotalOrRecord],HL      ; the CP/M record
    POP HL                          ; HL = the record length
    POP BC                          ; BC = the FDB
    PUSH HL                         ; the bytes left to move
    LD HL,FileData::FIELD
    ADD HL,BC
    LD [FieldPointer],HL            ; the record buffer
    ;; Also: NXTOPD (GWBAS)
    NextPart:
    LD HL,FileData::BUFFER
    ADD HL,BC
    ADD HL,DE
    LD [RecordPointer],HL           ; the place in the file's buffer
    POP HL
    PUSH HL
    LD HL,RECORD_SIZE               ; HL = the bytes from there to the end of the CP/M record
    LD A,L
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    POP DE                          ; DE = the bytes left
    PUSH DE
    CALL CompareHlDe
    JP C,MovePart
    LD H,D                          ; HL = the fewer of them, the bytes to move this pass
    LD L,E
    ;; Also: DATMOF (GWBAS)
    MovePart:
    LD A,[IsPut]
    OR A
    JP Z,ReadPart                   ; GET
    LD DE,RECORD_SIZE
    CALL CompareHlDe
    JP NC,WritePart                 ; a whole CP/M record: no need to read it
    PUSH HL
    CALL ReadCpmRecord              ; read the CP/M record to change part of it
    POP HL
    ;; Also: NOFVRD (GWBAS)
    WritePart:
    PUSH BC
    LD B,H
    LD C,L
    EX DE,HL
    LD HL,[RecordPointer]
    EX DE,HL
    LD HL,[FieldPointer]
    CALL CopyBlock                  ; the record buffer to the file's buffer
    LD [FieldPointer],HL
    LD D,B
    LD E,C                          ; DE = the bytes moved
    POP BC
    CALL WriteCpmRecord             ; write the CP/M record
    ;; Also: NXFVBF (GWBAS)
    AfterPart:
    LD HL,[FieldTotalOrRecord]      ; the next CP/M record
    INC HL
    LD [FieldTotalOrRecord],HL
    POP HL
    LD A,L                          ; fewer bytes left
    SUB E
    LD L,A
    LD A,H
    SBC A,D
    LD H,A
    LD A,H
    OR L
    LD DE,$0000                     ; from the next CP/M record's start
    PUSH HL
    JP NZ,NextPart
    POP HL
    POP HL                          ; HL = the text
    RET
    ;; Also: FIVDRD (GWBAS)
    ReadPart:
    PUSH HL
    CALL ReadCpmRecord              ; read the CP/M record
    POP HL
    PUSH BC
    LD B,H
    LD C,L
    EX DE,HL
    LD HL,[FieldPointer]
    EX DE,HL
    LD HL,[RecordPointer]
    CALL CopyBlock                  ; the file's buffer to the record buffer
    EX DE,HL
    LD [FieldPointer],HL
    LD D,B
    LD E,C                          ; DE = the bytes moved
    POP BC
    JP AfterPart
.endproc

;; Writes a random file's buffer to the 128-byte CP/M record in <FieldTotalOrRecord>.
;;
;; In:    BC = the FDB, FieldTotalOrRecord = the CP/M record, from 0
;; See:   <ReadCpmRecord>
;; Also: PUTSUB (GWBAS)
.proc WriteCpmRecord
    .byte $F6                       ; OR $AF: skips the XOR A, leaving A nonzero
.endproc

;; Reads the 128-byte CP/M record in <FieldTotalOrRecord> into a random file's buffer, unless it is there already.
;;
;; <FileData::PHYSICAL_RECORD> remembers the record in the buffer. <WriteCpmRecord> always writes.
;;
;; In:    BC = the FDB, FieldTotalOrRecord = the CP/M record, from 0
;; Errors: the errors of reading and writing (<TransferRecord>)
;; Keeps: BC, DE, HL
;; Also: GETSUB (GWBAS)
.proc ReadCpmRecord
    XOR A
    LD [RandomWrite],A              ; nonzero to write
    PUSH BC
    PUSH DE
    PUSH HL
    EX DE,HL
    LD HL,[FieldTotalOrRecord]
    EX DE,HL
    LD HL,FileData::PHYSICAL_RECORD
    ADD HL,BC
    PUSH HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A                          ; HL = the record in the buffer, plus 1
    INC DE                          ; DE = the one wanted, plus 1
    CALL CompareHlDe
    POP HL
    LD [HL],E                       ; it will be in the buffer
    INC HL
    LD [HL],D
    JP NZ,Transfer                  ; another record
    LD A,[RandomWrite]
    OR A
    JP Z,RestoreAndReturn           ; reading the one already there
    Transfer:
    LD HL,RestoreAndReturn          ; the stack TransferRecord expects
    PUSH HL
    PUSH BC
    PUSH HL
    LD HL,FileData::RECORDS+1
    ADD HL,BC
    JP TransferRecord
    ;; Also: PGRET (GWBAS)
    RestoreAndReturn:
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Copies BC bytes from HL to DE, low addresses first.
;;
;; In:    HL = the source, DE = the destination, BC = the count (not 0)
;; Out:   HL, DE = past the bytes
;; Uses:  A
;; Keeps: BC
.proc CopyBlock
    PUSH BC
    NextByte:
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    DEC BC
    LD A,B
    OR C
    JP NZ,NextByte
    POP BC
    RET
.endproc

;; Writes a byte into a random file's record buffer, for `PRINT` #, keeping the file's column as <WriteSequentialByte>
;; does.
;;
;; In:    HL = the FDB, the stack = AF (the byte), then HL, as <WriteFileByte> pushed them
;; Errors: <FieldOverflowError> if the record buffer is full
.proc WriteRecordByte
    POP AF
    PUSH DE
    PUSH BC
    PUSH AF
    LD B,H
    LD C,L                          ; BC = the FDB
    CALL CompareRecordPosition::FileInBc
    JP Z,FieldOverflow              ; full
    CALL AdvanceRecordPosition      ; DE = the byte's position, from 1
    LD HL,FileData::FIELD-1
    ADD HL,BC
    ADD HL,DE
    POP AF
    LD [HL],A
    PUSH AF
    LD HL,FileData::BYTES_LEFT      ; the column
    ADD HL,BC
    LD D,[HL]
    LD [HL],$00
    CP Ascii::CR
    JP Z,RestoreAndReturn           ; a return: back to column 0
    ADD A,$E0                       ; carry = a printing character
    LD A,D
    ADC A,$00
    LD [HL],A
    RestoreAndReturn:
    POP AF
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Gives a FIELD overflow error.
;; Also: ER_FOV (GWBAS)
.proc FieldOverflow
    JP FieldOverflowError
.endproc

;; Reads the next byte of a random file's record buffer, for INPUT#.
;;
;; In:    HL = the FDB, the stack = HL, then BC, as <ReadFileByte> pushed them
;; Out:   A = the byte, carry clear
;; Errors: <FieldOverflowError> at the end of the record
;; Also: SINP50 (GWBAS)
.proc ReadRecordByte
    PUSH DE
    CALL CompareRecordPosition
    JP Z,FieldOverflow              ; read it all
    CALL AdvanceRecordPosition
    LD HL,FileData::FIELD-1
    ADD HL,BC
    ADD HL,DE
    LD A,[HL]
    OR A                            ; carry clear
    POP DE
    POP HL
    POP BC
    RET
.endproc

;; Returns a random file's record length.
;;
;; In:    BC = the FDB
;; Out:   DE = <FileData::RECORD_LENGTH>, HL = its high byte's address
;; Keeps: A, BC
;; Also: GETFSZ (GWBAS)
.proc GetRecordLength
    LD HL,FileData::RECORD_LENGTH
    JP GetRecordPosition::GetWord
.endproc

;; Returns a random file's position in its record buffer.
;;
;; In:    BC = the FDB
;; Out:   DE = <FileData::POSITION>, HL = its high byte's address
;; Keeps: A, BC
;; Also: GETFPS (GWBAS)
.proc GetRecordPosition
    LD HL,FileData::POSITION
    ;; Also: GETFP1 (GWBAS)
    GetWord:
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    RET
.endproc

;; Advances a random file's position in its record buffer.
;;
;; In:    BC = the FDB, DE = the position
;; Out:   DE = <FileData::POSITION> = the position + 1
;; Keeps: A, BC
.proc AdvanceRecordPosition
    INC DE
    LD HL,FileData::POSITION
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; Compares a random file's position in its record buffer with the record length.
;;
;; In:    HL = the FDB
;; Out:   BC = the FDB, DE = the position, HL = the record length, zero = set if the buffer is full
;; Entry: FileInBc = with BC = the FDB
;; Also: CMPFBC (GWBAS)
.proc CompareRecordPosition
    LD B,H
    LD C,L
    ;; Also: CMPFPS (GWBAS)
    FileInBc:
    CALL GetRecordPosition
    PUSH DE
    CALL GetRecordLength
    EX DE,HL
    POP DE
    CALL CompareHlDe
    RET
.endproc

;; Runs SAVE name,P: saves the program in binary, encoded so that it can be loaded and run but not listed.
;;
;; The program is encoded in place with <EncodeProgram>, written as by a binary SAVE but with $FE for its first byte,
;; and decoded again with <DecodeProgram>.
;;
;; In:    HL = the text at the P
;; Out:   HL = the text after the P, from <Work>
;; Also: PROSAV (GWBAS)
.proc SaveProtectedProgram
    CALL GetNextCharacter           ; skip the P
    LD [Work],HL
    CALL ConvertLinesToPointers::ToNumbers ; line numbers, not pointers, in the program
    CALL EncodeProgram
    LD A,$FE                        ; a protected file
    CALL SaveBinaryProgram::WithHeader ; write it and the program, and close the file
    CALL DecodeProgram
    JP LoadWorkAndReturn
.endproc

;; Encodes the program from <ProgramStart> to <VariablesStart> in place for a protected SAVE.
;;
;; Each byte becomes ((byte - B) XOR <AtnCoefficients>[C] XOR <SinCoefficients>[B]) + C, where B counts down from 13
;; to 1 and C from 11 to 1, each starting again at its top. The keys are the bytes of the math package's series
;; coefficients.
;;
;; Uses:  A, BC, DE, HL
;; Also: PENCOD (GWBAS)
.proc EncodeProgram
    LD BC,$0D0B                     ; B = 13, C = 11
    LD HL,[ProgramStart]
    EX DE,HL
    ;; Also: ENCDBL (GWBAS)
    NextByte:
    LD HL,[VariablesStart]
    CALL CompareHlDe
    RET Z                           ; at the end
    LD HL,AtnCoefficients
    LD A,L
    ADD A,C
    LD L,A
    LD A,H
    ADC A,$00
    LD H,A                          ; HL = AtnCoefficients + C
    LD A,[DE]
    SUB B
    XOR [HL]
    PUSH AF
    LD HL,SinCoefficients
    LD A,L
    ADD A,B
    LD L,A
    LD A,H
    ADC A,$00
    LD H,A                          ; HL = SinCoefficients + B
    POP AF
    XOR [HL]
    ADD A,C
    LD [DE],A
    INC DE
    DEC C
    JP NZ,CountB
    LD C,11
    ;; Also: CNTZER (GWBAS)
    CountB:
    DEC B
    JP NZ,NextByte
    LD B,13
    JP NextByte
.endproc

;; Decodes a protected program from <ProgramStart> to <VariablesStart> in place, undoing <EncodeProgram>.
;;
;; Each byte becomes ((byte - C) XOR <SinCoefficients>[B] XOR <AtnCoefficients>[C]) + B, with B and C counting as in
;; <EncodeProgram>.
;;
;; Uses:  A, BC, DE, HL
;; Also: PROLOD (GWBAS)
.proc DecodeProgram
    LD BC,$0D0B                     ; B = 13, C = 11
    LD HL,[ProgramStart]
    EX DE,HL
    ;; Also: DECDBL (GWBAS)
    NextByte:
    LD HL,[VariablesStart]
    CALL CompareHlDe
    RET Z
    LD HL,SinCoefficients
    LD A,L
    ADD A,B
    LD L,A
    LD A,H
    ADC A,$00
    LD H,A                          ; HL = SinCoefficients + B
    LD A,[DE]
    SUB C
    XOR [HL]
    PUSH AF
    LD HL,AtnCoefficients
    LD A,L
    ADD A,C
    LD L,A
    LD A,H
    ADC A,$00
    LD H,A                          ; HL = AtnCoefficients + C
    POP AF
    XOR [HL]
    ADD A,B
    LD [DE],A
    INC DE
    DEC C
    JP NZ,CountB
    LD C,11
    ;; Also: CNTZR2 (GWBAS)
    CountB:
    DEC B
    JP NZ,NextByte
    LD B,13
    JP NextByte
.endproc

;; Refuses a direct statement while a protected program is loaded.
;;
;; Errors: <IllegalFunctionCall> in direct mode (<CurrentLine> = $FFFF) when a protected program is loaded
;; Keeps: BC, DE, HL
;; Also: PRODIR (GWBAS)
.proc CheckDirectProtection
    PUSH HL
    LD HL,[CurrentLine]
    LD A,H
    AND L
    POP HL
    INC A
    RET NZ                          ; running a program
.endproc

;; Refuses to list or change a protected program.
;;
;; Errors: <IllegalFunctionCall> if a protected program is loaded (<ProtectedProgram>)
;; Keeps: AF, BC, DE, HL
;; Also: PROCHK (GWBAS)
.proc CheckProtection
    PUSH AF
    LD A,[ProtectedProgram]
    OR A
    JP NZ,IllegalFunctionCall
    POP AF
    RET
.endproc
