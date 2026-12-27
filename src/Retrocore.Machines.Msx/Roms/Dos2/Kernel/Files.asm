; retrocore: style=strict

;; Open files: the functions that take a file handle, and the tables of handles that each process has.
;;
;; A handle is a number from 0 to 62. The process's table has the address of the <OpenFile> for each, or 0. Handles that
;; were made by <DuplicateHandle>, or that a child process got, share an <OpenFile>, which counts them in the byte
;; before it.

;; Writes a character to a file handle.
;; In: B = the handle, A = the character
;; Out: A = 0 or the error
.proc WriteHandleByte
    EX AF,AF'
    CALL GetHandle
    RET NC
    RET Z
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR Z,ToFile
    LD L,[IX+FileInfo::VOLUME+2]        ; write is the second jump of a driver
    LD H,[IX+FileInfo::VOLUME+3]
    INC HL
    INC HL
    INC HL
    EX AF,AF'
    CallDevice:
    JP [HL]
    ToFile:
    EX AF,AF'
    LD DE,HandleByte
    LD [DE],A
    LD BC,1
    LD A,$FF
    CALL WriteFile
    RET
.endproc

;; Reads a character from a file handle.
;; In: B = the handle
;; Out: B = the character, A = 0 or the error
.proc ReadHandleByte
    CALL GetHandle
    RET NC
    RET Z
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR Z,FromFile
    RES DEVICE_END_BIT,[IX+FileInfo::DEVICE_FLAGS]
    LD L,[IX+FileInfo::VOLUME+2]
    LD H,[IX+FileInfo::VOLUME+3]
    PUSH BC
    CALL WriteHandleByte::CallDevice
    POP DE
    CP DOSERR_EOL
    JR Z,Good
    BIT DEVICE_ASCII_BIT,E              ; was the character asked for as text?
    RET NZ
    CP DOSERR_EOF
    RET NZ
    Good:
    XOR A
    RET
    FromFile:
    PUSH BC
    LD DE,HandleByte
    LD BC,1
    LD A,$FF
    CALL ReadFile
    LD HL,HandleByte
    LD B,[HL]
    POP DE
    OR A
    RET NZ                              ; an error, such as the file's end
    OR E                                ; as binary, control Z has no meaning
    RET Z
    LD A,B
    CP 'Z' - $40
    LD A,DOSERR_EOF
    RET Z
    XOR A
    RET
.endproc

;; Makes a file and opens it. Function <DOS_CREATE>.
;; In: DE = the address of the path, A = the mode, B = the attributes, with <CREATE_NEW_BIT> if it must not exist yet
;; Out: A = 0 or the error, B = the handle, $FF for a directory
.proc CreateFile
    EX AF,AF'
    BIT VOLUME_BIT,B
    LD A,DOSERR_IATTR
    RET NZ
    CALL FindOrMakeFile
    RET NZ
    LD B,$FF
    BIT DIRECTORY_BIT,A
    JR NZ,OpenPath::Good
    JR OpenPath::Open
.endproc

;; Opens a file. Function <DOS_OPEN>.
;; In: DE = the address of the path or of a <FileInfo>, A = the mode
;; Out: A = 0 or the error, B = the handle
.proc OpenPath
    EX AF,AF'
    CALL FindTheFile
    RET NZ
    BIT DIRECTORY_BIT,A
    LD A,DOSERR_DIRX
    RET NZ
    Open:
    PUSH HL
    CALL FindFreeHandle
    JR NZ,Finish
    PUSH HL
    CALL NewOpenFile
    JR NZ,Failed
    EX DE,HL
    EX [SP],HL
    LD [HL],E                           ; put the file into the table
    INC HL
    LD [HL],D
    PUSH BC
    PUSH DE
    EX [SP],IX
    POP HL
    LD BC,OpenFile::UNIT
    LDIR
    POP BC
    POP DE
    LD [IX+FileInfo::SEARCH],ATTRIBUTE_SYSTEM | ATTRIBUTE_HIDDEN
    XOR A
    LD [IX+OpenFile::POSITION],A
    LD [IX+OpenFile::POSITION+1],A
    LD [IX+OpenFile::POSITION+2],A
    LD [IX+OpenFile::POSITION+3],A
    POP HL
    EX AF,AF'
    CALL SetOpenFile
    CALL SetRedirection
    Good:
    XOR A
    RET
    Failed:
    POP HL
    Finish:
    POP HL
    RET
.endproc

;; Closes a file handle. Function <DOS_CLOSE>.
;; In: B = the handle
;; Out: A = 0 or the error
.proc CloseHandle
    CALL GetHandle
    RET NC
    RET Z
    CALL DropHandle
    CALL SetRedirection
    JR EnsureHandle::Ensure
.endproc

;; Writes what is still in memory of a file to the disk. Function <DOS_ENSURE>.
;; In: B = the handle
;; Out: A = 0 or the error
.proc EnsureHandle
    CALL GetHandle
    RET NC
    RET Z
    Ensure:
    CALL UpdateIfChanged
    LD A,[IX+FileInfo::DRIVE]
    CALL FlushDriveNumber
    XOR A
    RET
.endproc

;; Makes another handle for an open file. Function <DOS_DUP>.
;; In: B = the handle
;; Out: A = 0 or the error, B = the new handle
.proc DuplicateHandle
    CALL GetHandle
    RET NC
    RET Z
    CALL FindFreeHandle
    RET NZ
    CALL AddReference
    RET NZ
    LD [HL],E
    INC HL
    LD [HL],D
    CALL SetRedirection
    XOR A
    RET
.endproc

;; Reads from a file handle. Function <DOS_READ>.
;; In: B = the handle, DE = the address for the bytes, HL = the number of bytes
;; Out: A = 0 or the error, HL = the number of bytes read
.proc ReadHandle
    PUSH DE
    PUSH HL
    CALL GetHandle
    POP BC
    POP DE
    RET NC
    RET Z
    XOR A
    CALL ReadFile
    PUSH BC
    POP HL
    RET
.endproc

;; Writes to a file handle. Function <DOS_WRITE>.
;; In: B = the handle, DE = the address of the bytes, HL = the number of bytes
;; Out: A = 0 or the error, HL = the number of bytes written
.proc WriteHandle
    PUSH DE
    PUSH HL
    CALL GetHandle
    POP BC
    POP DE
    RET NC
    RET Z
    XOR A
    CALL WriteFile
    PUSH BC
    POP HL
    RET
.endproc

;; Changes the place in a file. Function <DOS_SEEK>.
;; In: B = the handle, A = 0 to count from the start, 1 from the place now, 2 from the end, DE = the high half of the
;;   distance, HL = its low half
;; Out: A = 0 or the error, DE = the high half of the new place, HL = its low half
.proc SeekHandle
    EX AF,AF'
    PUSH DE
    PUSH HL
    CALL GetHandle
    POP DE
    POP HL
    RET NC
    RET Z
    EX AF,AF'
    PUSH HL
    LD HL,0
    LD BC,0
    OR A
    JR Z,Add
    LD L,[IX+OpenFile::POSITION]
    LD H,[IX+OpenFile::POSITION+1]
    LD C,[IX+OpenFile::POSITION+2]
    LD B,[IX+OpenFile::POSITION+3]
    DEC A
    JR Z,Add
    LD L,[IX+FileInfo::SIZE]
    LD H,[IX+FileInfo::SIZE+1]
    LD C,[IX+FileInfo::SIZE+2]
    LD B,[IX+FileInfo::SIZE+3]
    Add:
    ADD HL,DE
    EX [SP],HL
    POP DE
    ADC HL,BC
    EX DE,HL
    LD [IX+OpenFile::POSITION],L
    LD [IX+OpenFile::POSITION+1],H
    LD [IX+OpenFile::POSITION+2],E
    LD [IX+OpenFile::POSITION+3],D
    XOR A
    RET
.endproc

;; Tells about a handle, or sets how a device handles text. Function <DOS_IOCTL>.
;; In: B = the handle, A = 0 for its flags, 1 to set them to DE, 2 to ask whether reading is possible, 3 for writing, 4
;; for the size of the screen
;; Out: A = 0 or the error, DE = the answer
.proc ControlHandle
    EX AF,AF'
    PUSH DE
    CALL GetHandle
    POP DE
    RET NC
    RET Z
    EX AF,AF'
    LD L,[IX+FileInfo::VOLUME+2]
    LD H,[IX+FileInfo::VOLUME+3]
    OR A
    JR Z,GetFlags
    DEC A
    JR Z,SetFlags
    DEC A
    JR Z,ReadReady
    DEC A
    JR Z,WriteReady
    DEC A
    JR Z,ScreenSize
    BadFunction:
    LD A,DOSERR_ISBFN
    RET
    SetFlags:
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR Z,BadFunction
    LD A,[IX+FileInfo::DEVICE_FLAGS]
    XOR E
    AND ~DEVICE_ASCII & $FF             ; only this one can be changed
    XOR E
    RES DEVICE_END_BIT,A
    LD [IX+FileInfo::DEVICE_FLAGS],A
    GetFlags:
    LD E,[IX+FileInfo::DEVICE_FLAGS]
    XOR A
    LD D,A
    BIT DEVICE_BIT,E
    RET NZ
    FileFlags:
    LD E,[IX+FileInfo::DRIVE]
    DEC E                               ; a file has the drive's number from 0
    LD B,4                              ; from the highest byte: is the place in the file before its end?
    Compare:
    LD A,[IX+OpenFile::POSITION+3]
    CP [IX+FileInfo::SIZE+3]
    JR C,Finish
    JR NZ,AtEnd
    DEC IX
    DJNZ Compare
    AtEnd:
    SET DEVICE_END_BIT,E
    Finish:
    XOR A
    LD D,A
    RET
    ReadReady:
    BIT NO_READING_BIT,[IX+OpenFile::MODE]
    JR NZ,Ready
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,AskDevice
    CALL FileFlags
    BIT DEVICE_END_BIT,E
    JR NZ,Ready
    LD E,0
    RET
    WriteReady:
    BIT NO_WRITING_BIT,[IX+OpenFile::MODE]
    JR NZ,Ready
    INC HL
    INC HL
    INC HL
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,AskDevice
    Ready:
    LD E,$FF
    RET
    AskDevice:
    LD BC,6                             ; the third jump of a driver tells about reading, the fourth about writing
    ADD HL,BC
    LD C,[IX+FileInfo::DEVICE_FLAGS]
    JP [HL]
    ScreenSize:
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,DeviceSize
    XOR A
    LD E,A
    LD D,A
    RET
    DeviceSize:
    LD BC,12                            ; the fifth jump of a driver
    ADD HL,BC
    JP [HL]
.endproc

;; Deletes a file or an empty directory. Function <DOS_DELETE>.
;; In: DE = the address of the path or of a <FileInfo>
;; Out: A = 0 or the error
.proc DeleteFile
    CALL FindTheFile
    RET NZ
    LD A,$FF
    CALL DeleteEntry
    RET
.endproc

;; Closes a file handle and deletes the file. Function <DOS_HDELETE>.
;; In: B = the handle
;; Out: A = 0 or the error
.proc DeleteHandle
    CALL GetHandle
    RET NC
    RET Z
    CALL DropHandle
    CALL SetRedirection
    CALL UpdateEntry
    SET FILE_DELETED_BIT,[IX+OpenFile::MODE]
    OR A
    RET NZ
    CALL ReadEntry
    LD A,$FF
    CALL DeleteEntry
    RET
.endproc

;; Gives a file another name. Function <DOS_RENAME>.
;; In: DE = the address of the path or of a <FileInfo>, HL = the address of the new name
;; Out: A = 0 or the error
.proc RenameFile
    PUSH HL
    CALL FindTheFile
    POP BC
    RET NZ
    CALL RenameEntry
    RET
.endproc

;; Gives an open file another name. Function <DOS_HRENAME>.
;; In: B = the handle, HL = the address of the new name
;; Out: A = 0 or the error
.proc RenameHandle
    PUSH HL
    CALL GetHandle
    POP BC
    RET NC
    RET Z
    PUSH BC
    CALL UpdateEntry
    POP BC
    OR A
    RET NZ
    CALL ReadEntry
    CALL RenameEntry
    OR A
    RET NZ
    CALL EntryToOpenFile
    XOR A
    RET
.endproc

;; Moves a file to another directory. Function <DOS_MOVE>.
;; In: DE = the address of the path or of a <FileInfo>, HL = the address of the directory's path
;; Out: A = 0 or the error
.proc MoveFile
    PUSH HL
    CALL FindTheFile
    POP BC
    RET NZ
    CALL MoveEntry
    RET
.endproc

;; Moves an open file to another directory. Function <DOS_HMOVE>.
;; In: B = the handle, HL = the address of the directory's path
;; Out: A = 0 or the error
.proc MoveHandle
    PUSH HL
    CALL GetHandle
    POP BC
    RET NC
    RET Z
    PUSH BC
    CALL UpdateEntry
    POP BC
    OR A
    RET NZ
    CALL ReadEntry
    CALL MoveEntry
    OR A
    RET NZ
    CALL EntryToOpenFile
    XOR A
    RET
.endproc

;; Gives or sets a file's attributes. Function <DOS_ATTR>.
;; In: DE = the address of the path or of a <FileInfo>, A = 0 to get them or 1 to set them, L = the attributes
;; Out: A = 0 or the error, L = the attributes
.proc ControlAttributes
    EX AF,AF'
    PUSH HL
    CALL FindTheFile
    POP BC
    RET NZ
    EX AF,AF'
    OR A
    CALL NZ,SetAttributes
    OR A
    RET NZ
    CALL ReadEntry
    LD HL,DirectoryEntry::ATTRIBUTES
    ADD HL,DE
    LD L,[HL]
    XOR A
    RET
.endproc

;; Gives or sets an open file's attributes. Function <DOS_HATTR>.
;; In: B = the handle, A = 0 to get them or 1 to set them, L = the attributes
;; Out: A = 0 or the error, L = the attributes, but nothing after setting a device's, which does nothing
.proc ControlHandleAttributes
    EX AF,AF'
    LD C,L
    CALL GetHandle
    RET NC
    RET Z
    EX AF,AF'
    OR A
    JR Z,Get
    PUSH BC
    CALL UpdateEntry
    POP BC
    OR A
    RET NZ
    CALL ReadEntry
    CALL SetAttributes
    RET NZ
    CALL EntryToOpenFile
    Get:
    LD L,[IX+FileInfo::ATTRIBUTES]
    XOR A
    RET
.endproc

;; Gives or sets a file's time and date. Function <DOS_FTIME>.
;; In: DE = the address of the path or of a <FileInfo>, A = 0 to get them or 1 to set them, IX = the time, HL = the date
;; Out: A = 0 or the error, DE = the time, HL = the date
.proc ControlTime
    EX AF,AF'
    PUSH IX
    PUSH HL
    CALL FindTheFile
    POP BC
    POP DE
    RET NZ
    EX AF,AF'
    OR A
    CALL NZ,SetEntryTimeTo
    OR A
    RET NZ
    CALL ReadEntry
    LD HL,DirectoryEntry::TIME
    ADD HL,DE
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    XOR A
    RET
.endproc

;; Gives or sets an open file's time and date. Function <DOS_HFTIME>.
;; In: B = the handle, A = 0 to get them or 1 to set them, IX = the time, HL = the date
;; Out: A = 0 or the error, DE = the time, HL = the date, but nothing after setting a device's, which does nothing
.proc ControlHandleTime
    EX AF,AF'
    PUSH IX
    PUSH HL
    CALL GetHandle
    POP BC
    POP DE
    RET NC
    RET Z
    EX AF,AF'
    OR A
    JR Z,Get
    PUSH BC
    PUSH DE
    CALL UpdateEntry
    POP DE
    POP BC
    OR A
    RET NZ
    CALL SetEntryTimeTo
    RET NZ
    CALL EntryToOpenFile
    Get:
    LD E,[IX+FileInfo::TIME]
    LD D,[IX+FileInfo::TIME+1]
    LD L,[IX+FileInfo::DATE]
    LD H,[IX+FileInfo::DATE+1]
    XOR A
    RET
.endproc

;; Tells whether a handle is for a file. Function <DOS_HTEST>.
;; In: B = the handle, DE = the address of the path or of a <FileInfo>
;; Out: A = 0 or the error, B = $FF if they are the same file, else 0
.proc TestHandle
    PUSH BC
    CALL FindTheFile
    POP BC
    RET NZ
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR NZ,NotSame
    PUSH HL
    CALL GetHandle
    POP HL
    RET NC
    RET Z
    LD B,$FF
    CALL IsEntryOfFile
    RET Z
    NotSame:
    XOR A
    LD B,A
    RET
.endproc

;; Starts a child process, which gets the handles that may be inherited. Function <DOS_FORK>.
;; Out: A = 0 or the error, B = the number of the process before
.proc ForkProcess
    LD HL,HANDLES + 1                   ; two bytes for each, and the link
    ADD HL,HL
    CALL TakeHeapMemory
    RET NZ
    LD DE,[HandleTables]
    LD [HandleTables],HL
    LD [HL],E
    INC HL
    LD [HL],D
    LD A,D
    OR E
    JR Z,Finish
    INC DE
    LD B,HANDLES
    Next:
    PUSH BC
    INC HL
    INC DE
    LD A,[DE]
    LD C,A
    INC DE
    LD A,[DE]
    LD B,A
    OR C
    JR Z,Skip
    PUSH BC
    POP IX
    BIT INHERITED_BIT,[IX+OpenFile::MODE]
    JR Z,Skip
    CALL AddReference
    JR NZ,Skip
    LD [HL],C
    INC HL
    LD [HL],B
    DEC HL
    Skip:
    INC HL
    POP BC
    DJNZ Next
    Finish:
    LD A,[ProcessNumber]
    LD B,A
    INC A
    LD [ProcessNumber],A
    CALL SetRedirection
    XOR A
    RET
.endproc

;; Goes back to a process, and closes the handles of those that it started. Function <DOS_JOIN>.
;; In: B = the number of the process, 0 to start over with new handles
;; Out: A = 0 or the error
.proc JoinProcess
    LD A,B
    OR A
    JR Z,Known
    LD HL,ProcessNumber
    CP [HL]
    LD A,DOSERR_IPROC
    RET NC
    Known:
    CALL GiveSegments
    LD HL,[HandleTables]
    PUSH HL
    NextProcess:
    LD A,H
    OR L
    JR Z,TablesDone
    PUSH BC
    PUSH HL
    CALL GiveMemory
    LD B,$FF
    NextHandle:
    INC B
    CALL GetHandle
    JR NC,ProcessDone
    CALL NZ,DropReference
    JR NextHandle
    ProcessDone:
    POP HL
    POP BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX DE,HL
    LD [HandleTables],HL
    LD A,[ProcessNumber]
    DEC A
    LD [ProcessNumber],A

    ; Go on to the process with the number B. For 0 all go.
    INC B
    DEC B
    JR Z,NextProcess
    CP B
    JR NZ,NextProcess
    XOR A
    LD [DE],A                           ; the loop below still reads the tables, though their memory was given back
    DEC DE
    LD [DE],A
    TablesDone:
    LD A,B
    LD [ProcessNumber],A

    ; Bring the entries of the files that the ended processes had up to date.
    NextTable:
    POP HL
    LD A,H
    OR L
    JR Z,FilesDone
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    LD B,HANDLES
    NextFile:
    INC HL
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH DE
    POP IX
    LD A,D
    OR E
    PUSH HL
    PUSH BC
    CALL NZ,UpdateIfChanged
    POP BC
    POP HL
    DJNZ NextFile
    JR NextTable
    FilesDone:
    LD A,$FF
    CALL FlushDrive
    LD A,[ProcessNumber]
    OR A
    JR NZ,Finish
    CALL ForkProcess
    CALL OpenStandardHandles
    CALL ResetConsole
    Finish:
    CALL SetRedirection
    CALL EmptyConsoleLine
    XOR A
    RET
.endproc

;; Sets <Redirection>: whether the handles 0 and 1 are for anything but the console.
;; Keeps: BC, DE, HL, IX
.proc SetRedirection
    PUSH BC
    PUSH DE
    PUSH HL
    PUSH IX
    LD C,0
    LD B,0
    CALL GetHandle
    JR NC,Output
    JR Z,Output
    LD A,[IX+FileInfo::DEVICE_FLAGS]
    AND IS_DEVICE | DEVICE_CONSOLE_IN
    CP IS_DEVICE | DEVICE_CONSOLE_IN
    JR Z,Output
    SET 0,C
    Output:
    LD B,1
    CALL GetHandle
    JR NC,Set
    JR Z,Set
    LD A,[IX+FileInfo::DEVICE_FLAGS]
    AND IS_DEVICE | DEVICE_CONSOLE_OUT
    CP IS_DEVICE | DEVICE_CONSOLE_OUT
    JR Z,Set
    SET 1,C
    Set:
    LD A,C
    LD [Redirection],A
    POP IX
    POP HL
    POP DE
    POP BC
    RET
.endproc

;; Finds a handle that isn't in use.
;; Out: A = 0 with zero = set or <DOSERR_NHAND>, B = the handle, HL = the address of its place in the table
;; Keeps: DE, IX
.proc FindFreeHandle
    PUSH DE
    PUSH IX
    LD B,$FF
    Next:
    INC B
    CALL GetHandle
    LD A,DOSERR_NHAND
    JR NC,Finish
    JR NZ,Next
    XOR A
    Finish:
    POP IX
    POP DE
    OR A
    RET
.endproc

;; Finds the open file of a handle.
;; In: B = the handle
;; Out: carry = clear with A = <DOSERR_IHAND> if there is no such handle, zero = set with A = <DOSERR_NOPEN> if it isn't
;; open, IX = the address of the <OpenFile>, HL = the address of the handle's place in the table
;; Keeps: BC
.proc GetHandle
    LD A,B
    CP HANDLES
    JR NC,NoHandle
    LD HL,[HandleTables]
    LD A,H
    OR L
    JR Z,NoHandle
    PUSH BC
    INC HL
    INC HL
    LD C,B
    LD B,0
    ADD HL,BC
    ADD HL,BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    DEC HL
    POP BC
    PUSH DE
    POP IX
    LD A,D
    OR E
    SCF
    LD A,DOSERR_NOPEN
    RET
    NoHandle:
    LD A,DOSERR_IHAND
    OR A
    RET
.endproc

;; Counts another handle for an open file.
;; In: IX = the address of the <OpenFile>
;; Out: A = 0 with zero = set or <DOSERR_NHAND>
.proc AddReference
    LD A,[IX-1]
    INC A
    JR Z,TooMany
    LD [IX-1],A
    XOR A
    RET
    TooMany:
    LD A,DOSERR_NHAND
    OR A
    RET
.endproc

;; Counts a handle less for an open file, and gives its memory back after the last one.
;; In: IX = the address of the <OpenFile>
;; Keeps: BC, DE, HL
.proc DropReference
    LD A,[IX-1]
    DEC A
    LD [IX-1],A
    RET NZ
    PUSH DE
    PUSH BC
    PUSH IX
    EX [SP],HL
    LD BC,-OPEN_FILE_LINK & $FFFF
    ADD HL,BC
    EX DE,HL
    LD HL,OpenFiles
    CALL DropFromList
    POP HL
    POP BC
    POP DE
    XOR A
    RET
.endproc

;; Gives the memory of an item of a list back, and takes it out of the list.
;; In: DE = the address of the item, HL = the address of the list's first link
;; Out: A = 0 if it isn't in the list
.proc DropFromList
    EX DE,HL
    LD B,H
    LD C,L
    CALL GiveMemory
    EX DE,HL
    Next:
    LD E,[HL]
    INC HL
    LD D,[HL]
    LD A,D
    OR E
    RET Z
    EX DE,HL
    SBC HL,BC
    ADD HL,BC
    JR NZ,Next
    DEC DE
    LD A,[HL]
    LD [DE],A
    INC HL
    INC DE
    LD A,[HL]
    LD [DE],A
    RET
.endproc

;; Gets memory for an <OpenFile>, for one handle.
;; Out: A = 0 with zero = set or the error, HL = the address of the <OpenFile>
;; Keeps: DE
.proc NewOpenFile
    LD HL,OPEN_FILE_LINK + .sizeof(OpenFile)
    CALL TakeHeapMemory
    RET NZ
    PUSH DE
    LD DE,[OpenFiles]
    LD [OpenFiles],HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],1
    INC HL
    POP DE
    RET
.endproc

;; Opens the handles 0 to 4 for the console, the auxiliary device and the printer.
.proc OpenStandardHandles
    LD B,5
    LD HL,StandardHandles
    Next:
    PUSH BC
    LD E,[HL]
    INC HL
    LD D,[HL]
    INC HL
    LD B,[HL]
    INC HL
    PUSH HL
    PUSH BC
    LD A,B
    CALL OpenPath
    POP BC
    OR A
    LD DE,NullName
    LD A,B
    CALL NZ,OpenPath                    ; the device isn't there
    POP HL
    POP BC
    DJNZ Next
    RET
.endproc

;; For each standard handle the address of the device's name, a word, and its mode, a byte.
StandardHandles:
    .word ConsoleName
    .byte 1 << INHERITED_BIT | 1 << NO_WRITING_BIT
    .word ConsoleName
    .byte 1 << INHERITED_BIT | 1 << NO_READING_BIT
    .word ConsoleName
    .byte 1 << INHERITED_BIT
    .word AuxiliaryName
    .byte 1 << INHERITED_BIT
    .word PrinterName
    .byte 1 << INHERITED_BIT | 1 << NO_READING_BIT

;; The console.
ConsoleName:
    .byte "CON", 0

;; The auxiliary device.
AuxiliaryName:
    .byte "AUX", 0

;; The printer.
PrinterName:
    .byte "PRN", 0

;; The device that takes everything and gives nothing.
NullName:
    .byte "NUL", 0

;; Goes to the directory's entry of an open file, by its name.
;; In: IX = the address of the <OpenFile>
;; Out: A = 0 with zero = set or the error, HL = the address of the <DriveUnit> or of a device's <DeviceBlock::DRIVER>,
;;   DE = the address of the entry
;; Keeps: IX
.proc FindOpenFile
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    JR Z,OnDisk
    CALL GetDeviceEntry
    XOR A
    RET
    OnDisk:
    LD C,[IX+FileInfo::DRIVE]
    LD B,CHECK_SAME_DISK
    CALL CheckDisk
    OR A
    RET NZ
    LD E,[IX+OpenFile::DIRECTORY]
    LD D,[IX+OpenFile::DIRECTORY+1]
    LD [EntryPlace+DirectoryPlace::DIRECTORY],DE
    PUSH IX
    EX [SP],HL
    LD BC,FileInfo::NAME
    ADD HL,BC
    LD [PathText],HL
    POP HL
    LD DE,PathName
    CALL ParseItem
    OR A
    LD A,DOSERR_IFNM
    RET NZ
    LD DE,PathName
    LD [IY+SearchFlags-KernelState],1 << SEARCH_ONLY_BIT
    CALL SearchDirectory
    OR A
    RET
.endproc

;; Brings a file's entry up to date, if the file was written to.
;; In: IX = the address of the <OpenFile>
;; Out: A = 0 or the error, zero = set for 0
.proc UpdateIfChanged
    XOR A
    BIT FILE_CHANGED_BIT,[IX+OpenFile::MODE]
    RET Z
.endproc

;; Finds an open file's entry, and brings it up to date if the file was written to.
;; In: IX = the address of the <OpenFile>
;; Out: A = 0 or the error, HL = the address of the <DriveUnit> or of a device's <DeviceBlock::DRIVER>, DE = the address
;;   of the entry, but not if the file was written to
.proc UpdateEntry
    BIT FILE_DELETED_BIT,[IX+OpenFile::MODE]
    LD A,DOSERR_HDEAD
    RET NZ
    CALL FindOpenFile
    RET NZ
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET NZ
    BIT FILE_CHANGED_BIT,[IX+OpenFile::MODE]
    RET Z
    CALL SetEntryTime
    PUSH IX
    EX [SP],HL
    LD BC,FileInfo::SIZE
    ADD HL,BC
    EX DE,HL
    LD BC,DirectoryEntry::ATTRIBUTES
    ADD HL,BC
    SET ARCHIVE_BIT,[HL]
    LD BC,DirectoryEntry::FIRST_CLUSTER - DirectoryEntry::ATTRIBUTES
    ADD HL,BC
    LD C,[IX+OpenFile::FIRST]
    LD B,[IX+OpenFile::FIRST+1]
    LD [HL],C
    INC HL
    LD [HL],B
    INC HL
    EX DE,HL
    LD BC,4                             ; the size
    LDIR
    CALL MarkChanged
    POP HL
.endproc

;; Takes an open file's particulars from its entry again.
;; In: IX = the address of the <OpenFile>, HL = the address of the <DriveUnit>
.proc EntryToOpenFile
    CALL ReadEntry
    LD A,[IX+OpenFile::MODE]
.endproc

;; Takes an open file's particulars from the entry at hand.
;; In: IX = the address of the <OpenFile>, HL = the address of the <DriveUnit>, DE = the address of the entry, A = the
;;   mode
;; Out: A = 0
;; Keeps: BC, HL
.proc SetOpenFile
    PUSH BC
    EX AF,AF'
    CALL EntryToInfo
    EX AF,AF'
    AND 1 << NO_WRITING_BIT | 1 << NO_READING_BIT | 1 << INHERITED_BIT
    LD [IX+OpenFile::MODE],A
    LD [IX+OpenFile::UNIT],L
    LD [IX+OpenFile::UNIT+1],H
    LD BC,[EntryPlace+DirectoryPlace::SECTOR]
    LD [IX+OpenFile::SECTOR],C
    LD [IX+OpenFile::SECTOR+1],B
    LD A,[EntryPlace+DirectoryPlace::ENTRIES]
    SUB [IY+EntryPlace+DirectoryPlace::LEFT-KernelState]
    LD [IX+OpenFile::ENTRY],A
    LD BC,[EntryPlace+DirectoryPlace::DIRECTORY]
    LD [IX+OpenFile::DIRECTORY],C
    LD [IX+OpenFile::DIRECTORY+1],B
    LD C,[IX+FileInfo::CLUSTER]
    LD B,[IX+FileInfo::CLUSTER+1]
    LD [IX+OpenFile::FIRST],C
    LD [IX+OpenFile::FIRST+1],B
    LD [IX+OpenFile::CLUSTER],C
    LD [IX+OpenFile::CLUSTER+1],B
    XOR A
    LD [IX+OpenFile::INDEX],A
    LD [IX+OpenFile::INDEX+1],A
    POP BC
    RET
.endproc

;; Frees a handle.
;; In: HL = the address of its place in the table, IX = the address of the <OpenFile>
.proc DropHandle
    CALL DropReference
    XOR A
    LD [HL],A
    INC HL
    LD [HL],A
    RET
.endproc

;; Checks that no handle has the file at hand open, but the one that is asked for. DE and HL stay the same.
;; In: HL = the address of the <DriveUnit>, IX = the address of the <FileInfo> or <OpenFile> that doesn't count
;; Out: A = 0 or <DOSERR_FOPEN>, zero = set for 0
;; Keeps: BC, IX
.proc CheckOtherHandles
    PUSH DE
    PUSH BC
    EX DE,HL
    PUSH IX
    POP BC
    LD IX,OpenFiles + OPEN_FILE_LINK
    Next:
    LD L,[IX-OPEN_FILE_LINK]
    LD H,[IX+1-OPEN_FILE_LINK]
    LD A,H
    OR L
    JR Z,Finish
    PUSH DE
    LD DE,OPEN_FILE_LINK
    ADD HL,DE
    POP DE
    PUSH HL
    POP IX
    OR A
    SBC HL,BC
    JR Z,Next
    EX DE,HL
    CALL IsEntryOfFile
    EX DE,HL
    JR NZ,Next
    LD A,DOSERR_FOPEN
    Finish:
    PUSH BC
    POP IX
    EX DE,HL
    POP BC
    POP DE
    OR A
    RET
.endproc

;; Tells whether the entry at hand is an open file's. HL stays the same.
;; In: IX = the address of the <OpenFile>, HL = the address of the <DriveUnit>
;; Out: zero = set if it is
;; Keeps: BC
.proc IsEntryOfFile
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET NZ
    LD A,[EntryPlace+DirectoryPlace::ENTRIES]
    SUB [IY+EntryPlace+DirectoryPlace::LEFT-KernelState]
    CP [IX+OpenFile::ENTRY]
    RET NZ
    PUSH HL
    LD DE,[EntryPlace+DirectoryPlace::SECTOR]
    LD L,[IX+OpenFile::SECTOR]
    LD H,[IX+OpenFile::SECTOR+1]
    OR A
    SBC HL,DE
    POP HL
    RET NZ
    LD E,[IX+OpenFile::UNIT]
    LD D,[IX+OpenFile::UNIT+1]
    XOR A
    SBC HL,DE
    ADD HL,DE
    RET
.endproc

;; Deletes the file or directory at hand.
;; In: DE = the address of the entry, HL = the address of the <DriveUnit>, IX = the address of the <FileInfo>, A = 0 so
;; that the file can't be undeleted, else any other value
;; Out: A = 0 or the error
.proc DeleteEntry
    LD C,A
    XOR A
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET NZ
    CALL CheckOtherHandles
    RET NZ
    PUSH HL
    LD HL,DirectoryEntry::ATTRIBUTES
    ADD HL,DE
    LD B,[HL]
    POP HL
    BIT READ_ONLY_BIT,B
    LD A,DOSERR_FILRO
    RET NZ
    BIT DIRECTORY_BIT,B
    JR Z,Delete
    CALL IsDotEntry
    RET C
    CALL KeepFreePlace
    CALL SetDirectoryFromEntry
    CALL FirstEntry
    NextInDirectory:
    JR Z,Empty
    CALL IsDotEntry                     ; . and .. don't count
    LD A,DOSERR_DIRNE
    RET NZ
    CALL NextEntry
    JR NC,NextInDirectory
    Empty:
    CALL GoToFreePlace                  ; back to the directory's own entry
    Delete:
    CALL ReadEntry
    LD A,C
    PUSH HL
    LD HL,DirectoryEntry::FIRST_CLUSTER
    ADD HL,DE
    LD C,[HL]
    INC HL
    LD B,[HL]
    POP HL
    OR A
    CALL NZ,BeginUndelete               ; the last FAT keeps the chain, so that the file can be brought back
    LD D,B
    LD E,C
    LD A,D
    OR E
    CALL NZ,FreeClusters
    CALL ReadEntry
    PUSH HL
    LD HL,ENTRY_FIRST_LETTER
    ADD HL,DE
    LD A,[DE]
    LD [HL],A
    LD A,ENTRY_DELETED
    LD [DE],A
    POP HL
.endproc

;; Marks a changed entry's file for the archive. For a directory, the drive's current directory must
;; be looked for again.
;; In: DE = the address of the entry, HL = the address of the <DriveUnit>
;; Out: A = 0, zero = set
.proc FinishEntry
    CALL MarkForArchive
    CALL NZ,ForgetDirectory
    XOR A
    RET
.endproc

;; Gives the file at hand another name.
;; In: DE = the address of the entry, HL = the address of the <DriveUnit>, BC = the address of the new name, IX = the
;; address of the <FileInfo>
;; Out: A = 0 or the error
.proc RenameEntry
    XOR A
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET NZ
    CALL CheckOtherHandles
    RET NZ
    CALL IsDotEntry
    RET C
    LD [PathText],BC
    PUSH DE
    LD DE,PatternName
    CALL ParseItem
    POP DE
    OR A
    LD A,DOSERR_IFNM
    RET NZ
    PUSH HL
    LD HL,PatternName
    LD BC,PatternName                   ; its wildcards come from the old name
    CALL FillPattern
    POP HL
    LD DE,PatternName
    LD [WantedName],DE
    LD A,$FF
    CALL CheckNewName
    RET NZ
    CALL IsDotEntry
    RET C
    CALL KeepFreePlace
    CALL FirstEntry
    CALL FindName
    LD A,DOSERR_DUPF
    RET C
    CALL GoToFreePlace
    CALL ReadEntry
    PUSH HL
    PUSH DE
    LD HL,PatternName
    LD B,11
    LD A,[HL]
    CP ENTRY_DELETED
    JR NZ,Store
    LD A,ENTRY_STARTS_E5
    Store:
    LD [DE],A
    INC HL
    INC DE
    LD A,[HL]
    DJNZ Store
    POP DE
    POP HL
    JP FinishEntry
.endproc

;; Moves the file at hand to another directory.
;; In: DE = the address of the entry, HL = the address of the <DriveUnit>, BC = the address of the directory's path, IX
;; = the address of the <FileInfo>
;; Out: A = 0 or the error
.proc MoveEntry
    XOR A
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET NZ
    CALL CheckOtherHandles
    RET NZ
    CALL IsDotEntry
    RET C
    PUSH HL
    LD HL,DirectoryEntry::FIRST_CLUSTER
    ADD HL,DE
    LD A,[HL]
    INC HL
    LD H,[HL]
    LD L,A
    LD [MovedDirectory],HL
    LD HL,DirectoryEntry::ATTRIBUTES
    ADD HL,DE
    LD A,[HL]
    POP HL
    BIT DIRECTORY_BIT,A
    CALL NZ,ForgetDirectory
    PUSH BC
    PUSH HL
    LD HL,PatternName
    LD B,11
    LD A,[DE]
    CP ENTRY_STARTS_E5
    JR NZ,Store
    LD A,ENTRY_DELETED
    Store:
    LD [HL],A
    INC HL
    INC DE
    LD A,[DE]
    DJNZ Store
    LD HL,EntryPlace
    LD DE,MovedPlace
    LD BC,.sizeof(DirectoryPlace)
    LDIR
    POP HL
    POP DE
    LD C,1 << PATH_SAME_DRIVE_BIT | 1 << PATH_SEARCH_BIT | 1 << PATH_NO_DEVICES_BIT
    LD B,[IX+FileInfo::SEARCH]
    LD A,[IX+FileInfo::DRIVE]
    LD [IY+SearchFlags-KernelState],0
    CALL FindPath
    RET NZ
    OR C                                ; something follows the path
    LD A,DOSERR_IPATH
    RET NZ
    BIT SEARCH_LOOP_BIT,[IY+SearchFlags-KernelState] ; the directory can't go into itself
    LD A,DOSERR_DIRE
    RET NZ
    CALL FirstEntry
    LD BC,PatternName
    LD [WantedName],BC
    CALL FindName
    LD A,DOSERR_DUPF
    RET C
    CALL GoToFreePlace
    RET NZ
    CALL KeepFreePlace
    PUSH HL
    LD HL,MovedPlace
    LD DE,EntryPlace
    LD BC,.sizeof(DirectoryPlace)
    LDIR
    POP HL
    CALL ReadEntry
    PUSH HL
    LD HL,MovedEntry
    PUSH DE
    EX DE,HL
    LD BC,.sizeof(DirectoryEntry)
    LDIR
    POP HL
    LD [HL],ENTRY_DELETED
    CALL MarkChanged
    POP HL
    CALL GoToFreePlace
    CALL ReadEntry
    PUSH HL
    LD HL,MovedEntry
    LD BC,.sizeof(DirectoryEntry)
    PUSH DE
    LDIR
    POP DE
    POP HL
    CALL MarkForArchive
    RET Z

    ; The entry .. of a directory gets the cluster of the new one above.
    CALL ForgetDirectory
    LD BC,[EntryPlace+DirectoryPlace::DIRECTORY]
    PUSH BC
    CALL SetDirectoryFromEntry
    CALL FirstEntry
    LD BC,DotDotText
    LD [WantedName],BC
    CALL FindName
    POP BC
    RET NC
    AND ATTRIBUTE_DIRECTORY
    RET Z
    BIT 7,B                             ; the root's cluster, $FFFF, is 0 in an entry
    JR Z,SetCluster
    LD BC,0
    SetCluster:
    PUSH HL
    LD HL,DirectoryEntry::FIRST_CLUSTER
    ADD HL,DE
    LD [HL],C
    INC HL
    LD [HL],B
    CALL MarkChanged
    XOR A
    POP HL
    RET
.endproc

;; Sets the attributes of the file at hand. HL stays the same.
;; In: DE = the address of the entry, HL = the address of the <DriveUnit>, C = the attributes, IX = the address of the
;; <FileInfo>
;; Out: A = 0 or the error
.proc SetAttributes
    XOR A
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET NZ
    CALL CheckOtherHandles
    RET NZ
    PUSH HL
    LD HL,DirectoryEntry::ATTRIBUTES
    ADD HL,DE
    LD A,[HL]
    LD B,~(ATTRIBUTE_ARCHIVE | ATTRIBUTE_HIDDEN) & $FF
    BIT DIRECTORY_BIT,A
    JR NZ,Compare
    LD B,~(ATTRIBUTE_ARCHIVE | ATTRIBUTE_SYSTEM | ATTRIBUTE_HIDDEN | ATTRIBUTE_READ_ONLY) & $FF
    Compare:
    XOR C
    AND B                               ; only the others may be changed
    LD A,DOSERR_IATTR
    JR NZ,Finish
    LD [HL],C
    CALL MarkChanged
    XOR A
    Finish:
    POP HL
    RET
.endproc

;; Sets the time and date of the file at hand.
;; In: DE = the time, BC = the date, HL = the address of the <DriveUnit>, IX = the address of the <FileInfo>
;; Out: A = 0 or the error
.proc SetEntryTimeTo
    XOR A
    BIT DEVICE_BIT,[IX+FileInfo::DEVICE_FLAGS]
    RET NZ
    CALL CheckOtherHandles
    RET NZ
    PUSH HL
    PUSH DE
    CALL ReadEntry
    LD HL,DirectoryEntry::TIME
    ADD HL,DE
    EX DE,HL
    EX [SP],HL
    EX DE,HL
    LD [HL],E
    INC HL
    LD [HL],D
    INC HL
    LD [HL],C
    INC HL
    LD [HL],B
    POP DE
    POP HL
.endproc

;; Sets the archive attribute of the entry at hand, unless it is a directory's, and marks its sector as changed.
;; In: DE = the address of the entry, HL = the address of the <DriveUnit>
;; Out: A = 0, zero = clear for a directory
;; Keeps: BC, DE, HL
.proc MarkForArchive
    PUSH HL
    LD HL,DirectoryEntry::ATTRIBUTES
    ADD HL,DE
    BIT DIRECTORY_BIT,[HL]
    JR NZ,Changed
    SET ARCHIVE_BIT,[HL]
    Changed:
    CALL MarkChanged
    POP HL
    LD A,0
    RET
.endproc

;; Tells whether an entry is . or ..
;; In: DE = the address of the entry or of a name
;; Out: carry = set if it is, A = <DOSERR_DOT>
;; Keeps: BC, DE, HL
.proc IsDotEntry
    PUSH HL
    PUSH BC
    LD HL,DotText
    XOR A
    CALL CompareEntry
    JR Z,Finish
    LD HL,DotDotText
    XOR A
    CALL CompareEntry
    Finish:
    POP BC
    POP HL
    LD A,DOSERR_DOT
    RET
.endproc

;; The name of the directory above.
DotDotText:
    .byte "."

;; The name of the directory itself.
DotText:
    .byte ".          "
