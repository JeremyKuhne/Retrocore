; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE DIRECTORY, THE COMMAND PARSER AND OPEN ($EF28-$F8C7)

.scope Directory continued

;; TODO
.proc StartListing
        lda #$00
        sta SecondaryAddress
        lda #$01
        jsr Files::GetReadChannel
        lda #$00
        jsr Files::SetPointer
        ldx Channel
        lda #$00
        sta ChannelLastByte,x
        jsr Files::GetActiveBuffer
        tax
        lda DriveNumber
        sta LastJobs,x
        lda #$00
        sta BufferPositions,x
        lda #<LISTING_LOAD_ADDRESS
        jsr Files::PutByte
        lda #>LISTING_LOAD_ADDRESS
        jsr Files::PutByte
        lda #LINK_PLACEHOLDER
        jsr Files::PutByte
        jsr Files::PutByte
        lda DriveNumber
        jsr Files::PutByte
        lda #$00
        jsr Files::PutByte
        jsr PutLineText
        jsr Files::GetActiveBuffer
        asl a
        tax
        dec BufferPositions,x
        dec BufferPositions,x
        lda #$00
        jsr Files::PutByte
    L_EF76:  ; 4040: FillBuffer
        lda #LINK_PLACEHOLDER
        jsr Files::PutByte
        jsr Files::PutByte
        jsr NextLine
        bcc L_EFAE
        lda BlockTotal
        jsr Files::PutByte
        lda BlockTotal + 1
        jsr Files::PutByte
        jsr PutLineText
        lda #$00
        jsr Files::PutByte
        bne L_EF76
    L_EF99:  ; 4040: BufferFull
        jsr Files::GetActiveBuffer
        asl a
        tax
        lda #$00
        sta BufferPositions,x
        lda #CHANNEL_TALK
        ldy Channel
        sta ListingActive
        sta a:ChannelStatus,y
        lda DataByte
        rts
    L_EFAE:  ; 4040: LastLine
        lda BlockTotal
        jsr Files::PutByte
        lda BlockTotal + 1
        jsr Files::PutByte
        jsr PutLineText
        jsr Files::GetActiveBuffer
        asl a
        tax
        dec BufferPositions,x
        dec BufferPositions,x
        lda #$00
        jsr Files::PutByte
        jsr Files::PutByte
        jsr Files::PutByte
        jsr Files::GetActiveBuffer
        asl a
        tay
        lda a:BufferPositions,y
        ldx Channel
        sta ChannelLastByte,x
        dec ChannelLastByte,x
        jmp L_EF99
.endproc

;; TODO
.proc PutLineText
        ldy #$00
    L_EFE4:  ; 4040: Loop
        lda ListingLine,y
        jsr Files::PutByte
        iny
        cpy #LISTING_TEXT_LENGTH
        bne L_EFE4
        rts
.endproc

;; TODO
.proc NextListingByte
        jsr Files::GetByte
        beq L_EFF6
        rts
    L_EFF6:  ; 4040: BufferEnd
        sta DataByte
        ldy Channel
        lda a:ChannelLastByte,y
        beq L_F007
        lda #CHANNEL_TALK_LAST
        sta a:ChannelStatus,y
        lda DataByte
        rts
    L_F007:  ; 4040: Refill
        jmp StartListing::L_EF76
.endproc

.endscope

.scope Bam continued

;; TODO
.proc CopyFreeBlocks
        ldx DriveNumber
        lda BamPages,x
        sta Temporary + 1
        lda #$04
        sta Temporary
        lda #$00
        sta BlockTotal
        sta BlockTotal + 1
        lda #$22
        sta Temporary + 2
    L_F021:
        ldy #$00
        clc
        lda (Temporary),y
        adc BlockTotal
        sta BlockTotal
        lda BlockTotal + 1
        adc #$00
        sta BlockTotal + 1
        lda Temporary
    L_F036:
        clc
        adc #$04
        cmp #Directory::DIRECTORY_TRACK * 4
        beq L_F036
        sta Temporary
        dec Temporary + 2
        bne L_F021
        rts
.endproc

.endscope

.scope Commands continued

;; TODO
.proc Execute
        jsr Prepare
        lda a:CommandBuffer,y
        sta Character
        ldx #COUNT - 1
    L_F04E:
        lda CommandLetters,x
        cmp Character
        beq L_F05D
        dex
        bpl L_F04E
        lda #ERROR_INVALID_COMMAND
        jmp Fail
    L_F05D:
        stx CommandNumber
        cpx #FIRST_PARSED
        bcc L_F066
        jsr ParseNames
    L_F066:
        ldx CommandNumber
        lda CommandRoutinesLow,x
        sta Temporary
        lda CommandRoutinesHigh,x
        sta Temporary + 1
        jmp (Temporary)
.endproc

;; TODO
.proc Finish
        ldy #$00
        tya
        sty Track
    L_F07A:
        sty Sector
        sty CommandPointer
        jsr Errors::SetMessage
        lda DriveNumber
        sta LastDrive
        lda Riot2PortB
        and #255 - LED_ERROR
        sta Riot2PortB
        jmp Files::FreeInternalChannels
.endproc

;; TODO
.proc Fail
        ldy #$00
        sty Track
        sty Sector
        jmp Errors::Abort
.endproc

;; TODO
.proc ParseDriveOnly
        ldx #$00
        stx FileNameStart
        lda #':'
        jsr ScanFor
        beq L_F0A8
        dey
        dey
        sty FileNameStart
    L_F0A8:
        jmp FindDrive
.endproc

;; TODO
.proc ParseNames
        ldy #$00
        ldx #$00
        lda #':'
        jsr ScanFor
        bne L_F0BB
    L_F0B6:
        lda #ERROR_NO_NAME
        jmp Fail
    L_F0BB:
        dey
        dey
        sty FileNameStart
        txa
        bne L_F0B6
    L_F0C2:  ; 4040: Equals
        lda #'='
        jsr ScanFor
        txa
        beq L_F0CC
        lda #%01000000
    L_F0CC:  ; 4040: FirstNames
        ora #%00100001
        sta Structure
        inx
        stx FirstStreamEnd
        stx SecondStreamEnd
        lda PatternFlag
        beq L_F0E3
        lda #%10000000
        ora Structure
        sta Structure
        lda #$00
        sta PatternFlag
    L_F0E3:
        tya
        beq L_F107
        sta FileNameStart,x
        lda FirstStreamEnd
        sta SecondStreamStart
        lda #SHIFTED_RETURN
        jsr ScanFor
        inx
        stx SecondStreamEnd
        dex
        lda PatternFlag
        beq L_F0FB
        lda #%1000
    L_F0FB:
        cpx FirstStreamEnd
        beq L_F101
        ora #%0100
    L_F101:
        ora #%0011
        eor Structure
        sta Structure
    L_F107:
        ldx CommandNumber
        and PATTERN_ORIGIN,x
        bne L_F10F
        rts
    L_F10F:  ; 4040: BadSyntax
        sta PendingError
        lda #ERROR_SYNTAX
        jmp Fail
.endproc

;; TODO
.proc ScanFor
        sta Character
    L_F119:
        cpy CommandLength
        bcs L_F147
        lda a:CommandBuffer,y
        iny
        cmp Character
        beq L_F149
        cmp #'*'
        beq L_F12D
        cmp #'?'
        bne L_F12F
    L_F12D:
        inc PatternFlag
    L_F12F:
        cmp #','
        bne L_F119
        tya
        sta FileNameStart + 1,x
        lda PatternFlag
        and #$7F
        beq L_F142
        lda #$80
        sta FileNameTrack,x
        sta PatternFlag
    L_F142:
        inx
        cpx #FILE_NAME_COUNT - 1
        bcc L_F119
    L_F147:
        ldy #$00
    L_F149:
        lda CommandLength
        sta FileNameStart + 1,x
        lda PatternFlag
        and #$7F
        beq L_F157
        lda #$80
        sta FileNameTrack,x
    L_F157:  ; 4040: Return
        tya
        rts
.endproc

;; TODO
.proc Prepare
        ldy CommandPointer
        beq L_F171
        dey
        beq L_F170
        lda a:CommandBuffer,y
        cmp #CARRIAGE_RETURN
        beq L_F171
        dey
        lda a:CommandBuffer,y
        cmp #CARRIAGE_RETURN
        beq L_F171
        iny
    L_F170:  ; 4040: Whole
        iny
    L_F171:
        sty CommandLength
        cpy #COMMAND_LENGTH_MAX + 1
        ldy #$FF
        bcc L_F180
        sty CommandNumber
        lda #ERROR_LINE_TOO_LONG
        jmp Fail
    L_F180:
        iny
    L_F181:
        sty CommandPointer
        tya
        sta MatchType
        sta NameIndex
        sta SecondStreamStart
        sta FirstStreamEnd
        sta SecondStreamEnd
        sta PatternFlag
        sta PendingError
        ldx #FILE_NAME_COUNT
    L_F195:
        sta FileNameStart - 1,x
        sta FileNameEntry - 1,x
        sta FileNameDrive - 1,x
        sta FileNameTrack - 1,x
        sta FileNameSector - 1,x
        dex
        bne L_F195
        rts
.endproc

;; TODO
.proc SetFirstDrive
        lda SecondStreamEnd
        sta FirstStreamEnd
        lda #$01
        sta SecondStreamEnd
        sta SecondStreamStart
.endproc

;; TODO
.proc SetDrives
        ldy LastDrive
        ldx #$00
    L_F1B1:
        stx NameIndex
        lda FileNameStart,x
        jsr DriveOfName
        ldx NameIndex
        sta FileNameStart,x
        tya
        sta FileNameDrive,x
        inx
        cpx SecondStreamEnd
        bcc L_F1B1
        rts
.endproc

;; TODO
.proc DriveOfName
        tax
        lda #':'
        cmp CommandBuffer + 1,x
        beq L_F1D7
        cmp CommandBuffer,x
        bne L_F1E5
        inx
    L_F1D1:  ; 4040: Default
        tya
    L_F1D2:  ; 4040: Number
        and #$01
    L_F1D4:  ; 4040: Return
        tay
        txa
        rts
    L_F1D7:
        lda CommandBuffer,x
        inx
        inx
        cmp #'0'
        beq L_F1D2
        cmp #'1'
        beq L_F1D2
        bne L_F1D1
    L_F1E5:  ; 4040: NoColon
        tya
        ora #$80
        and #$81
        bne L_F1D4
.endproc

;; TODO
.proc FindDrive
        lda #$00
        sta Structure
        ldy FileNameStart
    L_F1F2:
        lda a:CommandBuffer,y
        cmp #'0'
        beq L_F20B
        cmp #'1'
        beq L_F20B
        iny
        cpy CommandLength
        bcs L_F207
        ldy CommandLength
        dey
        bne L_F1F2
    L_F207:
        dec Structure
        lda LastDrive
    L_F20B:  ; 4040: Found
        and #$01
        sta DriveNumber
        jmp Bam::TurnOnActivityLed
.endproc

.endscope

.scope Directory continued

;; TODO
.proc ToggleDrive
        lda DriveNumber
        eor #$01
        and #$01
        sta DriveNumber
        rts
.endproc

.endscope

.scope Commands continued

;; TODO
.proc TakeType
        ldy #$00
        lda FirstStreamEnd
        cmp SecondStreamEnd
        beq L_F238
        dec SecondStreamEnd
        ldy SecondStreamEnd
        lda a:FileNameStart,y
        tay
        lda a:CommandBuffer,y
        ldy #TYPE_COUNT - 1
    L_F230:  ; 4040: Search
        cmp TypeFirstLetters,y
        beq L_F238
        dey
        bne L_F230
    L_F238:  ; 4040: Store
        tya
        asl a
        sta MatchType
        rts
.endproc

;; TODO
.proc DriveDigit
        cmp #'0'
        beq L_F247
        cmp #'1'
        beq L_F247
        ora #$80
    L_F247:  ; 4040: Mask
        and #$81
        rts
.endproc

.endscope

.scope Directory continued

;; TODO
.proc ChooseDrives
        lda #$00
        sta Temporary
        sta DriveSearchFlag
        sta DriveSearchFlag
        pha
        ldx SecondStreamEnd
    L_F255:  ; 4040: NextName
        pla
        ora Temporary
        pha
        lda #$01
        sta Temporary
        dex
        bmi L_F26F
        lda FileNameDrive,x
        bpl L_F268
        asl Temporary
        asl Temporary
    L_F268:  ; 4040: DriveBit
        lsr a
        bcc L_F255
        asl Temporary
        bne L_F255
    L_F26F:  ; 4040: Choose
        pla
        tax
        lda SearchOrder - 1,x
        pha
        and #$03
        sta DriveSearches
        pla
        asl a
        bpl L_F286
        lda FileNameDrive
    L_F27F:  ; 4040: SetDrive
        and #$01
        sta DriveNumber
        jmp Bam::TurnOnActivityLed
    L_F286:
        rol a
        jmp L_F27F
.endproc

;; For each mask of drives the names ask for, 1 to 15: bits 0 and 1 are the passes after the first, each on the other
;; drive; bit 6 set means start on the first name's drive, else bit 7 is the drive.
SearchOrder:
    .byte 0, $80, $41
    .byte 1, 1, 1, 1
    .byte $81, $81, $81, $81
    .byte $42, $42, $42, $42

;; TODO
.proc FindAll
        jsr ChooseDrives
    L_F29C:
        lda #$00
        sta FreeEntryIndex
        jsr Search
        bne L_F2BD
    L_F2A5:
        dec DriveSearches
        bpl L_F2AA
        rts
    L_F2AA:
        lda #$01
        sta DriveSearchFlag
        jsr ToggleDrive
        jsr Bam::TurnOnActivityLed
        beq L_F29C
        bne L_F29C
    L_F2B8:  ; 4040: NextEntry
        jsr Search::L_F429
        beq L_F2CB
    L_F2BD:  ; 4040: Compare
        jsr MatchEntry
        lda Found
        beq L_F2C5
        rts
    L_F2C5:
        lda EntryFound
        bmi L_F2B8
        bpl L_F2BD
    L_F2CB:
        lda Found
        beq L_F2A5
        rts
.endproc

;; TODO
.proc FindFile
        jsr Search::L_F419
        beq L_F2EC
        bne L_F2FA
    L_F2D7:  ; 4040: OtherDrive
        lda #$01
        sta DriveSearchFlag
        jsr ToggleDrive
        jsr Bam::TurnOnActivityLed
    L_F2E1:
        lda #$00
        sta FreeEntryIndex
        jsr Search
        bne L_F2FA
        sta Found
    L_F2EC:
        lda Found
        bne L_F313
        dec DriveSearches
        bpl L_F2D7
        rts
    L_F2F5:
        jsr Search::L_F429
        beq L_F2EC
    L_F2FA:
        jsr MatchEntry
        ldx EntryFound
        bpl L_F307
        lda Found
        beq L_F2F5
        bne L_F313
    L_F307:
        lda MatchType
        beq L_F313
        lda FileNameDrive,x
        and #$1E
        cmp MatchType
        bne L_F2F5
    L_F313:
        rts
.endproc

;; TODO
.proc MatchEntry
        ldx #$FF
        stx EntryFound
        inx
        stx PatternFlag
        jsr NextUnfound
        beq L_F326
    L_F320:  ; 4040: Done
        rts
    L_F321:  ; 4040: NextName
        jsr NextUnfound::L_F3BC
        bne L_F320
    L_F326:  ; 4040: CheckDrive
        lda DriveNumber
        eor FileNameDrive,x
        lsr a
        bcc L_F337
        and #$40
        beq L_F321
        lda #$02
        cmp DriveSearches
        beq L_F321
    L_F337:
        lda FileNameStart,x
        tax
        jsr Commands::FindNameEnd
        ldy #$03
        lda (BufferPointer),y
    L_F341:
        cpx StringEnd
        bcs L_F321
        cmp CommandBuffer,x
        beq L_F34F
        lda #$3F
        cmp CommandBuffer,x
        bne L_F3AB
    L_F34F:
        iny
        inx
        lda (BufferPointer),y
        cmp #$A0
        beq L_F35B
        cpy #$13
        bcc L_F341
    L_F35B:
        lda #$2A
        cmp CommandBuffer,x
        beq L_F365
        cpx StringEnd
        bcc L_F321
    L_F365:
        ldx SecondStreamStart
        stx EntryFound
        lda FileNameTrack,x
        and #$80
        sta PatternFlag
        sta FileNameTrack,x
        lda EntryOffset
        and #$E0
        sta Temporary
        lda Sector
        ora Temporary
        sta FileNameEntry,x
        ldy #$00
        lda (BufferPointer),y
        iny
        pha
        and #$40
        sta Temporary
        pla
        asl a
        and #$1E
        bcs L_F38F
        ora #$20
    L_F38F:  ; 4040: StoreType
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
        jmp NextUnfound
    L_F3AB:
        lda #$2A
        cmp CommandBuffer,x
        beq L_F365
        jmp L_F321
.endproc

;; TODO
.proc NextUnfound
        lda #$FF
        sta Found
        lda SecondStreamEnd
        sta SecondStreamStart
    L_F3BC:
        dec SecondStreamStart
        bpl L_F3C1
        rts
    L_F3C1:
        ldx SecondStreamStart
        lda FileNameTrack,x
        bmi L_F3C9
        bne L_F3BC
    L_F3C9:
        lda #$00
        sta Found
        rts
.endproc

;; TODO
.proc Search
        ldy #$00
        sty FreeEntrySector
        dey
        sty EntryFound
        lda #DIRECTORY_TRACK
        sta Track
        lda #$01
        sta Sector
        sta LastBlock
        jsr Files::OpenInternalRead
    L_F3E2:
        lda LastBlock
        bne L_F3E7
        rts
    L_F3E7:
        lda #$07
        sta EntriesLeft
        lda #$00
        jsr Files::PeekByte
        sta LastBlock
    L_F3F2:
        jsr Files::GetPointer
        dec EntriesLeft
        ldy #$00
        lda (BufferPointer),y
        bne L_F411
        lda FreeEntrySector
        bne L_F429
        jsr Files::GetChannelBlock
        lda Sector
        sta FreeEntrySector
        lda BufferPointer
        ldx FreeEntryIndex
        sta FreeEntryIndex
        beq L_F429
        rts
    L_F411:
        ldx #$01
        cpx FreeEntryIndex
        bne L_F441
        beq L_F429
    L_F419:
        lda #DIRECTORY_TRACK
        sta Track
        lda SearchSector
        sta Sector
        jsr Files::OpenInternalRead
        lda EntryOffset
        jsr Files::SetPointer
    L_F429:
        lda #$FF
        sta EntryFound
        lda EntriesLeft
        bmi L_F43A
        lda #$20
        jsr Files::AdvancePointer
        bne L_F3F2
        beq L_F3F2
    L_F43A:
        jsr Files::FollowLink
        bne L_F3E2
        beq L_F3E2
    L_F441:
        lda BufferPointer
        sta EntryOffset
        jsr Files::GetChannelBlock
        lda Sector
        sta SearchSector
        rts
.endproc

.endscope

.scope Commands continued

;; TODO
.proc CopyName
        pha
        jsr FindNameEnd
        jsr CopyToBuffer
        pla
        sec
        sbc Temporary + 3
        tax
        beq L_F465
        bcc L_F465
        lda #$A0
    L_F45F:  ; 4040: Pad
        sta (BufferPointer),y
        iny
        dex
        bne L_F45F
    L_F465:  ; 4040: Return
        rts
.endproc

;; TODO
.proc CopyToBuffer
        tya
        asl a
        tay
        lda a:BufferPositions,y
        sta BufferPointer
        lda a:BufferPositions + 1,y
        sta BufferPointer + 1
        ldy #$00
    L_F475:
        lda CommandBuffer,x
        sta (BufferPointer),y
        iny
        beq L_F481
        inx
        cpx StringEnd
        bcc L_F475
    L_F481:
        rts
.endproc

.endscope

.scope Directory continued

;; TODO
.proc AddEntry
        lda SecondaryAddress
        pha
        lda Channel
        pha
        lda Sector
        pha
        lda Track
        pha
        lda #INTERNAL_SECONDARY
        sta SecondaryAddress
        jsr Files::GetChannelBlock
        ldx JobNumber
        lda LastJobs,x
        ldx Commands::NameIndex
        eor FileNameDrive,x
        lsr a
        bcc L_F4B5
        lda FileNameDrive,x
        and #$01
        sta DriveNumber
        ldx #$01
        stx FreeEntryIndex
        dex
        stx FreeEntrySector
        jsr Search
        beq L_F4CE
        bne L_F4D9
    L_F4B5:
        lda FreeEntrySector
        beq L_F4C5
        cmp Sector
        beq L_F4D9
        sta Sector
        jsr Jobs::ReadTrackSector
        jmp L_F4D9
    L_F4C5:  ; 4040: SearchOn
        lda #$01
        sta FreeEntryIndex
        jsr Search::L_F429
        bne L_F4D9
    L_F4CE:
        jsr NewBlock
        lda Sector
        sta FreeEntrySector
        lda #$02
        sta FreeEntryIndex
    L_F4D9:
        lda FreeEntryIndex
        jsr Files::SetPointer
        lda FileType
        jsr Files::PutByte
        pla
        ldx Commands::NameIndex
        sta FileNameTrack,x
        jsr Files::PutByte
        pla
        ldx Commands::NameIndex
        sta FileNameSector,x
        jsr Files::PutByte
        jsr Files::GetActiveBuffer
        tay
        ldx Commands::NameIndex
        lda FileNameStart,x
        tax
        lda #$10
        jsr Commands::CopyName
        ldy #$17
        lda #$00
    L_F505:  ; 4040: ClearRest
        sta (BufferPointer),y
        iny
        cpy #$1B
        bcc L_F505
        jsr Jobs::WriteTrackSector
        pla
        sta Channel
        pla
        sta SecondaryAddress
        ldx Commands::NameIndex
        lda FreeEntrySector
        and #$1F
        sta FileNameEntry,x
        lda FreeEntryIndex
        and #$E0
        ora FileNameEntry,x
        sta FileNameEntry,x
        lda FileType
        asl a
        and #$1E
        ora DriveNumber
        sta FileNameDrive,x
        rts
.endproc

.endscope

.scope Commands continued

;; TODO
.proc FindNameEnd
        lda #$00
        sta Temporary + 3
        txa
        pha
    L_F535:
        lda CommandBuffer,x
        cmp #','
        beq L_F54C
        cmp #'='
        beq L_F54C
        inc Temporary + 3
        inx
        lda #$0F
        cmp Temporary + 3
        bcc L_F54C
        cpx CommandLength
        bcc L_F535
    L_F54C:
        stx StringEnd
        pla
        tax
        rts
.endproc

.endscope

.scope Directory continued

;; TODO
.proc NextLine
        lda SecondaryAddress
        pha
        lda Channel
        pha
        jsr BuildLine
        pla
        sta Channel
        pla
        sta SecondaryAddress
        rts
.endproc

;; TODO
.proc BuildLine
        lda #INTERNAL_SECONDARY
        sta SecondaryAddress
        jsr Files::FindReadChannel
        jsr Files::GetPointer
        lda EntryFound
        bpl L_F576
        jsr FreeLine
        clc
        jmp L_F622
    L_F576:
        lda DriveSearchFlag
        beq L_F599
        dec DriveSearchFlag
        bne L_F58A
        dec DriveSearchFlag
        jsr ToggleDrive
        jsr FreeLine
        sec
        jmp ToggleDrive
    L_F58A:  ; 4040: Header
        lda #$00
        sta BlockTotal + 1
        sta DriveSearchFlag
        jsr HeaderLine
        stx BlockTotal
        sec
        rts
    L_F599:  ; 4040: Entry
        ldx #$18
        ldy #$1D
        lda (BufferPointer),y
        sta BlockTotal + 1
        beq L_F5A6
        ldx #$16
    L_F5A6:  ; 4040: Low
        dey
        lda (BufferPointer),y
        sta BlockTotal
        cpx #$16
        beq L_F5BA
        cmp #$0A
        bcc L_F5BA
        dex
        cmp #$64
        bcc L_F5BA
        dex
    L_F5BA:  ; 4040: Type
        jsr BlankLine
        lda (BufferPointer),y
        pha
        asl a
        pla
        and #$0F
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
        bcs L_F5E2
        lda #'*'
        sta ListingLine + 1,x
    L_F5E2:  ; 4040: Name
        lda #$A0
        sta ListingLine,x
        dex
        ldy #$12
    L_F5EA:  ; 4040: NameCharacters
        lda (BufferPointer),y
        sta ListingLine,x
        dex
        dey
        cpy #$03
        bcs L_F5EA
        lda #'"'
        sta ListingLine,x
    L_F5FA:  ; 4040: Quote
        inx
        cpx #$20
        bcs L_F60A
        lda ListingLine,x
        cmp #'"'
        beq L_F60A
        cmp #$A0
        bne L_F5FA
    L_F60A:  ; 4040: CloseQuote
        lda #'"'
        sta ListingLine,x
    L_F60F:  ; 4040: Unshift
        inx
        cpx #$20
        bcs L_F61E
        lda #$7F
        and ListingLine,x
        sta ListingLine,x
        bpl L_F60F
    L_F61E:  ; 4040: NextEntry
        jsr FindFile::L_F2F5
        sec
    L_F622:  ; 4040: Return
        rts
.endproc

;; TODO
.proc BlankLine
        ldy #LISTING_TEXT_LENGTH
        lda #' '
    L_F627:  ; 4040: Loop
        sta ListingLine - 1,y
        dey
        bne L_F627
        rts
.endproc

;; TODO
.proc HeaderLine
        jsr BlankLine
        lda #$FF
        sta Temporary
        ldx DriveNumber
        lda BamPages,x
        sta BufferPointer + 1
        lda #DISK_LABEL_OFFSET
        sta BufferPointer
        ldy #$15
    L_F642:  ; 4040: FormatLetter
        lda (BufferPointer),y
        sta ListingLine + 2,y
        dey
        bpl L_F642
        lda #$12
        sta ListingLine
        lda #'"'
        sta ListingLine + 1
        sta ListingLine + 18
        lda #' '
        sta ListingLine + 19
        rts
.endproc

;; TODO
.proc FreeLine
        jsr BlankLine
        ldy #BLOCKS_FREE_LENGTH - 1
    L_F662:  ; 4040: Loop
        lda FreeText,y
        sta ListingLine,y
        dey
        bpl L_F662
        jmp Bam::CopyFreeBlocks
.endproc

;; The text `BLOCKS FREE.`, <BLOCKS_FREE_LENGTH> characters.
FreeText:
    .byte "BLOCKS FREE."
    .assert * = FreeText + BLOCKS_FREE_LENGTH, "BLOCKS_FREE_LENGTH is the text's length."

.endscope

.scope Files continued

;; TODO
.proc Open
        lda SecondaryAddress
        cmp #COMMAND_SECONDARY
        bne L_F686
        jsr FreeAllChannels
        jmp Commands::Execute
    L_F686:
        sta SavedSecondary
        jsr Commands::Prepare
        stx CommandNumber
        ldx CommandBuffer
        lda SavedSecondary
        bne L_F6B9
        cpx #'*'
        bne L_F6B9
        lda LastProgramTrack
        beq L_F6E0
        lsr a
        sta Track
        lda #$00
        rol a
        sta DriveNumber
        ora #TYPE_PROGRAM + TYPE_PROGRAM
        sta FileNameDrive
        lda LastProgramSector
        sta Sector
        jsr OpenReadChannel
        lda FileNameDrive
    L_F6B1:  ; 4040: SetType
        ldx Channel
        sta a:ChannelFileType,y
        jmp Commands::Finish
    L_F6B9:  ; 4040: NotLastProgram
        cpx #'$'
        bne L_F6D9
        lda SavedSecondary
        bne L_F6C4
        jmp LoadDirectory
    L_F6C4:  ; 4040: DirectoryAsFile
        jsr Commands::ParseDriveOnly
        lda #Directory::DIRECTORY_TRACK
        sta Track
        lda #$00
        sta Sector
        jsr OpenReadChannel
        lda DriveNumber
        ora #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
        jmp L_F6B1
    L_F6D9:  ; 4040: NotDirectory
        cpx #'#'
        bne L_F6E7
        jmp OpenDirect
    L_F6E0:  ; 4040: NoLastProgram
        lda #TYPE_PROGRAM + TYPE_PROGRAM
        sta MatchType
        jsr Bam::InitializeDrive
    L_F6E7:
        ldx #$00
        lda #':'
        jsr Commands::ScanFor
        beq L_F6FC
        txa
        beq L_F6F8
        lda #ERROR_SYNTAX
        jmp Commands::Fail
    L_F6F8:  ; 4040: BeforeColon
        dey
        beq L_F6FC
        dey
    L_F6FC:
        sty FileNameStart
        lda #Commands::SHIFTED_RETURN
        jsr Commands::ScanFor
        inx
        stx SecondStreamEnd
        jsr Commands::SetFirstDrive
        jsr Directory::ChooseDrives
        jsr Directory::FindFile::L_F2E1
        ldx SavedSecondary
        stx SecondaryAddress
        cpx #$02
        bcs L_F723
        lda #TYPE_PROGRAM
        sta FileType
        stx Mode
        txa
        bne L_F75D
        jmp L_F7C9
    L_F723:
        ldx #$00
        stx Mode
        inx
        stx FileType
        cpx FirstStreamEnd
        bcs L_F759
        lda FileNameStart,x
        tay
        lda a:CommandBuffer,y
        ldy #TYPE_COUNT - 1
    L_F736:
        cmp TypeFirstLetters,y
        beq L_F73F
        dey
        bne L_F736
        iny
    L_F73F:
        sty FileType
        inx
        cpx FirstStreamEnd
        bcs L_F759
        lda FileNameStart,x
        tay
        lda a:CommandBuffer,y
        ldy #MODE_COUNT - 1
    L_F74E:
        cmp FileModes,y
        beq L_F757
        dey
        bpl L_F74E
        iny
    L_F757:
        sty Mode
    L_F759:
        ldx Mode
        beq L_F7C9
    L_F75D:
        lda PatternFlag
        beq L_F766
        lda #ERROR_INVALID_NAME
        jmp Commands::Fail
    L_F766:
        lda #$20
        bit FileNameDrive
        beq L_F778
        lda Mode
        cmp #MODE_MODIFY
        beq L_F7DF
        jsr Directory::DeleteEntry
        jmp L_F80F
    L_F778:
        lda FileNameTrack
        and #$3F
        bne L_F781
        jmp L_F80F
    L_F781:
        lda CommandBuffer
        cmp #'@'
        beq L_F78C
        lda #ERROR_FILE_EXISTS
        jmp Commands::Fail
    L_F78C:
        lda FileNameDrive
        and #$1F
        pha
        lsr a
        cmp FileType
        bne L_F7E8
        jsr OpenWriteChannel
        lda Channel
        sta WriteChannel
        lda #INTERNAL_SECONDARY
        sta SecondaryAddress
        jsr FindReadChannel
        lda EntryOffset
        jsr SetPointer
        ldy #$1A
        lda Track
        sta (BufferPointer),y
        iny
        lda Sector
        sta (BufferPointer),y
        lda FileNameEntry
        ldx WriteChannel
        sta ChannelEntry,x
        pla
        sta ChannelFileType,x
        jsr GetChannelBlock
        jsr Jobs::WriteTrackSector
        jmp Commands::Finish
    L_F7C9:
        lda FileNameTrack
        and #$3F
        bne L_F7D4
        lda #ERROR_FILE_NOT_FOUND
        jmp Commands::Fail
    L_F7D4:
        lda #$20
        bit FileNameDrive
        beq L_F7DF
        lda #ERROR_FILE_OPEN
        jmp Commands::Fail
    L_F7DF:  ; 4040: CheckType
        lda FileNameDrive
        lsr a
        and #$0F
        cmp FileType
        beq L_F7ED
    L_F7E8:  ; 4040: TypeMismatch
        lda #ERROR_FILE_TYPE_MISMATCH
        jmp Commands::Fail
    L_F7ED:
        lda FileNameTrack
        and #$3F
        sta Track
        sta Temporary + 4
        lda FileNameSector
        sta Sector
        sta Temporary + 5
        jsr OpenReadChannel
        ldy Channel
        lda FileNameEntry
        sta ChannelEntry,y
        lda FileNameDrive
        and #$1F
        sta a:ChannelFileType,y
        jmp L_F83B
    L_F80F:
        jsr OpenWriteChannel
        lda Track
        pha
        lda Sector
        pha
        jsr Directory::AddEntry
        ldx Channel
        lda FreeEntrySector
        and #$1F
        sta ChannelEntry,x
        lda FreeEntryIndex
        and #$E0
        ora ChannelEntry,x
        sta ChannelEntry,x
        lda FileType
        asl a
        ora DriveNumber
        sta ChannelFileType,x
        pla
        sta Temporary + 5
        pla
        sta Temporary + 4
    L_F83B:
        ldx SavedSecondary
        dex
        dex
        bpl L_F84E
        lda DriveNumber
        lsr a
        lda Temporary + 4
        rol a
        sta LastProgramTrack
        lda Temporary + 5
        sta LastProgramSector
    L_F84E:
        jmp Commands::Finish
.endproc

;; TODO
.proc LoadDirectory
        lda #Commands::LOAD_STRUCTURE
        sta CommandNumber
        ldx CommandLength
        dex
        bne L_F86C
        lda #'*'
        sta CommandBuffer
        lda #$80
        sta FileNameTrack
        ora LastDrive
        sta FileNameDrive
        inc FirstStreamEnd
        inc SecondStreamEnd
        bne L_F8A7
    L_F86C:
        dex
        bne L_F88A
        lda CommandBuffer + 1
        jsr Commands::DriveDigit
        bmi L_F88A
        and #$01
        sta FileNameDrive
        inc FirstStreamEnd
        inc SecondStreamEnd
        inc FileNameStart
        lda #$80
        sta FileNameTrack
        lda #'*'
        sta CommandBuffer + 1
        bne L_F8A7
    L_F88A:
        ldx #$00
        lda #':'
        jsr Commands::ScanFor
        bne L_F89A
        ldy #$00
        jsr Commands::Prepare::L_F181
        ldy #$03
    L_F89A:
        dey
        dey
        sty FileNameStart
        jsr Commands::ParseNames::L_F0C2
        jsr Commands::TakeType
        jsr Commands::SetDrives
    L_F8A7:  ; 4040: Search
        jsr Directory::ChooseDrives
        jsr Directory::HeaderLine
        jsr Directory::FindFile::L_F2E1
        jsr Directory::StartListing
        jsr GetByte
        ldx Channel
        sta ChannelByte,x
        lda DriveNumber
        sta LastDrive
        ora #TYPE_PROGRAM + TYPE_PROGRAM
        sta ChannelFileType,x
        lda #$00
        sta CommandPointer
        rts
.endproc

.endscope
