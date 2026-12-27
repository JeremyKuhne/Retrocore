; retrocore: style=strict

;; The records of files, and the commands for the directory.

.scope Records

;; Reads the next record of the input file.
;; In: HL = where it goes
;; Out: carry = set if there was one
;; Keeps: BC, DE, HL
.proc ReadRecord
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH HL
    LD DE,Area::INPUT_FILE
    CALL Messages::AddDeToArea
    CALL FindRecord
    JR NC,End
    EX DE,HL
    EX [SP],HL
    CALL Directory::ReadDiskRecord
    POP DE
    JR WriteRecord::Done
    End:
    POP HL
    POP BC
    POP DE
    POP HL
    OR A
    RET
.endproc

;; Writes the next record of the output file.
;; In: HL = the record
;; Out: carry = set
;; Keeps: BC, DE, HL
.proc WriteRecord
    PUSH HL
    PUSH DE
    PUSH BC
    PUSH HL
    LD DE,Area::OUTPUT_FILE
    CALL Messages::AddDeToArea
    CALL Directory::HasExtent
    JR C,Find
    LD A,Message::DISK_FULL
    JP NZ,Tapes::Fail                   ; the file has 8M
    CALL Directory::AddEntry
    CALL Directory::SetExtent
    Find:
    CALL Directory::GetDiskRecord
    LD C,0
    JR C,Write                          ; its block is there already
    PUSH DE
    EX DE,HL                            ; DE = the place of the block's number
    CALL Directory::TakeBlock
    EX DE,HL
    LD A,Message::DISK_FULL
    JP NC,Tapes::Fail
    LD [HL],E
    LD A,B
    OR A
    JR Z,Again
    INC HL
    LD [HL],D
    Again:
    POP DE
    CALL Directory::GetDiskRecord
    LD C,RecordKind::NEW_BLOCK
    Write:
    EX DE,HL
    EX [SP],HL                          ; HL = the record's bytes; the file is on the stack
    CALL Directory::WriteDiskRecord
    POP DE
    CALL Directory::CountRecord
    Done:
    CALL Directory::NextRecord
    POP BC
    POP DE
    POP HL
    SCF
    RET
.endproc

;; Writes the first record of the output file, which was left out.
;; In: HL = the record
;; Out: carry = clear
.proc WriteHeaderRecord
    PUSH HL
    LD DE,Area::OUTPUT_FILE
    CALL Messages::AddDeToArea
    CALL Directory::Rewind
    CALL FindRecord
    EX DE,HL
    POP HL
    LD C,0
    JP C,Directory::WriteDiskRecord     ; the record's block is there
    JP Tapes::FailBadCommand
.endproc

;; Finds the disk's record for a file's next one, with the directory entry that it needs.
;; In: DE = the <OpenFile>
;; Out: carry = set and HL = the disk's record, counted from the first after the reserved tracks; or carry = clear if
;;   the file has no such record
;; Keeps: DE
.proc FindRecord
    CALL Directory::HasExtent
    JR C,Test
    RET NZ
    CALL Directory::SetExtent
    PUSH DE
    LD B,D
    LD C,E
    INC BC                              ; BC = the <DirectoryEntry>
    PUSH BC
    CALL Directory::FindEntry
    EX DE,HL
    POP DE
    CALL C,Names::CopyEntry
    POP DE
    Test:
    CALL C,Directory::HasRecord
    JP C,Directory::GetDiskRecord
    RET
.endproc

;; |DIR: shows the names of the files and the free space.
;; In: A = the number of parameters, up to 1; IX = the parameter: a string with a pattern
.proc ShowDirectory
    CALL Tapes::StartCommand
    LD B,0
    OR A
    JR Z,Parse
    CALL Tapes::NeedOneParameter
    CALL Tapes::GetString
    Parse:
    CALL Names::ParsePattern
    CALL Tapes::UseDriveOf
    CALL Names::ShowDriveAndUser
    LD A,1+NAME_SIZE
    CALL GetColumns
    LD H,L                              ; as at the start of a line
    PUSH HL                             ; H = the columns; L = those that are left
    CALL Directory::StartScan
    Next:
    CALL Directory::NextMatch
    JR NC,End
    CALL Directory::IsSystemFile
    JR C,Next                           ; a system file
    EX [SP],HL
    PUSH BC
    LD A,H                              ; the first of a line needs a new line, not the gap
    CP L
    CALL NZ,Names::ShowGap
    CALL Z,Messages::ShowNewLine
    CALL Names::ShowName
    DEC L
    JR NZ,Go
    LD L,H
    Go:
    POP BC
    EX [SP],HL
    JR Next
    End:
    POP HL
    JP ShowFree
.endproc

;; Gives the number of columns that the window has space for. It counts from the screen's left side.
;; In: A = the width of a column
;; Out: L = the number, at least 1
;; Keeps: BC, DE
.proc GetColumns
    ADD A,3                             ; the gap
    LD H,A
    PUSH DE
    PUSH HL
    CALL Text::GetWindow
    LD A,D
    POP HL
    POP DE
    ADD A,1+3                           ; the last column has no gap
    LD L,0
    Next:
    INC L
    SUB H
    JR NC,Next
    DEC L
    RET NZ
    LD L,1
    RET
.endproc

;; |ERA: deletes files.
;; In: A = the number of parameters; IX = the parameter: a string with a pattern
.proc Erase
    CALL Tapes::StartCommand
    CALL Tapes::NeedOneParameter
    CALL Tapes::GetString
    CALL Names::ParseNeededPattern
    CALL Tapes::UseDriveOf
    CALL Directory::StartScan
    CALL Directory::NextMatch
    JR NC,FailNotFound
    Next:
    CALL TryDeleteEntry
    CALL Directory::NextMatch
    JR C,Next
    RET
.endproc

;; Deletes a directory entry. If the file is read only, the routine ends with a message.
;; In: DE = the entry; HL = its number
;; Out: carry = set
.proc DeleteEntry
    CALL TryDeleteEntry
    JP NC,Tapes::FailWith
    RET
.endproc

;; Deletes a directory entry, or shows a message if the file is read only.
;; In: DE = the entry; HL = its number
;; Out: carry = set if it was deleted; A = <Message::READ_ONLY> if not
;; Keeps: BC, HL
.proc TryDeleteEntry
    CALL Directory::IsReadOnly
    CCF
    LD A,Message::READ_ONLY
    JP NC,Names::ShowWithDrive
    XOR A                               ; its blocks are free
    CALL Directory::MarkBlocks
    LD A,FREE_ENTRY
    LD [DE],A
    JP Directory::WriteEntry
.endproc

;; |REN: gives a file another name.
;; In: A = the number of parameters; IX = the parameters: strings with the new name and, last, the old one
.proc Rename
    CALL Tapes::StartCommand
    CALL Tapes::NeedTwoParameters
    CALL Tapes::GetString               ; the last parameter: the old name
    CALL Names::ParseOldName
    PUSH BC
    CALL Tapes::GetString
    CALL Names::ParseNewName
    POP HL
    LD A,[BC]
    CP [HL]
    JP NZ,Tapes::FailBadCommand         ; they are on two drives
    CALL Tapes::UseDriveOf
    INC HL
    PUSH HL                             ; the old name
    CALL Directory::NeedNoFile
    POP HL
    PUSH BC                             ; the new name
    LD B,H
    LD C,L
    CALL Directory::StartScan
    CALL Directory::NextMatch
    JR NC,FailNotFound
    Next:
    CALL Directory::IsReadOnly
    JP C,Files::FailReadOnly
    EX [SP],HL
    PUSH HL
    PUSH BC
    LD BC,USER_NAME_SIZE
    LDIR
    POP BC
    POP HL
    EX [SP],HL
    CALL Directory::WriteEntry
    CALL Directory::NextMatch
    JR C,Next
    POP HL
    RET
.endproc

;; Ends with a message: there is no such file.
;; In: BC = the name
;; Out: A, F = as <Tapes::Fail>, for the caller of the routine
.proc FailNotFound
    LD D,B
    LD E,C
    LD A,Message::NOT_FOUND
    JP Tapes::Fail
.endproc

;; Shows the names of the files in order, their sizes and the free space.
;; In: DE = a buffer of 2K
;; Out: carry = clear; zero = clear; after an error of the disk zero = set and A = the error
.proc ShowCatalog
    CALL Tapes::StartCommand
    PUSH DE
    POP IX
    LD BC,BUFFER_SIZE
    CALL Messages::Clear
    CALL Names::ParseAll
    CALL Tapes::UseDriveOf
    CALL Names::ShowDriveAndUser
    XOR A
    PUSH AF                             ; the number of names
    CALL Directory::StartScan
    Next:
    CALL Directory::NextMatch
    JR NC,Show
    CALL Directory::IsSystemFile
    JR C,Next
    EX [SP],HL
    CALL InsertName
    EX [SP],HL
    JR C,Next                           ; there was space for it
    Show:
    LD A,17                             ; a name, `*` or a blank, and the size
    CALL GetColumns
    LD D,L
    POP AF

    ; The names go down the columns.
    LD E,0
    Divide:
    INC E
    SUB D
    JR NC,Divide
    ADD A,D
    JR NZ,Start
    DEC E
    Start:
    PUSH IX                             ; HL = the first name of a line; C = the lines; E = the names in a column
    POP HL
    LD C,E
    NextLine:
    LD B,D
    PUSH HL
    NextName:
    CALL ShowEntry
    PUSH DE
    EX DE,HL
    LD H,0
    CALL MultiplyByEntry
    ADD HL,DE
    POP DE
    DJNZ NextName
    POP HL
    PUSH DE
    LD DE,$0E
    ADD HL,DE
    POP DE
    DEC C
    JR Z,ShowFree
    LD A,[HL]
    OR A
    JR NZ,NextLine
    ; Falls into ShowFree.
.endproc

;; Shows the free space.
;; Out: carry = clear; zero = clear
.proc ShowFree
    CALL Directory::GetFreeSpace
    LD A,Message::FREE
    OR A
    JP Messages::Show
.endproc

;; Shows a name and its size, if there is one.
;; In: HL = the entry in the catalog's table; B = the columns that are left; D = the columns of a line
;; Keeps: BC, DE, HL
.proc ShowEntry
    RST $20                             ; from the RAM
    OR A
    RET Z
    PUSH HL
    PUSH DE
    PUSH BC
    LD A,B
    CP D
    CALL NZ,Names::ShowGap              ; the first of a line needs a new line, not the gap
    CALL Z,Messages::ShowNewLine
    EX DE,HL
    CALL Names::ShowName
    CALL Directory::IsReadOnly
    LD A,'*'
    JR C,Mark
    LD A,' '
    Mark:
    CALL Text::Output
    LD HL,1+NAME_SIZE                   ; the size
    ADD HL,DE
    RST $20
    LD E,A
    INC HL
    RST $20
    LD D,A
    LD A,Message::SIZE
    CALL Messages::Show
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Puts a directory entry into the catalog's table, in the alphabet's order. For another entry of the same file it adds
;; the size.
;; In: DE = the <DirectoryEntry>; H = the number of names; IX = the table
;; Out: H = the number of names; carry = clear if there was no space for the name
;; Keeps: BC
.proc InsertName
    PUSH BC
    LD C,H
    LD B,0
    PUSH IX
    POP HL
    Next:
    RST $20                             ; from the RAM
    OR A
    JR Z,Put
    INC B
    CALL CompareNames
    JR Z,Same
    JR NC,Before
    PUSH DE
    LD DE,CATALOG_ENTRY_SIZE
    ADD HL,DE
    POP DE
    LD A,B
    CP CATALOG_ENTRIES
    JR C,Next
    JR Done
    Same:
    PUSH HL
    CALL Directory::GetEntrySize
    EX [SP],HL
    LD DE,1+NAME_SIZE
    ADD HL,DE
    RST $20
    LD E,A
    INC HL
    RST $20
    LD D,A
    DEC HL
    EX [SP],HL
    ADD HL,DE
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    SCF
    JR Done
    Before:
    LD A,C
    CP CATALOG_ENTRIES
    JR Z,Done

    ; Moves the others up.
    PUSH HL
    PUSH DE
    PUSH BC
    EX DE,HL
    LD A,C
    SUB B
    INC A
    LD L,A
    LD H,0
    CALL MultiplyByEntry
    LD B,H                              ; BC = the bytes; DE = the entry
    LD C,L
    ADD HL,DE
    DEC HL
    EX DE,HL                            ; DE = the last byte
    LD HL,CATALOG_ENTRY_SIZE
    ADD HL,DE
    EX DE,HL
    CALL Kernel::CopyDown
    POP BC
    POP DE
    POP HL
    Put:
    INC C
    PUSH BC
    PUSH DE
    LD [HL],$FF                         ; the entry is used
    INC HL
    INC DE
    EX DE,HL
    LD BC,NAME_SIZE
    CALL Kernel::CopyUp
    EX DE,HL
    EX [SP],HL                          ; HL = the <DirectoryEntry>
    EX DE,HL
    CALL Directory::GetEntrySize
    EX DE,HL
    POP HL
    LD [HL],E
    INC HL
    LD [HL],D
    POP BC
    SCF
    Done:
    LD H,C
    POP BC
    RET
.endproc

;; Compares a name in the catalog's table with a directory entry's. Bit 7 doesn't count.
;; In: HL = the table's entry; DE = the <DirectoryEntry>
;; Out: zero = set if they are the same; carry = set if the table's is before the other
;; Keeps: BC, DE, HL
.proc CompareNames
    PUSH HL
    PUSH DE
    PUSH BC
    LD B,NAME_SIZE
    Next:
    INC DE
    INC HL
    LD A,[DE]
    AND $7F
    LD C,A
    RST $20                             ; from the RAM
    AND $7F
    CP C
    JR NZ,Done
    DJNZ Next
    Done:
    POP BC
    POP DE
    POP HL
    RET
.endproc

;; Multiplies by <CATALOG_ENTRY_SIZE>.
;; In: HL = the number
;; Out: HL = 14 times the number
;; Keeps: A, BC, DE
.proc MultiplyByEntry
    PUSH DE
    LD D,H
    LD E,L
    ADD HL,HL
    ADD HL,DE                           ; three times
    ADD HL,HL
    ADD HL,DE                           ; seven times
    ADD HL,HL
    POP DE
    RET
.endproc

.endscope
