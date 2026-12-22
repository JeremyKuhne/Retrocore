; retrocore: style=strict
;; CP/M 2.2's BDOS: functions 12 to 40, and the way back to the program
;;
;; Most select the FCB's drive (<SelectFcbDrive>), then do their work and return through <EndCall>. The functions for
;; the console, 1 to 11, are in BdosConsole.asm, and <SelectDiskFunction>, <ProtectDrive> and <SetRandomRecord> are
;; where the files' own code uses them.

;; Function 12, <BdosFunction::RETURN_VERSION_NUMBER>.
;; Out: ReturnValue = <BDOS_VERSION>
;; Also: func12 (DRICPM22)
.proc VersionFunction
    ld a,BDOS_VERSION
    jp ReturnA
.endproc

;; Function 13, <BdosFunction::RESET_DISK_SYSTEM>: logs every drive out, makes them writable, selects A: and has records
;; read to <DefaultBuffer>.
;; Out: ReturnValue = $FF in its low byte when the user has a file on A: whose name starts with a dollar sign
;;      (<LogInDrive>)
;; Also: func13 (DRICPM22)
.proc ResetDisksFunction
    ld hl,0
    ld [ReadOnlyDrives],hl
    ld [LoggedInDrives],hl
    xor a
    ld [SelectedDrive],a
    ld hl,DefaultBuffer
    ld [RecordAddress],hl
    call UseRecordAddress
    jp SelectAndLogIn
.endproc

;; Function 15, <BdosFunction::OPEN_FILE>.
;; Out: ReturnValue = 0 to 3, or <NOT_FOUND>
;; Also: func15 (DRICPM22)
.proc OpenFileFunction
    call ClearModule
    call SelectFcbDrive
    jp OpenFile
.endproc

;; Function 16, <BdosFunction::CLOSE_FILE>.
;; Out: ReturnValue = 0 to 3, or <NOT_FOUND>
;; Also: func16 (DRICPM22)
.proc CloseFileFunction
    call SelectFcbDrive
    jp CloseFile
.endproc

;; Function 17, <BdosFunction::SEARCH_FOR_FIRST>: finds the first entry that matches the FCB, and copies its directory
;; record to the program's address.
;;
;; A question mark for the drive matches every entry of the current drive up to the end that the BDOS keeps of those in
;; use, whatever its user, free ones among them. One for the extent matches every extent, but of the FCB's own module.
;; In: DE = the FCB
;; Out: ReturnValue = the entry's place in the record, 0 to 3, or <NOT_FOUND>
;; Also: func17 (DRICPM22)
.proc SearchFirstFunction
    ld c,0                          ; compare nothing, for every entry
    ex de,hl
    ld a,[hl]
    cp '?'
    jp z,Search
    call GetExtentAddress
    ld a,[hl]
    cp '?'
    call nz,ClearModule
    call SelectFcbDrive
    ld c,ENTRY_KEY_SIZE

    ;; Also: qselect (DRICPM22)
    Search:
    call SearchFirst
    jp CopyDirectoryToUser
.endproc

;; Function 18, <BdosFunction::SEARCH_FOR_NEXT>: finds the next entry, as function 17 does. The FCB must not have moved.
;; Out: ReturnValue = the entry's place in the record, 0 to 3, or <NOT_FOUND>
;; Also: func18 (DRICPM22)
.proc SearchNextFunction
    ld hl,[MatchFcb]
    ld [Parameter],hl
    call SelectFcbDrive
    call SearchNext
    jp CopyDirectoryToUser
.endproc

;; Function 19, <BdosFunction::DELETE_FILE>.
;; Out: ReturnValue = 0, or <NOT_FOUND>
;; Also: func19 (DRICPM22)
.proc DeleteFileFunction
    call SelectFcbDrive
    call DeleteFiles
    jp ReturnAnyFound
.endproc

;; Function 20, <BdosFunction::READ_SEQUENTIAL>.
;; Out: ReturnValue = 0 (but see <SelectFcbDrive>), or 1 at the file's end
;; Also: func20 (DRICPM22)
.proc ReadSequentialFunction
    call SelectFcbDrive
    jp ReadNextRecord
.endproc

;; Function 21, <BdosFunction::WRITE_SEQUENTIAL>.
;; Out: ReturnValue = 0 (but see <SelectFcbDrive>), or what <WriteNextRecord> gives
;; Also: func21 (DRICPM22)
.proc WriteSequentialFunction
    call SelectFcbDrive
    jp WriteNextRecord
.endproc

;; Function 22, <BdosFunction::MAKE_FILE>. It doesn't check that the name is free.
;; Out: ReturnValue = 0 to 3, or <NOT_FOUND> when the directory is full
;; Also: func22 (DRICPM22)
.proc MakeFileFunction
    call ClearModule
    call SelectFcbDrive
    jp MakeEntry
.endproc

;; Function 23, <BdosFunction::RENAME_FILE>.
;; Out: ReturnValue = 0, or <NOT_FOUND>
;; Also: func23 (DRICPM22)
.proc RenameFileFunction
    call SelectFcbDrive
    call RenameFiles
    jp ReturnAnyFound
.endproc

;; Function 24, <BdosFunction::RETURN_LOGIN_VECTOR>.
;; Out: ReturnValue = <LoggedInDrives>
;; Also: func24 (DRICPM22)
.proc LoginVectorFunction
    ld hl,[LoggedInDrives]
    jp ReturnHl
.endproc

;; Function 25, <BdosFunction::RETURN_CURRENT_DISK>.
;; Out: ReturnValue = <SelectedDrive>
;; Also: func25 (DRICPM22)
.proc CurrentDiskFunction
    ld a,[SelectedDrive]
    jp ReturnA
.endproc

;; Function 26, <BdosFunction::SET_DMA_ADDRESS>.
;; In: DE = the address
;; Also: func26 (DRICPM22)
.proc SetDmaFunction
    ex de,hl
    ld [RecordAddress],hl
    jp UseRecordAddress
.endproc

;; Function 27, <BdosFunction::GET_ALLOCATION_ADDRESS>.
;; Out: ReturnValue = <AllocationVector>
;; Also: func27 (DRICPM22)
.proc AllocationFunction
    ld hl,[AllocationVector]
    jp ReturnHl
.endproc

;; Function 29, <BdosFunction::GET_READ_ONLY_VECTOR>.
;; Out: ReturnValue = <ReadOnlyDrives>
;; Also: func29 (DRICPM22)
.proc ReadOnlyVectorFunction
    ld hl,[ReadOnlyDrives]
    jp ReturnHl
.endproc

;; Function 30, <BdosFunction::SET_FILE_ATTRIBUTES>.
;; Out: ReturnValue = 0, or <NOT_FOUND>
;; Also: func30 (DRICPM22)
.proc SetAttributesFunction
    call SelectFcbDrive
    call SetAttributes
    jp ReturnAnyFound
.endproc

;; Function 31, <BdosFunction::GET_DISK_PARAMETERS>.
;; Out: ReturnValue = <ParameterBlock>
;; Also: func31 (DRICPM22)
.proc DiskParametersFunction
    ld hl,[ParameterBlock]
    ; Falls into ReturnHl.
.endproc

;; Has the function return a word.
;; In: HL = the word
;; Out: ReturnValue = the word
;; Keeps: A, BC, DE, HL
;; Also: sthlret (DRICPM22)
.proc ReturnHl
    ld [ReturnValue],hl
    ret
.endproc

;; Function 32, <BdosFunction::SET_USER_CODE>: sets the user number, or returns it.
;; In: ParameterLow = the user number, of which 5 bits count, or $FF
;; Out: ReturnValue = the user number, for $FF
;; Also: func32 (DRICPM22)
.proc UserCodeFunction
    ;; What asks for the user number.
    GET_USER = $FF

    ;; The bits of a user number.
    USER_MASK = $1F

    ld a,[ParameterLow]
    cp GET_USER
    jp nz,SetUser
    ld a,[UserNumber]
    jp ReturnA

    ;; Also: setusrcode (DRICPM22)
    SetUser:
    and USER_MASK
    ld [UserNumber],a
    ret
.endproc

;; Function 33, <BdosFunction::READ_RANDOM>.
;; Out: ReturnValue = 0, or what <ReadRandomRecord> gives
;; Also: func33 (DRICPM22)
.proc ReadRandomFunction
    call SelectFcbDrive
    jp ReadRandomRecord
.endproc

;; Function 34, <BdosFunction::WRITE_RANDOM>.
;; Out: ReturnValue = 0, or what <WriteRandomRecord> gives
;; Also: func34 (DRICPM22)
.proc WriteRandomFunction
    call SelectFcbDrive
    jp WriteRandomRecord
.endproc

;; Function 35, <BdosFunction::COMPUTE_FILE_SIZE>.
;; Out: ReturnValue = <NOT_FOUND>, as its search always runs to the directory's end
;; Also: func35 (DRICPM22)
.proc FileSizeFunction
    call SelectFcbDrive
    jp ComputeFileSize
.endproc

;; Function 37, <BdosFunction::RESET_DRIVE>: logs drives out and makes them writable, so that each is logged in afresh
;; when it is next selected.
;; In: Parameter = a bit for each drive, A: in bit 0
;; Also: func37 (DRICPM22)
.proc ResetDriveFunction
    ; DE = the drives to keep, those logged in that aren't named.
    ld hl,[Parameter]
    ld a,l
    cpl
    ld e,a
    ld a,h
    cpl
    ld hl,[LoggedInDrives]
    and h
    ld d,a
    ld a,l
    and e
    ld e,a

    ; Only those stay read-only.
    ld hl,[ReadOnlyDrives]
    ex de,hl
    ld [LoggedInDrives],hl
    ld a,l
    and e
    ld l,a
    ld a,h
    and d
    ld h,a
    ld [ReadOnlyDrives],hl
    ret
.endproc

;; Ends a function: puts back the FCB's drive byte, and the drive that was current, if <SelectFcbDrive> changed them. A
;; question mark for the drive, which it takes for the current one, becomes 0.
;; Also: goback (DRICPM22)
.proc EndCall
    ld a,[DriveReselected]
    or a
    jp z,LeaveBdos
    ld hl,[Parameter]
    ld [hl],0
    ld a,[FcbDrive]
    or a
    jp z,LeaveBdos
    ld [hl],a
    ld a,[DriveBefore]
    ld [ParameterLow],a
    call SelectDiskFunction
    ; Falls into LeaveBdos.
.endproc

;; Goes back to the program, on its own stack, with the function's result.
;; Out: HL = the result, A = its low byte, B = its high byte
;; Also: retmon (DRICPM22)
.proc LeaveBdos
    ld hl,[CallerStack]
    ld sp,hl
    ld hl,[ReturnValue]
    ld a,l
    ld b,h
    ret
.endproc

;; Function 40, <BdosFunction::WRITE_RANDOM_ZERO_FILL>: writes a random record, filling its block with zeros first when
;; the block is new.
;; Out: ReturnValue = 0, or what <WriteRandomRecord> gives
;; Also: func40 (DRICPM22)
.proc WriteZeroFillFunction
    call SelectFcbDrive
    ld a,ACCESS_ZERO_FILL
    ld [AccessMode],a
    ld c,0
    call SeekRandom
    call z,WriteFileRecord
    ret
.endproc
