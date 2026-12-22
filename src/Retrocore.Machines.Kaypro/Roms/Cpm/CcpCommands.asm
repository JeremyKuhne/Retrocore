; retrocore: style=strict
;; CP/M 2.2: the command processor's built-in commands, and loading a program
;;
;; Each command parses its own arguments from <NextWord> on, with the drive an argument names selected while the
;; command runs. One that finishes goes to <EndCommand>, which wants nothing left on the line.

;; Prints `READ ERROR`.
;; Also: readerr (DRICPM22)
.proc PrintReadError
    ld bc,Text
    jp PrintMessage

    ;; Also: rdmsg (DRICPM22)
    Text:
    .byte "READ ERROR", 0
.endproc

;; Prints `NO FILE`.
;; Also: nofile (DRICPM22)
.proc PrintNoFile
    ld bc,Text
    jp PrintMessage

    ;; Also: nofmsg (DRICPM22)
    Text:
    .byte "NO FILE", 0
.endproc

;; Takes the command's next word for a decimal number, 0 to 255. Anything else is a <CommandError>.
;; Out: A = the number, which is 0 for an empty word
;; Also: getnumber (DRICPM22)
.proc ParseNumber
    ; Take it as a file name, then turn the name's digits into a number, in B.
    call ParseName
    ld a,[NamedDrive]
    or a
    jp nz,CommandError
    ld hl,CommandFcb + FileControlBlock::NAME
    ld bc,FILE_NAME_SIZE            ; B = 0

    ;; Also: conv0 (DRICPM22)
    NextDigit:
    ld a,[hl]
    cp ' '
    jp z,CheckRest
    inc hl
    sub '0'
    cp 10
    jp nc,CommandError
    ld d,a

    ; Multiply the number by ten, eight times it and twice it more, and add the digit.
    ld a,b
    and $E0
    jp nz,CommandError
    ld a,b
    rlca
    rlca
    rlca
    add a,b
    jp c,CommandError
    add a,b
    jp c,CommandError
    add a,d
    jp c,CommandError
    ld b,a
    dec c
    jp nz,NextDigit
    ret

    ;; The rest of the name and type have to be spaces.
    ;; Also: conv1 (DRICPM22)
    CheckRest:
    ld a,[hl]
    cp ' '
    jp nz,CommandError
    inc hl
    dec c
    jp nz,CheckRest
    ld a,b
    ret
.endproc

;; Copies a file type, three bytes.
;; In: HL = the source, DE = the destination
;; Also: movename (DRICPM22)
.proc CopyType
    ld b,.sizeof(FileControlBlock::TYPE)
    ; Falls into CopyBytes.
.endproc

;; Copies bytes.
;; In: HL = the source, DE = the destination, B = how many
;; Out: HL = just past the source, DE = just past the destination, B = 0
;; Keeps: C
;; Also: move0 (DRICPM22)
.proc CopyBytes
    ld a,[hl]
    ld [de],a
    inc hl
    inc de
    dec b
    jp nz,CopyBytes
    ret
.endproc

;; Gets a byte of a directory entry from the record at <DefaultBuffer>.
;; In: C = the entry's offset in the record, A = the byte's in the entry
;; Out: A = the byte, HL = its address
;; Keeps: BC, DE
;; Also: addhcf (DRICPM22)
.proc GetEntryByte
    ld hl,DefaultBuffer
    add a,c
    call AddToHl
    ld a,[hl]
    ret
.endproc

;; Selects the drive the command's file name gave, if any, and clears the FCB's drive, so that it means the selected
;; one.
;; Also: setdisk (DRICPM22)
.proc SelectNamedDrive
    xor a
    ld [CommandFcb],a
    ld a,[NamedDrive]
    or a
    ret z
    dec a
    ld hl,LoggedDrive
    cp [hl]
    ret z
    jp SelectDrive
.endproc

;; Selects the CCP's drive again, if <SelectNamedDrive> changed it and <NamedDrive> still has that drive.
;; Also: resetdisk (DRICPM22)
.proc RestoreDrive
    ld a,[NamedDrive]
    or a
    ret z
    dec a
    ld hl,LoggedDrive
    cp [hl]
    ret z
    ld a,[LoggedDrive]
    jp SelectDrive
.endproc

;; DIR: lists the files that match a name, or all of them, four to a line. System files are left out. A key stops it.
;; Also: direct (DRICPM22)
.proc DirCommand
    ;; An entry's offset in its record, once its place, 0 to 3, is in the top bits: 32 times it.
    ENTRY_MASK = $60

    ;; How many files a line has, less one.
    LINE_MASK = 3

    ;; The file on a line that is its last, from 0.
    LAST_ON_LINE = 3

    call ParseName
    call SelectNamedDrive

    ; With no name, match everything.
    ld hl,CommandFcb + FileControlBlock::NAME
    ld a,[hl]
    cp ' '
    jp nz,Search
    ld b,FILE_NAME_SIZE

    ;; Also: dir0 (DRICPM22)
    FillName:
    ld [hl],'?'
    inc hl
    dec b
    jp nz,FillName

    ;; Find the first file. E counts those listed, on the stack.
    ;; Also: dir1 (DRICPM22)
    Search:
    ld e,0
    push de
    call FindCommandFile
    call z,PrintNoFile

    ;; List the entry the search found. <PrintNoFile> returns with zero set too, so there is nothing to list after it.
    ;; Also: dir2 (DRICPM22)
    ListEntry:
    jp z,Finish

    ; Work out its offset in the record, and skip a system file.
    ld a,[DirectoryCode]
    rrca
    rrca
    rrca
    and ENTRY_MASK
    ld c,a
    ld a,SYSTEM_ATTRIBUTE
    call GetEntryByte
    rla
    jp c,Next

    ; Every fourth file starts a line, with the drive's letter.
    pop de
    ld a,e
    inc e
    push de
    and LINE_MASK
    push af                         ; the file's place on the line
    jp nz,SameLine
    call PrintNewLine
    push bc
    call GetDrive
    pop bc
    add a,'A'
    call PrintKeepingBc
    ld a,':'
    call PrintKeepingBc
    jp PrintName

    ;; Also: dirhdr0 (DRICPM22)
    SameLine:
    call PrintSpace
    ld a,':'
    call PrintKeepingBc

    ;; Print the name, from its first character, B.
    ;; Also: dirhdr1 (DRICPM22)
    PrintName:
    call PrintSpace
    ld b,FileControlBlock::NAME

    ;; Also: dir3 (DRICPM22)
    NextCharacter:
    ld a,b
    call GetEntryByte
    and $7F                         ; without the attribute
    cp ' '
    jp nz,PrintIt

    ; A space: on the line's last file, stop here if there is no type either.
    pop af
    push af
    cp LAST_ON_LINE
    jp nz,PrintBlank
    ld a,FileControlBlock::TYPE
    call GetEntryByte
    and $7F
    cp ' '
    jp z,EndEntry

    ;; Also: dirb (DRICPM22)
    PrintBlank:
    ld a,' '

    ;; Also: dir4 (DRICPM22)
    PrintIt:
    call PrintKeepingBc
    inc b
    ld a,b
    cp FileControlBlock::EXTENT
    jp nc,EndEntry

    ; A space between the name and the type.
    cp FileControlBlock::TYPE
    jp nz,NextCharacter
    call PrintSpace
    jp NextCharacter

    ;; Also: dir5 (DRICPM22)
    EndEntry:
    pop af

    ;; Also: dir6 (DRICPM22)
    Next:
    call KeyPressed
    jp nz,Finish
    call FindNext
    jp ListEntry

    ;; Also: endir (DRICPM22)
    Finish:
    pop de
    jp EndCommand
.endproc

;; ERA: deletes the files that match a name. For `*.*` it asks first.
;; Also: erase (DRICPM22)
.proc EraCommand
    call ParseName
    cp FILE_NAME_SIZE
    jp nz,Delete

    ; All question marks. Only a Y alone will do.
    ld bc,AskAll
    call PrintMessage
    call ReadCommand
    ld hl,CommandLength
    dec [hl]
    jp nz,CommandLoop
    inc hl
    ld a,[hl]
    cp 'Y'
    jp nz,CommandLoop
    inc hl
    ld [NextWord],hl                ; past the Y, for EndCommand

    ;; Also: erasefile (DRICPM22)
    Delete:
    call SelectNamedDrive
    ld de,CommandFcb
    call DeleteFiles
    inc a
    call z,PrintNoFile
    jp EndCommand

    ;; Also: ermsg (DRICPM22)
    AskAll:
    .byte "ALL (Y/N)?", 0
.endproc

;; TYPE: prints a text file up to its Control-Z. A key stops it.
;; Also: type (DRICPM22)
.proc TypeCommand
    call ParseName
    jp nz,CommandError
    call SelectNamedDrive
    call OpenCommandFile
    jp z,NoFile
    call PrintNewLine

    ; Start past the end of the buffer, so that a record is read first.
    ld hl,TypePosition
    ld [hl],$FF

    ;; Also: type0 (DRICPM22)
    NextCharacter:
    ld hl,TypePosition
    ld a,[hl]
    cp RECORD_SIZE
    jp c,PrintIt
    push hl
    call ReadCommandFile
    pop hl
    jp nz,EndFile
    xor a
    ld [hl],a

    ;; Also: type1 (DRICPM22)
    PrintIt:
    inc [hl]
    ld hl,DefaultBuffer
    call AddToHl
    ld a,[hl]
    cp END_OF_FILE
    jp z,EndCommand
    call PrintCharacter
    call KeyPressed
    jp nz,EndCommand
    jp NextCharacter

    ;; There is no record: 1 is the file's end.
    ;; Also: typeof (DRICPM22)
    EndFile:
    dec a
    jp z,EndCommand
    call PrintReadError

    ;; Also: typerr (DRICPM22)
    NoFile:
    call RestoreDrive
    jp CommandError
.endproc

;; SAVE: writes memory from <ProgramBase> to a file, as many 256-byte pages as it is told.
;; Also: save (DRICPM22)
.proc SaveCommand
    call ParseNumber
    push af
    call ParseName
    jp nz,CommandError
    call SelectNamedDrive

    ; Replace any file of that name.
    ld de,CommandFcb
    push de
    call DeleteFiles
    pop de
    call MakeFile
    jp z,NoSpace
    xor a
    ld [CommandFcb + FileControlBlock::CURRENT_RECORD],a

    ; HL = the records to write, two a page, and DE = where from.
    pop af
    ld l,a
    ld h,0
    add hl,hl
    ld de,ProgramBase

    ;; Also: save0 (DRICPM22)
    NextRecord:
    ld a,h
    or l
    jp z,Close
    dec hl
    push hl
    ld hl,RECORD_SIZE
    add hl,de
    push hl
    call SetRecordAddress
    ld de,CommandFcb
    call WriteRecord
    pop de
    pop hl
    jp nz,NoSpace
    jp NextRecord

    ;; Also: save1 (DRICPM22)
    Close:
    ld de,CommandFcb
    call CloseFile

    ; The source means this to find a file that couldn't be closed, but CloseFile has made that 0 already, so it is 1
    ; here, and SAVE says nothing.
    inc a
    jp nz,Saved

    ;; The disk or its directory is full. What was written of the file is left, without being closed.
    ;; Also: saverr (DRICPM22)
    NoSpace:
    ld bc,Full
    call PrintMessage

    ;; Also: retsave (DRICPM22)
    Saved:
    call UseDefaultBuffer
    jp EndCommand

    ;; Also: fullmsg (DRICPM22)
    Full:
    .byte "NO SPACE", 0
.endproc

;; REN: renames a file, `REN new=old`. A drive on the new name is for both files; one on the old name must be the
;; same.
;; Also: rename (DRICPM22)
.proc RenCommand
    call ParseName
    jp nz,CommandError
    ld a,[NamedDrive]
    push af
    call SelectNamedDrive
    call FindCommandFile
    jp nz,Exists

    ; The new name goes in the FCB's second half.
    ld hl,CommandFcb
    ld de,CommandFcb + SECOND_NAME
    ld b,SECOND_NAME
    call CopyBytes
    ld hl,[NextWord]
    ex de,hl
    call SkipSpaces
    cp '='
    jp z,ParseOld
    cp LEFT_ARROW
    jp nz,Wrong

    ;; Take the old name.
    ;; Also: ren1 (DRICPM22)
    ParseOld:
    ex de,hl
    inc hl
    ld [NextWord],hl
    call ParseName
    jp nz,Wrong                     ; NamedDrive is the old name's now, so the new name's drive may stay selected

    ; If it has a drive, it has to be the new name's.
    pop af
    ld b,a
    ld hl,NamedDrive
    ld a,[hl]
    or a
    jp z,SameDrive
    cp b
    ld [hl],b
    jp nz,Wrong

    ;; Also: ren2 (DRICPM22)
    SameDrive:
    ld [hl],b                       ; for RestoreDrive
    xor a
    ld [CommandFcb],a
    call FindCommandFile
    jp z,NoFile
    ld de,CommandFcb
    call CallRename
    jp EndCommand

    ;; Also: renerr1 (DRICPM22)
    NoFile:
    call PrintNoFile
    jp EndCommand

    ;; Also: renerr2 (DRICPM22)
    Wrong:
    call RestoreDrive
    jp CommandError

    ;; Also: renerr3 (DRICPM22)
    Exists:
    ld bc,ExistsText
    call PrintMessage
    jp EndCommand

    ;; Also: renmsg (DRICPM22)
    ExistsText:
    .byte "FILE EXISTS", 0
.endproc

;; USER: sets the user number, 0 to 15, whose files the commands then work on.
;; Also: user (DRICPM22)
.proc UserCommand
    call ParseNumber
    cp USER_NUMBERS
    jp nc,CommandError
    ld e,a
    ld a,[CommandFcb + FileControlBlock::NAME]
    cp ' '                          ; an empty word is no 0
    jp z,CommandError
    call SetUserNumber
    jp EndCommand::SameDrive
.endproc

;; Runs a program: loads the .COM file the command names at <ProgramBase> and calls it. A drive alone, such as `B:`,
;; changes the CCP's drive instead.
;;
;; The program finds its first two arguments as file names at <DefaultFcb>, the rest of the command at <DefaultBuffer>
;; with its length first, and 14 bytes of the CCP's stack to use. If it returns, the CCP goes on; most end with a warm
;; boot instead.
;; Also: userfunc (DRICPM22)
.proc RunProgram
    call CheckSerialNumber
    ld a,[CommandFcb + FileControlBlock::NAME]
    cp ' '
    jp nz,Load

    ; There is no name: change the drive, if there is one.
    ld a,[NamedDrive]
    or a
    jp z,EndCommand::SameDrive
    dec a
    ld [LoggedDrive],a
    call SaveDrive
    call SelectDrive
    jp EndCommand::SameDrive

    ;; Open the file, whose type isn't given.
    ;; Also: user0 (DRICPM22)
    Load:
    ld de,CommandFcb + FileControlBlock::TYPE
    ld a,[de]
    cp ' '
    jp nz,CommandError
    push de
    call SelectNamedDrive
    pop de
    ld hl,ComType
    call CopyType
    call OpenCommandFile
    jp z,NoFile
    ld hl,ProgramBase

    ;; Read it a record at a time, as far as the CCP.
    ;; Also: load0 (DRICPM22)
    NextRecord:
    push hl
    ex de,hl
    call SetRecordAddress
    ld de,CommandFcb
    call ReadRecord
    jp nz,Loaded
    pop hl
    ld de,RECORD_SIZE
    add hl,de
    ld de,CCP_BASE
    ld a,l
    sub e
    ld a,h
    sbc a,d
    jp nc,BadLoad
    jp NextRecord

    ;; Only the file's end, 1, will do.
    ;; Also: load1 (DRICPM22)
    Loaded:
    pop hl
    dec a
    jp nz,BadLoad

    ; Make FCBs of its first two arguments.
    call RestoreDrive
    call ParseName
    ld hl,NamedDrive
    push hl
    ld a,[hl]
    ld [CommandFcb],a
    ld a,SECOND_NAME
    call ParseSecondName
    pop hl
    ld a,[hl]
    ld [CommandFcb + SECOND_NAME],a
    xor a
    ld [CommandFcb + FileControlBlock::CURRENT_RECORD],a
    ld de,DefaultFcb
    ld hl,CommandFcb
    ld b,FileControlBlock::RANDOM_RECORD
    call CopyBytes

    ; Copy what follows the program's name to the default buffer.
    ld hl,CommandBuffer

    ;; Also: bmove0 (DRICPM22)
    SkipCommand:
    ld a,[hl]
    or a
    jp z,CopyTail
    cp ' '
    jp z,CopyTail
    inc hl
    jp SkipCommand

    ;; B counts the characters.
    ;; Also: bmove1 (DRICPM22)
    CopyTail:
    ld b,0
    ld de,DefaultBuffer + 1

    ;; Also: bmove2 (DRICPM22)
    NextCharacter:
    ld a,[hl]
    ld [de],a
    or a
    jp z,Run
    inc b
    inc hl
    inc de
    jp NextCharacter

    ;; Also: bmove3 (DRICPM22)
    Run:
    ld a,b
    ld [DefaultBuffer],a
    call PrintNewLine
    call UseDefaultBuffer
    call SaveUserAndDrive
    call ProgramBase

    ; The program returned.
    ld sp,CcpStack
    call SaveDrive
    call SelectDrive
    jp CommandLoop

    ;; Also: userer (DRICPM22)
    NoFile:
    call RestoreDrive
    jp CommandError

    ;; The program is too big, or couldn't be read.
    ;; Also: loaderr (DRICPM22)
    BadLoad:
    ld bc,BadLoadText
    call PrintMessage
    jp EndCommand

    ;; Also: loadmsg (DRICPM22)
    BadLoadText:
    .byte "BAD LOAD", 0

    ;; Also: comtype (DRICPM22)
    ComType:
    .byte "COM"
.endproc

;; Ends a command: selects the CCP's drive again, and goes to the prompt. Anything left on the line is a
;; <CommandError>.
;; Entry: SameDrive = the same, when the drive hasn't changed
;; Also: retcom (DRICPM22)
.proc EndCommand
    call RestoreDrive

    ;; The drive hasn't changed.
    ;; Also: endcom (DRICPM22)
    SameDrive:
    call ParseName
    ld a,[CommandFcb + FileControlBlock::NAME]
    sub ' '
    ld hl,NamedDrive
    or [hl]
    jp nz,CommandError
    jp CommandLoop
.endproc
