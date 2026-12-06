; retrocore: style=strict
; COMMODORE 4040 DOS: COMMANDS

.scope Bam continued

;; TODO FRETS
;; Also: FRETS (D4040)
.proc MarkFree
    jsr SetPointer ; point bmpnt at bam
    jsr FindBit ; calc index into bam
    sec ; flag for no action
    bne Done ; free already
    lda (BamPointer),y ; not free, free it
    ora BitMasks,x
    sta (BamPointer),y
    ldy Temporary ; index to free sec cnt
    lda (BamPointer),y ; add one (c=1)
    adc #0
    sta (BamPointer),y

    ;; TODO FRERTS
    ;; Also: FRERTS (D4040)
    Done:
    rts
.endproc

.endscope

;; TODO SETLDS
;; Also: SETLDS (D4040)
.proc TurnOnActivityLed
    lda #$E7
    and Riot2PortB
    pha
    lda DriveNumber
    beq Drive0
    pla
    ora #LED_DRIVE1
    bne Store

    ;; TODO LEDS0
    ;; Also: LEDS0 (D4040)
    Drive0:
    pla
    ora #LED_DRIVE0

    ;; TODO LEDS1
    ;; Also: LEDS1 (D4040)
    Store:
    sta Riot2PortB
    rts
.endproc

.scope Errors continued

;; TODO ERROFF
;; Also: ERROFF (D4040)
.proc StopFlashing
    lda Riot2PortB
    and #$FF - LED_ERROR
    sta Riot2PortB
    rts
.endproc

.endscope

.scope Directory continued

;; TODO STDIR
;; Also: STDIR (D4040)
.proc StartListing
    lda #0
    sta SecondaryAddress
    lda #1 ; allocate chanl and 1 bufefer
    jsr Files::GetReadChannel
    lda #0
    jsr Files::SetPointer
    ldx Channel
    lda #0
    sta ChannelLastByte,x
    jsr Files::GetActiveBuffer
    tax
    lda DriveNumber
    sta LastJobs,x
    lda #1 ; put sal in buffer
    jsr Files::PutByte
    lda #4 ; put sah in buffer
    jsr Files::PutByte
    lda #1 ; insert fhoney links (0101)
    jsr Files::PutByte
    jsr Files::PutByte
    lda BlockTotal
    jsr Files::PutByte ; put in drvnum
    lda #0
    jsr Files::PutByte
    jsr PutLineText ; get disk name
    jsr Files::GetActiveBuffer
    asl a
    tax
    dec BufferPositions,x
    dec BufferPositions,x
    lda #0 ; end of this line
    jsr Files::PutByte

    ;; TODO DIR1
    ;; Also: DIR1 (D4040)
    FillBuffer:
    lda #1 ; insert fhoney links ($0101)
    jsr Files::PutByte
    jsr Files::PutByte
    jsr NextLine ; get #bufrs and file name
    bcc LastLine ; test if last entry
    lda BlockTotal
    jsr Files::PutByte
    lda BlockTotal + 1
    jsr Files::PutByte
    jsr PutLineText
    lda #0 ; end of entry
    jsr Files::PutByte
    bne FillBuffer

    ;; TODO DIR10
    ;; Also: DIR10 (D4040)
    BufferFull:
    jsr Files::GetActiveBuffer
    asl a
    tax
    lda #0
    sta BufferPositions,x
    lda #CHANNEL_TALK
    ldy Channel
    sta ListingActive
    sta ChannelStatus,y ; directory list buffer full
    lda DataByte
    rts

    ;; TODO DIR3
    ;; Also: DIR3 (D4040)
    LastLine:
    lda BlockTotal ; this is end of load
    jsr Files::PutByte
    lda BlockTotal + 1
    jsr Files::PutByte
    jsr PutLineText
    jsr Files::GetActiveBuffer
    asl a
    tax
    dec BufferPositions,x
    dec BufferPositions,x
    lda #0 ; end of listing (000)
    jsr Files::PutByte
    jsr Files::PutByte
    jsr Files::PutByte
    jsr Files::GetActiveBuffer
    asl a
    tay
    lda BufferPositions,y
    ldx Channel
    sta ChannelLastByte,x
    dec ChannelLastByte,x
    jmp BufferFull
.endproc

;; TODO MOVBUF
;; Also: MOVBUF (D4040)
.proc PutLineText
    ldy #0

    ;; TODO MOVB1
    ;; Also: MOVB1 (D4040)
    Loop:
    lda ListingLine,y
    jsr Files::PutByte
    iny
    cpy #27
    bne Loop
    rts
.endproc

;; TODO GETDIR
;; Also: GETDIR (D4040)
.proc NextListingByte
    jsr Files::GetByte
    beq BufferEnd
    rts

    ;; TODO GETD3
    ;; Also: GETD3 (D4040)
    BufferEnd:
    sta DataByte
    ldy Channel
    lda ChannelLastByte,y
    beq Refill
    lda #CHANNEL_TALK_LAST
    sta ChannelStatus,y
    lda DataByte
    rts

    ;; TODO GD1
    ;; Also: GD1 (D4040)
    Refill:
    .if REVISION = 1
    jmp StartListing::FillBuffer
    .else
    pha
    jsr StartListing::FillBuffer
    pla
    rts
    .endif
.endproc

.endscope

.scope Bam continued

;; TODO NUMFRE
;; Also: NUMFRE (D4040)
.proc CopyFreeBlocks
    ldx DriveNumber
    lda BamPages,x
    sta Temporary + 1
    ldy #4
    lda #0
    sta Temporary ; 0 low ptr
    tax ; 0 hi byte

    ;; TODO NUMF1
    ;; Also: NUMF1 (D4040)
    Add:
    clc
    adc (Temporary),y
    bcc NextTrack
    inx

    ;; TODO NUMF2
    ;; Also: NUMF2 (D4040)
    NextTrack:
    iny
    iny
    iny
    iny
    cpy #$48 ; dont count the dir
    beq NextTrack
    cpy #$90
    bne Add
    sta BlockTotal
    stx BlockTotal + 1
    rts
.endproc

.endscope

.scope Commands continued

;; TODO PARSXQ
;; Also: PARSXQ (D4040)
.proc Execute
    jsr Errors::SetOk
    lda SecondaryCommand
    bpl CommandChannel
    and #$F
    cmp #$F
    beq CommandChannel
    jmp Files::Open

    ;; TODO PS05
    ;; Also: PS05 (D4040)
    CommandChannel:
    jsr Prepare ; set variables,regs
    lda (CommandPointer),y
    sta Character
    ldx #COUNT - 1 ; search cmd table

    ;; TODO PS10
    ;; Also: PS10 (D4040)
    Search:
    lda CommandLetters,x
    cmp Character
    beq Found
    dex
    bpl Search
    lda #ERROR_INVALID_COMMAND ; no such cmd
    jmp Fail

    ;; TODO PS20
    ;; Also: PS20 (D4040)
    Found:
    stx CommandNumber ; x= cmd #
    cpx #FIRST_PARSED ; cmds not parsed
    bcc Dispatch
    jsr ParseNames ; set tables, pointers &patterns

    ;; TODO PS30
    ;; Also: PS30 (D4040)
    Dispatch:
    ldx CommandNumber
    lda CommandRoutinesLow,x
    sta Temporary
    lda CommandRoutinesHigh,x
    sta Temporary + 1
    jmp (Temporary) ; command table jump
.endproc

;; TODO ENDCMD
;; Also: ENDCMD (D4040)
.proc Finish
    lda ErrorFlash
    bne Fail
    ldy #0
    tya
    sty Track

    ;; TODO SCREND
    ;; Also: SCREND (D4040)
    Report:
    sty Sector ; scratch entry
    sty CommandPointer
    jsr Errors::SetMessage
    jsr Errors::StopFlashing
    lda DriveNumber
    sta LastDrive
    jsr ClearBuffer
    jmp Files::FreeInternalChannels ; free internal channel
.endproc

;; TODO CLRCB
;; Also: CLRCB (D4040)
.proc ClearBuffer
    ldy #COMMAND_LENGTH_MAX - 1
    lda #0

    ;; TODO CLRB2
    ;; Also: CLRB2 (D4040)
    Loop:
    sta CommandBuffer,y
    dey
    bpl Loop
    rts
.endproc

;; TODO CMDERR
;; Also: CMDERR (D4040)
.proc Fail
    ldy #0
    sty Track
    sty Sector
    jmp Errors::Abort
.endproc

;; TODO SIMPRS
;; Also: SIMPRS (D4040)
.proc ParseDriveOnly
    ldx #0 ; simple parser
    stx FileNameStart
    lda #':'
    jsr ScanFor
    beq ToFindDrive
    dey
    dey
    sty FileNameStart

    ;; TODO SP10
    ;; Also: SP10 (D4040)
    ToFindDrive:
    jmp FindDrive ; set drive #
.endproc

;; TODO PRSCLN
;; Also: PRSCLN (D4040)
.proc FindColon
    ldy #0
    ldx #0
    lda #':'
    jmp ScanFor ; find pos'n of ":"
.endproc

;; TODO TAGCMD
;; Also: TAGCMD (D4040)
.proc ParseNames
    jsr FindColon
    bne AfterColon

    ;; TODO TC25
    ;; Also: TC25 (D4040)
    NoName:
    lda #ERROR_NO_NAME ; none, no files
    jmp Fail

    ;; TODO TC30
    ;; Also: TC30 (D4040)
    AfterColon:
    dey
    dey
    sty FileNameStart ; ":"-1 starts fs1
    txa
    bne NoName ; err: "," before ":"

    ;; TODO TC35
    ;; Also: TC35 (D4040)
    Equals:
    lda #'=' ; search: "="
    jsr ScanFor
    txa ; ?file count= 1-1?
    beq FirstNames
    lda #%01000000 ; g1-bit

    ;; TODO TC40
    ;; Also: TC40 (D4040)
    FirstNames:
    ora #%00100001 ; e1,^e2-bits
    sta Structure ; fs structure
    inx
    stx FirstStreamEnd
    stx SecondStreamEnd ; init for no fs2
    lda PatternFlag
    beq SecondNames
    lda #%10000000 ; p1-bit
    ora Structure
    sta Structure
    lda #0
    sta PatternFlag ; clear pattern flag

    ;; TODO TC50
    ;; Also: TC50 (D4040)
    SecondNames:
    tya ; ptr to fs2
    beq Check ; fs2 not here
    sta FileNameStart,x
    lda FirstStreamEnd ; fs2 is here now,...
    sta SecondStreamStart ; ...now set f2 ptr
    lda #$8D ; find cr-shifted
    jsr ScanFor ; parse rest of cmd string
    inx ; advance filtbl ptr to end
    stx SecondStreamEnd ; save it
    dex ; restore for test
    lda PatternFlag ; save last pattern
    beq CountSecond ; ?any patterns?
    lda #%1000 ; yes, p2-bit

    ;; TODO TC60
    ;; Also: TC60 (D4040)
    CountSecond:
    cpx FirstStreamEnd ; ?f2cnt=f1cnt+1?
    beq SecondGiven
    ora #%0100 ; g2-bit

    ;; TODO TC70
    ;; Also: TC70 (D4040)
    SecondGiven:
    ora #%0011 ; e2-bit,^e2-bit
    eor Structure ; eor clears ^e2-bit
    sta Structure

    ;; TODO TC75
    ;; Also: TC75 (D4040)
    Check:
    lda Structure
    ldx CommandNumber
    and PATTERN_ORIGIN,x ; match cmd template
    bne BadSyntax
    rts

    ;; TODO TC80
    ;; Also: TC80 (D4040)
    BadSyntax:
    sta ErrorFlash ; **could be warning
    lda #ERROR_SYNTAX ; err: bad syntax
    jmp Fail
.endproc

;; TODO PARSE
;; Also: PARSE (D4040)
.proc ScanFor
    sta Character ; save var'bl char

    ;; TODO PR10
    ;; Also: PR10 (D4040)
    Next:
    cpy CommandLength ; stay in string
    bcs NotFound
    lda (CommandPointer),y ; match char
    iny
    cmp Character
    beq Found ; found char
    cmp #'*' ; match pattern chars
    beq Pattern
    cmp #'?'
    bne Comma

    ;; TODO PR20
    ;; Also: PR20 (D4040)
    Pattern:
    inc PatternFlag ; set pattern flag

    ;; TODO PR25
    ;; Also: PR25 (D4040)
    Comma:
    cmp #',' ; match file separator
    bne Next
    tya
    sta FileNameStart + 1,x ; put ptrs in table
    lda PatternFlag ; save pattern for ea file
    and #$7F
    beq NextName
    lda #$80 ; retain pattern presence...
    sta FileNameTrack,x
    sta PatternFlag ; ...but clear count

    ;; TODO PR28
    ;; Also: PR28 (D4040)
    NextName:
    inx
    cpx #FILE_NAME_COUNT - 1
    bcc Next ; no more than mxfils

    ;; TODO PR30
    ;; Also: PR30 (D4040)
    NotFound:
    ldy #0 ; y=0 (z=1)

    ;; TODO PR35
    ;; Also: PR35 (D4040)
    Found:
    lda CommandLength
    sta FileNameStart + 1,x
    lda PatternFlag
    and #$7F
    beq Return
    lda #$80
    sta FileNameTrack,x

    ;; TODO PR40
    ;; Also: PR40 (D4040)
    Return:
    tya ; z is set
    rts
.endproc

;; TODO CMDSET
;; Also: CMDSET (D4040)
.proc Prepare
    ldy BufferPositions + COMMAND_BUFFER_SLOT
    beq SetSize
    dey
    beq Whole
    lda CommandBuffer,y
    cmp #CARRIAGE_RETURN
    beq SetSize
    dey
    lda CommandBuffer,y
    cmp #CARRIAGE_RETURN
    beq SetSize
    iny

    ;; TODO CS07
    ;; Also: CS07 (D4040)
    Whole:
    iny

    ;; TODO CS08
    ;; Also: CS08 (D4040)
    SetSize:
    sty CommandLength ; set cmd string size
    cpy #COMMAND_LENGTH_MAX + 1
    ldy #$FF
    bcc ClearTables
    sty CommandNumber
    lda #ERROR_LINE_TOO_LONG ; long line error
    jmp Fail

    ;; TODO CMDRST
    ;; Also: CMDRST (D4040)
    ClearTables:
    ldy #0
    tya
    sta BufferPositions + COMMAND_BUFFER_SLOT
    sta RecordSize
    sta FileType
    sta MatchType
    sta NameIndex
    sta SecondStreamStart
    sta FirstStreamEnd
    sta SecondStreamEnd
    sta PatternFlag
    sta ErrorFlash
    ldx #FILE_NAME_COUNT

    ;; TODO CS10
    ;; Also: CS10 (D4040)
    ClearEntry:
    sta FileNameStart - 1,x
    sta FileNameEntry - 1,x
    sta FileNameDrive - 1,x
    sta FileNameTrack - 1,x
    sta FileNameSector - 1,x
    dex
    bne ClearEntry
    rts
.endproc

;; TODO ONEDRV
;; Also: ONEDRV (D4040)
.proc SetFirstDrive
    lda SecondStreamEnd
    sta FirstStreamEnd
    lda #1
    sta SecondStreamEnd
    sta SecondStreamStart
.endproc

;; TODO ALLDRS
;; Also: ALLDRS (D4040)
.proc SetDrives
    ldy LastDrive ; set up drive #'s...
    ldx #0 ; ...into file entry table...

    ;; TODO AD10
    ;; Also: AD10 (D4040)
    Next:
    stx NameIndex ; ...on sector ptr byte
    lda FileNameStart,x
    jsr DriveOfName
    ldx NameIndex
    sta FileNameStart,x ; incr ptr past ":"
    tya ; bits rep drives
    sta FileNameDrive,x ; bit7: default
    inx ; bit0: drive #
    cpx SecondStreamEnd
    bcc Next
    rts
.endproc

;; TODO SETDRV
;; Also: SETDRV (D4040)
.proc DriveOfName
    tax ; x= cmdbuf index
    lda #':'
    cmp CommandBuffer + 1,x ; for xxx:file
    beq Colon ; ^
    cmp CommandBuffer,x ; for xxx:file
    bne NoColon ; ^
    inx ; found ":", so...

    ;; TODO SD20
    ;; Also: SD20 (D4040)
    Default:
    tya ; drive= default

    ;; TODO SD22
    ;; Also: SD22 (D4040)
    Number:
    and #1 ; convert to numeric

    ;; TODO SD24
    ;; Also: SD24 (D4040)
    Return:
    tay ; restore drive
    txa ; a=index & xxxxfile
    rts ; ^

    ;; TODO SD40
    ;; Also: SD40 (D4040)
    Colon:
    lda CommandBuffer,x
    inx ; xxx:file
    inx ; --^
    cmp #'0' ; for xx0:file
    beq Number ; ^
    cmp #'1' ; for xx1:file
    beq Number ; ^
    bne Default ; cmd:file or xx,:file
    ;; TODO SD50
    ;; Also: SD50 (D4040)
    NoColon:
    tya ; for xxx,file or xx=file
    ora #$80 ; ^          ^
    and #$81 ; drive= -default
    bne Return ; finish testing
.endproc

;; TODO SETANY
;; Also: SETANY (D4040)
.proc FindDrive
    lda #0
    sta Structure
    ldy FileNameStart

    ;; TODO SA05
    ;; Also: SA05 (D4040)
    Try:
    lda (CommandPointer),y
    jsr DriveDigit
    bpl Found
    iny
    cpy CommandLength
    bcs Default
    ldy CommandLength
    dey
    bne Try

    ;; TODO SA10
    ;; Also: SA10 (D4040)
    Default:
    dec Structure
    lda LastDrive

    ;; TODO SA20
    ;; Also: SA20 (D4040)
    Found:
    and #1
    sta DriveNumber
    jmp TurnOnActivityLed
.endproc

.endscope

.scope Directory continued

;; TODO TOGDRV
;; Also: TOGDRV (D4040)
.proc ToggleDrive
    lda DriveNumber
    eor #1
    and #1
    sta DriveNumber
    rts
.endproc

.endscope

.scope Commands continued

;; TODO FS1SET
;; Also: FS1SET (D4040)
.proc TakeType
    ldy #0
    lda FirstStreamEnd
    cmp SecondStreamEnd
    beq Store
    dec SecondStreamEnd
    ldy SecondStreamEnd
    lda FileNameStart,y
    tay
    lda (CommandPointer),y
    ldy #TYPE_COUNT - 1

    ;; TODO FS10
    ;; Also: FS10 (D4040)
    Search:
    cmp TypeFirstLetters,y
    beq Store
    dey
    bne Search

    ;; TODO FS15
    ;; Also: FS15 (D4040)
    Store:
    tya
    asl a
    sta MatchType
    rts
.endproc

;; TODO TST0V1
;; Also: TST0V1 (D4040)
.proc DriveDigit
    cmp #'0'
    beq Mask
    cmp #'1'
    beq Mask
    ora #$80

    ;; TODO T0V1
    ;; Also: T0V1 (D4040)
    Mask:
    and #$81
    rts
.endproc

;; TODO AUTOIT
;; Also: AUTOIT (D4040)
.proc AutoInitialize
    ldx #$FF ; flag for error rtn
    stx JobErrorReturn
    jsr Bam::ReadDiskId ; .a=drvnum< >=error
    cmp #03 ; chk missing disk
    beq TbdCatid3

    ;; TODO CATID5
    ;; Also: CATID5 (D4040)
    TbdCatid5:
    cmp #2 ; chk for okay
    bcc TbdCatid4

    ;; TODO CATID2
    ;; Also: CATID2 (D4040)
    TbdCatid2:
    jmp Errors::JobError ; must be an error

    ;; TODO CATID3
    ;; Also: CATID3 (D4040)
    TbdCatid3:
    ldy DriveSearches ; chk for single
    beq TbdCatid2
    lda #0 ; only one good drive?
    sta DriveSearches
    .if REVISION = 1
    lda DriveNumber ; flip to chk other drv
    eor #1
    sta DriveNumber
    .else
    jsr Directory::ToggleDrive
    .endif
    jmp AutoInitialize

    ;; TODO CATID4
    ;; Also: CATID4 (D4040)
    TbdCatid4:
    txa ; x preserved
    asl a ; mult *8
    asl a
    asl a
    tay
    lda DriveNumber
    asl a
    tax
    lda JobHeaders,y ; chk disk id
    cmp DiskId,x ; against old id
    bne TbdCatid1
    lda JobHeaders + 1,y
    cmp DiskId + 1,x
    bne TbdCatid1
    lda JobNumber ; retrieve job
    jsr Jobs::SetHeader::ForBuffer ; so can set restore all
    rts ; same id

    ;; TODO CATID1
    ;; Also: CATID1 (D4040)
    TbdCatid1:
    jmp Bam::InitializeDrive ; diff so init
.endproc

.endscope

.scope Directory continued

;; TODO OPTSCH
;; Also: OPTSCH (D4040)
.proc ChooseDrives
    lda #0 ; determine optimal search
    sta Temporary ; init drive mask
    sta DriveSearchFlag
    pha
    ldx SecondStreamEnd

    ;; TODO OS10
    ;; Also: OS10 (D4040)
    NextName:
    pla
    ora Temporary
    pha
    lda #1
    sta Temporary
    dex
    bmi Choose
    lda FileNameDrive,x
    bpl DriveBit
    asl Temporary
    asl Temporary

    ;; TODO OS15
    ;; Also: OS15 (D4040)
    DriveBit:
    lsr a
    bcc NextName
    asl Temporary
    bne NextName ; (branch)

    ;; TODO OS30
    ;; Also: OS30 (D4040)
    Choose:
    pla
    tax
    lda SearchOrder - 1,x
    pha
    and #3
    sta DriveSearches
    pla
    asl a
    bpl FixedDrive
    lda FileNameDrive

    ;; TODO OS35
    ;; Also: OS35 (D4040)
    SetDrive:
    and #1
    sta DriveNumber
    lda Bam::AutoInitializeOff
    bne TbdOx0000
    jsr Commands::AutoInitialize
    lda DriveSearches
    beq TbdOx0000
    lda DriveNumber
    pha ; save drvnum
    .if REVISION = 1
    eor #1 ; flip drvnum
    sta DriveNumber
    .else
    jsr ToggleDrive
    .endif
    jsr Commands::AutoInitialize
    pla ; restore drvnum
    sta DriveNumber

    ;; TODO OX0000
    ;; Also: OX0000 (D4040)
    TbdOx0000:
    jmp TurnOnActivityLed

    ;; TODO OS40
    ;; Also: OS40 (D4040)
    FixedDrive:
    rol a
    jmp SetDrive
.endproc

;; TODO SCHTBL
;; Also: SCHTBL (D4040)
SearchOrder:
    .byte 0, $80, $41
    .byte 1, 1, 1, 1
    .byte $81, $81, $81, $81
    .byte $42, $42, $42, $42
;; TODO LOOKUP
;; Also: LOOKUP (D4040)
.proc FindAll
    jsr ChooseDrives

    ;; TODO LK05
    ;; Also: LK05 (D4040)
    SearchDrive:
    lda #0
    sta FreeEntryIndex
    jsr Search ; start search
    bne Compare

    ;; TODO LK10
    ;; Also: LK10 (D4040)
    NextDrive:
    dec DriveSearches
    bpl OtherDrive
    rts ; no more drive searches

    ;; TODO LK15
    ;; Also: LK15 (D4040)
    OtherDrive:
    lda #1 ; toggle drive #
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr TurnOnActivityLed ; turn on led
    beq SearchDrive ; (branch)
    bne SearchDrive

    ;; TODO LK20
    ;; Also: LK20 (D4040)
    NextEntry:
    jsr Search::Next ; find valid fn
    beq EndOfDirectory ; end of search

    ;; TODO LK25
    ;; Also: LK25 (D4040)
    Compare:
    jsr MatchEntry ; compare dir w/ table
    lda Found ; found flag
    beq NotAllFound ; all fn's not found, yet
    rts

    ;; TODO LK26
    ;; Also: LK26 (D4040)
    NotAllFound:
    lda EntryFound
    bmi NextEntry
    bpl Compare

    ;; TODO LK30
    ;; Also: LK30 (D4040)
    EndOfDirectory:
    lda Found
    beq NextDrive
    rts
.endproc

;; TODO FFRE
;; Also: FFRE (D4040)
.proc FindFile
    jsr Search::Again ; find file re-entry
    beq EndOfDirectory
    bne Compare

    ;; TODO FF15
    ;; Also: FF15 (D4040)
    OtherDrive:
    lda #1
    sta DriveSearchFlag
    jsr ToggleDrive
    jsr TurnOnActivityLed

    ;; TODO FFST
    ;; Also: FFST (D4040)
    First:
    lda #0 ; find file start entry
    sta FreeEntryIndex
    jsr Search
    bne Compare
    sta Found

    ;; TODO FF10
    ;; Also: FF10 (D4040)
    EndOfDirectory:
    lda Found
    bne Done
    dec DriveSearches
    bpl OtherDrive
    rts

    ;; TODO FNDFIL
    ;; Also: FNDFIL (D4040)
    Next:
    jsr Search::Next ; find file continuous...
    beq EndOfDirectory ; ... re-entry, no channel activity

    ;; TODO FF25
    ;; Also: FF25 (D4040)
    Compare:
    jsr MatchEntry ; compare file names
    ldx EntryFound
    bpl CheckType
    lda Found
    beq Next
    bne Done

    ;; TODO FF30
    ;; Also: FF30 (D4040)
    CheckType:
    lda MatchType
    beq Done ; no type restriction
    lda FileNameDrive,x
    and #$1E
    cmp MatchType
    bne Next

    ;; TODO FF40
    ;; Also: FF40 (D4040)
    Done:
    rts
.endproc

;; TODO COMPAR
;; Also: COMPAR (D4040)
.proc MatchEntry
    ldx #$FF
    stx EntryFound
    inx
    stx PatternFlag
    jsr NextUnfound
    beq CheckDrive

    ;; TODO CP02
    ;; Also: CP02 (D4040)
    Done:
    rts ; all are found

    ;; TODO CP05
    ;; Also: CP05 (D4040)
    NextName:
    jsr NextUnfound::Continue
    bne Done

    ;; TODO CP10
    ;; Also: CP10 (D4040)
    CheckDrive:
    lda DriveNumber
    eor FileNameDrive,x
    lsr a
    bcc CompareName ; right drive
    and #$40
    beq NextName ; no default
    lda #2
    cmp DriveSearches
    beq NextName ; don't use default

    ;; TODO CP20
    ;; Also: CP20 (D4040)
    CompareName:
    lda FileNameStart,x ; good drive match
    tax
    jsr Commands::FindNameEnd
    ldy #3
    jmp CheckPattern

    ;; TODO CP30
    ;; Also: CP30 (D4040)
    CompareCharacter:
    lda CommandBuffer,x
    cmp (BufferPointer),y
    beq NextCharacter ; chars are =
    cmp #'?'
    bne NextName ; no single pattern
    lda (BufferPointer),y
    cmp #$A0
    beq NextName ; end of filename

    ;; TODO CP32
    ;; Also: CP32 (D4040)
    NextCharacter:
    inx
    iny

    ;; TODO CP33
    ;; Also: CP33 (D4040)
    CheckPattern:
    cpx StringEnd
    bcs EndOfPattern ; end of pattern
    lda CommandBuffer,x
    cmp #'*'
    beq Matched ; star matches all
    bne CompareCharacter ; keep checking

    ;; TODO CP34
    ;; Also: CP34 (D4040)
    EndOfPattern:
    cpy #19
    bcs Matched ; end of filename
    lda (BufferPointer),y
    cmp #$A0
    bne NextName

    ;; TODO CP40
    ;; Also: CP40 (D4040)
    Matched:
    ldx SecondStreamStart ; filenames match
    stx EntryFound
    lda FileNameTrack,x ; store info in tables
    and #$80
    sta PatternFlag
    sta FileNameTrack,x
    lda EntryOffset
    and #$E0
    sta Temporary
    lda Sector
    ora Temporary
    sta FileNameEntry,x
    ldy #0
    lda (BufferPointer),y
    iny
    pha
    and #$40
    sta Temporary
    pla
    asl a
    and #$1E
    bcs StoreType
    ora #$20

    ;; TODO CP42
    ;; Also: CP42 (D4040)
    StoreType:
    ora Temporary
    sta Temporary
    lda #$80
    and FileNameDrive,x
    ora DriveNumber
    ora Temporary
    sta FileNameDrive,x
    lda (BufferPointer),y
    ora FileNameTrack,x
    sta FileNameTrack,x
    iny
    lda (BufferPointer),y
    sta FileNameSector,x
    lda RecordSize
    bne NextUnfound
    ldy #21
    lda (BufferPointer),y
    sta RecordSize
.endproc

;; TODO CP50
;; Also: CP50 (D4040)
;; Also: CMPCHK (D4040)
.proc NextUnfound
    lda #$FF
    sta Found
    lda SecondStreamEnd
    sta SecondStreamStart

    ;; TODO CC10
    ;; Also: CC10 (D4040)
    Continue:
    dec SecondStreamStart
    bpl Check
    rts ; table exhausted

    ;; TODO CC15
    ;; Also: CC15 (D4040)
    Check:
    ldx SecondStreamStart
    lda FileNameTrack,x
    bmi NotFound
    bne Continue

    ;; TODO CC20
    ;; Also: CC20 (D4040)
    NotFound:
    lda #0
    sta Found
    rts
.endproc

;; TODO SRCHST
;; Also: SRCHST (D4040)
.proc Search
    ldy #0 ; init deleted sector
    sty FreeEntrySector
    dey
    sty EntryFound
    lda #18 ; start search at beginning
    sta Track
    lda #1
    sta Sector
    sta LastBlock
    jsr Files::OpenInternalRead ; open internal read chnl

    ;; TODO SR10
    ;; Also: SR10 (D4040)
    NextBlock:
    lda LastBlock ; last buffer if 0
    bne ReadBlock
    rts ; (z=1)

    ;; TODO SR15
    ;; Also: SR15 (D4040)
    ReadBlock:
    lda #7
    sta EntriesLeft
    lda #0 ; read track #
    jsr Files::PeekByte
    sta LastBlock ; update end flag

    ;; TODO SR20
    ;; Also: SR20 (D4040)
    NextEntry:
    jsr Files::GetPointer
    dec EntriesLeft
    ldy #0
    lda (BufferPointer),y ; read file type
    bne InUse
    lda FreeEntrySector ; deleted entry found
    bne Next ; deleted entry already found
    jsr Files::GetChannelBlock ; get current sector
    lda Sector
    sta FreeEntrySector
    lda BufferPointer ; get current index
    ldx FreeEntryIndex ; bit1: want deleted entry
    sta FreeEntryIndex
    beq Next ; need valid entry
    rts ; (z=0)

    ;; TODO SR30
    ;; Also: SR30 (D4040)
    InUse:
    ldx #1
    cpx FreeEntryIndex ; ?looking for deleted?
    bne Found ; no!
    beq Next

    ;; TODO SRRE
    ;; Also: SRRE (D4040)
    Again:
    lda #18
    sta Track
    lda SearchSector
    sta Sector
    jsr Files::OpenInternalRead
    lda EntryOffset
    jsr Files::SetPointer

    ;; TODO SEARCH
    ;; Also: SEARCH (D4040)
    Next:
    lda #$FF
    sta EntryFound
    lda EntriesLeft ; adjust file count
    bmi EndOfBlock
    lda #32 ; incr by 32
    jsr Files::AdvancePointer
    jmp NextEntry

    ;; TODO SR40
    ;; Also: SR40 (D4040)
    EndOfBlock:
    jsr Files::FollowLink ; new buffer
    jmp NextBlock ; (branch)

    ;; TODO SR50
    ;; Also: SR50 (D4040)
    Found:
    lda BufferPointer ; found valid entry
    sta EntryOffset ; save index
    jsr Files::GetChannelBlock ; get sector
    lda Sector
    sta SearchSector
    rts ; (z=0)
.endproc

.endscope

.scope Commands continued

;; TODO TRNAME
;; Also: TRNAME (D4040)
.proc CopyName
    pha
    jsr FindNameEnd
    jsr CopyToBuffer
    pla
    sec
    sbc StringLength
    tax
    beq Return
    bcc Return
    lda #$A0

    ;; TODO TN10
    ;; Also: TN10 (D4040)
    Pad:
    sta (BufferPointer),y
    iny
    dex
    bne Pad

    ;; TODO TN20
    ;; Also: TN20 (D4040)
    Return:
    rts
.endproc

;; TODO TRCMBF
;; Also: TRCMBF (D4040)
.proc CopyToBuffer
    tya
    asl a
    tay
    lda BufferPositions,y
    sta BufferPointer
    lda BufferPositions + 1,y
    sta BufferPointer + 1
    ldy #0

    ;; TODO TR10
    ;; Also: TR10 (D4040)
    Loop:
    lda CommandBuffer,x
    sta (BufferPointer),y
    iny
    beq Return
    inx
    cpx StringEnd
    bcc Loop

    ;; TODO TR20
    ;; Also: TR20 (D4040)
    Return:
    rts
.endproc

;; TODO FNDLMT
;; Also: FNDLMT (D4040)
.proc FindNameEnd
    lda #0
    sta StringLength
    txa
    pha

    ;; TODO FL05
    ;; Also: FL05 (D4040)
    Next:
    lda CommandBuffer,x
    cmp #','
    beq Done
    cmp #'='
    beq Done
    inc StringLength
    inx
    lda #15
    cmp StringLength
    bcc Done
    cpx CommandLength
    bcc Next

    ;; TODO FL10
    ;; Also: FL10 (D4040)
    Done:
    stx StringEnd
    pla
    tax
    rts
.endproc

.endscope

.scope Directory continued

;; TODO GETNAM
;; Also: GETNAM (D4040)
.proc NextLine
    lda SecondaryAddress ; save variables
    pha
    lda Channel
    pha
    jsr BuildLine
    pla ; restore variables
    sta Channel
    pla
    sta SecondaryAddress
    rts
.endproc

;; TODO GNSUB
;; Also: GNSUB (D4040)
.proc BuildLine
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress
    jsr Files::FindReadChannel
    jsr Files::GetPointer
    lda EntryFound
    bpl More ; more files
    lda DriveSearchFlag
    bne Pending
    jsr FreeLine ; send blocks free
    clc ; (c=0): end
    jmp TbdGn45 ; terminate

    ;; TODO GN05
    ;; Also: GN05 (D4040)
    More:
    lda DriveSearchFlag ; (drvflg=0):
    beq Entry ; send file name

    ;; TODO GN050
    ;; Also: GN050 (D4040)
    Pending:
    dec DriveSearchFlag ; (drvflg=-1):new dir
    bne Header
    dec DriveSearchFlag ; (drvflg=-1):
    jsr ToggleDrive ; send blocks free
    jsr FreeLine
    sec
    jmp ToggleDrive

    ;; TODO GN051
    ;; Also: GN051 (D4040)
    Header:
    lda #0
    sta BlockTotal + 1
    sta DriveSearchFlag ; reset flag
    jsr HeaderLine
    sec
    rts

    ;; TODO GN10
    ;; Also: GN10 (D4040)
    Entry:
    ldx #BLOCK_COUNT_END ; set number blocks
    ldy #29 ; & adjust spacing
    lda (BufferPointer),y
    sta BlockTotal + 1
    beq Low
    ldx #BLOCK_COUNT_END - 2

    ;; TODO GN12
    ;; Also: GN12 (D4040)
    Low:
    dey
    lda (BufferPointer),y
    sta BlockTotal
    cpx #BLOCK_COUNT_END - 2
    beq Type
    cmp #10
    bcc Type
    dex
    cmp #100
    bcc Type
    dex

    ;; TODO GN14
    ;; Also: GN14 (D4040)
    Type:
    jsr BlankLine ; clear name buffer
    lda (BufferPointer),y ; set type chars
    pha
    asl a ; (used in bcs)
    bpl TypeLetters
    lda #'<'
    sta ListingLine + 1,x

    ;; TODO GN15
    ;; Also: GN15 (D4040)
    TypeLetters:
    pla
    and #$F
    tay
    lda TypeThirdLetters,y
    sta ListingLine,x
    dex
    lda TypeSecondLetters,y
    sta ListingLine,x
    dex
    lda TypeFirstLetters,y
    sta ListingLine,x
    dex
    dex
    bcs Name ; (from asl)
    lda #'*' ; file not closed
    sta ListingLine + 1,x

    ;; TODO GN20
    ;; Also: GN20 (D4040)
    Name:
    lda #$A0
    sta ListingLine,x
    dex
    ldy #18

    ;; TODO GN22
    ;; Also: GN22 (D4040)
    NameCharacters:
    lda (BufferPointer),y
    sta ListingLine,x
    dex
    dey
    cpy #3
    bcs NameCharacters
    lda #'"' ; send name in quotes
    sta ListingLine,x

    ;; TODO GN30
    ;; Also: GN30 (D4040)
    Quote:
    inx
    cpx #$20
    bcs CloseQuote
    lda ListingLine,x
    cmp #'"'
    beq CloseQuote
    cmp #$A0
    bne Quote

    ;; TODO GN35
    ;; Also: GN35 (D4040)
    CloseQuote:
    lda #'"'
    sta ListingLine,x

    ;; TODO GN37
    ;; Also: GN37 (D4040)
    Unshift:
    inx
    cpx #$20
    bcs NextEntry
    lda #$7F
    and ListingLine,x
    sta ListingLine,x
    bpl Unshift

    ;; TODO GN40
    ;; Also: GN40 (D4040)
    NextEntry:
    jsr FindFile::Next
    sec

    ;; TODO GN45
    ;; Also: GN45 (D4040)
    TbdGn45:
    rts
.endproc

;; TODO BLKNB
;; Also: BLKNB (D4040)
.proc BlankLine
    ldy #LISTING_TEXT_LENGTH ; blank nambuf
    lda #$20

    ;; TODO BLKNB1
    ;; Also: BLKNB1 (D4040)
    Loop:
    sta ListingLine - 1,y
    dey
    bne Loop
    rts
.endproc

;; TODO NEWDIR
;; Also: NEWDIR (D4040)
.proc HeaderLine
    jsr BlankLine
    lda #$FF
    sta Temporary
    ldx DriveNumber
    stx BlockTotal
    lda #0
    sta BlockTotal + 1
    lda BamPages,x
    sta BufferPointer + 1
    lda #$90
    sta BufferPointer
    ldy #22

    ;; TODO ND10
    ;; Also: ND10 (D4040)
    TbdNd10:
    lda (BufferPointer),y
    cmp #$A0
    bne Store
    lda #'1' ; version # 1
    .byte $2C

    ;; TODO ND15
    ;; Also: ND15 (D4040)
    Next:
    lda (BufferPointer),y
    cmp #$A0
    bne Store
    lda #$20

    ;; TODO ND20
    ;; Also: ND20 (D4040)
    Store:
    sta ListingLine + 2,y
    dey
    bpl Next
    lda #$12
    sta ListingLine
    lda #'"'
    sta ListingLine + 1
    sta ListingLine + 18
    lda #$20
    sta ListingLine + 19
    rts
.endproc

;; TODO MSGFRE
;; Also: MSGFRE (D4040)
.proc FreeLine
    jsr BlankLine
    ldy #BLOCKS_FREE_LENGTH - 1

    ;; TODO MSG1
    ;; Also: MSG1 (D4040)
    Loop:
    lda FreeText,y
    sta ListingLine,y
    dey
    bpl Loop
    jmp Bam::CopyFreeBlocks
.endproc

;; TODO FREMSG
;; Also: FREMSG (D4040)
FreeText:
    .byte "BLOCKS FREE."
.endscope

.scope Commands continued

;; TODO NEW
;; Also: NEW (D4040)
.proc New
    jsr SetFirstDrive
    lda FileNameDrive ; set up drive #
    bpl Drive
    lda #ERROR_INVALID_NAME
    jmp Fail

    ;; TODO N101
    ;; Also: N101 (D4040)
    Drive:
    and #1
    sta DriveNumber
    jsr TurnOnActivityLed
    jsr Bam::SetPointer
    lda DriveNumber
    asl a
    tax
    ldy FileNameStart + 1 ; get disk id
    cpy CommandLength ; ?is this new or clear?
    beq Clear ; end of cmd string
    lda CommandBuffer,y
    sta DiskId,x ; store in proper drive
    lda CommandBuffer + 1,y ; (y=0)
    sta DiskId + 1,x
    lda #1 ; ...in track, track=1
    sta Track
    jsr Format ; transfer format to ram
    jmp Build

    ;; TODO N108
    ;; Also: N108 (D4040)
    Clear:
    jsr Bam::InitializeDrive
    ldy #2
    lda (BamPointer),y ; use current version #
    cmp FormatType
    beq Build
    jmp Jobs::VersionError

    ;; TODO N110
    ;; Also: N110 (D4040)
    Build:
    lda #0
    tay

    ;; TODO N111
    ;; Also: N111 (D4040)
    TbdN111:
    sta (BamPointer),y ; clear buffer
    iny
    bne TbdN111
    lda DriveNumber
    clc
    adc #BAM_BUFFER ; buf #13 + drvnum
    sta JobNumber
    asl a
    tax
    lda #$90
    sta BufferPositions,x
    ldy #1
    sty Sector
    lda #$FF
    sta (BamPointer),y
    lda #18
    sta Track
    jsr Jobs::WriteTrackSector ; clear directory
    jsr Bam::BuildEmpty ; new bam
    ldy #2
    lda FormatType
    sta (BamPointer),y ; set version #
    jsr Bam::MarkUsed ; use 18.1
    dec Sector
    jsr Bam::MarkUsed ; use 18.0
    ldy JobNumber
    ldx FileNameStart
    lda #27
    jsr CopyName ; transfer cmd buf to buf0
    ldy #$12
    lda DriveNumber ; set up current i.d.
    asl a
    tax
    lda DiskId,x
    sta (BufferPointer),y
    iny
    lda DiskId + 1,x
    sta (BufferPointer),y
    iny
    iny
    lda #DOS_VERSION + $30
    sta (BufferPointer),y
    iny
    lda FormatType ; show ver #
    sta (BufferPointer),y
    jsr Jobs::WriteTrackSector ; write it out
    jmp Finish
.endproc

;; TODO SCRTCH
;; Also: SCRTCH (D4040)
.proc Scratch
    jsr TakeType ; set up for 1 stream
    jsr SetDrives
    jsr Directory::ChooseDrives
    lda #0
    sta Work0 ; used as file count
    jsr Directory::FindFile::First
    bmi Done

    ;; TODO SC15
    ;; Also: SC15 (D4040)
    Match:
    jsr Files::TestEntryOpen ; is it active ?
    bcc NextMatch ; yes - dont scratch
    ldy #0
    lda (BufferPointer),y
    and #$40 ; lock bit
    bne NextMatch ; it's locked
    jsr Directory::DeleteEntry ; delete directory
    ldy #19 ; is this a relative ?
    lda (BufferPointer),y ; has a ss ?
    beq Chain ; no
    sta Track ; yes - save track
    iny
    lda (BufferPointer),y ; get sector
    sta Sector
    jsr Bam::FreeChain ; delete by links

    ;; TODO SC17
    ;; Also: SC17 (D4040)
    Chain:
    ldx EntryFound
    lda #$20
    and FileNameDrive,x
    bne Count ; created, not closed
    lda FileNameTrack,x ; delete by links
    and #$7F
    sta Track
    lda FileNameSector,x
    sta Sector
    jsr Bam::FreeChain

    ;; TODO SC20
    ;; Also: SC20 (D4040)
    Count:
    inc Work0

    ;; TODO SC25
    ;; Also: SC25 (D4040)
    NextMatch:
    jsr Directory::FindFile
    bpl Match

    ;; TODO SC30
    ;; Also: SC30 (D4040)
    Done:
    lda Work0 ; finished, set
    sta Track ; file count
    lda #1
    ldy #0
    jmp Finish::Report ; end of scratch
.endproc

.endscope

.scope Bam continued

;; TODO DELFIL
;; Also: DELFIL (D4040)
.proc FreeChain
    jsr MarkFree ; delete file by links
    jsr Files::OpenInternalRead ; update bam

    ;; TODO DEL2
    ;; Also: DEL2 (D4040)
    Next:
    lda #0
    jsr Files::SetPointer
    jsr Files::ReadByte
    sta Track
    jsr Files::ReadByte
    sta Sector
    lda Track
    bne FreeNext
    jsr WriteForChannel
    jmp Files::FreeChannel

    ;; TODO DEL1
    ;; Also: DEL1 (D4040)
    FreeNext:
    jsr MarkFree
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Directory continued

;; TODO DELDIR
;; Also: DELDIR (D4040)
.proc DeleteEntry
    ldy #0 ; delete dir entry
    tya
    sta (BufferPointer),y
    jsr Files::WriteBuffer
    jmp Jobs::Wait
.endproc

.endscope

.scope Commands continued

;; TODO DUPLCT
;; Also: DUPLCT (D4040)
.proc Duplicate
    jsr ParseEquals
    lda FileNameDrive + 1
    sta DriveNumber
    lda #LED_DRIVE0 + LED_DRIVE1
    ora Riot2PortB
    sta Riot2PortB
    jsr Bam::InitializeDrive ; init src
    jsr Bam::SetPointer
    ldy #2
    lda (BamPointer),y
    cmp FormatType
    beq TbdDup1
    jmp Jobs::VersionError

    ;; TODO DUP1
    ;; Also: DUP1 (D4040)
    TbdDup1:
    jsr Directory::ToggleDrive
    asl a
    tay
    eor #2
    tax
    lda DiskId,x
    sta DiskId,y
    lda DiskId + 1,x
    sta DiskId + 1,y
    jsr Bam::SetPointer
    ldy #2
    lda FormatType
    sta (BamPointer),y
    jsr Files::FreeDriveChannels
    lda #1
    sta Track
    jsr Format ; format dst drive

    ;; TODO CPYD1
    ;; Also: CPYD1 (D4040)
    TbdCpyd1:
    lda Track
    jsr SectorsOnTrack
    sta Sector
    dec Sector
    jsr CopyTrack ; copy one track
    inc Track
    lda Track
    cmp #TrackLimit
    bne TbdCpyd1
    jsr Bam::InitializeDrive
    jmp Finish
.endproc

;; TODO CPYTRK
;; Also: CPYTRK (D4040)
.proc CopyTrack
    jsr SetCopyHeaders
    jsr ReadCopyBlocks ; read 10 sectors
    jsr WriteCopyBlocks ; write 10 sectors
    lda Sector
    bpl CopyTrack
    rts
.endproc

;; TODO SETRH
;; Also: SETRH (D4040)
.proc SetCopyHeaders
    lda DriveNumber
    eor #1
    sta JobCommand

    ;; TODO SETR5
    ;; Also: SETR5 (D4040)
    TbdSetr5:
    lda #10
    sta Temporary + 2

    ;; TODO SETR3
    ;; Also: SETR3 (D4040)
    TbdSetr3:
    lda Temporary + 2
    jsr Jobs::SetHeader::ForBuffer
    dec Sector
    bmi TbdSetr6
    dec Temporary + 2
    bpl TbdSetr3
    inc Temporary + 2

    ;; TODO SETR6
    ;; Also: SETR6 (D4040)
    TbdSetr6:
    rts
.endproc

;; TODO READS
;; Also: READS (D4040)
.proc ReadCopyBlocks
    lda JobCommand
    ora #JOB_READ
    sta JobCommand
    ldx Temporary + 2

    ;; TODO READS1
    ;; Also: READS1 (D4040)
    TbdReads1:
    lda JobCommand
    jsr Jobs::Start
    cpx #10
    beq TbdReads8
    inx
    bne TbdReads1

    ;; TODO READS8
    ;; Also: READS8 (D4040)
    TbdReads8:
    ldx Temporary + 2

    ;; TODO READS3
    ;; Also: READS3 (D4040)
    TbdReads3:
    jsr Jobs::Wait

    ;; TODO READ10
    ;; Also: READ10 (D4040)
    TbdRead10:
    cpx #10
    beq TbdRead15
    inx
    bne TbdReads3

    ;; TODO READ15
    ;; Also: READ15 (D4040)
    TbdRead15:
    rts
.endproc

;; TODO WRITES
;; Also: WRITES (D4040)
.proc WriteCopyBlocks
    lda #JOB_WRITE
    ora DriveNumber
    sta JobCommand
    ldx Temporary + 2

    ;; TODO WRIT0
    ;; Also: WRIT0 (D4040)
    TbdWrit0:
    jsr Jobs::Start

    ;; TODO WRIT30
    ;; Also: WRIT30 (D4040)
    TbdWrit30:
    cpx #10
    beq TbdWrit5
    inx
    bne TbdWrit0

    ;; TODO WRIT5
    ;; Also: WRIT5 (D4040)
    TbdWrit5:
    ldx Temporary + 2

    ;; TODO WRIT10
    ;; Also: WRIT10 (D4040)
    TbdWrit10:
    jsr Jobs::Wait

    ;; TODO WRIT15
    ;; Also: WRIT15 (D4040)
    TbdWrit15:
    cpx #10
    beq TbdWrit20
    inx
    bne TbdWrit10

    ;; TODO WRIT20
    ;; Also: WRIT20 (D4040)
    TbdWrit20:
    rts
.endproc

;; TODO FORMAT
;; Also: FORMAT (D4040)
.proc Format
    ldy #0

    ;; TODO FMT102
    ;; Also: FMT102 (D4040)
    TbdFmt102:
    lda FormatCode,y
    sta Buffers,y
    lda FormatCode + 256,y
    sta Buffers + 256,y
    lda FormatCode + 512,y
    sta Buffers + 512,y
    iny
    bne TbdFmt102
    lda #0
    jsr Jobs::SetHeader::ForBuffer
    lda DriveNumber
    ora #JOB_EXECUTE
    sta JobQueue

    ;; TODO FMT105
    ;; Also: FMT105 (D4040)
    Wait:
    lda JobQueue
    bmi Wait
    cmp #1
    beq Return
    lda #3
    ldx #0
    jmp Errors::JobError

    ;; TODO FMT110
    ;; Also: FMT110 (D4040)
    Return:
    rts
.endproc

;; TODO DSKCPY
;; Also: DSKCPY (D4040)
.proc Copy
    jsr FindColon ; find ":"
    bne Parse
    jsr ParseEquals
    lda #'*' ; cpy all
    ldx #39 ; put at buffer end
    stx FileNameStart + 1
    sta CommandBuffer,x ; place *
    inx
    stx CommandLength
    ldx #1 ; set up cnt's
    stx FirstStreamEnd
    inx
    stx SecondStreamEnd
    jmp CopyAllFiles::FirstFile ; enter routine

    ;; TODO DX0000
    ;; Also: DX0000 (D4040)
    Parse:
    jsr ParseNames::AfterColon ; normal parse

    ;; TODO DX0005
    ;; Also: DX0005 (D4040)
    TbdDx0005:
    jsr SetDrives ; put drv's in filtbl
    lda Structure ; get parse image
    and #%01010101 ; val for patt copy
    bne NoPatterns ; must be concat or normal
    ldx FileNameStart ; chk for *
    lda CommandBuffer,x
    cmp #'*'
    bne NoPatterns
    ldx #1 ; set cnt's
    stx FirstStreamEnd
    inx
    stx SecondStreamEnd
    jmp CopyAllFiles ; go copy

    ;; TODO DX0010
    ;; Also: DX0010 (D4040)
    BadSyntax:
    lda #ERROR_SYNTAX ; syntax error
    jmp Fail

    ;; TODO DX0020
    ;; Also: DX0020 (D4040)
    NoPatterns:
    lda Structure ; chk for normal
    and #%11011001
    bne BadSyntax
    jmp CopyFiles
.endproc

;; TODO PRSEQ
;; Also: PRSEQ (D4040)
.proc ParseEquals
    lda #'=' ; special case
    jsr ScanFor
    bne TbdX0020

    ;; TODO X0015
    ;; Also: X0015 (D4040)
    TbdX0015:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; TODO X0020
    ;; Also: X0020 (D4040)
    TbdX0020:
    lda CommandBuffer,y
    jsr DriveDigit
    bmi TbdX0015
    sta FileNameDrive + 1 ; src drv
    dey
    dey
    lda CommandBuffer,y
    jsr DriveDigit
    bmi TbdX0015
    cmp FileNameDrive + 1 ; cannot be equal
    beq TbdX0015
    sta FileNameDrive ; dest drv
    rts
.endproc

;; TODO CPYDTD
;; Also: CPYDTD (D4040)
.proc CopyAllFiles
    lda FileNameStart + 1 ; save in temp
    sta Temporary
    ldy #40 ; 40 char buffer
    ldx CommandLength ; prep to move
    sty CommandLength ; end of filename2

    ;; TODO MOVLP1
    ;; Also: MOVLP1 (D4040)
    TbdMovlp1:
    dey
    dex
    lda CommandBuffer,x ; mov fn lifo
    sta CommandBuffer,y
    cpx Temporary ; actual f2 val
    bne TbdMovlp1
    sty FileNameStart + 1 ; pointer to f2

    ;; TODO MOVLP2
    ;; Also: MOVLP2 (D4040)
    FirstFile:
    jsr Directory::ChooseDrives
    jsr SetUpCopyAll ; setup first pass
    jsr Directory::FindFile::First ; first match
    bpl TbdFixit ; entry found?
    bmi TbdEndit ; no

    ;; TODO EXLP0
    ;; Also: EXLP0 (D4040)
    NextFile:
    pla ; pull needed vars
    sta Directory::SearchSector
    pla
    sta FileNameStart + 1
    pla
    sta Directory::LastBlock
    pla
    sta Directory::EntriesLeft
    pla
    sta EntryOffset
    pla
    sta Directory::Found
    pla
    sta FreeEntryIndex
    pla
    sta Directory::DriveSearchFlag

    ;; TODO EXLP1
    ;; Also: EXLP1 (D4040)
    TbdExlp1:
    jsr SetUpCopyAll ; set up vars
    jsr Directory::FindFile ; next match
    bpl TbdFixit ; found one?

    ;; TODO ENDIT
    ;; Also: ENDIT (D4040)
    TbdEndit:
    jmp Finish ; no! so bye

    ;; TODO FIXIT
    ;; Also: FIXIT (D4040)
    TbdFixit:
    lda Directory::DriveSearchFlag ; push needed vars
    pha
    lda FreeEntryIndex
    pha
    lda Directory::Found
    pha
    lda EntryOffset
    pha
    lda Directory::EntriesLeft
    pha
    lda Directory::LastBlock
    pha
    lda FileNameStart + 1
    pha
    lda Directory::SearchSector
    pha

    ;; TODO EXLP2
    ;; Also: EXLP2 (D4040)
    TbdExlp2:
    jsr CopyEntryName ; transfer name
    lda #1 ; fake out lookup
    sta FirstStreamEnd
    sta SecondStreamEnd
    jsr Directory::FindAll
    lda #1
    sta FirstStreamEnd
    lda #2 ; real
    sta SecondStreamEnd
    jsr CreateCopy ; copy it
    jmp NextFile ; next one folks
.endproc

;; TODO TRFNME
;; Also: TRFNME (D4040)
.proc CopyEntryName
    ldy #3 ; both indexes
    sty FileNameStart ; begining of filename1

    ;; TODO TRF0
    ;; Also: TRF0 (D4040)
    TbdTrf0:
    lda (BufferPointer),y ; move it
    sta CommandBuffer,y
    iny
    cpy #19 ; all 16 chars passed?
    bne TbdTrf0
    rts
.endproc

;; TODO PUPS1
;; Also: PUPS1 (D4040)
.proc SetUpCopyAll
    lda #0
    .if REVISION = 2
    sta RecordSize
    .endif
    sta DriveSearches
    sta FileNameTrack
    sta FileNameTrack + 1
    lda FileNameDrive + 1 ; get drive number
    and #1 ; only
    sta DriveNumber
    ora #1
    sta FreeEntrySector ; nonzero
    lda FileNameStart + 1 ; fn1=fn2
    sta FileNameStart
    rts
.endproc

;; TODO COPY
;; Also: COPY (D4040)
.proc CopyFiles
    jsr Directory::FindAll ; look ip all files
    lda SecondStreamEnd
    cmp #3
    bcc ToNew
    lda FileNameDrive
    cmp FileNameDrive + 1
    bne ToNew
    lda FileNameEntry
    cmp FileNameEntry + 1
    bne ToNew
    jsr CheckSources ; concat
    lda #1
    sta SecondStreamStart
    jsr OpenSource
    jsr Files::ChannelType
    beq Mismatch
    cmp #TYPE_PROGRAM
    bne Append

    ;; TODO COP01
    ;; Also: COP01 (D4040)
    Mismatch:
    lda #ERROR_FILE_TYPE_MISMATCH
    jsr Fail

    ;; TODO COP05
    ;; Also: COP05 (D4040)
    Append:
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    lda SecondaryChannels + INTERNAL_READ_SECONDARY
    sta SecondaryChannels + INTERNAL_WRITE_SECONDARY
    lda #$FF
    sta SecondaryChannels + INTERNAL_READ_SECONDARY
    jsr Files::Append
    ldx #2
    jsr CreateCopy::CopySources
    jmp Finish

    ;; TODO COP10
    ;; Also: COP10 (D4040)
    ToNew:
    jsr CreateCopy
    jmp Finish
.endproc

;; TODO CY
;; Also: CY (D4040)
.proc CreateCopy
    jsr CheckFiles ; check files for existence
    lda FileNameDrive
    and #1
    sta DriveNumber
    jsr Files::OpenInternalWrite ; open internal write chnl
    jsr Directory::AddEntry ; add to directory
    ldx FirstStreamEnd

    ;; TODO CY10
    ;; Also: CY10 (D4040)
    CopySources:
    stx SecondStreamStart ; set up read file
    jsr OpenSource
    lda #CHANNEL_MORE
    sta MoreBytes
    jmp NextByte

    ;; TODO CY15
    ;; Also: CY15 (D4040)
    Put:
    jsr Files::AcceptInternalByte

    ;; TODO CY20
    ;; Also: CY20 (D4040)
    NextByte:
    jsr GetInternalByte
    lda #RELATIVE_LAST_RECORD
    jsr Files::TestFlag
    beq Put
    jsr Files::ChannelType
    beq NextFile
    jsr Files::AcceptInternalByte

    ;; TODO CY30
    ;; Also: CY30 (D4040)
    NextFile:
    ldx SecondStreamStart
    inx
    cpx SecondStreamEnd
    bcc CopySources ; more files to copy
    lda #INTERNAL_WRITE_SECONDARY
    sta SecondaryAddress
    jmp Files::CloseChannel ; close copy channel, file
.endproc

;; TODO OPIRFL
;; Also: OPIRFL (D4040)
.proc OpenSource
    ldx SecondStreamStart
    lda FileNameDrive,x
    and #1
    sta DriveNumber
    lda #18
    sta Track
    lda FileNameEntry,x
    and #$1F
    sta Sector
    jsr Files::OpenInternalRead
    ldx SecondStreamStart
    lda FileNameEntry,x
    and #$E0
    ora #2
    jsr Files::SetPointer
    ldx SecondStreamStart
    lda FileNameDrive,x
    and #TYPE_MASK
    lsr a
    sta FileType
    lda #0
    sta RecordSize
    jsr Files::OpenRead
    ldy #1
    jsr Files::ChannelType
    beq SetPointer
    iny

    ;; TODO OPIR10
    ;; Also: OPIR10 (D4040)
    SetPointer:
    tya
    jmp Files::SetPointer
.endproc

;; TODO GIBYTE
;; Also: GIBYTE (D4040)
.proc GetInternalByte
    lda #INTERNAL_READ_SECONDARY
    sta SecondaryAddress

    ;; TODO GCBYTE
    ;; Also: GCBYTE (D4040)
    AnyChannel:
    jsr Files::ReadChannelByte
    sta DataByte
    ldx Channel
    lda ChannelStatus,x
    and #CHANNEL_MORE
    sta MoreBytes
    bne Return
    jsr Files::ChannelType
    beq Return
    lda #RELATIVE_LAST_RECORD
    jsr Files::SetFlag

    ;; TODO GIB20
    ;; Also: GIB20 (D4040)
    Return:
    rts
.endproc

;; TODO RENAME
;; Also: RENAME (D4040)
.proc Rename
    jsr SetDrives ; set both drive #'s
    lda FileNameDrive + 1
    and #1
    sta FileNameDrive + 1
    cmp FileNameDrive
    beq LookUp ; same drive #'s
    ora #$80 ; check both drives for name

    ;; TODO RN10
    ;; Also: RN10 (D4040)
    LookUp:
    sta FileNameDrive
    jsr Directory::FindAll ; look up both names
    jsr CheckFiles ; check for existence
    lda FileNameDrive + 1
    and #1
    sta DriveNumber
    lda FileNameEntry + 1
    pha
    and #$1F
    sta Sector
    jsr Files::ReadBlock ; read directory sector
    jsr Jobs::Wait
    pla
    and #$E0 ; set sector index
    ora #5 ; ...+5
    jsr Files::SetPointer
    jsr Files::GetActiveBuffer
    tay
    ldx FileNameStart
    lda #16
    jsr CopyName ; transfer name
    jsr Files::WriteBuffer ; write sector out
    jsr Jobs::Wait
    jmp Finish
.endproc

;; TODO CHKIN
;; Also: CHKIN (D4040)
.proc CheckSources
    lda FileNameDrive + 1 ; 1st file bears type
    and #TYPE_MASK
    lsr a
    sta FileType
    ldx SecondStreamEnd

    ;; TODO CK10
    ;; Also: CK10 (D4040)
    Next:
    dex
    cpx FirstStreamEnd
    bcc Return
    lda FileNameTrack,x
    and #$7F
    bne Next
    lda #ERROR_FILE_NOT_FOUND ; input file not found
    jmp Fail

    ;; TODO CK20
    ;; Also: CK20 (D4040)
    Return:
    rts
.endproc

;; TODO CHKIO
;; Also: CHKIO (D4040)
.proc CheckFiles
    jsr CheckSources

    ;; TODO CK25
    ;; Also: CK25 (D4040)
    Test:
    lda FileNameTrack,x
    and #$7F
    beq Next
    lda #ERROR_FILE_EXISTS
    jmp Fail

    ;; TODO CK30
    ;; Also: CK30 (D4040)
    Next:
    dex
    bpl Test
    rts
.endproc

.endscope

.scope Directory continued

;; TODO VERDIR
;; Also: VERDIR (D4040)
;; Also: VALDAT (D4040)
.proc Validate
    jsr Commands::ParseDriveOnly ; extract drive #
    jsr Bam::InitializeDrive ; init the drive for name, id
    jsr Bam::SetPointerAndBuildEmpty ; set new bam
    lda #0
    sta FreeEntryIndex
    jsr Search ; search for first file
    bne CheckEntry ; found one

    ;; TODO VD10
    ;; Also: VD10 (D4040)
    Finish:
    lda #0 ; set directory sectors...
    sta Sector ; ...in bam
    lda #18
    sta Track
    jsr MarkFileBlocks
    lda DriveNumber
    jsr Bam::WriteForChannel::TbdMo10 ; write out bam
    jmp Commands::Finish

    ;; TODO VD15
    ;; Also: VD15 (D4040)
    ClosedFile:
    iny
    lda (BufferPointer),y
    pha ; save track
    iny
    lda (BufferPointer),y
    pha ; save sector
    ldy #19 ; get ss track
    lda (BufferPointer),y ; is this relative ?
    beq DataBlocks ; no
    sta Track ; yes - save track
    iny
    lda (BufferPointer),y ; get ss sector
    sta Sector
    jsr MarkFileBlocks ; validate ss by links

    ;; TODO VD17
    ;; Also: VD17 (D4040)
    DataBlocks:
    pla
    sta Sector ; now do data blocks
    pla
    sta Track
    jsr MarkFileBlocks ; set bit used in bam

    ;; TODO VD20
    ;; Also: VD20 (D4040)
    NextFile:
    jsr Search::Again ; search for more
    beq Finish ; no more files

    ;; TODO VD25
    ;; Also: VD25 (D4040)
    CheckEntry:
    ldy #0
    lda (BufferPointer),y
    bmi ClosedFile
    jsr DeleteEntry ; not closed delete dir
    jmp NextFile
.endproc

;; TODO MRKBAM
;; Also: MRKBAM (D4040)
.proc MarkFileBlocks
    jsr Bam::SetPointer
    jsr Bam::MarkUsed
    jsr Files::OpenInternalRead

    ;; TODO MRK2
    ;; Also: MRK2 (D4040)
    Next:
    lda #0
    jsr Files::SetPointer
    jsr Files::GetByte
    sta Track
    jsr Files::GetByte
    sta Sector
    lda Track
    bne Mark
    jmp Files::FreeChannel

    ;; TODO MRK1
    ;; Also: MRK1 (D4040)
    Mark:
    jsr Bam::MarkUsed
    jsr Files::FollowLink
    jmp Next
.endproc

.endscope

.scope Bam continued

;; TODO NEWMPV
;; Also: NEWMPV (D4040)
.proc SetPointerAndBuildEmpty
    jsr SetPointer
.endproc

;; TODO NEWMAP
;; Also: NEWMAP (D4040)
.proc BuildEmpty
    ldy #0
    lda #18 ; set link to 18.1
    sta (BamPointer),y
    iny
    tya
    sta (BamPointer),y
    iny
    iny
    iny ; .y=4

    ;; TODO NM10
    ;; Also: NM10 (D4040)
    NextTrack:
    lda #0 ; clear track map
    sta Temporary
    sta Temporary1
    sta Temporary2
    tya
    lsr a
    lsr a ; .a=track #
    jsr SectorsOnTrack
    sta (BamPointer),y
    iny
    tax

    ;; TODO NM20
    ;; Also: NM20 (D4040)
    SetBits:
    sec ; set map bits
    rol Temporary
    rol Temporary1
    rol Temporary2
    dex
    bne SetBits

    ;; TODO NM30
    ;; Also: NM30 (D4040)
    StoreBits:
    lda Temporary,x
    sta (BamPointer),y
    iny
    inx
    cpx #3
    bcc StoreBits
    cpy #$90 ; end of bam
    bcc NextTrack
    rts
.endproc

.endscope

;; TODO ECHKSM
;; Also: ECHKSM (D4040)
MiddleRomChecksum:
    .if REVISION = 1
    .byte $47
    .else
    .byte $45
    .endif

.scope Commands continued

;; TODO MEM
;; Also: MEM (D4040)
.proc Memory
    lda CommandBuffer + 1
    cmp #'-'
    bne BadSyntax
    lda CommandBuffer + 3 ; set address in temp
    sta Temporary
    lda CommandBuffer + 4
    sta Temporary + 1
    ldy #0
    lda CommandBuffer + 2
    cmp #'W'
    beq Write ; write
    cmp #'R'
    beq Read ; read
    cmp #'E'
    bne BadSyntax ; error

    ;; TODO MEMEX
    ;; Also: MEMEX (D4040)
    TbdMemex:
    jmp (Temporary)

    ;; TODO MEMRD
    ;; Also: MEMRD (D4040)
    Read:
    lda (Temporary),y
    sta DataByte
    lda CommandLength
    cmp #6
    bcc OneByte
    ldx CommandBuffer + 5
    dex
    beq OneByte
    txa
    clc
    adc Temporary
    inc Temporary
    sta ChannelLastByte + MESSAGE_CHANNEL
    lda Temporary
    sta CommandPointer + 2
    lda Temporary + 1
    sta CommandPointer + 3
    jmp Files::NextByte::ErrorReady

    ;; TODO M30
    ;; Also: M30 (D4040)
    OneByte:
    jsr Files::FindReadChannel
    jmp Files::NextByte::ErrorEnd

    ;; TODO MEMERR
    ;; Also: MEMERR (D4040)
    BadSyntax:
    lda #ERROR_INVALID_COMMAND ; bad command
    jmp Fail

    ;; TODO MEMWRT
    ;; Also: MEMWRT (D4040)
    ;; Also: M10 (D4040)
    Write:
    lda CommandBuffer + 6,y
    sta (Temporary),y ; transfer from cmdbuf
    iny
    cpy CommandBuffer + 5 ; # of bytes to write
    bcc Write
    rts
.endproc

;; TODO USER
;; Also: USER (D4040)
.proc User
    ldy CommandBuffer + 1
    cpy #'0'
    bne Run ; 0 resets pntr

    ;; TODO USRINT
    ;; Also: USRINT (D4040)
    Reset:
    lda #<UserCommandVectors ; set default block add
    sta UserVectorsPointer
    lda #>UserCommandVectors
    sta UserVectorsPointer + 1
    rts

    ;; TODO US10
    ;; Also: US10 (D4040)
    Run:
    jsr UserJump ; execute code by table
    jmp Finish
.endproc

;; TODO USREXC
;; Also: USREXC (D4040)
.proc UserJump
    dey ; entry is(((index-1)and$f)*2)
    tya
    and #$F
    asl a
    tay
    lda (UserVectorsPointer),y
    sta Pointer
    iny
    lda (UserVectorsPointer),y
    sta Pointer + 1
    jmp (Pointer)
.endproc

.endscope

.scope Files continued

;; TODO OPNBLK
;; Also: OPNBLK (D4040)
.proc OpenDirect
    ldx CommandLength
    dex
    bne Requested
    lda #1 ; get any buffer
    jsr GetReadChannel
    jmp SetChannel

    ;; TODO OB05
    ;; Also: OB05 (D4040)
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Commands::Fail

    ;; TODO OB10
    ;; Also: OB10 (D4040)
    Requested:
    ldy #1 ; buffer # is requested
    jsr Commands::BlockParameters::FromY
    ldx FileNameSector
    cpx #BAM_BUFFER ; must be less than 13.
    bcs NoChannel
    lda #0
    sta Temporary
    sta Temporary + 1
    sec

    ;; TODO OB15
    ;; Also: OB15 (D4040)
    Bit:
    rol Temporary
    rol Temporary + 1
    dex
    bpl Bit
    lda Temporary
    and BuffersInUse
    bne NoChannel ; buffer is used
    lda Temporary + 1
    and BuffersInUse + 1
    bne NoChannel ; buf is used
    lda Temporary
    ora BuffersInUse ; set buffer as used
    sta BuffersInUse
    lda Temporary + 1
    ora BuffersInUse + 1
    sta BuffersInUse + 1
    lda #0 ; set up channel
    jsr GetReadChannel
    ldx Channel
    lda FileNameSector
    sta ChannelBuffer,x

    ;; TODO OB30
    ;; Also: OB30 (D4040)
    SetChannel:
    ldx SecondaryAddress
    lda SecondaryChannels,x ; set lindx table
    ora #$40
    sta SecondaryChannels,x
    ldy Channel
    lda #$FF
    sta ChannelLastByte,y
    lda #CHANNEL_RANDOM
    sta ChannelStatus,y ; set channel ready
    lda ChannelBuffer,y
    sta ChannelByte,y ; buffer # as 1st char
    asl a
    tax
    lda #1
    sta BufferPositions,x
    lda #TYPE_DIRECT + TYPE_DIRECT
    sta ChannelFileType,y ; set direct file type
    jmp Commands::Finish
.endproc

.endscope

.scope Commands continued

;; TODO BLOCK
;; Also: BLOCK (D4040)
.proc Block
    ldy #0
    ldx #0
    lda #'-' ; "-" separates cmd from subcmd
    jsr ScanFor ; locate sub-cmd
    bne Dash

    ;; TODO BLK10
    ;; Also: BLK10 (D4040)
    BadCommand:
    lda #ERROR_INVALID_COMMAND
    jmp Fail

    ;; TODO BLK30
    ;; Also: BLK30 (D4040)
    BadSyntax:
    lda #ERROR_SYNTAX
    jmp Fail

    ;; TODO BLK40
    ;; Also: BLK40 (D4040)
    Dash:
    txa
    bne BadSyntax
    ldx #BLOCK_SUBCOMMAND_COUNT - 1 ; find command
    lda CommandBuffer,y

    ;; TODO BLK50
    ;; Also: BLK50 (D4040)
    Search:
    cmp Subcommands,x
    beq Dispatch
    dex
    bpl Search
    bmi BadCommand

    ;; TODO BLK60
    ;; Also: BLK60 (D4040)
    Dispatch:
    txa
    ora #$80
    sta CommandNumber
    jsr BlockParameters ; parse parms
    lda CommandNumber
    asl a
    tax
    lda SubcommandHandlers + 1,x
    sta Temporary + 1
    lda SubcommandHandlers,x
    sta Temporary
    jmp (Temporary) ; goto command

    ;; TODO BCTAB
    ;; Also: BCTAB (D4040)
    Subcommands:
    .byte "AFRWEP"

    ;; TODO BCJMP
    ;; Also: BCJMP (D4040)
    SubcommandHandlers:
    .word BlockAllocate ; block-allocate
    .word BlockFree ; block-free
    .word BlockRead ; block-read
    .word BlockWrite ; block-write
    .word BlockExecute ; block-execute
    .word SetBufferPosition ; block-pointer
.endproc

;; TODO BLKPAR
;; Also: BLKPAR (D4040)
.proc BlockParameters
    ldy #0 ; parse block parms
    ldx #0
    lda #':'
    jsr ScanFor
    bne FromY ; found ":"
    ldy #3 ; else char #3 is beginning

    ;; TODO BP05
    ;; Also: BP05 (D4040)
    FromY:
    lda CommandBuffer,y
    cmp #' '
    beq Skip
    cmp #29 ; skip character
    beq Skip
    cmp #','
    bne Number

    ;; TODO BP10
    ;; Also: BP10 (D4040)
    Skip:
    iny
    cpy CommandLength
    bcc FromY
    rts ; that's all

    ;; TODO BP20
    ;; Also: BP20 (D4040)
    Number:
    jsr ParseNumber
    inc FirstStreamEnd
    ldy SecondStreamStart
    cpx #FILE_NAME_COUNT - 1
    bcc Skip
    bcs Block::BadSyntax ; bad syntax
.endproc

;; TODO ASCHEX
;; Also: ASCHEX (D4040)
.proc ParseNumber
    lda #0
    sta Temporary
    sta Temporary + 1
    sta Temporary + 3
    ldx #$FF

    ;; TODO AH10
    ;; Also: AH10 (D4040)
    Digit:
    lda CommandBuffer,y ; test for dec #
    cmp #$40
    bcs Convert ; non-numeric terminates
    cmp #$30
    bcc Convert ; non-numeric
    and #$F
    pha
    lda Temporary + 1 ; shift digits (*10)
    sta Temporary + 2
    lda Temporary
    sta Temporary + 1
    pla
    sta Temporary
    iny
    cpy CommandLength
    bcc Digit ; still in string

    ;; TODO AH20
    ;; Also: AH20 (D4040)
    Convert:
    sty SecondStreamStart ; convert digits to...
    clc ; ...binary by dec table
    lda #0

    ;; TODO AH30
    ;; Also: AH30 (D4040)
    Place:
    inx
    cpx #3
    bcs Store
    ldy Temporary,x

    ;; TODO AH35
    ;; Also: AH35 (D4040)
    Add:
    dey
    bmi Place
    adc PlaceValues,x
    bcc Add
    clc
    inc Temporary + 3
    bne Add

    ;; TODO AH40
    ;; Also: AH40 (D4040)
    Store:
    pha
    ldx FirstStreamEnd
    lda Temporary + 3
    sta FileNameTrack,x ; store result in table
    pla
    sta FileNameSector,x
    rts
.endproc

;; TODO DECTAB
;; Also: DECTAB (D4040)
PlaceValues:
    .byte 1, 10, 100 ; decimal table
;; TODO BLKFRE
;; Also: BLKFRE (D4040)
.proc BlockFree
    jsr CheckBlock
    jsr Bam::MarkFree
    jmp Finish
.endproc

;; TODO BLKALC
;; Also: BLKALC (D4040)
.proc BlockAllocate
    jsr CheckBlock
    ldx DriveNumber
    lda BamPages,x
    sta BamPointer + 1

    ;; TODO BA10
    ;; Also: BA10 (D4040)
    TbdBa10:
    jsr Bam::LoadTrack

    ;; TODO BA20
    ;; Also: BA20 (D4040)
    Search:
    jsr Bam::LoadTrack::ShiftOnce
    bcs Full ; search for next avail sector
    ldx Sector
    inx
    stx Sector
    stx ErrorFlash ; set not avail flag
    cpx Work0
    bcc Search
    lda #0
    sta Sector
    ldx Track
    inx
    stx Track
    cpx #36
    bcs Taken
    jsr CheckBlock::TbdBt05
    jmp TbdBa10

    ;; TODO BA30
    ;; Also: BA30 (D4040)
    Taken:
    sta Track

    ;; TODO BA35
    ;; Also: BA35 (D4040)
    TbdBa35:
    lda #ERROR_NO_BLOCK
    jmp Errors::Abort

    ;; TODO BA40
    ;; Also: BA40 (D4040)
    Full:
    ldx ErrorFlash ; finished search
    bne TbdBa35 ; block was'nt available
    jsr Bam::MarkUsed ; block avail, set as used
    jmp Finish
.endproc

;; TODO BLKRD2
;; Also: BLKRD2 (D4040)
.proc FetchBlock
    jsr CheckChannelBlock ; test parms
    jmp Jobs::ReadTrackSector
.endproc

;; TODO GETSIM
;; Also: GETSIM (D4040)
.proc PeekByte
    jsr Files::BufferIndexes ; get byte w/o inc
    lda (BufferPositions,x)
    rts
.endproc

;; TODO BLKRD3
;; Also: BLKRD3 (D4040)
.proc FetchCountedBlock
    jsr FetchBlock
    lda #0
    jsr Files::SetPointer
    jsr PeekByte ; y=lindx
    sta ChannelLastByte,y
    lda #CHANNEL_RANDOM
    sta ChannelStatus,y
    rts
.endproc

;; TODO BLKRD
;; Also: BLKRD (D4040)
.proc BlockRead
    jsr FetchCountedBlock
    jsr Files::NextByte::NextRandom
    jmp Finish
.endproc

;; TODO UBLKRD
;; Also: UBLKRD (D4040)
.proc UserRead
    jsr BlockParameters
    jsr FetchCountedBlock
    lda ChannelLastByte,y
    sta ChannelByte,y
    lda #$FF
    sta ChannelLastByte,y
    jmp Finish ; (rts)
.endproc

;; TODO BLKWT
;; Also: BLKWT (D4040)
.proc BlockWrite
    jsr CheckChannelBlock
    jsr Files::GetPointer
    tay
    dey
    cmp #2
    bcs SetCount
    ldy #1

    ;; TODO BW10
    ;; Also: BW10 (D4040)
    SetCount:
    lda #0 ; set record size
    jsr Files::SetPointer
    tya
    jsr Files::PutByte
    txa
    pha

    ;; TODO BW20
    ;; Also: BW20 (D4040)
    TbdBw20:
    jsr Jobs::WriteTrackSector ; write block
    pla
    tax
    .if REVISION = 2
    ldy Channel
    .endif
    jsr Files::NextByte::RandomAtPointer
    jmp Finish
.endproc

;; TODO UBLKWT
;; Also: UBLKWT (D4040)
.proc UserWrite
    jsr BlockParameters
    jsr CheckChannelBlock
    jsr Jobs::WriteTrackSector
    jmp Finish
.endproc

;; TODO BLKEXC
;; Also: BLKEXC (D4040)
.proc BlockExecute
    jsr FetchBlock ; read block & execute
    lda #0

    ;; TODO BE05
    ;; Also: BE05 (D4040)
    TbdBe05:
    sta Temporary
    ldx JobNumber
    lda BufferPages,x
    sta Temporary + 1
    jsr Call ; indirect jsr
    jmp Finish

    ;; TODO BE10
    ;; Also: BE10 (D4040)
    Call:
    jmp (Temporary)
.endproc

;; TODO BLKPTR
;; Also: BLKPTR (D4040)
.proc SetBufferPosition
    jsr FindBlockChannel
    lda JobNumber
    asl a
    tax
    lda FileNameSector + 1
    sta BufferPositions,x
    jsr Files::BufferIndexes
    jsr Files::NextByte::RandomAtPointer ; set up get
    jmp Finish
.endproc

;; TODO BUFTST
;; Also: BUFTST (D4040)
.proc FindBlockChannel
    ldx NameIndex
    inc NameIndex
    lda FileNameSector,x
    tay
    dey
    dey
    cpy #BAM_BUFFER
    bcc Valid

    ;; TODO BT15
    ;; Also: BT15 (D4040)
    NoChannel:
    lda #ERROR_NO_CHANNEL
    jmp Fail

    ;; TODO BT20
    ;; Also: BT20 (D4040)
    Valid:
    sta SecondaryAddress
    jsr Files::FindReadChannel
    bcs NoChannel
    jsr Files::GetActiveBuffer
    sta JobNumber
    rts
.endproc

;; TODO BKOTST
;; Also: BKOTST (D4040)
.proc CheckChannelBlock
    jsr FindBlockChannel
.endproc

;; TODO BLKTST
;; Also: BLKTST (D4040)
.proc CheckBlock
    ldx NameIndex
    lda FileNameSector,x
    and #1
    sta DriveNumber
    lda FileNameSector + 2,x
    sta Sector
    lda FileNameSector + 1,x
    sta Track

    ;; TODO BT05
    ;; Also: BT05 (D4040)
    TbdBt05:
    jsr Jobs::CheckTrackSector
    sta Work0
    jmp TurnOnActivityLed ; (rts)
.endproc

.endscope

