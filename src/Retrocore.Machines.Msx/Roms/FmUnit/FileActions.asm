; retrocore: style=strict

;; What the file screen does with files: loading and saving, deleting, and the directory of a disk.

;; Loads or saves a file, for the <FileMenu> of the operations.
.proc TransferFile
    LD A,[Request+FileRequest::DEVICE]
    CP FileDevice::DISK
    JR C,Ask
    LD A,[EntryType]
    BIT ENTRY_DISK_BIT,A
    JR NZ,Ask
    LD A,FileMessage::NO_DEVICE
    JP ShowMessage
    Ask:
    CALL AskSure
    RET NC
    Transfer:
    CALL PauseMonitor
    LD A,SetupCall::USE_FILE
    LD DE,Request
    CALL SetupEntry
    PUSH AF
    PUSH BC
    CALL StopMotor
    CALL ResumeMonitor
    POP BC
    POP AF
    JR C,Error
    LD A,[Request]
    OR A
    JR NZ,NotTracks
    CALL TakeTrackFile
    LD B,FileMessage::BAD_TYPE
    JR C,GotMessage

    ; From a cassette, the file may have another name. Then go on to the next.
    LD A,[Request+FileRequest::DEVICE]
    OR A
    JR NZ,Complete
    CALL CheckTracksName
    JR NC,Complete
    CALL ShowSkipped
    JR Transfer
    NotTracks:
    CP FileAction::READ_VOICES
    JR NZ,Complete
    LD A,[Request+FileRequest::DEVICE]
    AND FILE_DEVICE_MASK
    CP FileDevice::DISK
    JR Z,Complete
    CALL CheckVoicesName
    JR NC,Complete
    LD A,[Request+FileRequest::DEVICE]
    OR A
    JR NZ,NotFound
    CALL ShowSkipped
    JR Transfer
    NotFound:
    LD B,FileMessage::NOT_FOUND
    JR GotMessage
    Complete:
    CALL ShowName
    XOR A                               ; <FileMessage::COMPLETE>
    JR Show
    Error:
    PUSH AF
    PUSH BC
    LD A,[Request]
    OR A
    CALL Z,ClearTracks
    POP BC
    POP AF

    ; Find the message for the driver's error.
    LD D,A
    LD A,C
    CP ERROR_TYPE
    LD B,FileMessage::BAD_TYPE
    JR Z,GotMessage
    CP ERROR_SIZE
    LD B,FileMessage::TOO_BIG
    JR Z,GotMessage
    CP ERROR_BUSY
    LD B,FileMessage::IO_ERROR
    JR Z,GotMessage
    LD A,[Request+FileRequest::DEVICE]
    CP FileDevice::DISK
    CALL C,FindTapeError
    CALL Z,FindDiskError
    GotMessage:
    LD A,B
    SCF
    Show:
    JP ShowMessage
.endproc

;; Finds the message for an error with a cassette or the data cartridge.
;; In: A = the <FileDevice>; C = the error
;; Out: B = the <FileMessage>
;; Keeps: AF, C, DE, HL
.proc FindTapeError
    PUSH AF
    CP FileDevice::CARTRIDGE
    JR NZ,Other
    LD A,C
    CP ERROR_TRANSFER
    LD B,FileMessage::NO_DEVICE
    JR Z,Return
    Other:
    LD B,FileMessage::IO_ERROR
    Return:
    POP AF
    RET
.endproc

;; Finds the message for an error with a disk.
;; In: C = the error; D = what the driver was doing, as in <FileBlock::ERROR_PLACE>
;; Out: B = the <FileMessage>
;; Keeps: AF, C, DE, HL
.proc FindDiskError
    PUSH AF
    LD A,C
    CP FileMessage::IO_ERROR
    JR C,Same
    CP ERROR_DOS
    JR NZ,Other
    LD A,D
    CP PLACE_READ_HEADER
    LD B,FileMessage::NOT_FOUND
    JR C,Return
    CP PLACE_CREATE
    JR C,Other
    LD B,FileMessage::BAD_NAME
    JR Z,Return
    CP PLACE_WRITE_BODY+1
    LD B,FileMessage::DISK_FULL
    JR C,Return
    Other:
    LD B,FileMessage::IO_ERROR
    JR Return
    Same:
    LD B,A
    Return:
    POP AF
    RET
.endproc

;; Deletes a file of a disk, and shows the directory's names that were on the screen again, or the first ones.
.proc KillFile
    LD A,[EntryType]
    BIT ENTRY_DISK_BIT,A
    JR NZ,Ask
    LD A,FileMessage::NO_DEVICE
    JP ShowMessage
    Ask:
    CALL AskSure
    RET NC
    CALL PauseMonitor
    CALL DeleteFile
    PUSH AF
    CALL ResumeMonitor
    POP AF
    JR C,Error
    PUSH AF
    CALL PauseMonitor
    LD HL,ShowNames
    RES 0,[HL]
    LD A,[FilesRead]
    CP DIRECTORY_NAMES+1
    JR NC,Long
    LD HL,ShowNames
    SET 0,[HL]
    CALL ClearDirectory
    CALL ReadFirstNames
    JR Done

    ; Read the names without showing them, up to the ones that were on the screen.
    Long:
    LD B,A
    PUSH BC
    CALL ReadFirstNames
    POP BC
    OR A
    JR NZ,EndOfNames
    NextNames:
    LD A,[FilesRead]
    ADD A,DIRECTORY_NAMES
    CP B
    JR NC,LastNames
    PUSH BC
    CALL ReadNextNames
    POP BC
    OR A
    JR NZ,EndOfNames
    JR NextNames
    LastNames:
    LD HL,ShowNames
    SET 0,[HL]
    CALL ClearDirectory
    CALL ReadNextNames
    JR Done
    EndOfNames:
    LD HL,ShowNames
    SET 0,[HL]
    Done:
    CALL ResumeMonitor
    POP AF
    JR Show
    Error:
    CP $FF
    JR NZ,Show
    LD A,FileMessage::NOT_FOUND
    Show:
    JP ShowMessage
.endproc

;; Shows a disk's files, 20 at a time.
.proc ShowFiles
    LD A,[EntryType]
    BIT ENTRY_DISK_BIT,A
    JR NZ,Read
    LD A,FileMessage::NO_DEVICE
    JP ShowMessage
    Read:
    CALL PauseMonitor
    CALL ClearDirectory
    CALL ReadFirstNames
    PUSH AF
    CALL ResumeMonitor
    POP AF
    NextNames:
    JR C,End
    CALL AskNext
    RET NC
    CALL PauseMonitor
    CALL ClearDirectory
    CALL ReadNextNames
    PUSH AF
    CALL ResumeMonitor
    POP AF
    JR NextNames
    End:
    CP $FF
    JR NZ,Show
    LD A,[FilesRead]
    OR A
    JP NZ,ClearMessage
    LD A,FileMessage::NOT_FOUND
    Show:
    JP ShowMessage
.endproc

;; Checks if the tracks that were read from a cassette have the name that was typed. An empty name fits all.
;; Out: carry = clear if they have, and <TypedName> = the file's name; otherwise carry = set, A = 1 for another name or
;;   2 for something else than tracks
.proc CheckTracksName
    LD HL,[RecordMemory]
    PUSH HL
    LD A,TrackFile::NAME
    ADD A,L
    LD L,A
    JR NC,GotAddress
    INC H
    GotAddress:
    EX DE,HL
    LD HL,TypedName
    LD A,[HL]
    CP ' '
    JR Z,SameName
    LD B,8
    NextCharacter:
    LD A,[DE]
    CP 'a'
    JR C,Compare
    AND %01011111                       ; the capital letter
    Compare:
    CP [HL]
    JR NZ,OtherName
    INC DE
    INC HL
    DJNZ NextCharacter
    SameName:
    POP HL
    PUSH HL
    LD A,TrackFile::MARK
    ADD A,L
    LD L,A
    JR NC,GotMark
    INC H
    GotMark:
    LD A,[HL]
    CP $80
    POP HL
    LD A,2
    JR NZ,No
    LD A,TrackFile::NAME
    ADD A,L
    LD L,A
    JR NC,GotName
    INC H
    GotName:
    LD DE,TypedName
    LD BC,8
    LDIR
    OR A
    RET
    OtherName:
    POP HL
    LD A,1
    No:
    SCF
    RET
.endproc

;; Checks if the voices that were read have the name that was typed. An empty name fits all.
;; Out: carry = set if not
.proc CheckVoicesName
    LD DE,[UserVoices]
    LD HL,TypedName
    LD A,[HL]
    CP ' '
    JR NZ,Compare
    EX DE,HL
    LD BC,8
    LDIR
    OR A
    RET
    Compare:
    LD B,8
    NextCharacter:
    LD A,[DE]
    CP 'a'
    JR C,GotCapital
    AND %01011111
    GotCapital:
    LD C,A
    LD A,[HL]
    CP 'a'
    JR C,GotTyped
    AND %01011111
    GotTyped:
    CP C
    JR NZ,No
    INC DE
    INC HL
    DJNZ NextCharacter
    OR A
    RET
    No:
    SCF
    RET
.endproc

;; Asks if an operation is wanted.
;; Out: carry = set for yes; the question is gone for no
.proc AskSure
    CALL ClearMessage
    LD HL,SureText
    LD DE,$25<<8|$31
    CALL AskYesNo
    JR NC,No
    RET
    No:
    PUSH AF
    CALL ClearMessage
    POP AF
    RET
.endproc

;; The question, with its length before it.
SureText:
    .byte 6, "Sure ?"

;; Asks if more names are wanted.
;; Out: carry = set for yes
.proc AskNext
    CALL ClearMessage
    LD HL,NextText
    LD DE,$25<<8|$31
    CALL AskYesNo
    PUSH AF
    CALL ClearMessage
    POP AF
    RET
.endproc

;; That question.
NextText:
    .byte 6, "Next ?"

;; Shows a question, waits for a key, and shows a Y or an N for it.
;; In: HL = the question, with its length before it; D, E = its Y and X
;; Out: carry = set for yes
.proc AskYesNo
    LD B,[HL]
    INC HL
    LD C,6
    LD A,$F0
    PUSH BC
    PUSH DE
    CALL DrawText
    LD HL,YesKeys
    CALL WaitAnswer
    POP DE
    POP BC
    PUSH AF
    INC B
    LD H,B
    LD A,C
    CALL MultiplyByte
    LD A,L
    ADD A,E
    LD C,A
    LD B,D
    POP AF
    LD E,'Y'
    JR C,GotAnswer
    LD E,'N'
    GotAnswer:
    PUSH AF
    LD A,$F0
    CALL DrawCharacter
    POP AF
    RET
.endproc

;; The keys for yes, with a 0 at the end.
YesKeys:
    .byte "Yy", $0D, 0

;; Waits for a key.
;; In: HL = the keys for yes, with a 0 at the end
;; Out: carry = set if it is one of them
.proc WaitAnswer
    PUSH HL
    WaitKey:
    CALL ReadComputerKeyEntry
    OR A
    JR Z,WaitKey
    POP HL
    LD B,A
    NextKey:
    LD A,[HL]
    OR A
    RET Z
    CP B
    JR Z,Yes
    INC HL
    JR NextKey
    Yes:
    SCF
    RET
.endproc

;; Shows the name of a file on a cassette that isn't the one wanted.
.proc ShowSkipped
    CALL ClearMessage
    LD DE,SkipMessage
    CALL RunDrawingStep
    LD DE,$25<<8|$55
    LD A,[FileChoices+1]
    CP FileOperation::LOAD_VOICES
    JR C,Tracks
    LD HL,[UserVoices]
    JR Show
    Tracks:
    LD HL,[RecordMemory]
    LD BC,TrackFile::NAME
    ADD HL,BC
    JR Show

    ; Nothing in the ROM comes here, to show the typed name in a clear message.
    PUSH DE
    CALL ClearMessage
    POP DE
    LD HL,TypedName
    Show:
    LD BC,8<<8|6
    LD A,[FileChoices]
    CP DISK_CHOICE
    JR NZ,GotLength
    LD B,12
    GotLength:
    LD A,$F0
    JP DrawText
.endproc

;; Clears the names of the directory from the screen.
.proc ClearDirectory
    LD DE,ClearDirectoryBoxes
    JP RunDrawing
.endproc

;; Starts without a directory and with an empty name.
.proc StartDirectory
    XOR A
    LD [DirectoryDrive],A
    LD [DirectoryPlace],A
    LD [FilesRead],A
    INC A
    LD [ShowNames],A
    LD HL,TypedName
    LD B,12
    LD A,' '
    NextCharacter:
    LD [HL],A
    INC HL
    DJNZ NextCharacter
    JP ClearNames
.endproc

;; Clears the names of the directory in memory.
.proc ClearNames
    LD HL,[DirectoryNames]
    LD BC,(DIRECTORY_NAMES+1)*12
    NextCharacter:
    LD [HL],' '
    DEC BC
    INC HL
    LD A,B
    OR C
    JR NZ,NextCharacter
    RET
.endproc

;; Fills <DirectoryBlock> in for all files.
.proc ClearFileControl
    LD DE,[DirectoryBlock]
    LD A,[DirectoryDrive]
    LD [DE],A
    INC DE
    LD A,'?'
    LD B,11
    NextCharacter:
    LD [DE],A
    INC DE
    DJNZ NextCharacter
    XOR A
    LD B,25
    NextByte:
    LD [DE],A
    INC DE
    DJNZ NextByte
    RET
.endproc

;; Calls MSX-DOS.
;; In: C = the <Dos> function; DE = the file control block, or the address for <Dos::SET_TRANSFER>
;; Out: A = 0, or $FF if there is no such file, or a <FileMessage> for an error of the disk
;; Keeps: IX, IY
.proc DoDiskFunction
    PUSH IX
    PUSH IY
    CALL DiskEntry
    OR A
    JR Z,Return
    CP $FF
    JR Z,Return
    CP DOS_DISK_ERROR
    JR Z,DiskError
    LD A,$FF
    JR Return
    DiskError:
    LD A,C
    CP FileMessage::WRITE_PROTECT
    JR Z,Return
    CP 4
    JR NC,OtherError
    LD A,FileMessage::NOT_READY
    JR Return
    OtherError:
    LD A,FileMessage::IO_ERROR
    Return:
    POP IY
    POP IX
    RET
.endproc

;; Finds the name with the number <DirectoryPlace> in memory.
;; Out: HL = its address
.proc FindDirectoryName
    LD A,[DirectoryPlace]
    LD H,12
    CALL MultiplyByte
    LD DE,[DirectoryNames]
    ADD HL,DE
    RET
.endproc

;; Takes that name as the file's.
.proc TakeDirectoryName
    CALL FindDirectoryName
    LD DE,TypedName
    LD BC,12
    LDIR
    RET
.endproc

;; Fills <DirectoryBlock> in for the file's name.
.proc SetFileControl
    CALL ClearFileControl
    LD HL,TypedName
    LD DE,[DirectoryBlock]
    INC DE
    LD BC,8
    LDIR
    INC HL                              ; skips the point
    LD BC,3
    LDIR
    RET
.endproc

;; Deletes the file with the name on a disk.
;; Out: carry = set for an error, with A as from <DoDiskFunction>, and 6 for a file that isn't there
.proc DeleteFile
    CALL SetFileControl
    LD C,Dos::DELETE
    LD DE,[DirectoryBlock]
    CALL DoDiskFunction
    OR A
    JR Z,StopMotor
    CP $FF
    JR NZ,Error
    LD A,FileMessage::NOT_FOUND
    Error:
    SCF
.endproc

;; Calls the timer's hook 512 times without the wait for its interrupts, so that a disk interface that counts them there
;; stops its drive's motor. Without a disk interface it does nothing.
;; Keeps: AF
.proc StopMotor
    PUSH AF
    LD A,[EntryType]
    BIT ENTRY_DISK_BIT,A
    JR Z,Return
    LD HL,$200
    NextCall:
    PUSH HL
    DI
    CALL HookTimer
    EI
    POP HL
    DEC HL
    LD A,H
    OR L
    JR NZ,NextCall
    Return:
    POP AF
    RET
.endproc

;; Reads the first names of a disk's directory.
;; Out: carry, A = as from <ReadNextNames>
.proc ReadFirstNames
    XOR A
    LD [FilesRead],A
.endproc

;; Reads the next names of a disk's directory, and shows them if <ShowNames> says so.
;; Out: carry = clear if the screen is full; otherwise carry = set, and A as from <DoDiskFunction>
.proc ReadNextNames
    CALL ClearNames
    LD C,Dos::SET_TRANSFER
    LD HL,[DirectoryBlock]
    LD DE,$40
    ADD HL,DE
    EX DE,HL
    CALL DoDiskFunction
    CALL ClearFileControl
    LD A,1
    LD [DirectoryPlace],A
    XOR A

    ; Search again from the first name on, and pass the ones that were read before.
    SkipName:
    PUSH AF
    LD B,A
    LD A,[FilesRead]
    CP B
    JR Z,Passed
    LD A,B
    CALL SearchName
    OR A
    JR NZ,End
    POP AF
    INC A
    JR SkipName
    Passed:
    POP AF
    NextName:
    PUSH AF
    CALL SearchName
    OR A
    JR NZ,End
    CALL TakeName
    JR C,Full
    POP AF
    INC A
    JR NextName
    Full:
    POP AF
    KeepCount:
    INC A
    LD [FilesRead],A
    XOR A
    LD [DirectoryPlace],A
    JP StopMotor
    End:
    LD B,A
    POP AF
    PUSH BC
    CALL KeepCount
    POP AF
    SCF
    RET
.endproc

;; Finds a name in a disk's directory.
;; In: A = 0 for the first, otherwise the next
;; Out: A = as from <DoDiskFunction>
.proc SearchName
    LD DE,[DirectoryBlock]
    LD C,Dos::SEARCH_FIRST
    OR A
    JR Z,Search
    LD C,Dos::SEARCH_NEXT
    Search:
    JP DoDiskFunction
.endproc

;; Puts the name that was found in the list, with a point, and shows it if <ShowNames> says so.
;; Out: carry = set if the list is full
.proc TakeName
    LD A,[DirectoryPlace]
    CALL FindDirectoryName
    EX DE,HL
    PUSH DE
    LD HL,[DirectoryBlock]
    LD BC,$40+1                         ; the name in the entry that the disk interface left
    ADD HL,BC
    LD BC,8
    LDIR
    LD A,'.'
    LD [DE],A
    INC DE
    LD BC,3
    LDIR
    POP DE
    LD A,[ShowNames]
    RRCA                                ; bit 0
    CALL C,ShowChosenName::ShowDirectoryName
    LD HL,DirectoryPlace
    INC [HL]
    LD A,[HL]
    CP DIRECTORY_NAMES+1
    JR Z,Full
    OR A
    RET
    Full:
    SCF
    RET
.endproc

;; The rest of the ROM. The computer sees nothing from $7F80 on, and the unit's registers from $7FF0 to $7FF7.
UnusedEnd:
    .res 128, $FF
    .byte $00
