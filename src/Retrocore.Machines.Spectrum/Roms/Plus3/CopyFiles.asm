; retrocore: style=strict

;; COPY of files on the +3. File 0 is the one that is copied, file 1 the new one, and file 2 a temporary one on drive M.
;;
;; The data goes through <COPY_PART> bytes of page 0, at the address of <DiskBuffer>, where BASIC's programs can have
;; data.

;; Copies files, as COPY asks. <NameBuffer> has the new name, or `COPY TO SCREEN$`'s only one, and then the other.
;; In: A = <Token::SCREEN_STRING> or <Token::LPRINT> for those, with zero = clear; carry = set for files, or clear with
;; zero = set for COPY TO SPECTRUM FORMAT
;; Errors: Bad filename, Destination cannot be wild, Destination must be drive, File already exists, or an error of
;; +3DOS
.proc CopyFiles
    CALL UseEditorStack
    LD [CopyDevice],A
    PUSH AF
    JR Z,Screen
    CP Token::LPRINT
    LD A,PRINTER_STREAM
    JR Z,HaveStream
    Screen:
    LD A,SCREEN_STREAM
    HaveStream:
    CALL UseBasicStack
    CallBasic Basic48::OpenChannel
    CALL UseEditorStack
    POP AF
    JR Z,CopyToFiles

    ; To the screen or the printer.
    LD HL,NameBuffer
    LD BC,1                             ; file 0, which only this one reads
    LD DE,1                             ; an error if it isn't there; after its header
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    NextCharacter:
    LD B,0                              ; file 0
    CALL UseDosStack
    CallDos Dos::ReadByte
    CALL LeaveDosStack
    JR C,HaveCharacter
    CP DOS_END_OF_FILE
    JP NZ,CopyFailed
    JR AtEnd
    HaveCharacter:
    LD A,[CopyDevice]
    CP Token::SCREEN_STRING
    LD A,C
    JR NZ,Print                         ; the printer gets it as it is
    CP Control::ENTER
    JR Z,Print
    CP ' '
    JR NC,Print
    LD A,' '                            ; the other control characters are spaces
    Print:
    CALL UseBasicStack
    CallBasic Basic48::Restart10
    CALL UseEditorStack
    JR NextCharacter
    AtEnd:
    LD B,0
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    CALL UseBasicStack
    RET
.endproc

;; COPY to files.
.proc CopyToFiles
    PUSH AF
    LD HL,NameBuffer
    LD [CopyTargetName],HL              ; the new name comes first
    LD DE,CopyTarget
    CALL CopyDosName
    PUSH HL
    LD A,$FF                            ; asks for the usual drive
    CALL UseDosStack
    CallDos Dos::SetDrive
    CALL LeaveDosStack
    LD [CopyTargetDrive],A
    LD [CopySourceDrive],A
    LD HL,CopyTarget
    CALL SkipDrive
    JR NZ,HaveTargetDrive               ; no drive
    LD DE,CopyTargetDrive
    CALL StoreDrive
    HaveTargetDrive:
    POP HL
    POP AF
    JP NC,CopyToSpectrumFormat
    LD [CopySourceName],HL              ; the other name
    LD DE,CopySource
    CALL CopyDosName
    LD HL,CopySource
    CALL SkipDrive
    JR NZ,HaveSourceDrive
    LD DE,CopySourceDrive
    CALL StoreDrive
    HaveSourceDrive:
    LD [ScrollCount],A
    LD A,Control::ENTER
    RST $10
    XOR A
    LD [NameIsWild],A
    LD [CopyCount],A
    LD [CopyDevice],A
    LD HL,CopyTarget
    CALL TestWildName
    LD A,[NameIsWild]
    OR A
    JR Z,TargetGood
    CALL UseBasicStack
    CALL RaiseError
    .byte DiskError::WILD_DESTINATION
    TargetGood:
    LD HL,TemporaryFileName
    LD DE,TemporaryName
    LD BC,OneFileText-TemporaryFileName
    LDIR
    LD HL,CopySource
    CALL TestWildName
    LD A,[NameIsWild]
    OR A
    JR NZ,SeveralFiles                  ; more than one file
    CALL CopyOneFile
    JP AllCopied
    SeveralFiles:
    LD HL,[CopyTargetName]
    CALL SkipDrive
    LD A,DOS_NAME_END
    CP [HL]
    JR Z,OnlyDrive                      ; it has only a drive
    CALL UseBasicStack
    CALL RaiseError
    .byte DiskError::NEEDS_DRIVE
    OnlyDrive:
    LD HL,LastCatalogEntry

    ; The first entry is all 0, for +3DOS to start at the beginning.
    XOR A
    LD B,CATALOG_ENTRY_SIZE
    ClearEntry:
    LD [HL],A
    INC HL
    DJNZ ClearEntry
    NextFile:
    LD HL,LastCatalogEntry
    LD DE,CatalogStart
    LD BC,CATALOG_ENTRY_SIZE
    LDIR
    LD HL,[CopySourceName]
    LD BC,2<<8                          ; an entry after the one before, without the files that have `S`
    LD DE,CatalogStart
    CALL UseDosStack
    CallDos Dos::ReadCatalog
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD HL,CopyDevice
    LD A,[HL]
    OR A
    JR NZ,NotFirst                      ; it isn't the first time
    INC A
    LD [HL],A
    LD A,DOS_NO_FILE
    DEC B
    JP Z,CopyFailed                     ; there is no such file
    INC B
    NotFirst:
    DEC B
    JR Z,AllCopied                      ; there are no more
    LD HL,CopySource
    CALL SkipDrive
    EX DE,HL                            ; DE = the place after the drive
    LD HL,LastCatalogEntry
    LD B,8
    CALL CopyNamePart
    LD HL,LastCatalogEntry+8
    LD A,'.'
    LD [DE],A
    INC DE
    LD B,3
    CALL CopyNamePart
    LD A,DOS_NAME_END
    LD [DE],A
    LD HL,CopyTarget
    CALL SkipDrive
    LD [HL],DOS_NAME_END                ; only the drive: the copy gets the same name
    CALL CopyOneFile
    JP NextFile
    AllCopied:
    LD HL,TemporaryName
    CALL UseDosStack
    CallDos Dos::DeleteFiles
    CALL LeaveDosStack
    LD A,[CopyCount]
    DEC A
    LD HL,OneFileText
    JR Z,ShowCount
    INC A
    LD L,A
    LD H,0
    LD A,Control::ENTER
    RST $10
    LD E,' '
    CALL PrintThreeDigits
    LD HL,FilesText
    ShowCount:
    CALL PrintName
    LD A,23                             ; no question while the report scrolls
    LD [ScrollCount],A
    CALL UseBasicStack
    RET
.endproc

;; Copies the file <CopySource> to <CopyTarget>. If both are only a drive, it copies the whole disk.
;;
;; The copy goes through a temporary file on drive M if there is room for one, so that a machine with one drive needs
;; fewer changes of the disk.
;; Errors: File already exists, or an error of +3DOS
.proc CopyOneFile
    LD HL,CopyTarget
    LD DE,CopySource

    ; Are the names the same?
    CompareNames:
    LD A,[DE]
    CP [HL]
    JR NZ,Different
    LD A,DOS_NAME_END
    CP [HL]
    JR NZ,SameCharacter
    CALL UseBasicStack
    CALL RaiseError
    .byte DiskError::FILE_EXISTS
    SameCharacter:
    INC HL
    INC DE
    JR CompareNames
    Different:
    LD HL,CopyTarget
    CALL SkipDrive
    LD A,[HL]
    CP DOS_NAME_END
    JR NZ,HaveName                      ; it has a name
    LD HL,CopyTarget
    CALL SkipDrive
    PUSH HL
    LD HL,CopySource
    CALL SkipDrive
    POP DE
    CopyName:
    LD A,[HL]
    LD [DE],A
    INC A
    JR Z,HaveName
    INC DE
    INC HL
    JR CopyName
    HaveName:
    XOR A
    LD [CopyDirectly],A

    ; How much room does drive M have?
    LD A,'M'
    CALL UseDosStack
    CallDos Dos::GetFreeSpace
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,H                              ; HL = the free room in K
    OR A
    JR Z,Below256
    LD HL,63
    Below256:
    LD A,L
    CP 64
    JR C,HaveRoom
    LD HL,63                            ; no more than an address can count
    HaveRoom:
    LD H,L                              ; K to bytes
    LD L,0
    ADD HL,HL
    ADD HL,HL
    LD [CopyRoom],HL
    LD DE,COPY_PART
    OR A
    SBC HL,DE
    JR NC,RoomTested
    LD A,$FF
    LD [ScrollCount],A
    LD A,1
    LD [CopyDirectly],A
    RoomTested:
    XOR A
    LD [CopyTargetMade],A
    LD [CopyAtEnd],A

    ; Is it a whole disk?
    LD HL,CopyTarget
    CALL SkipDrive
    LD A,[HL]
    CP DOS_NAME_END
    JP NZ,NotDisk
    LD HL,CopySource
    CALL SkipDrive
    LD A,[HL]
    CP DOS_NAME_END
    JP NZ,NotDisk
    LD A,[CopyTargetDrive]
    CP 'M'
    JP Z,NotDisk
    LD A,[CopySourceDrive]
    CP 'M'
    JP Z,NotDisk
    LD A,'A'
    CALL UseDosStack
    CallDos Dos::GetDriveBlock
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD C,0                              ; unit 0
    CALL UseDosStack
    CallDos Dos::LogIn
    CALL LeaveDosStack
    JP NC,CopyFailed
    OR A                                ; A = the format's type
    LD A,DOS_UNKNOWN_FORMAT
    JP NZ,CopyFailed                    ; it isn't the +3's own
    LD A,[CopySourceDrive]
    LD BC,1                             ; file 0, which only this one reads
    CALL UseDosStack
    CallDos Dos::OpenDrive
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,[CopyTargetDrive]
    LD BC,1<<8|2                        ; file 1, which only this one writes
    CALL UseDosStack
    CallDos Dos::OpenDrive
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,1
    LD [CopyTargetMade],A
    LD A,[CopyDirectly]
    OR A
    JP Z,FillTemporary
    JP CopyPart
    NotDisk:
    LD HL,CopySource
    LD A,$FF
    LD [ScrollCount],A
    PUSH HL
    PUSH HL

    ; The name, with spaces after it up to 16 characters: <MAX_NAME> less the byte that ends it.
    CALL PrintName
    POP DE
    EX DE,HL
    OR A
    SBC HL,DE
    LD DE,MAX_NAME
    ADD HL,DE
    LD B,L
    NextSpace:
    PUSH BC
    LD A,' '
    RST $10
    POP BC
    DJNZ NextSpace
    POP HL
    LD A,[CopyTargetDrive]
    OR 1<<CASE_BIT
    CP 'm'
    JR Z,WithoutTemporary
    LD A,[CopyDirectly]
    OR A
    JR NZ,WithoutTemporary              ; <CopyDirectly>
    LD A,[CopySourceDrive]
    OR $20
    CP 'm'
    JP NZ,WithTemporary

    ; Straight from one file to the other.
    WithoutTemporary:
    LD HL,CopySource
    LD BC,1                             ; file 0, which only this one reads
    LD DE,2                             ; an error if it isn't there; its header is copied too
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD HL,CopyTarget
    PUSH HL
    CALL PrintName
    POP HL
    LD BC,1<<8|2                        ; file 1, which only this one writes
    LD DE,2<<8|4                        ; a new one without a header, in place of an old one
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,1
    LD [CopyTargetMade],A
    CopyPart:
    LD BC,0                             ; file 0, and page 0
    LD DE,COPY_PART
    LD HL,DiskBuffer
    CALL UseDosStack
    CallDos Dos::ReadFile
    CALL LeaveDosStack
    JR C,WholePart
    CP DOS_END_OF_FILE
    JP NZ,CopyFailed
    LD A,1
    LD [CopyAtEnd],A
    PUSH DE                             ; DE = how many bytes it didn't read
    LD B,0
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    POP DE
    JP NC,CopyFailed
    LD HL,COPY_PART
    OR A
    SBC HL,DE
    EX DE,HL
    JR WritePart
    WholePart:
    LD DE,COPY_PART
    WritePart:
    LD A,E
    OR D
    JR Z,PartWritten
    LD HL,DiskBuffer
    LD BC,1<<8                          ; file 1, and page 0
    CALL UseDosStack
    CallDos Dos::WriteFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    PartWritten:
    LD A,[CopyAtEnd]
    OR A
    JP Z,CopyPart
    JP Copied
    WithTemporary:
    LD HL,CopySource
    LD BC,1                             ; file 0, which only this one reads
    LD DE,2                             ; an error if it isn't there; its header is copied too
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed

    ; As much as fits goes to the temporary file.
    FillTemporary:
    LD HL,TemporaryName
    LD BC,2<<8|3                        ; file 2, which only this one uses
    LD DE,2<<8|4                        ; a new one without a header, in place of an old one
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD HL,0
    LD [CopyLength],HL
    ReadPart:
    LD BC,0                             ; file 0, and page 0
    LD DE,COPY_PART
    LD HL,DiskBuffer
    CALL UseDosStack
    CallDos Dos::ReadFile
    CALL LeaveDosStack
    JR C,WholePartRead
    CP DOS_END_OF_FILE
    JP NZ,CopyFailed
    LD A,1
    LD [CopyAtEnd],A
    PUSH DE                             ; DE = how many bytes it didn't read
    LD B,0
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    POP DE
    JP NC,CopyFailed
    LD HL,COPY_PART
    OR A
    SBC HL,DE
    EX DE,HL
    JR StorePart
    WholePartRead:
    LD DE,COPY_PART
    StorePart:
    LD A,E
    OR D
    JR Z,PartStored
    PUSH DE
    LD HL,DiskBuffer
    LD BC,2<<8                          ; file 2, and page 0
    CALL UseDosStack
    CallDos Dos::WriteFile
    CALL LeaveDosStack
    POP DE
    JP NC,CopyFailed
    PartStored:
    LD HL,[CopyLength]
    ADD HL,DE
    LD [CopyLength],HL
    LD DE,COPY_PART
    ADD HL,DE
    EX DE,HL
    LD HL,[CopyRoom]
    LD A,[CopyAtEnd]
    OR A
    JR NZ,EmptyTemporary
    SBC HL,DE
    JR NC,ReadPart                      ; there is room for another part

    ; The temporary file goes to the new one.
    EmptyTemporary:
    LD A,[CopySourceDrive]
    AND ~(1<<CASE_BIT) & $FF
    CALL UseDosStack
    CallDos Dos::FlushDrive
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD B,2
    LD HL,0                             ; E and HL = its start
    LD E,0
    CALL UseDosStack
    CallDos Dos::SetPosition
    CALL LeaveDosStack
    LD A,[CopyTargetMade]
    OR A
    JR NZ,CopyBack
    LD HL,CopyTarget
    PUSH HL
    CALL PrintName
    POP HL
    LD BC,1<<8|2                        ; file 1, which only this one writes
    LD DE,2<<8|4                        ; a new one without a header, in place of an old one
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,1
    LD [CopyTargetMade],A
    CopyBack:
    LD HL,DiskBuffer
    LD DE,COPY_PART
    LD BC,2<<8                          ; file 2, and page 0
    CALL UseDosStack
    CallDos Dos::ReadFile
    CALL LeaveDosStack
    LD HL,COPY_PART
    JR C,HavePart
    CP DOS_END_OF_FILE
    JP NZ,CopyFailed
    LD HL,COPY_PART
    OR A
    SBC HL,DE
    HavePart:
    EX DE,HL
    LD BC,1<<8                          ; file 1, and page 0
    LD HL,DiskBuffer
    CALL UseDosStack
    CallDos Dos::WriteFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD HL,[CopyLength]
    LD DE,COPY_PART
    OR A
    SBC HL,DE
    JR C,TemporaryEmpty
    LD A,H
    OR L
    LD [CopyLength],HL
    JR NZ,CopyBack
    TemporaryEmpty:
    LD B,2
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    LD A,[CopyTargetDrive]
    AND ~(1<<CASE_BIT) & $FF
    CALL UseDosStack
    CallDos Dos::FlushDrive
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,[CopyAtEnd]
    OR A
    JP Z,FillTemporary                  ; there is more of the file
    LD HL,TemporaryName
    CALL UseDosStack
    CallDos Dos::DeleteFiles
    CALL LeaveDosStack
    Copied:
    LD B,1
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,Control::ENTER
    RST $10
    LD HL,CopyCount
    INC [HL]
    RET
.endproc

;; Sets <NameIsWild> for a name with a `?` or a `*`. It is meant to stop with an error after <MAX_NAME> bytes, but it
;; starts the count again for each one.
;; In: HL = the name
.proc TestWildName
    LD B,MAX_NAME
    LD A,[HL]
    CP '?'
    JR NZ,NotQuestionMark
    PUSH AF
    LD A,1
    LD [NameIsWild],A
    POP AF
    NotQuestionMark:
    CP '*'
    JR NZ,NotStar
    PUSH AF
    LD A,1
    LD [NameIsWild],A
    POP AF
    NotStar:
    INC HL
    INC A                               ; <DOS_NAME_END>
    RET Z
    DJNZ TestWildName
    LD A,DOS_BAD_NAME
    JP CopyFailed
.endproc

;; Copies a part of a catalog entry's name, without the spaces after it.
;; In: HL = the part; DE = where to; B = its length
;; Out: DE = the byte after the copy
.proc CopyNamePart
    LD A,[HL]
    CP ' '
    RET Z
    LD [DE],A
    INC HL
    INC DE
    DJNZ CopyNamePart
    RET
.endproc

;; Stores the letter of a name's drive, as a small one, if it is a letter.
;; In: HL = the character after the colon; DE = where to
.proc StoreDrive
    DEC HL
    DEC HL
    LD A,[HL]
    OR 1<<CASE_BIT
    CP 'a'
    RET C
    CP 'z'+1
    RET NC
    LD [DE],A
    RET
.endproc

;; Skips a name's drive, with its colon.
;; In: HL = the name
;; Out: zero = set if there is a drive; HL = the character after the colon, or the name's start if there is no drive
.proc SkipDrive
    PUSH HL
    POP DE
    LD A,[HL]
    INC A                               ; <DOS_NAME_END>
    JR Z,NoDrive
    LD B,3
    NextCharacter:
    LD A,[HL]
    CP ':'
    JR Z,Colon
    INC A
    JR Z,NoDrive
    INC HL
    DJNZ NextCharacter
    NoDrive:
    OR $FF                              ; zero = clear
    EX DE,HL
    RET
    Colon:
    INC HL
    RET
.endproc

;; Copies a name, up to its <DOS_NAME_END>. It is meant to stop after <MAX_NAME> bytes, but it starts the count
;; again for each one.
;; In: HL = the name; DE = where to
;; Out: HL = the byte after it; DE = the byte after the copy
.proc CopyDosName
    LD B,MAX_NAME
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    INC A
    JR Z,Done
    DJNZ CopyDosName
    LD A,DOS_BAD_NAME
    JP CopyFailed
    Done:
    RET
.endproc

;; Clears the screen, and prints on it. Nothing comes here.
.proc ClearForCopy
    CallBasic Basic48::ClearScreen
    LD A,SCREEN_STREAM
    CallBasic Basic48::OpenChannel
    RET
.endproc

;; COPY TO SPECTRUM FORMAT: copies a file without a header, a byte at a time, to one with a header for CODE. The new
;; name has the type `HED`.
.proc CopyToSpectrumFormat
    XOR A
    LD [NameIsWild],A
    LD [CopyTargetMade],A
    LD HL,CopyTarget
    CALL TestWildName
    LD A,[NameIsWild]
    OR A
    JR Z,NotWild
    CALL UseBasicStack
    CALL RaiseError
    .byte DiskError::WILD_DESTINATION

    ; The new name: the old one up to its dot.
    NotWild:
    LD HL,CopyTarget
    LD B,MAX_NAME+1
    FindDot:
    LD A,[HL]
    CP '.'
    INC HL
    JR Z,FoundEnd
    INC A                               ; <DOS_NAME_END>
    JR NZ,FindDot
    FoundEnd:
    DEC HL
    EX DE,HL
    LD HL,HeaderFileType
    LD BC,4                             ; without its end
    LDIR
    LD HL,[CopyTargetName]
    LD BC,1                             ; file 0, which only this one reads
    LD DE,1                             ; an error if it isn't there; after its header
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD HL,CopyTarget
    LD BC,1<<8|2                        ; file 1, which only this one writes
    LD DE,1<<8|4                        ; a new one with a header, in place of an old one
    CALL UseDosStack
    CallDos Dos::OpenFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,1
    LD [CopyTargetMade],A
    LD HL,0
    LD [CopyLength],HL
    NextByte:
    LD B,0                              ; file 0
    CALL UseDosStack
    CallDos Dos::ReadByte
    CALL LeaveDosStack
    JR C,WriteByte
    CP DOS_END_OF_FILE
    JP NZ,CopyFailed
    JR Z,AtEnd
    WriteByte:
    LD B,1
    CALL UseDosStack
    CallDos Dos::WriteByte
    CALL LeaveDosStack
    LD HL,[CopyLength]
    INC HL
    LD [CopyLength],HL
    JR C,NextByte                       ; carry = set, unless the write failed
    JP CopyFailed
    AtEnd:
    LD B,0                              ; file 0
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,[CopyTargetDrive]
    CALL UseDosStack
    CallDos Dos::FlushDrive
    CALL LeaveDosStack

    ; The header, as for `SAVE ... CODE` with the address 0.
    LD B,1
    CALL UseDosStack
    CallDos Dos::GetHeader
    CALL LeaveDosStack
    JP NC,CopyFailed
    LD A,TapeType::BYTES
    LD [IX+DosHeader::TYPE],A
    LD HL,[CopyLength]
    LD [IX+DosHeader::LENGTH],L
    LD [IX+DosHeader::LENGTH+1],H
    XOR A
    LD [IX+DosHeader::START],A
    LD [IX+DosHeader::START+1],A
    LD B,1
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    JP NC,CopyFailed
    CALL UseBasicStack
    RET
.endproc

;; The type of the new name.
HeaderFileType:
    .byte ".HED", DOS_NAME_END

;; Closes COPY's files, takes the new one off the disk, and the temporary one, and makes +3DOS's error.
;; In: A = the error; the editor's stack is in use
.proc CopyFailed
    PUSH AF
    LD B,3
    NextFile:
    PUSH BC
    DEC B                               ; the file's number
    PUSH BC
    CALL UseDosStack
    CallDos Dos::CloseFile
    CALL LeaveDosStack
    POP BC
    JR C,Closed
    CALL UseDosStack
    CallDos Dos::AbandonFile
    CALL LeaveDosStack
    Closed:
    POP BC
    DJNZ NextFile
    LD A,Control::ENTER
    RST $10
    LD A,[CopyTargetMade]
    OR A
    JR Z,TargetGone
    LD HL,CopyTarget
    CALL UseDosStack
    CallDos Dos::DeleteFiles
    CALL LeaveDosStack
    TargetGone:
    LD HL,TemporaryName
    CALL UseDosStack
    CallDos Dos::DeleteFiles
    CALL LeaveDosStack
    POP AF
    CALL UseBasicStack
    CALL RaiseDiskError
    .byte DiskError::FROM_DOS
.endproc

;; Prints a name or a text, up to a 0 or <DOS_NAME_END>.
;; In: HL = the text
;; Out: HL = the byte after it
.proc PrintName
    LD A,[HL]
    INC HL
    OR A
    RET Z
    CP DOS_NAME_END
    RET Z
    AND $7F
    RST $10
    JR PrintName
.endproc

;; Waits for a key. Nothing comes here.
;; Out: A = the key's character
.proc WaitForCopyKey
    LD HL,Flags
    RES NEW_KEY,[HL]
    TestKey:
    BIT NEW_KEY,[HL]
    JR Z,TestKey
    RES NEW_KEY,[HL]
    LD A,[LastKey]
    RET
.endproc

;; The name for <TemporaryName>.
TemporaryFileName:
    .byte "M:VAXNSUZ.$$$", DOS_NAME_END

;; What COPY shows for one file.
OneFileText:
    .byte Control::ENTER
    .byte "  1 file copied.",Control::ENTER
    .byte Control::ENTER
    .byte 0

;; What it shows for more, after how many.
FilesText:
    .byte " files copied.",Control::ENTER
    .byte Control::ENTER
    .byte 0
