; retrocore: style=strict

;; The files, for the 13 entries that the firmware has for tapes. An open file has an <OpenFile> and a <Stream>.

.scope Files

;; Sets up the state of the input. The length is 8M, the most that a file can have, for a file without a header.
;; In: DE = the buffer of 2K; BC = the file's <DirectoryEntry>
;; Out: HL = the <FileHeader>
;; Keeps: BC
.proc StartInput
    LD HL,Area::INPUT
    CALL StartStream
    PUSH HL
    LD DE,FileHeader::LENGTH+2
    ADD HL,DE
    LD [HL],$80
    POP HL
    RET
.endproc

;; Sets up the state of the output.
;; In: DE = the buffer of 2K; BC = the name, as in a <DirectoryEntry>
;; Out: HL = the <FileHeader>
;; Keeps: BC, DE
.proc StartOutput
    LD HL,Area::OUTPUT
    ; Falls into StartStream.
.endproc

;; Sets up the state of the input or the output, with a header for a text.
;; In: HL = the place of the <Stream> in the <Area>; DE = the buffer; BC = the name
;; Out: HL = the <FileHeader>
;; Keeps: BC, DE
.proc StartStream
    PUSH BC
    PUSH DE
    CALL Messages::AddHlToArea
    LD [HL],0
    INC HL                              ; the buffer
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL                              ; the next character
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    PUSH HL
    PUSH BC
    LD BC,FILE_HEADER_SIZE
    EX DE,HL
    CALL Messages::Clear
    POP BC
    LD H,B
    LD L,C
    POP DE
    PUSH DE
    LD BC,USER_NAME_SIZE
    LDIR
    POP HL
    POP DE
    PUSH HL
    LD BC,FileHeader::TYPE
    ADD HL,BC
    LD [HL],TEXT_FILE
    INC HL
    INC HL
    INC HL
    LD [HL],E                           ; the address of the data
    INC HL
    LD [HL],D
    INC HL
    LD [HL],$FF                         ; <FileHeader::FIRST>
    POP HL
    POP BC
    RET
.endproc

;; Adds up the bytes of a file's header.
;; In: HL = the header
;; Out: DE = the sum; HL = the address of <FileHeader::CHECKSUM>
;; Changes: A, F, B
.proc AddHeader
    PUSH HL
    LD HL,0
    LD D,H
    LD B,CHECKED_SIZE
    Next:
    EX [SP],HL
    LD A,[HL]
    INC HL
    EX [SP],HL
    LD E,A
    ADD HL,DE
    DJNZ Next
    EX DE,HL
    POP HL
    RET
.endproc

;; Writes the output file's header.
;; In: HL = the header
;; Out: carry = clear
.proc WriteHeader
    PUSH HL
    CALL AddHeader
    LD [HL],E
    INC HL
    LD [HL],D
    POP HL
    JP Records::WriteHeaderRecord
.endproc

;; Opens a file to read it. If the name has no type, the file may have none, or the type BAS or BIN.
;; In: HL = the name; B = its length; DE = a buffer of 2K
;; Out: carry = set and zero = clear if it is open; then HL = the <FileHeader>, DE = the data's address, BC = the
;;   length in the header, or 0 for a file without one; A = the type. If not: carry = clear; A = the
;;   error; zero = set, or zero = clear if a file is open already
.proc OpenInput
    CALL Tapes::NeedNoInput
    PUSH DE
    CALL Names::ParseInputName
    CALL Tapes::UseDriveOf
    LD HL,DirectoryEntry::TYPE
    ADD HL,BC
    LD A,[HL]
    INC A                               ; $FF: the name has no type
    JR Z,TryTypes
    CALL Directory::FindFile
    JP NC,Records::FailNotFound
    JR Found
    TryTypes:
    CALL ClearType
    CALL Directory::FindFile
    JR C,Found
    CALL SetBasicType
    CALL Directory::FindFile
    JR C,Found
    CALL SetBinaryType
    CALL Directory::FindFile
    PUSH AF                             ; without a type for the message
    CALL NC,ClearType
    POP AF
    JP NC,Records::FailNotFound
    Found:
    POP DE
    CALL StartInput
    PUSH HL
    LD DE,Area::INPUT_FILE
    CALL Messages::AddDeToArea
    DEC BC
    LD A,[BC]                           ; the drive, which makes the file an open one
    LD [DE],A
    CALL Directory::Rewind              ; to the file's start
    LD HL,Area::RECORD
    CALL Messages::AddHlToArea
    CALL Records::ReadRecord
    JR NC,Done                          ; the file is empty
    PUSH HL
    PUSH DE
    CALL AddHeader
    CALL Names::GetWord
    CALL Names::Compare
    POP DE
    POP HL
    JR NZ,NoHeader                      ; it has no header, and is a text
    LD DE,Area::INPUT+Stream::HEADER
    CALL Messages::AddDeToArea
    LD BC,FILE_HEADER_SIZE
    LDIR
    JR Done
    NoHeader:
    CALL Directory::Rewind
    Done:
    POP HL
    PUSH HL
    LD DE,FileHeader::ADDRESS
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    INC HL                              ; <FileHeader::TOTAL>
    LD C,[HL]
    INC HL
    LD B,[HL]
    POP HL
    SCF                                 ; carry = set; Z = clear
    SBC A,A
    LD A,[IY+Area::INPUT+Stream::HEADER+FileHeader::TYPE]
    RET
.endproc

;; Opens a file to write it. It gets the type $$$ until it is closed.
;; In: HL = the name; B = its length; DE = a buffer of 2K
;; Out: carry = set and zero = clear if it is open; then HL = the <FileHeader>. If not: carry = clear; A = the error;
;;   zero = set, or zero = clear if a file is open already
.proc OpenOutput
    CALL Tapes::NeedNoOutput
    PUSH DE
    CALL Names::ParseOutputName
    CALL Tapes::UseDriveOf
    POP DE
    CALL StartOutput
    PUSH HL
    CALL SetNewType
    CALL Directory::DeleteFiles         ; deletes one that was left
    LD H,B
    LD L,C
    DEC HL
    LD DE,Area::OUTPUT_FILE
    CALL Messages::AddDeToArea
    LD BC,1+USER_NAME_SIZE
    LDIR                                ; the drive, the user and the name
    LD BC,ENTRY_SIZE+4-(1+USER_NAME_SIZE) ; the rest of the <OpenFile>
    CALL Messages::Clear
    POP HL
    SCF
    SBC A,A
    RET
.endproc

;; Reads a character from the input file. CTRL-Z is the end of a text, but can be read over.
;; Out: carry = set and zero = clear for a character in A. If not: carry = clear; zero = clear; A = CTRL-Z,
;;   <END_OF_FILE> or
;;   <WRONG_STATE>; or zero = set for an error of the disk in A
;; Keeps: BC, DE, HL
.proc ReadCharacter
    PUSH HL
    PUSH DE
    PUSH BC
    CALL GetByte
    POP BC
    POP DE
    POP HL
    RET NC
    CP Ascii::SUB
    SCF
    RET NZ
    OR A
    RET
.endproc

;; Reads a byte of the input file.
;; Out: carry = set for a character in A, also CTRL-Z; the zero flag tells nothing then. If not: A, F = as
;;   <ReadCharacter>
;; Changes: BC, DE, HL
.proc GetByte
    CALL Tapes::UseInput
    PUSH IY
    POP DE
    LD HL,Area::INPUT
    ADD HL,DE
    LD A,[HL]
    CP AS_WHOLE
    JP Z,Tapes::FailState
    LD [HL],BY_CHARACTERS
    LD HL,Area::INPUT+Stream::HEADER+FileHeader::LENGTH
    ADD HL,DE
    LD A,[HL]
    INC HL
    OR [HL]
    INC HL
    OR [HL]
    JR Z,End
    LD HL,Area::INPUT+Stream::HEADER+FileHeader::LEFT
    ADD HL,DE
    LD A,[HL]
    INC HL
    OR [HL]
    DEC HL
    CALL Z,FillBuffer
    LD A,[HL]
    INC HL
    OR [HL]
    JR Z,End
    LD B,[HL]
    DEC HL
    LD C,[HL]
    DEC BC
    LD [HL],C
    INC HL
    LD [HL],B
    LD HL,Area::INPUT+Stream::HEADER+FileHeader::LENGTH
    ADD HL,DE
    LD B,3
    Next:
    LD A,[HL]
    SUB 1
    LD [HL],A
    JR NC,Get
    INC HL
    DJNZ Next
    Get:
    LD HL,Area::INPUT+Stream::NEXT
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    RST $20                             ; from the RAM, also under the ROMs
    EX DE,HL
    INC DE
    LD [HL],D
    DEC HL
    LD [HL],E
    SCF
    RET
    End:
    LD A,END_OF_FILE
    OR A
    RET
.endproc

;; Reads up to 2K of the input file into its buffer.
;; In: DE = the <Area>; HL = the address of the input's <FileHeader::LEFT>
;; Keeps: DE, HL
;; Changes: A, F, BC
.proc FillBuffer
    PUSH HL
    PUSH DE
    PUSH HL
    LD HL,Area::INPUT+Stream::BUFFER
    ADD HL,DE
    CALL Names::GetWord
    PUSH HL
    LD BC,BUFFER_SIZE/RECORD_SIZE
    CALL ReadRecords
    LD A,BUFFER_SIZE/RECORD_SIZE
    SUB C
    LD B,A
    LD C,0                              ; BC = 256 times the records; half of it is their bytes
    SRL B
    RR C
    POP DE
    POP HL
    LD [HL],C
    INC HL
    LD [HL],B
    LD BC,Stream::NEXT-(Stream::HEADER+FileHeader::LEFT+1) & $FFFF
    ADD HL,BC
    LD [HL],E
    INC HL
    LD [HL],D
    POP DE
    POP HL
    RET
.endproc

;; Reads the whole input file, by the low 16 bits of the length in its header: of a file without one it reads nothing.
;; In: HL = where it goes
;; Out: carry = set and zero = clear; HL = the <FileHeader::ENTRY>. If the file isn't open or was read by characters:
;;   carry = clear; zero = clear; A = <WRONG_STATE>. For an error of the disk: carry = clear; zero = set; A = the error
.proc ReadDirect
    CALL Tapes::UseInput
    PUSH HL
    LD HL,Area::INPUT
    CALL Messages::AddHlToArea
    LD A,[HL]
    CP BY_CHARACTERS
    JP Z,Tapes::FailState
    LD [HL],AS_WHOLE
    LD DE,Stream::HEADER+FileHeader::LENGTH
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    PUSH DE                             ; the low 16 bits only: 0 for a file without a header
    PUSH HL
    EX DE,HL
    LD A,7                              ; 128 bytes in a record
    CALL Names::ShiftRight
    LD B,H
    LD C,L
    POP HL
    CALL ReadRecords
    POP DE
    JR NC,Done
    LD A,E
    AND RECORD_SIZE-1
    JR Z,Done

    ; The last record isn't full, so it goes to another place first.
    PUSH AF
    PUSH HL
    LD HL,Area::RECORD
    CALL Messages::AddHlToArea
    PUSH HL
    LD BC,1
    CALL ReadRecords
    POP HL                              ; HL = the record
    POP DE                              ; DE = the rest of the place
    POP BC                              ; B = the number of bytes
    JR NC,Done
    LD C,B
    LD B,0
    LDIR
    Done:
    LD HL,Area::INPUT+Stream::HEADER+FileHeader::ENTRY
    CALL Messages::AddHlToArea
    SCF
    SBC A,A
    JP Names::GetWord
.endproc

;; Reads records of the input file.
;; In: HL = where they go; BC = how many
;; Out: carry = set if all were read; HL = the byte after the last one; BC = how many are missing. For more than 256
;;   records of a protected file the count is wrong, because <Cipher> loses B
.proc ReadRecords
    JR Test
    Next:
    CALL Records::ReadRecord
    RET NC
    LD DE,Area::INPUT+Stream::HEADER+FileHeader::TYPE
    CALL Messages::AddDeToArea
    LD A,[DE]
    RRA                                 ; a protected file
    CALL C,Cipher
    LD DE,RECORD_SIZE
    ADD HL,DE
    DEC BC
    Test:
    LD A,B
    OR C
    JR NZ,Next
    SCF
    RET
.endproc

;; Tells if the input file has another character.
;; Out: A, F = as <ReadCharacter>
;; Keeps: BC, DE, HL
.proc TestEnd
    CALL ReadCharacter
    RET NC
    ; Falls into ReturnCharacter.
.endproc

;; Puts the last character of the input file back.
;; Keeps: A, F, BC, DE, HL
.proc ReturnCharacter
    PUSH HL
    PUSH DE
    PUSH AF
    LD HL,Area::INPUT+Stream::NEXT
    CALL Messages::AddHlToArea
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC DE
    LD [HL],D
    DEC HL
    LD [HL],E
    LD D,H
    LD E,L
    LD HL,Stream::HEADER+FileHeader::LENGTH-Stream::NEXT
    ADD HL,DE
    CALL Directory::Increment
    LD HL,Stream::HEADER+FileHeader::LEFT-Stream::NEXT
    ADD HL,DE
    INC [HL]
    JR NZ,Done
    INC HL
    INC [HL]
    Done:
    POP AF
    POP DE
    POP HL
    RET
.endproc

;; Writes a character to the output file. If that worked, BC, DE and HL are as before.
;; In: A = the character
;; Out: carry = set and zero = clear if it was written. If not: carry = clear; A = the error; zero = clear for
;;   <WRONG_STATE>, or zero = set for an error of the disk
;; Changes: BC, DE, HL
.proc WriteCharacter
    CALL Tapes::UseOutput
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH AF
    PUSH IY
    POP DE
    LD HL,Area::OUTPUT
    ADD HL,DE
    LD A,[HL]
    CP AS_WHOLE
    JP Z,Tapes::FailState
    LD [HL],BY_CHARACTERS
    LD HL,Area::OUTPUT+Stream::HEADER+FileHeader::LEFT
    ADD HL,DE
    PUSH HL
    CALL Names::GetWord
    LD BC,-BUFFER_SIZE & $FFFF
    ADD HL,BC
    PUSH DE
    CALL C,FlushOutput                  ; the buffer is full
    POP DE
    POP HL
    INC [HL]
    INC HL
    JR NZ,Put
    INC [HL]
    Put:
    LD HL,Area::OUTPUT+Stream::HEADER+FileHeader::LENGTH
    ADD HL,DE
    CALL Directory::Increment
    LD HL,Area::OUTPUT+Stream::NEXT
    ADD HL,DE
    POP AF
    LD C,[HL]
    INC HL
    LD B,[HL]
    DEC HL
    LD [BC],A
    INC [HL]
    JR NZ,Done
    INC HL
    INC [HL]
    Done:
    POP BC
    POP DE
    POP HL
    SCF
    SBC A,A
    RET
.endproc

;; Writes the whole output file.
;; In: HL = the data; DE = its length; BC = where the program starts; A = the type
;; Out: carry = set and zero = clear if it was written. If not: carry = clear; A = the error; zero = clear for
;;   <WRONG_STATE>, or zero = set for an error of the disk
.proc WriteDirect
    CALL Tapes::UseOutput
    PUSH AF
    PUSH HL
    PUSH DE
    LD HL,Area::OUTPUT
    CALL Messages::AddHlToArea
    LD A,[HL]
    CP BY_CHARACTERS
    JP Z,Tapes::FailState
    LD [HL],AS_WHOLE
    LD DE,Stream::HEADER+FileHeader::ENTRY+1
    ADD HL,DE
    LD [HL],B
    DEC HL
    LD [HL],C
    POP BC                              ; BC = the length
    DEC HL                              ; <FileHeader::TOTAL>
    LD [HL],B
    DEC HL
    LD [HL],C
    LD DE,FileHeader::LENGTH+1-FileHeader::TOTAL
    ADD HL,DE
    LD [HL],B
    DEC HL
    LD [HL],C
    LD DE,FileHeader::LEFT-FileHeader::LENGTH & $FFFF
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B
    POP BC                              ; BC = the data
    INC HL                              ; <FileHeader::ADDRESS>
    LD [HL],C
    INC HL
    LD [HL],B
    LD DE,Stream::BUFFER-(Stream::HEADER+FileHeader::ADDRESS+1) & $FFFF ; the data is the buffer
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B
    POP AF
    LD DE,Stream::HEADER+FileHeader::TYPE-(Stream::BUFFER+1)
    ADD HL,DE
    LD [HL],A
    ; Falls into FlushOutput.
.endproc

;; Writes the bytes in the output's buffer. The place for the header is left out before the first ones, unless the file
;; is a text.
;; Out: carry = set; zero = clear
;; Changes: BC, DE, HL
.proc FlushOutput
    PUSH IY
    POP DE
    LD HL,Area::OUTPUT+Stream::HEADER+FileHeader::FIRST
    ADD HL,DE
    LD A,[HL]
    OR A
    JR Z,Write
    LD HL,Area::OUTPUT+Stream::HEADER+FileHeader::TYPE
    ADD HL,DE
    LD A,[HL]
    AND TYPE_MASK
    CP TEXT_KIND
    JR Z,Write
    LD HL,Area::OUTPUT_FILE
    ADD HL,DE
    PUSH DE
    EX DE,HL
    CALL Directory::NextRecord
    CALL Directory::CountRecord
    POP DE
    Write:
    LD HL,Area::OUTPUT+Stream::HEADER+FileHeader::LEFT
    ADD HL,DE
    PUSH HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD BC,Stream::BUFFER-(Stream::HEADER+FileHeader::LEFT+1) & $FFFF
    ADD HL,BC
    CALL Names::GetWord
    PUSH HL
    CALL WriteBytes
    POP BC                              ; BC = the buffer
    POP HL
    LD [HL],0
    INC HL
    LD [HL],0
    INC HL
    INC HL
    INC HL
    LD [HL],0                           ; <FileHeader::FIRST>
    LD DE,Stream::NEXT-(Stream::HEADER+FileHeader::FIRST) & $FFFF
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B
    SCF
    SBC A,A
    RET
.endproc

;; Writes bytes to the output file. The rest of the last record gets CTRL-Z after them, and then what was in
;; <Area::RECORD>.
;; In: HL = the bytes; DE = their number
.proc WriteBytes
    PUSH DE
    LD A,7                              ; 128 bytes in a record
    EX DE,HL
    CALL Names::ShiftRight
    EX DE,HL
    LD B,D
    LD C,E
    CALL WriteRecords
    POP BC
    LD A,C
    AND RECORD_SIZE-1
    RET Z
    LD C,A
    LD B,0
    LD DE,Area::RECORD
    CALL Messages::AddDeToArea
    PUSH DE
    CALL Kernel::CopyUp
    LD A,Ascii::SUB
    LD [DE],A
    POP HL
    INC BC                              ; BC = 1
    ; Falls into WriteRecords.
.endproc

;; Writes records to the output file. Of a protected file it writes a wrong number if there are more than 256,
;; because <Cipher> loses B.
;; In: HL = the records; BC = how many
.proc WriteRecords
    JR Test
    Next:
    PUSH HL
    LD DE,Area::OUTPUT+Stream::HEADER+FileHeader::TYPE
    CALL Messages::AddDeToArea
    LD A,[DE]
    RRA
    JR NC,Write

    ; A protected file: encrypts a copy.
    PUSH BC
    LD DE,Area::RECORD
    CALL Messages::AddDeToArea
    PUSH DE
    LD BC,RECORD_SIZE
    CALL Kernel::CopyUp
    POP HL
    POP BC
    CALL Cipher
    Write:
    CALL Records::WriteRecord
    POP HL
    LD DE,RECORD_SIZE
    ADD HL,DE
    DEC BC
    Test:
    LD A,B
    OR C
    JR NZ,Next
    RET
.endproc

;; Closes the input file, and stops the drive's motor.
;; Out: carry = set and zero = clear if it was open; or carry = clear, zero = clear and A = <WRONG_STATE>
.proc CloseInput
    CALL Tapes::UseInput
    CALL Disk::StopMotor
    ; Falls into AbandonInput.
.endproc

;; Closes the input file.
;; Out: carry = set; zero = clear
.proc AbandonInput
    LD [IY+Area::INPUT_FILE],CLOSED
    JR Succeed
.endproc

;; Gives up the output file: the blocks of its last directory entry are free again. The entries that were written before
;; stay on the disk, with the type $$$.
;; Out: carry = set and zero = clear if it was open; or carry = clear, zero = clear and A = <WRONG_STATE>
.proc AbandonOutput
    CALL Tapes::UseOutput
    LD DE,Area::OUTPUT_FILE+OpenFile::ENTRY
    CALL Messages::AddDeToArea
    XOR A
    CALL Directory::MarkBlocks
    DEC DE
    LD A,CLOSED
    LD [DE],A
    CALL Disk::GoHome
    JR Succeed
.endproc

;; Closes the output file: writes what is left, the header and the directory entry, and gives the file its name. A file
;; without a character is given up.
;; Out: carry = set and zero = clear if it is closed with its name, or given up without a character. If not:
;;   carry = clear; A = the error; zero = clear for <WRONG_STATE>, or set for an error of the disk or if the file before
;;   it is read only
.proc CloseOutput
    LD HL,Area::OUTPUT+Stream::HEADER+FileHeader::LENGTH
    CALL Messages::AddHlToArea
    LD A,[HL]
    INC HL
    OR [HL]
    INC HL
    OR [HL]
    JR Z,AbandonOutput
    CALL Tapes::UseOutput
    CALL FlushOutput
    LD DE,Area::OUTPUT_FILE
    CALL Messages::AddDeToArea
    PUSH DE
    CALL Directory::AddEntry
    LD BC,Area::OUTPUT+Stream::HEADER
    CALL Messages::AddBcToArea
    LD HL,FileHeader::TYPE
    ADD HL,BC
    LD E,[HL]                           ; E = the type
    LD HL,DirectoryEntry::TYPE
    ADD HL,BC
    LD A,[HL]
    INC A
    JR NZ,WriteHeader                   ; the name has a type
    LD A,E
    AND KIND_MASK
    JR NZ,TryBinary
    CALL SetBasicType
    JR WriteHeader
    TryBinary:
    CP BINARY_KIND
    JR NZ,NoType
    CALL SetBinaryType
    JR WriteHeader
    NoType:
    CALL ClearType
    WriteHeader:
    LD H,B
    LD L,C
    LD A,E
    AND TYPE_MASK
    CP TEXT_KIND
    CALL NZ,Files::WriteHeader
    POP BC                              ; the <OpenFile>
    LD A,CLOSED
    LD [BC],A
    INC BC                              ; the <DirectoryEntry>
    CALL FinishOutput
    ; Falls into Succeed.
.endproc

;; Ends a routine that worked.
;; Out: carry = set; zero = clear; A = $FF
.proc Succeed
    SCF
    SBC A,A
    RET
.endproc

;; Closes the files on the selected drive, because its disk was changed.
;; Changes: A, F, DE, H
.proc CloseChangedDisk
    LD H,[IY+Area::SELECTED]
    LD [IY+Area::IS_KNOWN],0
    LD DE,Area::INPUT_FILE
    CALL CloseIfOn
    LD DE,Area::OUTPUT_FILE
    ; Falls into CloseIfOn.
.endproc

;; Closes a file with a message if it is on a drive.
;; In: DE = the place of the <OpenFile> in the <Area>; H = the drive
;; Keeps: BC, HL
.proc CloseIfOn
    CALL Messages::AddDeToArea
    LD A,[DE]
    CP H
    RET NZ
    LD A,CLOSED
    LD [DE],A
    INC DE                              ; DE = the name
    LD A,Message::DISK_CHANGED
    JP Names::ShowWithDrive
.endproc

;; Encrypts or decrypts a record of a protected file: XOR with two keys of different lengths. As the last POPs show, it
;; doesn't keep BC but copies it to DE.
;; In: HL = the record
;; Out: B = 0; DE = BC at the start
;; Changes: A, F, IX
;; Keeps: C, HL
.proc Cipher
    PUSH HL
    PUSH BC
    PUSH HL
    LD DE,1<<8|1                        ; both keys are at their ends
    LD B,RECORD_SIZE+1
    JR Loop
    Next:
    EX [SP],HL
    RST $20                             ; from the RAM
    EX [SP],HL
    XOR [HL]
    XOR [IX]
    EX [SP],HL
    LD [HL],A
    INC HL
    EX [SP],HL
    INC IX
    INC HL
    Loop:
    DEC D
    JR NZ,TrySecond
    LD D,SecondKey-FirstKey
    LD IX,FirstKey
    TrySecond:
    DEC E
    JR NZ,Count
    LD E,Types-SecondKey
    LD HL,SecondKey
    Count:
    DJNZ Next
    POP HL
    POP DE                              ; the ROM's mistake: B is lost
    POP HL
    RET
.endproc

;; The key of 11 bytes for <Cipher>.
FirstKey:
    .byte $49, $B1, $36, $F0, $2E, $1E, $06, $2A, $28, $19, $EA

;; The key of 13 bytes for <Cipher>.
SecondKey:
    .byte $E2, $9D, $DB, $1A, $42, $29, $39, $C6, $B3, $C6, $90, $45, $8A

;; The types that AMSDOS gives to files itself, for <SetTypeFrom>. The first one is no type.
Types:
    .byte "   "

;; The type of a file that is being written.
NewType:
    .byte "$$$"

;; The type of an old version.
OldType:
    .byte "BAK"

;; The type of a program in BASIC.
BasicType:
    .byte "BAS"

;; The type of a program or data in bytes.
BinaryType:
    .byte "BIN"

;; Takes the type from a name.
;; In: BC = the name, as in a <DirectoryEntry>
;; Changes: A, F
;; Keeps: BC, DE, HL
.proc ClearType
    XOR A
    JR SetTypeFrom
.endproc

;; Gives a name the type $$$ of a file that is being written.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
.proc SetNewType
    LD A,NewType-Types
    JR SetTypeFrom
.endproc

;; Gives a name the type BAK of an old version.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
.proc SetOldType
    LD A,OldType-Types
    JR SetTypeFrom
.endproc

;; Gives a name the type BAS.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
.proc SetBasicType
    LD A,BasicType-Types
    JR SetTypeFrom
.endproc

;; Gives a name the type BIN.
;; In: BC = the name
;; Changes: A, F
;; Keeps: BC, DE, HL
.proc SetBinaryType
    LD A,BinaryType-Types
    ; Falls into SetTypeFrom.
.endproc

;; Gives a name one of the types from <Types> on.
;; In: BC = the name; A = the type's distance from <Types>
;; Changes: A, F
;; Keeps: BC, DE, HL
.proc SetTypeFrom
    PUSH DE
    ADD A,<Types
    LD E,A
    ADC A,>Types
    SUB E
    LD D,A
    JR CopyType
.endproc

;; Gives a name the type that the output file is to have in the end.
;; In: BC = the name
;; Changes: F
;; Keeps: A, BC, DE, HL
.proc SetFinalType
    PUSH DE
    LD DE,Area::OUTPUT+Stream::HEADER+DirectoryEntry::TYPE
    CALL Messages::AddDeToArea
    ; Falls into CopyType.
.endproc

;; Copies a type into a name.
;; In: BC = the name; DE = the type; the caller's DE on the stack
;; Out: DE = the caller's
;; Changes: F
;; Keeps: A, BC, HL
.proc CopyType
    PUSH HL
    PUSH BC
    LD HL,DirectoryEntry::TYPE
    ADD HL,BC
    LD BC,3
    EX DE,HL
    LDIR
    POP BC
    POP HL
    POP DE
    RET
.endproc

;; Gives the new file its name. A file that had it becomes the old version, with the type BAK, and the old version
;; before is deleted. A file that is read only is never renamed or deleted.
;; In: BC = the name of the output file, as in a <DirectoryEntry>
.proc FinishOutput
    LD HL,DirectoryEntry::EXTENT
    ADD HL,BC
    LD [HL],$FF                         ; all entries of the files
    INC HL
    INC HL
    LD [HL],$FF
    CALL Directory::StartScan

    ; H is for the old version, L for the file: 0 = there is none, 1 = it is read only, 2 = it isn't.
    PUSH HL
    LD HL,0
    Next:
    EX [SP],HL
    CALL Directory::NextEntry
    EX [SP],HL
    JR NC,Found
    CALL SetOldType
    CALL Directory::IsMatch
    JR NC,TryFile
    LD H,1
    CALL Directory::IsReadOnly
    JR C,TryFile
    INC H
    TryFile:
    CALL SetFinalType
    CALL Directory::IsMatch
    JR NC,Test
    LD L,1
    CALL Directory::IsReadOnly
    JR C,Test
    INC L
    Test:
    LD A,H
    OR A
    JR Z,Next
    LD A,L
    OR A
    JR Z,Next
    Found:
    POP AF
    LD A,L
    OR A
    JR Z,RenameFiles                    ; there was no such file
    DEC A
    JR Z,FailFileReadOnly               ; it is read only, and the new one keeps the type $$$
    LD A,H
    OR A
    JR Z,RenameFiles                    ; there was no old version
    DEC A
    JR Z,KeepOldVersion                 ; the old version is read only
    CALL Directory::StartScan
    Loop:
    CALL Directory::NextEntry
    RET NC
    CALL ReplaceEntry
    JR Loop
.endproc

;; Does the work for a directory entry if the file and its old version can be changed: the old version is deleted.
;; In: BC = the name; DE = the entry; HL = its number
;; Changes: A, F, DE
.proc ReplaceEntry
    CALL SetOldType
    CALL Directory::IsMatch
    JP C,Records::DeleteEntry
    ; Falls into RenameEntry.
.endproc

;; Does the work for a directory entry: the new file gets its name, and the file before it becomes the old version.
;; In: BC = the name; DE = the entry; HL = its number
;; Changes: A, F, DE
.proc RenameEntry
    CALL RenameNew
    RET C
    CALL SetFinalType
    CALL Directory::IsMatch
    RET NC
    PUSH BC
    LD B,D
    LD C,E
    CALL SetOldType                     ; the entry gets the type
    JR WriteBack
.endproc

;; Gives an entry of the new file its final type.
;; In: BC = the name; DE = the entry; HL = its number
;; Out: carry = set if the entry was one of the new file
.proc RenameNew
    CALL SetNewType
    CALL Directory::IsMatch
    RET NC
    PUSH BC
    LD B,D
    LD C,E
    CALL SetFinalType
    ; Falls into WriteBack.
.endproc

;; Writes a changed entry to the disk.
;; In: DE = the entry; HL = its number; BC of the caller's caller on the stack
;; Out: carry = set
.proc WriteBack
    POP BC
    JP Directory::WriteEntry
.endproc

;; Renames the new file, and the one before it if there is one. An old version stays as it is: there is none, or there
;; is no file to take its place.
;; In: BC = the name
.proc RenameFiles
    CALL Directory::StartScan
    Next:
    CALL Directory::NextEntry
    RET NC
    CALL RenameEntry
    JR Next
.endproc

;; Renames the new file, and deletes the one before it, because the old version is read only.
;; In: BC = the name
.proc KeepOldVersion
    CALL Directory::StartScan
    Next:
    CALL Directory::NextEntry
    RET NC
    CALL ReplaceFileEntry
    JR Next
.endproc

;; Does the work for a directory entry if only the old version is read only.
;; In: BC = the name; DE = the entry; HL = its number
.proc ReplaceFileEntry
    CALL RenameNew
    RET C
    CALL SetFinalType
    CALL Directory::IsMatch
    JP C,Records::DeleteEntry
    RET
.endproc

;; Ends with a message: the file with the output file's final name is read only.
;; In: BC = the name
;; Out: A, F = as <Tapes::Fail>, for the caller of the routine
.proc FailFileReadOnly
    CALL SetFinalType
    LD D,B
    LD E,C
    ; Falls into FailReadOnly.
.endproc

;; Ends with a message: a file is read only.
;; In: DE = its <DirectoryEntry>
;; Out: A, F = as <Tapes::Fail>, for the caller of the routine
.proc FailReadOnly
    LD A,Message::READ_ONLY
    JP Tapes::Fail
.endproc

.endscope
