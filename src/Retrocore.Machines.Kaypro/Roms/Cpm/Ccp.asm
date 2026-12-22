; retrocore: style=strict
;; CP/M 2.2: the console command processor, CCP ($E400-$EBFF on the Kaypro II)
;;
;; The program behind the `A>` prompt. It reads a command, runs one of its six built-in ones (DIR, ERA, TYPE, SAVE, REN
;; and USER), or loads the .COM file of that name at <ProgramBase> and calls it. A program may use the CCP's memory for
;; its own, so a warm boot reads it back from the disk.
;;
;; The files, in memory order:
;;
;; - This one: the entries, the command buffer, the calls to the BDOS, reading a command and taking file names from it,
;;   the main loop, and its data.
;; - CcpCommands.asm: the built-in commands, and loading a program.
;;
;; A command comes from the keyboard, or from the file `$$$.SUB` on drive A:, which SUBMIT writes with its lines in
;; reverse order: the CCP runs the last record and takes it off the end, until there are none.
;;
;; The code is Digital Research's, from its source (DRICPM22, os2ccp.asm), with the names and comments Retrocore's.
;; docs/conversions/Cpm.md has the decisions. Maintained by hand; KayproCpmTests check that it assembles to the bytes on
;; Kaypro's CP/M 2.2 disk.

.cpu Z80
.include "CpmEquates.asm"

; What the CCP takes for a command line.

;; The longest command, as the BDOS is told it.
MAX_COMMAND = 127

;; The underscore, which ASCII once had as a left arrow. REN takes it for an equals sign.
;; Also: la (DRICPM22)
LEFT_ARROW = '_'

;; The end of a text file, Control-Z.
;; Also: eofile (DRICPM22)
END_OF_FILE = Ascii::SUB

;; What turns a drive's letter into an FCB's drive, 1 for A:.
DRIVE_LETTER = 'A' - 1

;; How many user numbers there are, 0 to 15.
USER_NUMBERS = 16

;; Where the second of a command's file names goes, after the first in the same FCB.
SECOND_NAME = 16

;; The size of the CCP's stack.
STACK_SIZE = 16

.org CCP_BASE

;; The CCP's two entries: a boot jumps to the first, which runs the command in <CommandBuffer> when
;; <CommandLength> isn't 0, so that a disk can start with a command of its own.
;; In: C = the drive in bits 0-3 and the user number in bits 4-7, as at <CurrentDisk>
;; Entry: WithoutCommand = the same, but with no command to start with
.proc CcpEntry
    jp StartCcp

    ;; With no command to start with.
    WithoutCommand:
    jp StartWithoutCommand
.endproc

;; The console buffer, as <BdosFunction::READ_CONSOLE_BUFFER> takes it: the most characters it can hold, how many it
;; does (<CommandLength>), then the characters (<CommandBuffer>).
;; Also: maxlen (DRICPM22)
CommandInput:
    .byte MAX_COMMAND

;; The command's length. The BIOS clears it for a warm boot, and a disk with a command of its own has it set.
;; Also: comlen (DRICPM22)
CommandLength:
    .byte 0

;; The command, with a 0 after it once it is read. Its first byte is 0 on the Kaypro's disk, as an empty command
;; leaves it, and a space in Digital Research's source.
;; Also: combuf (DRICPM22)
CommandBuffer:
    .byte 0, "       "
    .byte "        "
    .byte "COPYRIGHT (C) 1979, DIGITAL RESEARCH  "
    .res MAX_COMMAND + 1 - (* - CommandBuffer)

;; Where in <CommandBuffer> the next word starts.
;; Also: comaddr (DRICPM22)
NextWord:
    .word CommandBuffer

;; Where the word being read starts, for an error to show.
;; Also: staddr (DRICPM22)
WordStart:
    .res 2

; Printing.

;; Prints A.
;; In: A = the character
;; Also: printchar (DRICPM22)
.proc PrintCharacter
    ld e,a
    ld c,BdosFunction::CONSOLE_OUTPUT
    jp BdosJump
.endproc

;; Prints A, keeping BC.
;; In: A = the character
;; Keeps: BC
;; Also: printbc (DRICPM22)
.proc PrintKeepingBc
    push bc
    call PrintCharacter
    pop bc
    ret
.endproc

;; Starts a new line.
;; Keeps: BC
;; Also: crlf (DRICPM22)
.proc PrintNewLine
    ld a,Ascii::CR
    call PrintKeepingBc
    ld a,Ascii::LF
    jp PrintKeepingBc
.endproc

;; Prints a space.
;; Keeps: BC
;; Also: blank (DRICPM22)
.proc PrintSpace
    ld a,' '
    jp PrintKeepingBc
.endproc

;; Prints a text on a new line.
;; In: BC = the text, which ends with a 0
;; Also: print (DRICPM22)
.proc PrintMessage
    push bc
    call PrintNewLine
    pop hl
    ; Falls into PrintText.
.endproc

;; Prints a text.
;; In: HL = the text, which ends with a 0
;; Also: prin0 (DRICPM22)
.proc PrintText
    ld a,[hl]
    or a
    ret z
    inc hl
    push hl
    call PrintCharacter
    pop hl
    jp PrintText
.endproc

; Calls to the BDOS.

;; Forgets every disk's state and selects A:.
;; Out: A = $FF when the user has a file on A: whose name starts with a dollar sign, as SUBMIT's does
;; Also: initialize (DRICPM22)
.proc ResetDisks
    ld c,BdosFunction::RESET_DISK_SYSTEM
    jp BdosJump
.endproc

;; Selects a drive.
;; In: A = the drive, 0 for A:
;; Also: select (DRICPM22)
.proc SelectDrive
    ld e,a
    ld c,BdosFunction::SELECT_DISK
    jp BdosJump
.endproc

;; Calls the BDOS for a function that returns a directory position, or <NOT_FOUND>.
;; In: C = the function, DE = its parameter
;; Out: DirectoryCode = what it returned, zero = set when it found nothing
;; Also: bdosinr (DRICPM22)
.proc CallForEntry
    call BdosJump
    ld [DirectoryCode],a
    inc a
    ret
.endproc

;; Opens a file.
;; In: DE = its FCB
;; Out: zero = set when there is no such file
;; Also: open (DRICPM22)
.proc OpenFile
    ld c,BdosFunction::OPEN_FILE
    jp CallForEntry
.endproc

;; Opens the file the command names, at its first record.
;; Out: zero = set when there is no such file
;; Also: openc (DRICPM22)
.proc OpenCommandFile
    xor a
    ld [CommandFcb + FileControlBlock::CURRENT_RECORD],a
    ld de,CommandFcb
    jp OpenFile
.endproc

;; Closes a file.
;; In: DE = its FCB
;; Out: zero = set when its entry is gone
;; Also: close (DRICPM22)
.proc CloseFile
    ld c,BdosFunction::CLOSE_FILE
    jp CallForEntry
.endproc

;; Finds the first directory entry that matches.
;; In: DE = the FCB to match
;; Out: DirectoryCode = the entry's place in the record at <DefaultBuffer>, zero = set when there is none
;; Also: search (DRICPM22)
.proc FindFirst
    ld c,BdosFunction::SEARCH_FOR_FIRST
    jp CallForEntry
.endproc

;; Finds the next directory entry that matches.
;; Out: DirectoryCode = the entry's place in the record at <DefaultBuffer>, zero = set when there are no more
;; Also: searchn (DRICPM22)
.proc FindNext
    ld c,BdosFunction::SEARCH_FOR_NEXT
    jp CallForEntry
.endproc

;; Finds the first directory entry that matches the command's file name.
;; Out: DirectoryCode = the entry's place in the record at <DefaultBuffer>, zero = set when there is none
;; Also: searchcom (DRICPM22)
.proc FindCommandFile
    ld de,CommandFcb
    jp FindFirst
.endproc

;; Deletes every file that matches.
;; In: DE = the FCB to match
;; Out: A = <NOT_FOUND> when there was none
;; Also: delete (DRICPM22)
.proc DeleteFiles
    ld c,BdosFunction::DELETE_FILE
    jp BdosJump
.endproc

;; Calls the BDOS for a function that returns 0 when it worked.
;; In: C = the function, DE = its parameter
;; Out: A = what it returned, zero = set when it worked
;; Also: bdoscond (DRICPM22)
.proc CallForStatus
    call BdosJump
    or a
    ret
.endproc

;; Reads a file's next record.
;; In: DE = its FCB
;; Out: A = 0, or 1 at the file's end, zero = set when a record was read
;; Also: diskread (DRICPM22)
.proc ReadRecord
    ld c,BdosFunction::READ_SEQUENTIAL
    jp CallForStatus
.endproc

;; Reads the next record of the file the command names.
;; Out: A = 0, or 1 at the file's end, zero = set when a record was read
;; Also: diskreadc (DRICPM22)
.proc ReadCommandFile
    ld de,CommandFcb
    jp ReadRecord
.endproc

;; Writes a file's next record.
;; In: DE = its FCB
;; Out: zero = set when it was written
;; Also: diskwrite (DRICPM22)
.proc WriteRecord
    ld c,BdosFunction::WRITE_SEQUENTIAL
    jp CallForStatus
.endproc

;; Creates a file and opens it.
;; In: DE = its FCB
;; Out: zero = set when the directory is full
;; Also: make (DRICPM22)
.proc MakeFile
    ld c,BdosFunction::MAKE_FILE
    jp CallForEntry
.endproc

;; Renames a file.
;; In: DE = its FCB, with the new name in the second half
;; Also: renam (DRICPM22)
.proc CallRename
    ld c,BdosFunction::RENAME_FILE
    jp BdosJump
.endproc

;; Gets the user number.
;; Out: A = the user number
;; Also: getuser (DRICPM22)
.proc GetUserNumber
    ld e,$FF
    ; Falls into SetUserNumber, which returns it for $FF.
.endproc

;; Sets the user number.
;; In: E = the user number
;; Also: setuser (DRICPM22)
.proc SetUserNumber
    ld c,BdosFunction::SET_USER_CODE
    jp BdosJump
.endproc

;; Puts the user number and drive at <CurrentDisk>, where a warm boot finds them: a program, or a Control-C while a
;; command is typed, ends in one.
;; Also: saveuser (DRICPM22)
.proc SaveUserAndDrive
    call GetUserNumber
    add a,a
    add a,a
    add a,a
    add a,a
    ld hl,LoggedDrive
    or [hl]
    ld [CurrentDisk],a
    ret
.endproc

;; Puts the drive alone at <CurrentDisk>. The user number there becomes 0, though the BDOS keeps its own.
;; Also: setdiska (DRICPM22)
.proc SaveDrive
    ld a,[LoggedDrive]
    ld [CurrentDisk],a
    ret
.endproc

; Reading a command.

;; Makes a lowercase letter uppercase.
;; In: A = the character
;; Out: A = the character
;; Keeps: BC, DE, HL
;; Also: translate (DRICPM22)
.proc ToUppercase
    cp 'a'
    ret c
    cp 'z' + 1
    ret nc
    and $5F
    ret
.endproc

;; Reads the next command into <CommandBuffer>, from SUBMIT's file or the keyboard, and makes it uppercase.
;;
;; SUBMIT's file is read from its end: the last record becomes the command, and is taken off by closing the file with a
;; record less. Any trouble, or a key pressed while the command is shown, ends the SUBMIT.
;; Out: CommandBuffer = the command, ending with a 0, NextWord = its start
;; Also: readcom (DRICPM22)
.proc ReadCommand
    ld a,[SubmitActive]
    or a
    jp z,FromKeyboard

    ; The file is on A:. It is opened again for each line, as XSUB may have used it since.
    ld a,[LoggedDrive]
    or a
    ld a,0
    call nz,SelectDrive
    ld de,SubmitFcb
    call OpenFile
    jp z,FromKeyboard

    ; Read its last record.
    ld a,[SubmitFcb + FileControlBlock::RECORD_COUNT]
    dec a
    ld [SubmitFcb + FileControlBlock::CURRENT_RECORD],a
    ld de,SubmitFcb
    call ReadRecord
    jp nz,FromKeyboard

    ; The record is a length and the command, as the console buffer has them.
    ld de,CommandLength
    ld hl,DefaultBuffer
    ld b,RECORD_SIZE
    call CopyBytes

    ; Close the file with one record less. Bit 7 of the module has to be clear for the BDOS to write the entry.
    ld hl,SubmitFcb + FileControlBlock::MODULE
    ld [hl],0
    inc hl                          ; the record count
    dec [hl]
    ld de,SubmitFcb
    call CloseFile
    jp z,FromKeyboard

    ; Show the command, as if it were typed. A key ends the SUBMIT.
    ld a,[LoggedDrive]
    or a
    call nz,SelectDrive
    ld hl,CommandBuffer
    call PrintText
    call KeyPressed
    jp z,Read
    call DeleteSubmitFile
    jp CommandLoop

    ;; There is no SUBMIT file, or no more of it.
    ;; Also: nosub (DRICPM22)
    FromKeyboard:
    call DeleteSubmitFile
    call SaveUserAndDrive           ; for a Control-C, which warm boots
    ld c,BdosFunction::READ_CONSOLE_BUFFER
    ld de,CommandInput
    call BdosJump
    call SaveDrive

    ;; The command is in the buffer: make it uppercase.
    ;; Also: noread (DRICPM22)
    Read:
    ld hl,CommandLength
    ld b,[hl]

    ;; Also: readcom0 (DRICPM22)
    NextCharacter:
    inc hl
    ld a,b
    or a
    jp z,EndCommand
    ld a,[hl]
    call ToUppercase
    ld [hl],a
    dec b
    jp NextCharacter

    ;; Put the 0 after it.
    ;; Also: readcom1 (DRICPM22)
    EndCommand:
    ld [hl],a
    ld hl,CommandBuffer
    ld [NextWord],hl
    ret
.endproc

;; Tells whether a key was pressed, and takes it.
;; Out: A = the key, or 0, zero = set when there was none
;; Also: breakkey (DRICPM22)
.proc KeyPressed
    ld c,BdosFunction::GET_CONSOLE_STATUS
    call BdosJump
    or a
    ret z
    ld c,BdosFunction::CONSOLE_INPUT
    call BdosJump
    or a
    ret
.endproc

;; Gets the current drive.
;; Out: A = the drive, 0 for A:
;; Also: cselect (DRICPM22)
.proc GetDrive
    ld c,BdosFunction::RETURN_CURRENT_DISK
    jp BdosJump
.endproc

;; Has records read to and written from <DefaultBuffer>.
;; Also: setdmabuff (DRICPM22)
.proc UseDefaultBuffer
    ld de,DefaultBuffer
    ; Falls into SetRecordAddress.
.endproc

;; Sets where records are read to and written from.
;; In: DE = the address
;; Also: setdma (DRICPM22)
.proc SetRecordAddress
    ld c,BdosFunction::SET_DMA_ADDRESS
    jp BdosJump
.endproc

;; Ends a SUBMIT, if one is running, by deleting its file.
;; Also: delsub (DRICPM22)
.proc DeleteSubmitFile
    ld hl,SubmitActive
    ld a,[hl]
    or a
    ret z
    ld [hl],0
    xor a
    call SelectDrive
    ld de,SubmitFcb
    call DeleteFiles
    ld a,[LoggedDrive]
    jp SelectDrive
.endproc

;; Checks that the CCP and the BDOS have the same serial number, and goes to <SerialMismatch> if not.
;; Also: serialize (DRICPM22)
.proc CheckSerialNumber
    ld de,SerialNumber
    ld hl,BDOS_BASE
    ld b,SERIAL_NUMBER_SIZE

    ;; Also: ser0 (DRICPM22)
    NextByte:
    ld a,[de]
    cp [hl]
    jp nz,SerialMismatch
    inc de
    inc hl
    dec b
    jp nz,NextByte
    ret
.endproc

;; Reports a command that makes no sense: prints the word at fault with a question mark, ends any SUBMIT, and goes back
;; to the prompt.
;; In: WordStart = the word, which ends with a space or a 0
;; Also: comerr (DRICPM22)
.proc CommandError
    call PrintNewLine
    ld hl,[WordStart]

    ;; Also: comerr0 (DRICPM22)
    NextCharacter:
    ld a,[hl]
    cp ' '
    jp z,EndWord
    or a
    jp z,EndWord
    push hl
    call PrintCharacter
    pop hl
    inc hl
    jp NextCharacter

    ;; Also: comerr1 (DRICPM22)
    EndWord:
    ld a,'?'
    call PrintCharacter
    call PrintNewLine
    call DeleteSubmitFile
    jp CommandLoop
.endproc

; Taking file names from a command.

;; Tells whether a character ends a name. A control character is a <CommandError>.
;; In: DE = the character's address
;; Out: A = the character, zero = set when it ends a name
;; Keeps: BC, DE, HL
;; Also: delim (DRICPM22)
.proc IsDelimiter
    ld a,[de]
    or a
    ret z
    cp ' '
    jp c,CommandError
    ret z
    cp '='
    ret z
    cp LEFT_ARROW
    ret z
    cp '.'
    ret z
    cp ':'
    ret z
    cp ';'
    ret z
    cp '<'
    ret z
    cp '>'
    ret z
    ret
.endproc

;; Skips spaces.
;; In: DE = where to start
;; Out: DE = the first character that isn't a space, A = the character, zero = set at the command's end
;; Keeps: BC, HL
;; Also: deblank (DRICPM22)
.proc SkipSpaces
    ld a,[de]
    or a
    ret z
    cp ' '
    ret nz
    inc de
    jp SkipSpaces
.endproc

;; Adds A to HL.
;; In: A = the number, HL = the address
;; Out: HL = the sum
;; Keeps: BC, DE
;; Also: addh (DRICPM22)
.proc AddToHl
    add a,l
    ld l,a
    ret nc
    inc h
    ret
.endproc

;; Takes the command's next word for a file name, into <CommandFcb>. See <ParseSecondName>.
;; Out: A = how many question marks the name has, zero = set when it has none
;; Also: fillfcb0 (DRICPM22)
.proc ParseName
    ld a,0
    ; Falls into ParseSecondName.
.endproc

;; Takes the command's next word for a file name, into <CommandFcb> or its second half.
;;
;; The name may start with a drive and a colon. It and its type are padded with spaces, or cut to 8 and 3 characters; an
;; asterisk fills the rest of its part with question marks. An empty word gives a blank name.
;; In: A = where in <CommandFcb> to put it, 0 or <SECOND_NAME>, NextWord = where to start
;; Out: A = how many question marks the name has, zero = set when it has none, NextWord = the character after the name,
;;      WordStart = where the word starts, NamedDrive = the drive it named, 1 for A:, or 0
;; Also: fillfcb (DRICPM22)
.proc ParseSecondName
    ld hl,CommandFcb
    call AddToHl
    push hl
    push hl                         ; once more, to count the question marks
    xor a
    ld [NamedDrive],a

    ; Find the word.
    ld hl,[NextWord]
    ex de,hl
    call SkipSpaces
    ex de,hl
    ld [WordStart],hl
    ex de,hl
    pop hl

    ; Is its second character a colon? Then its first is the drive.
    ld a,[de]
    or a
    jp z,NoWord
    sbc a,DRIVE_LETTER              ; carry is clear after the OR
    ld b,a
    inc de
    ld a,[de]
    cp ':'
    jp z,SetDrive

    ;; It names no drive.
    ;; Also: setcur (DRICPM22)
    NoDrive:
    dec de

    ;; There is no word, or no drive: the FCB gets the drive the CCP is on, 0 for A:. The commands clear it before use
    ;; (<SelectNamedDrive>).
    ;; Also: setcur0 (DRICPM22)
    NoWord:
    ld a,[LoggedDrive]
    ld [hl],a
    jp SetName

    ;; Also: setdsk (DRICPM22)
    SetDrive:
    ld a,b
    ld [NamedDrive],a
    ld [hl],b
    inc de                          ; past the colon

    ;; Also: setname (DRICPM22)
    SetName:
    ld b,.sizeof(FileControlBlock::NAME)

    ;; Also: setnam0 (DRICPM22)
    NextOfName:
    call IsDelimiter
    jp z,PadName
    inc hl
    cp '*'
    jp nz,StoreName
    ld [hl],'?'                     ; and stay on the asterisk
    jp CountName

    ;; Also: setnam1 (DRICPM22)
    StoreName:
    ld [hl],a
    inc de

    ;; Also: setnam2 (DRICPM22)
    CountName:
    dec b
    jp nz,NextOfName

    ;; The name is full: skip the rest of it.
    ;; Also: trname (DRICPM22)
    SkipName:
    call IsDelimiter
    jp z,SetType
    inc de
    jp SkipName

    ;; Also: padname (DRICPM22)
    PadName:
    inc hl
    ld [hl],' '
    dec b
    jp nz,PadName

    ;; A type follows only a period.
    ;; Also: setty (DRICPM22)
    SetType:
    ld b,.sizeof(FileControlBlock::TYPE)
    cp '.'
    jp nz,PadType
    inc de

    ;; Also: setty0 (DRICPM22)
    NextOfType:
    call IsDelimiter
    jp z,PadType
    inc hl
    cp '*'
    jp nz,StoreType
    ld [hl],'?'
    jp CountType

    ;; Also: setty1 (DRICPM22)
    StoreType:
    ld [hl],a
    inc de

    ;; Also: setty2 (DRICPM22)
    CountType:
    dec b
    jp nz,NextOfType

    ;; The type is full: skip the rest of it.
    ;; Also: trtyp (DRICPM22)
    SkipType:
    call IsDelimiter
    jp z,EndName
    inc de
    jp SkipType

    ;; Also: padty (DRICPM22)
    PadType:
    inc hl
    ld [hl],' '
    dec b
    jp nz,PadType

    ;; Clear the extent and the two bytes after it.
    ;; Also: efill (DRICPM22)
    EndName:
    ld b,FileControlBlock::RECORD_COUNT - FileControlBlock::EXTENT

    ;; Also: efill0 (DRICPM22)
    ClearNext:
    inc hl
    ld [hl],0
    dec b
    jp nz,ClearNext
    ex de,hl
    ld [NextWord],hl

    ; Count the question marks.
    pop hl
    ld bc,FILE_NAME_SIZE            ; B = the count, 0

    ;; Also: scnq (DRICPM22)
    CountNext:
    inc hl
    ld a,[hl]
    cp '?'
    jp nz,NotQuestionMark
    inc b

    ;; Also: scnq0 (DRICPM22)
    NotQuestionMark:
    dec c
    jp nz,CountNext
    ld a,b
    or a
    ret
.endproc

;; The built-in commands' names, in the order of <CommandTable>.
;; Also: intvec (DRICPM22)
CommandNames:
    .byte "DIR "
    .byte "ERA "
    .byte "TYPE"
    .byte "SAVE"
    .byte "REN "
    .byte "USER"

;; The length of a built-in command's name.
COMMAND_NAME_SIZE = 4

;; How many built-in commands there are.
;; Also: intlen (DRICPM22)
COMMAND_COUNT = (* - CommandNames) / COMMAND_NAME_SIZE

;; The CCP's copy of the serial number, which has to match the BDOS's (<CheckSerialNumber>). Both are 0 here.
;; Also: serial (DRICPM22)
SerialNumber:
    .res SERIAL_NUMBER_SIZE

;; Looks the command up among the built-in ones.
;; In: CommandFcb = the command, as a file name
;; Out: A = its number in <CommandTable>, which is <COMMAND_COUNT> for one that isn't built in
;; Also: intrinsic (DRICPM22)
.proc FindBuiltIn
    ld hl,CommandNames
    ld c,0

    ;; Also: intrin0 (DRICPM22)
    NextCommand:
    ld a,c
    cp COMMAND_COUNT
    ret nc
    ld de,CommandFcb + FileControlBlock::NAME
    ld b,COMMAND_NAME_SIZE

    ;; Also: intrin1 (DRICPM22)
    NextCharacter:
    ld a,[de]
    cp [hl]
    jp nz,SkipRest
    inc de
    inc hl
    dec b
    jp nz,NextCharacter

    ; All four match: a space has to follow.
    ld a,[de]
    cp ' '
    jp nz,NotThis
    ld a,c
    ret

    ;; Also: intrin2 (DRICPM22)
    SkipRest:
    inc hl
    dec b
    jp nz,SkipRest

    ;; Also: intrin3 (DRICPM22)
    NotThis:
    inc c
    jp NextCommand
.endproc

;; Starts the CCP with no command in its buffer. Goes on as <StartCcp> does.
;; In: C = the drive and user number, as at <CurrentDisk>
;; Also: ccpclear (DRICPM22)
.proc StartWithoutCommand
    xor a
    ld [CommandLength],a
    ; Falls into StartCcp.
.endproc

;; Starts the CCP: sets the user number and drive it is given, and runs the command in its buffer if there is one.
;; In: C = the drive and user number, as at <CurrentDisk>
;; Also: ccpstart (DRICPM22)
.proc StartCcp
    ld sp,CcpStack

    ; The user number is in the high four bits.
    push bc
    ld a,c
    rra
    rra
    rra
    rra
    and $0F
    ld e,a
    call SetUserNumber

    ; A disk reset also tells whether A: has SUBMIT's file.
    call ResetDisks
    ld [SubmitActive],a

    ; The drive is in the low four.
    pop bc
    ld a,c
    and $0F
    ld [LoggedDrive],a
    call SelectDrive

    ; Run the command that is there already, if any.
    ld a,[CommandLength]
    or a
    jp nz,RunCommand
    ; Falls into CommandLoop.
.endproc

;; The main loop: prints the prompt, the drive's letter and a `>`, and reads a command and runs it. Commands and errors
;; end by jumping here.
;; Also: ccp (DRICPM22)
.proc CommandLoop
    ld sp,CcpStack
    call PrintNewLine
    call GetDrive
    add a,'A'
    call PrintCharacter
    ld a,'>'
    call PrintCharacter
    call ReadCommand
    ; Falls into RunCommand.
.endproc

;; Runs the command in <CommandBuffer>: a built-in one through <CommandTable>, or else a program.
;; In: NextWord = the command
;; Also: ccp0 (DRICPM22)
.proc RunCommand
    ld de,DefaultBuffer
    call SetRecordAddress
    call GetDrive
    ld [LoggedDrive],a

    ; Its first word is the command, which can't have question marks. With a drive, it is a program's.
    call ParseName
    call nz,CommandError
    ld a,[NamedDrive]
    or a
    jp nz,RunProgram
    call FindBuiltIn

    ; Jump to its routine.
    ld hl,CommandTable
    ld e,a
    ld d,0
    add hl,de
    add hl,de
    ld a,[hl]
    inc hl
    ld h,[hl]
    ld l,a
    jp [hl]
.endproc

;; The built-in commands' routines, in the order of <CommandNames>, then the one for any other command.
;; Also: jmptab (DRICPM22)
CommandTable:
    .word DirCommand, EraCommand, TypeCommand, SaveCommand, RenCommand, UserCommand
    .word RunProgram

;; Stops the computer when the CCP's and the BDOS's serial numbers differ: writes DI and HALT over the CCP's entry, and
;; jumps there.
;; Also: badserial (DRICPM22)
.proc SerialMismatch
    ;; DI, then HALT, as a word.
    DI_HALT = $76F3

    ld hl,DI_HALT
    ld [CcpEntry],hl
    ld hl,CcpEntry
    jp [hl]
.endproc

.include "CcpCommands.asm"

; The CCP's data.

    .res STACK_SIZE

;; The top of the CCP's stack.
;; Also: stack (DRICPM22)
CcpStack:

;; Nonzero while commands come from SUBMIT's file.
;; Also: submit (DRICPM22)
SubmitActive:
    .byte 0

;; The FCB of the file SUBMIT writes, `$$$.SUB`.
;; Also: subfcb (DRICPM22)
SubmitFcb:
    .byte 0, "$$$     SUB"
    .byte 0, 0, 0
    .res .sizeof(FileControlBlock) - FileControlBlock::RECORD_COUNT - .sizeof(FileControlBlock::RANDOM_RECORD)

;; The FCB of the command's name, or of the file it works on.
;; Also: comfcb (DRICPM22)
CommandFcb:
    .res FileControlBlock::RANDOM_RECORD

;; What the BDOS returned for the last call that finds an entry: its place in the directory record, 0 to 3, or
;; <NOT_FOUND>.
;; Also: dcnt (DRICPM22)
DirectoryCode:
    .res 1

;; The drive the CCP is on, 0 for A:.
;; Also: cdisk (DRICPM22)
LoggedDrive:
    .res 1

;; The drive the last name parsed gave, 1 for A:, or 0 for none.
;; Also: sdisk (DRICPM22)
NamedDrive:
    .res 1

;; TYPE's place in its record.
;; Also: bptr (DRICPM22)
TypePosition:
    .res 1

.assert * <= CCP_BASE + CCP_SIZE, "The CCP fits below the BDOS."
