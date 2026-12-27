; retrocore: style=strict

;; The formatting program, which a user starts at $C800:5 with a debugger. It uses DOS for the keyboard and the screen,
;; and the caller's stack segment for its variables, from <NewCylinders> on.

.proc Format
    jmps SkipTexts
.endproc

;; Nothing here uses these.
FormatMark:
    .byte $AA, $55, $1F, $07, $DB, $1E, $07, $DC

.proc SkipTexts
    jmps RunFormat
.endproc

;; What <ShowProblems> says for each code, a word each.
ProblemTexts:
    .word SplitProblem-ROM_BASE, DriveProblem-ROM_BASE, PartsProblem-ROM_BASE
    .word InterleaveProblem16-ROM_BASE, InterleaveProblem25-ROM_BASE, StepRateProblem-ROM_BASE
    .word CharacterProblem-ROM_BASE, ErrorLengthProblem-ROM_BASE, SectorProblem-ROM_BASE
    .word CylinderProblem-ROM_BASE, HeadProblem-ROM_BASE, PoolProblem-ROM_BASE

;; Asks for all it needs, formats a drive, marks the bad tracks, and starts the machine again.
.proc RunFormat
    push ss
    pop es
    mov bp, 0
    mov [bp+ProgramStack], sp

    ; The list of the bad tracks, which grows up to 300 bytes below the stack.
    mov di, BadTracks
    add di, bp
    mov [bp+FirstBadTrack], di
    dec di
    mov [bp+BadTracksEnd], di
    mov di, sp
    sub di, 300
    cmp di, [bp+FirstBadTrack]
    ja HaveLimit
    mov di, [bp+BadTracksEnd]
    HaveLimit:
    mov [bp+BadTracksLimit], di

    ; Everything up to <SwitchesNow> is 0.
    mov di, NewCylinders
    add di, bp
    xor al, al
    mov cx, 35
    rep
    stosb
    call AskForDrive
    push ss
    pop ds
    call AskForParameters

    ; Any byte but 0 says that the drive's first sector has parameters.
    mov byte [bp+NewMark], $53
    mov ax, [bp+Interleave]
    mov dl, ah
    or dl, $80

    ; A reset.
    mov ax, 1
    int $13

    ; Clears <FROM_TABLE> of both drives, so that their own parameters count.
    xor ax, ax
    mov ds, ax
    push cs
    pop ax
    mov bx, FirstController+DriveOptions
    cmp ah, $C8
    je HaveOptions
    mov bx, SecondController+DriveOptions
    HaveOptions:
    and word [bx], $7F7F
    push es

    ; The new parameters go to the controller.
    push ss
    pop es
    mov bx, NewCylinders
    mov ax, $1601
    int $13
    pop es
    call FormatAndMark
    mov dx, NothingDoneText-ROM_BASE
    jb ShowAndRestart
    mov dx, SuccessText-ROM_BASE
    ; Falls into <ShowAndRestart>.
.endproc

;; Shows a text, waits for a key, and starts the machine again.
;; In: DX = the text's offset
.proc ShowAndRestart
    push cs
    pop ds
    mov ah, 9
    int $21
    DropKeys:
    mov ah, 6
    mov dl, $FF
    int $21
    jne DropKeys
    mov dx, RestartText-ROM_BASE
    mov ah, 9
    int $21
    WaitForKey:
    mov ah, 6
    mov dl, $FF
    int $21
    je WaitForKey
    jmpf $FFFF:$0000
.endproc

;; Formats the drive, marks the bad tracks, and writes the parameters into the first sector.
;; Out: carry = set when the user didn't want it, or when that sector can't be written
.proc FormatAndMark
    call FormatDrive
    jb Return
    call AskForBadTracks
    mov ax, [bp+FirstBadTrack]
    cmp ax, [bp+BadTracksEnd]
    ja WriteParameters
    call FormatBadTracks

    ; The user's parameters go into the drive's first sector.
    WriteParameters:
    test byte [bp+Answers], OWN_PARAMETERS|MAY_SPLIT
    je Return
    mov ax, 0
    mov cx, 256
    mov di, Line
    add di, bp
    cld
    rep
    stosw
    mov di, Line+SavedParameters
    mov si, NewCylinders
    mov cx, 17
    rep
    es
    movsb

    ; Function 3, with the mark that <KeepParameters> knows.
    mov cx, 1
    mov dl, [bp+DriveNumber]
    add dl, $80
    mov dh, 0
    mov ax, $0301
    mov bx, Line
    add bx, bp
    es
    mov word [bx+SectorMark], SAVED_MARK
    int $13
    Return:
    ret
.endproc

;; Asks for bad tracks until there are no more, and shows them.
.proc AskForBadTracks
    and byte [bp+TracksTyped], ~TRACKS_TYPED&$FF
    xor ax, ax
    mov ds, ax

    ; The highest cylinder is 781 here, as some drives have 782 of 27 sectors a track, and the highest head the drive's.
    mov ax, 781
    mov [bp+CylinderLimit], ax
    mov al, [bp+NewHeads]
    and al, al
    je HaveHeads
    dec al
    HaveHeads:
    mov [bp+HeadLimit], al
    mov dx, BadTracksText-ROM_BASE
    call AskYesOrNo
    jne ShowThem
    More:
    ss
    mov byte [NewTrack], TRACK_BAD
    call ReadBadTracks
    mov dx, MoreText-ROM_BASE
    call AskYesOrNo
    je More
    ShowThem:
    test byte [bp+TracksTyped], TRACKS_TYPED
    je Return
    call ShowBadTracks
    Return:
    ret
.endproc

;; Reads a line of bad tracks into the list.
.proc ReadBadTracks
    mov dx, TrackListText-ROM_BASE
    call ReadLine
    ss
    mov [ProblemStack], sp
    call StartLine
    NextTrack:
    cmp dh, IS_END
    je Return
    call ReadBadTrack
    jb Return
    call SkipSeparator
    jmps NextTrack
    Return:
    ret
.endproc

;; Reads a cylinder and a head, and puts them into the list.
;; Out: carry = set after a mistake in the line, SI = the place after the head, CX = how much of the line is left
.proc ReadBadTrack
    call ReadCylinder
    ss
    mov [NewTrack+TRACK_CYLINDER], bx
    call SkipSeparator
    call ReadHeads
    ss
    mov [NewTrack+TRACK_HEAD], bl
    ss
    mov byte [NewTrack+TRACK_SECTOR], 1
    push cx
    push si
    call ShowProblems
    jb Return
    call AddBadTrack
    or byte [bp+TracksTyped], TRACKS_TYPED
    clc
    Return:
    pop si
    pop cx
    ret
.endproc

;; Puts <NewTrack> into the list, which is in the order of the tracks, unless it is there with the same reason.
.proc AddBadTrack
    call FindTrack
    jne Insert
    Compare:
    ss
    mov al, [NewTrack]
    ss
    cmp al, [di]
    je Return
    call FindNextTrack
    je Compare
    Insert:
    call MakeRoom
    mov cx, 5
    mov si, NewTrack
    cld
    push es
    pop ds
    push es
    push ss
    pop es
    rep
    movsb
    pop es
    Return:
    ret
.endproc

;; Finds the place of <NewTrack> in the list.
;; Out: DI = the first track of the list that isn't before <NewTrack>, zero = set when it is the same
.proc FindTrack
    mov di, [bp+FirstBadTrack]
    jmps CompareTrack
.endproc

;; Goes on from a track of the list to the place of <NewTrack>.
;; In: DI = a track of the list
;; Out: DI = the next one that isn't before <NewTrack>, zero = set when it is the same
.proc FindNextTrack
    add di, 5
    ; Falls into <CompareTrack>.
.endproc

;; Goes on from a track until one isn't before <NewTrack>.
;; In: DI = a track of the list, or its end
;; Out: DI = the first one that isn't before <NewTrack>, zero = set when it is the same
.proc CompareTrack
    cmp di, [bp+BadTracksEnd]
    ja Return
    ss
    mov ax, [NewTrack+TRACK_CYLINDER]
    ss
    cmp ax, [di+TRACK_CYLINDER]
    jne Order
    ss
    mov ax, [NewTrack+TRACK_SECTOR]
    ss
    cmp ax, [di+TRACK_SECTOR]
    Order:
    jg FindNextTrack
    Return:
    ret
.endproc

;; Moves the end of the list up by a track.
;; In: DI = the place for the new one
;; Keeps: DI
.proc MakeRoom
    mov ax, di
    mov si, [bp+BadTracksEnd]
    mov di, si
    add di, 5
    jb Full
    cmp di, [bp+BadTracksLimit]
    ja Full
    mov [bp+BadTracksEnd], di
    mov cx, si
    inc cx
    sub cx, ax
    push es
    push ss
    pop es
    std
    rep
    ss
    movsb
    pop es
    mov di, ax
    ret
    Full:
    mov dx, NoRoomText-ROM_BASE
    mov sp, [bp+ProgramStack]
    jmp ShowAndRestart
.endproc

;; Shows the list of the bad tracks.
.proc ShowBadTracks
    mov dx, NoErrorsText-ROM_BASE
    mov si, [bp+FirstBadTrack]
    cmp si, [bp+BadTracksEnd]
    ja Empty
    call ShowTrackMap
    ret
    Empty:
    jmp ShowText
.endproc

;; Shows the list, a screen at a time.
;; In: SI = the first one of the list
.proc ShowTrackMap
    mov al, TRACK_BAD
    call CheckKind
    jae Return
    NextScreen:
    mov dx, MapText-ROM_BASE
    call ShowText
    ss
    mov byte [LinesLeft], 24
    NextLine:
    call ShowTrackLine
    call NextBadTrack
    jae Return
    ss
    sub byte [LinesLeft], 1
    jne NextLine
    call WaitForScreen
    jmps NextScreen
    Return:
    ret
.endproc

;; Waits for a key when the screen is full.
.proc WaitForScreen
    mov dx, ScreenFullText-ROM_BASE
    call ShowText
    mov ah, 1
    int $21
    ret
.endproc

;; Shows two bad tracks in a line.
;; In: SI = the first one
;; Out: SI = the last one, or the end of the list when there was only one left
.proc ShowTrackLine
    call ClearLine
    NextTrack:
    call WriteTrackNumber
    call WriteReason
    cmp di, Line+38
    ja ShowLine
    call NextBadTrack
    jae ShowLine
    mov di, Line+38
    jmps NextTrack
.endproc

;; Nothing calls this: the same for bad sectors.
.proc ShowSectorLine
    call ClearLine
    NextSector:
    call WriteTrackNumber
    ss
    mov al, [si+TRACK_SECTOR]
    and al, $3F
    xor ah, ah
    inc di
    call WriteNumber
    call WriteReason
    cmp di, Line+38
    ja ShowLine
    call NextBadSector
    jae ShowLine
    mov di, Line+38
    jmps NextSector
.endproc

;; Shows the line up to DI.
;; In: DI = its end
.proc ShowLine
    mov dx, Line
    push es
    pop ds
    mov byte [di], '$'
    call ShowTextOf
    mov dx, NewLineText-ROM_BASE
    call ShowText
    ; Falls into <ClearLine>.
.endproc

;; Fills the line with blanks.
;; Out: DI = the line's start
.proc ClearLine
    mov al, ' '
    mov cx, 80
    mov di, Line
    cld
    rep
    stosb
    mov di, Line
    ret
.endproc

;; Finds the next track of the list that is bad as a whole.
;; In: SI = a track
;; Out: SI = the next one, carry = set when there is one
.proc NextBadTrack
    mov al, TRACK_BAD
    jmps NextOfKind
.endproc

;; Finds the next bad sector of the list. Only <ShowSectorLine> uses it.
;; In: SI = a track
;; Out: SI = the next one, carry = set when there is one
.proc NextBadSector
    mov al, SECTOR_BAD
    ; Falls into <NextOfKind>.
.endproc

;; Finds the next track of a kind.
;; In: SI = a track, AL = a bit of its first byte
;; Out: SI = the next one with that bit, carry = set when there is one
.proc NextOfKind
    add si, 5
    jb CheckKind::None
    ; Falls into <CheckKind>.
.endproc

;; Finds a track of a kind, from this one on.
;; In: SI = a track, AL = a bit of its first byte
;; Out: SI = the track, or a later one with that bit, carry = set when there is one
.proc CheckKind
    cmp si, [bp+BadTracksEnd]
    ja None
    ss
    test [si], al
    je NextOfKind
    jmp AnswerYes
    None:
    jmp AnswerNo
.endproc

;; Writes a track's cylinder and head into the line.
;; In: SI = the track, DI = the place
.proc WriteTrackNumber
    ss
    mov ax, [si+TRACK_CYLINDER]
    add di, 0
    call WriteNumber
    ss
    mov al, [si+TRACK_HEAD]
    and al, $1F
    xor ah, ah
    inc di
    jmps WriteNumber
    nop
.endproc

;; Writes why a track is bad into the line, at column 11, or 49 in its second half.
;; Keeps: SI, ES
.proc WriteReason
    push es
    push si
    ss
    mov bl, [si]
    and bl, $0F
    xor bh, bh
    shl bx, 1
    cs
    mov si, [bx+Reasons-ROM_BASE]
    cs
    mov cl, [si]
    xor ch, ch
    inc si
    cmp di, Line+38
    mov di, Line+49
    ja Write
    mov di, Line+11
    Write:
    cld
    rep
    cs
    movsb
    pop si
    pop es
    ret
.endproc

;; Writes a number into the line without 0s in front.
;; In: AX = the number, DI = the place
;; Out: DI = the place after it
.proc WriteNumber
    mov bx, Divisors-ROM_BASE
    FindDivisor:
    cs
    cmp ax, [bx]
    jge NextDigit
    add bx, 2
    cmp bx, Divisors-ROM_BASE+6
    jb FindDivisor
    jmps LastDigit
    NextDigit:
    xor dx, dx
    cs
    div word [bx]
    call WriteDigit
    mov ax, dx
    add bx, 2
    cmp bx, Divisors-ROM_BASE+6
    jb NextDigit
    LastDigit:
    jmps WriteDigit
    nop
.endproc

;; Writes a digit into the line.
;; In: AL = 0 to 9, DI = the place
;; Out: DI = the next one, AL = the character
.proc WriteDigit
    or al, '0'
    es
    mov [di], al
    inc di
    ret
.endproc

;; What <WriteNumber> divides by.
Divisors:
    .word 1000, 100, 10

;; Shows a text of the ROM.
;; In: DX = the offset of a text in the ROM
.proc ShowText
    push cs
    pop ds
    ; Falls into <ShowTextOf>.
.endproc

;; Shows a text.
;; In: DS:DX = a text that ends with a $
.proc ShowTextOf
    mov ah, 9
    int $21
    ret
.endproc

;; Formats the tracks of the list as bad ones.
.proc FormatBadTracks
    mov si, [bp+FirstBadTrack]
    NextTrack:
    cmp si, [bp+BadTracksEnd]
    ja Return

    ; Bits 6 and 7: bad sectors and bad tracks.
    ss
    test byte [si], TRACK_BAD|SECTOR_BAD
    je Done
    mov al, [bp+SwitchesNow]
    and al, $30
    cmp al, $30
    je ChangeNumbers

    ; CH, CL and DH as <DiskServices> takes them.
    ss
    mov al, [si+TRACK_CYLINDER+1]
    mov cl, 6
    shl al, cl
    mov cl, al
    ss
    mov ch, [si+TRACK_CYLINDER]
    ss
    mov dh, [si+TRACK_HEAD]
    ss
    add cl, [si+TRACK_SECTOR]
    FormatTrack:
    mov dl, [bp+DriveNumber]
    or dl, $80
    mov ax, $0601
    int $13
    jae Done

    ; The error is in AH, but <ShowError> shows BH, so this shows 00.
    jmp ShowError
    Done:
    add si, 5
    jmps NextTrack
    Return:
    ret

    ; The user has typed the drive's real tracks, of 27 sectors. This finds the one of 17 that its first sector is in.
    ; When that is a track's last sector, it takes the next track.
    ChangeNumbers:
    mov cl, [bp+NewHeads]
    xor ch, ch
    push cx
    mov cl, [bp+RealHeads]
    xor ch, ch
    ss
    mov ax, [si+TRACK_CYLINDER]
    mul cx
    ss
    mov dl, [si+TRACK_HEAD]
    xor dh, dh
    add ax, dx
    mov cx, 27
    mul cx
    ss
    mov cl, [si+TRACK_SECTOR]
    add ax, cx
    mov cx, 17
    div cx
    pop cx
    push dx
    xor dx, dx
    div cx
    mov ch, al
    mov cl, 6
    shl ah, cl
    mov cl, ah
    mov dh, dl
    pop ax
    and al, al
    jne HaveSector
    inc al
    HaveSector:
    or cl, al
    jmps FormatTrack
.endproc

;; Asks once more, and formats the whole drive.
;; Out: carry = set when the user didn't want it
.proc FormatDrive
    mov ax, cs
    mov ds, ax
    mov dx, ConfirmText-ROM_BASE
    mov ah, 9
    int $21
    mov ax, [bp+Interleave]
    or al, al
    jne HaveInterleave
    mov al, 3
    HaveInterleave:
    and ah, 7
    push ax
    add ah, 'C'
    mov dl, ah
    mov ah, 2
    int $21
    mov dx, WithInterleaveText-ROM_BASE
    mov ah, 9
    int $21
    pop ax
    push ax

    ; The interleave in decimal digits.
    mov ah, al
    and al, $0F
    daa
    and ah, $F0
    je ShowInterleave
    add al, $16
    daa
    ShowInterleave:
    call ShowByte
    call WaitForAnswer
    push cs
    pop ds
    cmp al, 'y'
    je Go
    cmp al, 'Y'
    je Go
    pop ax
    stc
    ret
    Go:
    mov dx, FormattingText-ROM_BASE
    mov ah, 9
    int $21

    ; This is to give the controller's sector buffer 0s. But the segment of the address is 0, and not the stack's where
    ; the 0s are, so it gets the interrupt vectors that are there.
    mov ax, 0
    mov cx, 256
    mov di, Line
    cld
    rep
    stosw
    pop ax
    push ax
    mov dl, ah
    add dl, $80
    mov ah, $0F
    push es
    xor bx, bx
    mov es, bx
    mov bx, Line
    int $13
    pop es
    mov bh, ah
    jb Failed

    ; Function 7: from the first track on.
    pop ax
    mov dl, ah
    add dl, $80
    sub dh, dh
    push dx
    mov cx, 1
    mov ah, 7
    int $13
    mov bh, ah
    jb Failed
    pop ax
    ret
    Failed:
    pop ax
    ; Falls into <ShowError>.
.endproc

;; Shows the number of an error, and starts the machine again.
;; In: BH = the error
.proc ShowError
    mov dx, ErrorText-ROM_BASE
    mov sp, [bp+ProgramStack]
    mov ah, 9
    int $21
    mov al, bh
    call ShowByte
    mov dx, NewLineText-ROM_BASE
    jmp ShowAndRestart
.endproc

;; Asks for the drive and the interleave.
.proc AskForDrive
    ; A function that isn't there makes <DiskServices> leave the address of the controller's variables.
    mov dl, $80
    mov ah, $20
    int $13
    push ds
    xor ax, ax
    mov ds, ax
    mov si, [Command]
    pop ds
    call ReadSwitches
    mov [bp+SwitchesNow], al

    ; An interleave of 3, or 5 for tracks of 27 sectors.
    mov word [bp+Interleave], 3
    not al
    and al, $30
    je AskDrive
    mov word [bp+Interleave], 5
    AskDrive:
    mov dx, TitleText-ROM_BASE
    push cs
    pop ds
    mov ah, 9
    int $21
    mov dl, [bp+DriveNumber]
    add dl, 'C'
    mov ah, 2
    int $21
    mov dx, DriveText-ROM_BASE
    call ReadLine
    jcxz AskInterleave
    call StartLine
    call ReadDrive
    call ShowProblems
    jb AskDrive
    mov [bp+DriveNumber], bl
    AskInterleave:
    mov dx, InterleaveText-ROM_BASE
    push cs
    pop ds
    mov ah, 9
    int $21
    mov dl, [bp+Interleave]
    add dl, '0'
    mov ah, 2
    int $21
    mov dx, NewInterleaveText-ROM_BASE
    call ReadLine
    jcxz Return
    call StartLine
    call ReadInterleave
    call ShowProblems
    jb AskInterleave
    mov [bp+Interleave], bl
    Return:
    ret
.endproc

;; Asks for the drive's parameters, or takes them from the table.
.proc AskForParameters
    mov word [bp+CylinderLimit], 2048
    mov byte [bp+HeadLimit], 16

    ; Where the BIOS changes the addresses, only the table counts.
    mov al, [bp+SwitchesNow]
    not al
    and al, $30
    xor al, $10
    je HaveAnswer
    mov dx, OwnParametersText-ROM_BASE
    call AskYesOrNo
    mov al, OWN_PARAMETERS|MAY_SPLIT
    je HaveAnswer
    xor al, al
    HaveAnswer:
    and byte [bp+Answers], ~(OWN_PARAMETERS|MAY_SPLIT|HALF_CYLINDERS)&$FF
    or [bp+Answers], al
    test byte [bp+Answers], OWN_PARAMETERS
    jne Own
    call TakeFromTable
    jmps Split
    nop
    Own:
    call TakeFromTable
    call AskForOwn
    Split:
    mov word [bp+NewCylinders], 0
    call AskForSplit
    mov di, 0
    ss
    mov cx, [SplitCylinders]
    mov [bp+NewCylinders], cx
    ret
.endproc

;; Asks for the drive's cylinders, heads and so on until there is no mistake.
.proc AskForOwn
    mov dx, ParametersText-ROM_BASE
    call ReadLine
    jcxz Quit
    call ReadDriveLine
    jb AskForOwn
    mov ax, [bp+NewAllCylinders]
    ss
    mov [UnusedCylinders], ax
    ret
.endproc

;; Copies the drive's parameters from the table.
.proc TakeFromTable
    mov al, [bp+SwitchesNow]
    mov ah, al
    not ah
    and ah, $30
    mov si, WholeTrackDrives-ROM_BASE
    je HaveTable
    mov si, Drives-ROM_BASE
    HaveTable:
    test byte [bp+DriveNumber], 1
    je HaveSwitches
    shr al, 1
    shr al, 1
    HaveSwitches:
    and ax, 3
    mov cl, 4
    shl ax, cl
    cld
    add si, ax
    push ds
    push es
    mov ax, cs
    mov ds, ax
    mov ax, ss
    mov es, ax
    mov cx, 17
    mov di, NewCylinders
    rep
    movsb
    mov ax, [bp+NewAllCylinders]
    ss
    mov [SplitCylinders], ax
    pop es
    pop ds
    ret
.endproc

;; Ends the program, with nothing done.
.proc Quit
    mov dx, NothingDoneText-ROM_BASE
    xor ax, ax
    mov es, ax
    mov sp, [bp+ProgramStack]
    jmp ShowAndRestart
.endproc

;; Asks where to split the drive.
;; Out: SplitCylinders = the first part's cylinders
.proc AskForSplit
    mov ax, [bp+NewAllCylinders]
    ss
    mov [SplitCylinders], ax
    call CheckSplit
    jb AskForPart
    and byte [bp+Answers], ~MAY_SPLIT&$FF
    ret
.endproc

;; Asks if the drive is to be split, which only the first one can be, when its parameters are the user's.
;; Out: carry = set for yes
.proc CheckSplit
    test byte [bp+DriveNumber], 1
    jne AnswerNo
    test byte [bp+Answers], MAY_SPLIT
    je AnswerNo
    mov dx, SplitText-ROM_BASE
    call Ask
    cmp al, 'y'
    je AnswerYes
    cmp al, 'Y'
    je AnswerYes
    ; Falls into <AnswerNo>.
.endproc

;; Says no.
;; Out: carry = clear
.proc AnswerNo
    clc
    ret
.endproc

;; Asks for the cylinders of the parts until there is no mistake. After an empty line it asks the question of
;; <AskForSplit> again.
;; Out: SplitCylinders = the first part's cylinders
.proc AskForPart
    mov dx, PartsText-ROM_BASE
    call ReadLine
    jcxz AskForSplit
    call ReadSplit
    jb AskForPart
    ; Falls into <AnswerYes>.
.endproc

;; Says yes.
;; Out: carry = set
.proc AnswerYes
    stc
    ret
.endproc

;; Goes to a new line, and reads an answer.
;; Out: AL = its first character
.proc WaitForAnswer
    mov dx, NewLineText-ROM_BASE
    ; Falls into <Ask>.
.endproc

;; Asks a question.
;; In: DX = the offset of the question
;; Out: AL = the answer's first character
.proc Ask
    call ReadLine
    es
    mov al, [si]
    ret
.endproc

;; Asks a question for yes or no.
;; In: DX = the offset of the question
;; Out: zero = set for yes
.proc AskYesOrNo
    call Ask
    cmp al, 'y'
    je Return
    cmp al, 'Y'
    Return:
    ret
.endproc

;; Shows a text and reads a line.
;; In: DX = the text's offset
;; Out: SI = the line's first character, CX = its length
.proc ReadLine
    push cs
    pop ds
    mov ah, 9
    int $21
    ss
    mov byte [Line], 80
    push es
    pop ds
    mov dx, Line
    mov ah, $0A
    int $21
    mov si, LineText
    ss
    mov cl, [LineLength]
    xor ch, ch
    ret
.endproc
