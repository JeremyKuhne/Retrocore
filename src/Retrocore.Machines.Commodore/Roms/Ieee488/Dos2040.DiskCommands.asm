; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: THE DISK COMMANDS AND THE VECTORS ($F8C8-$FFFF)

.scope Commands continued

;; TODO
.proc New
        jsr SetFirstDrive
        lda FileNameDrive
        bpl L_F8D4
        lda #ERROR_INVALID_NAME
        jmp Fail
    L_F8D4:  ; 4040: Drive
        and #$01
        sta DriveNumber
        asl a
        tax
        jsr Bam::TurnOnActivityLed
        ldy FileNameStart + 1
        cpy CommandLength
        beq L_F8F6
        lda a:CommandBuffer,y
        sta DiskId,x
        lda a:CommandBuffer + 1,y
        sta DiskId + 1,x
        lda #$01
        sta Track
        jsr Format
        beq L_F8F9
    L_F8F6:
        jsr Bam::InitializeDrive
    L_F8F9:
        ldx DriveNumber
        lda BamPages,x
        sta Pointer + 1
        lda #$00
        sta Pointer
        tay
    L_F905:
        sta (Pointer),y
        iny
        bne L_F905
        txa
        clc
        adc #BAM_BUFFER
        sta JobNumber
        asl a
        tax
        lda #Directory::DISK_LABEL_OFFSET
        sta BufferPositions,x
        lda #$04
        sta Sector
        lda #Directory::DIRECTORY_TRACK
        sta Track
    L_F91E:
        jsr Jobs::WriteTrackSector
        lda Sector
        clc
        adc #$03
        sta Sector
        cmp #$14
        bcc L_F91E
        sbc #$13
        sta Sector
        tax
        dex
        bne L_F91E
        ldy #$01
        lda #$FF
        sta (Pointer),y
        jsr Jobs::WriteTrackSector
        dec Sector
        jsr Bam::BuildEmpty
        ldy #$48
        lda #$12
        sta (Pointer),y
        iny
        lda #$FC
        sta (Pointer),y
        ldy JobNumber
        ldx FileNameStart
        lda #$1B
        jsr CopyName
        ldy #$12
        lda DriveNumber
        asl a
        tax
        lda DiskId,x
        sta (BufferPointer),y
        iny
        lda DiskId + 1,x
        sta (BufferPointer),y
        iny
        lda #$20
        sta (BufferPointer),y
        iny
        sta (BufferPointer),y
        jsr Jobs::WriteTrackSector
        jmp Finish
.endproc

;; TODO
.proc Scratch
        jsr TakeType
        jsr SetDrives
        jsr Directory::ChooseDrives
        lda #$00
        sta FilesScratched
        jsr Directory::FindFile::L_F2E1
        bmi L_F9A8
    L_F986:
        jsr Directory::DeleteEntry
        ldx EntryFound
        lda #$20
        and FileNameDrive,x
        bne L_F9A0
        ldx EntryFound
        lda FileNameTrack,x
        and #$7F
        sta Track
        lda FileNameSector,x
        sta Sector
        jsr Bam::FreeChain
    L_F9A0:
        inc FilesScratched
        jsr Directory::FindFile
        bpl L_F986
    L_F9A8:
        lda FilesScratched
        sta Track
        lda #$01
        ldy #$00
        sty Sector
        jmp Finish::L_F07A
.endproc

.endscope

.scope Bam continued

;; TODO
.proc FreeChain
        jsr MarkFree
        jsr Files::OpenInternalRead
    L_F9BC:  ; 4040: Next
        lda #$00
        jsr Files::SetPointer
        jsr Files::ReadByte
        sta Track
        jsr Files::ReadByte
        sta Sector
        lda Track
        bne L_F9D5
        jsr WriteForChannel
        jmp Files::FreeChannel
    L_F9D5:  ; 4040: FreeNext
        jsr MarkFree
        jsr Files::FollowLink
        jmp L_F9BC
.endproc

.endscope

.scope Directory continued

;; TODO
.proc DeleteEntry
        ldy #$00
        tya
        sta (BufferPointer),y
        iny
        sta (BufferPointer),y
        dey
        jsr Files::GetActiveBuffer
        jmp Jobs::WriteTrackSector
.endproc

.endscope

.scope Commands continued

;; TODO
.proc Duplicate
        lda #'='
        jsr ScanFor
        bne L_F9F9
    L_F9F4:
        lda #ERROR_SYNTAX
        jmp Fail
    L_F9F9:
        lda a:CommandBuffer,y
        jsr DriveDigit
        bmi L_F9F4
        tax
        dey
        dey
        lda a:CommandBuffer,y
        jsr DriveDigit
        bmi L_F9F4
        eor #$01
        sta DriveNumber
        lda #LED_DRIVE0 + LED_DRIVE1
        ora Riot2PortB
        sta Riot2PortB
        jsr Bam::InitializeDrive
        lda DriveNumber
        eor #$01
        sta DriveNumber
        asl a
        tay
        eor #$02
        tax
        lda DiskId,x
        sta a:DiskId,y
        lda DiskId + 1,x
        sta a:DiskId + 1,y
        lda #$01
        sta Track
        jsr Format
    L_FA37:  ; 4040: NextTrack
        lda Track
        jsr SectorsOnTrack
        sta Sector
        dec Sector
        jsr CopyTrack
        inc Track
        lda Track
        cmp #TRACK_LIMIT
        bne L_FA37
        jsr Bam::InitializeDrive
        jmp Finish
.endproc

;; TODO
.proc CopyTrack
        jsr SetCopyTracks
    L_FA54:
        jsr SetCopyHeaders
        jsr ReadCopyBlocks
        jsr WriteCopyBlocks
        lda Sector
        bpl L_FA54
        rts
.endproc

;; TODO
.proc SetCopyTracks
        ldx #LAST_COPY_BUFFER
        lda Track
    L_FA66:
        sta JobTracks,x
        dex
        bpl L_FA66
        rts
.endproc

;; TODO
.proc SetCopyHeaders
        lda DriveNumber
        eor #$01
        sta JobCommand
        lda #LAST_COPY_BUFFER
        sta Temporary + 2
    L_FA77:
        lda Temporary + 2
        asl a
        asl a
        asl a
        tay
        lda DriveNumber
        asl a
        tax
        lda DiskId,x
        sta JobHeaders,y
        lda DiskId + 1,x
        sta JobHeaders + 1,y
        lda Track
        sta JobHeaders + 2,y
        lda Sector
        sta JobHeaders + 3,y
        dec Sector
        bmi L_FA9F
        dec Temporary + 2
        bpl L_FA77
        inc Temporary + 2
    L_FA9F:  ; 4040: Return
        rts
.endproc

;; TODO
.proc ReadCopyBlocks
        lda JobCommand
        ora #JOB_READ
        sta JobCommand
        ldx Temporary + 2
    L_FAA8:
        sta JobQueue,x
        cpx #LAST_COPY_BUFFER
        beq L_FAB2
        inx
        bne L_FAA8
    L_FAB2:
        ldx Temporary + 2
        ldy #10
    L_FAB6:
        lda JobQueue,x
        bmi L_FAB6
        cmp #$04
        beq L_FAD0
        cmp #$01
        beq L_FAD0
        dey
        bpl L_FAC9
        jmp Errors::JobError
    L_FAC9:
        lda JobCommand
        sta JobQueue,x
        bmi L_FAB6
    L_FAD0:  ; 4040: CheckLast
        cpx #LAST_COPY_BUFFER
        beq L_FAD7
        inx
        bne L_FAB6
    L_FAD7:  ; 4040: Return
        rts
.endproc

;; TODO
.proc WriteCopyBlocks
        lda #JOB_WRITE
        ora DriveNumber
        sta JobCommand
        ldx Temporary + 2
    L_FAE0:
        ldy JobQueue,x
        cpy #$04
        bne L_FAF0
        lda #$01
        sta JobQueue,x
        lda JobCommand
        bne L_FAF3
    L_FAF0:
        sta JobQueue,x
    L_FAF3:
        cpx #LAST_COPY_BUFFER
        beq L_FAFA
        inx
        bne L_FAE0
    L_FAFA:
        ldx Temporary + 2
    L_FAFC:
        lda JobQueue,x
        bmi L_FAFC
        cmp #$01
        beq L_FB0C
        lda JobCommand
        sta JobQueue,x
        bmi L_FAFC
    L_FB0C:  ; 4040: CheckLast
        cpx #LAST_COPY_BUFFER
        beq L_FB13
        inx
        bne L_FAFC
    L_FB13:  ; 4040: Return
        rts
.endproc

;; TODO
.proc Format
        ldy #$00
    L_FB16:  ; 4040: CopyCode
        lda L_E040,y
        sta Buffers,y
        lda L_E040 + $100,y
        sta Buffers + $100,y
        iny
        bne L_FB16
        lda #$00
        jsr Jobs::SetHeader::L_E86B
        lda #$01
        sta JobTracks
        lda DriveNumber
        ora #JOB_EXECUTE
        sta JobQueue
    L_FB36:  ; 4040: Wait
        lda JobQueue
        bmi L_FB36
        cmp #$01
        beq L_FB46
        lda #$03
        ldx #$00
        jmp Errors::JobError
    L_FB46:  ; 4040: Return
        rts
.endproc

;; TODO
.proc Copy
        jsr SetDrives
        jsr Directory::ChooseDrives
        jsr Directory::FindAll
        lda FileNameDrive + 1
        lsr a
        and #$0F
        sta FileType
        jsr CheckFiles
        lda FileNameDrive
        and #$01
        sta DriveNumber
        lda #$00
        sta NameIndex
        jsr Files::OpenInternalWrite
        jsr Directory::AddEntry
        ldy Channel
        sty WriteChannel
        ldx NameIndex
        lda FileNameEntry,x
        sta ChannelEntry,y
        lda DriveNumber
        lsr a
        lda FileType
        rol a
        sta a:ChannelFileType,y
        ldx FirstStreamEnd
    L_FB81:
        stx SecondStreamStart
        lda FileNameSector,x
        sta Sector
        lda FileNameTrack,x
        and #$3F
        sta Track
        lda FileNameDrive,x
        and #$01
        sta DriveNumber
        jsr Files::OpenInternalRead
        lda Channel
        sta ReadChannel
        bpl L_FBAE
    L_FB9D:
        lda WriteChannel
        sta Channel
        pla
        jsr Files::WriteByte
        jsr Bam::TurnOnActivityLed
        lda ReadChannel
        sta Channel
    L_FBAE:
        jsr Files::ReadByte
        pha
        jsr Bam::TurnOnActivityLed
        ldx Channel
        lda ChannelStatus,x
        cmp #$80
        bne L_FB9D
        lda WriteChannel
        sta Channel
        pla
        jsr Files::WriteByte
        ldx SecondStreamStart
        inx
        cpx SecondStreamEnd
        bcc L_FB81
        jsr Files::Close
        jmp Finish
.endproc

;; TODO
.proc Rename
        jsr SetDrives
        lda FileNameDrive + 1
        and #$01
        sta FileNameDrive + 1
        cmp FileNameDrive
        beq L_FBE2
        ora #$80
    L_FBE2:  ; 4040: LookUp
        sta FileNameDrive
        jsr Directory::ChooseDrives
        jsr Directory::FindAll
        jsr CheckFiles
        lda FileNameDrive + 1
        and #$01
        sta DriveNumber
        lda FileNameEntry + 1
        pha
        and #$1F
        sta Sector
        jsr Jobs::ReadTrackSector
        pla
        and #$E0
        ora #$05
        jsr Files::SetPointer
        jsr Files::GetActiveBuffer
        tay
        ldx FileNameStart
        lda #$10
        jsr CopyName
        jsr Jobs::WriteTrackSector
        jmp Finish
.endproc

;; TODO
.proc CheckFiles
        ldx SecondStreamEnd
    L_FC18:
        dex
        cpx FirstStreamEnd
        bcc L_FC28
        lda FileNameTrack,x
        and #$7F
        bne L_FC18
        lda #ERROR_FILE_NOT_FOUND
        jmp Fail
    L_FC28:
        lda FileNameTrack,x
        and #$7F
        beq L_FC33
        lda #ERROR_FILE_EXISTS
        jmp Fail
    L_FC33:  ; 4040: Next
        dex
        bpl L_FC28
        rts
.endproc

.endscope

.scope Directory continued

;; TODO
.proc Validate
        jsr Commands::ParseDriveOnly
        jsr Bam::TurnOnActivityLed
        jsr Bam::InitializeDrive
        jsr Bam::SetPointerAndBuildEmpty
        lda #$00
        sta FreeEntryIndex
        jsr Search
        bne L_FC6F
    L_FC4C:  ; 4040: Finish
        lda #$00
        sta Sector
        lda #DIRECTORY_TRACK
        sta Track
        jsr MarkFileBlocks
        jsr Bam::WriteForChannel
        jmp Commands::Finish
    L_FC5D:
        iny
        lda (BufferPointer),y
        sta Track
        iny
        lda (BufferPointer),y
        sta Sector
        jsr MarkFileBlocks
    L_FC6A:
        jsr Search::L_F419
        beq L_FC4C
    L_FC6F:
        lda (BufferPointer),y
        bmi L_FC5D
        jsr DeleteEntry
        jmp L_FC6A
.endproc

;; TODO
.proc MarkFileBlocks
        jsr Bam::SetPointer
        jsr Bam::MarkUsed
        jsr Files::OpenInternalRead
    L_FC82:  ; 4040: Next
        lda #$00
        jsr Files::SetPointer
        jsr Files::GetByte
        sta Track
        jsr Files::GetByte
        sta Sector
        lda Track
        bne L_FC98
        jmp Files::FreeChannel
    L_FC98:  ; 4040: Mark
        jsr Bam::MarkUsed
        jsr Files::FollowLink
        jmp L_FC82
.endproc

.endscope

.scope Bam continued

;; TODO
.proc SetPointerAndBuildEmpty
        lda DriveNumber
        clc
        adc #>Drive0Bam
        sta Pointer + 1
        lda #$00
        sta Pointer
.endproc

;; TODO
.proc BuildEmpty
        lda Sector
        pha
        ldx #$00
        ldy #$00
        sty Sector
    L_FCB5:
        lda ZoneSectorCounts,x
        sta (Pointer),y
        iny
        lda #$FF
        sta (Pointer),y
        iny
        sta (Pointer),y
        iny
        lda ZoneHighSectorBits,x
        sta (Pointer),y
        iny
        inc Sector
        lda ZoneLastTracks,x
        cmp Sector
        bcs L_FCB5
        inx
        cpx #$04
        bcc L_FCB5
        ldy #$00
        lda #Directory::DIRECTORY_TRACK
        sta (Pointer),y
        iny
        tya
        sta (Pointer),y
        iny
        sta (Pointer),y
        iny
        lda #$00
        sta (Pointer),y
        pla
        sta Sector
        rts
.endproc

.endscope

.scope Commands continued

;; TODO
.proc Memory
        lda CommandBuffer + 1
        cmp #'-'
        bne L_FD23
        lda CommandBuffer + 2
        cmp #'W'
        beq L_FD28
        cmp #'R'
        beq L_FD0F
        cmp #'E'
        bne L_FD23
        jsr SetMemoryAddress
        jsr L_FD0C
    L_FD07:
        lda #$00
        sta CommandPointer
        rts
    L_FD0C:
        jmp (Temporary)
    L_FD0F:
        jsr SetMemoryAddress
        lda (Temporary),y
        sta Directory::ListingLine
        sta ChannelByte + MESSAGE_CHANNEL
        lda #<ErrorBuffer
        sta CommandPointer + 2
        sta ChannelLastByte + MESSAGE_CHANNEL
        jmp L_FD07
    L_FD23:
        lda #ERROR_INVALID_COMMAND
        jmp Fail
    L_FD28:
        jsr SetMemoryAddress
    L_FD2B:
        lda a:CommandBuffer + 6,y
        sta (Temporary),y
        iny
        cpy CommandBuffer + 5
        bcc L_FD2B
        jmp L_FD07
.endproc

;; TODO
.proc SetMemoryAddress
        lda CommandBuffer + 3
        sta Temporary
        lda CommandBuffer + 4
        sta Temporary + 1
        ldy #$00
        rts
.endproc

;; TODO
.proc User
        ldy CommandBuffer + 1
        cpy #'0'
        bne L_FD52
    L_FD49:  ; 4040: Reset
        lda #<UserCommandVectors
        sta UserVectorsPointer
        lda #>UserCommandVectors
        sta UserVectorsPointer + 1
        rts
    L_FD52:  ; 4040: Run
        jsr UserJump
        jmp Finish
.endproc

;; TODO
.proc UserJump
        dey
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

;; TODO
.proc OpenDirect
        ldx CommandLength
        dex
        bne L_FD7C
        lda #$01
        jsr GetReadChannel
        jmp L_FDBA
    L_FD77:  ; 4040: NoChannel
        lda #ERROR_NO_CHANNEL
        jmp Commands::Fail
    L_FD7C:  ; 4040: Requested
        ldy #$01
        jsr Commands::BlockParameters::L_FE41
        ldx FileNameSector
        cpx #BUFFER_COUNT
        bcs L_FD77
        lda #$00
        sta Temporary
        sta Temporary + 1
        sec
    L_FD8E:  ; 4040: Bit
        rol Temporary
        rol Temporary + 1
        dex
        bpl L_FD8E
        lda Temporary
        and BuffersInUse
        bne L_FD77
        lda Temporary + 1
        and BuffersInUse + 1
        bne L_FD77
        lda Temporary
        ora BuffersInUse
        sta BuffersInUse
        lda Temporary + 1
        ora BuffersInUse + 1
        sta BuffersInUse + 1
        lda #$00
        jsr GetReadChannel
        lda Channel
        asl a
        tax
        lda FileNameSector
        sta ChannelBuffer,x
    L_FDBA:
        lda SecondaryAddress
        asl a
        tax
        lda SecondaryChannels,x
        sta SecondaryChannels + 1,x
        tay
        lda #$FF
        sta a:ChannelLastByte,y
        lda #CHANNEL_RANDOM
        sta a:ChannelStatus,y
        tya
        asl a
        tax
        lda ChannelBuffer,x
        sta ChannelByte,y
        asl a
        tax
        lda #$01
        sta BufferPositions,x
        lda #TYPE_DIRECT + TYPE_DIRECT
        sta a:ChannelFileType,y
        jmp Commands::Finish
.endproc

.endscope

.scope Commands continued

;; TODO
.proc Block
        ldy #$00
        ldx #$00
        lda #'-'
        jsr ScanFor
        bne L_FDFA
    L_FDF0:  ; 4040: BadCommand
        lda #ERROR_INVALID_COMMAND
        jmp Fail
    L_FDF5:  ; 4040: BadSyntax
        lda #ERROR_SYNTAX
        jmp Fail
    L_FDFA:  ; 4040: Dash
        txa
        bne L_FDF5
        ldx #BLOCK_SUBCOMMAND_COUNT - 1
        lda a:CommandBuffer,y
    L_FE02:  ; 4040: Search
        cmp Subcommands,x
        beq L_FE0C
        dex
        bpl L_FE02
        bmi L_FDF0
    L_FE0C:
        stx CommandNumber
        jsr BlockParameters
        lda CommandNumber
        asl a
        tax
        lda SubcommandHandlers + 1,x
        sta Temporary + 1
        lda SubcommandHandlers,x
        sta Temporary
        jmp (Temporary)

    ;; The block commands' letters.
    Subcommands:
        .byte "AFRWEP"
        .assert * = Subcommands + BLOCK_SUBCOMMAND_COUNT, "BLOCK_SUBCOMMAND_COUNT letters."

    ;; Each block command's routine.
    SubcommandHandlers:
        .word BlockAllocate
        .word BlockFree
        .word BlockRead
        .word BlockWrite
        .word BlockExecute
        .word SetBufferPosition
.endproc

;; TODO
.proc BlockParameters
        ldy #$00
        ldx #$00
        lda #':'
        jsr ScanFor
        bne L_FE41
        ldy #$03
    L_FE41:  ; 4040: FromY
        lda a:CommandBuffer,y
        cmp #' '
        beq L_FE50
        cmp #CURSOR_RIGHT
        beq L_FE50
        cmp #','
        bne L_FE56
    L_FE50:  ; 4040: Skip
        iny
        cpy CommandLength
        bcc L_FE41
        rts
    L_FE56:
        jsr ParseNumber
        inc FirstStreamEnd
        ldy SecondStreamStart
        cpx #FILE_NAME_COUNT - 1
        bcc L_FE50
        bcs Block::L_FDF5
.endproc

;; TODO
.proc ParseNumber
        lda #$00
        sta Temporary
        sta Temporary + 1
        sta Temporary + 3
        ldx #$FF
    L_FE6D:  ; 4040: Digit
        lda a:CommandBuffer,y
        cmp #'0' + 16
        bcs L_FE8B
        cmp #'0'
        bcc L_FE8B
        and #$0F
        pha
        lda Temporary + 1
        sta Temporary + 2
        lda Temporary
        sta Temporary + 1
        pla
        sta Temporary
        iny
        cpy CommandLength
        bcc L_FE6D
    L_FE8B:
        sty SecondStreamStart
        clc
        lda #$00
    L_FE90:  ; 4040: Place
        inx
        cpx #$03
        bcs L_FEA4
        ldy Temporary,x
    L_FE97:  ; 4040: Add
        dey
        bmi L_FE90
        adc PlaceValues,x
        bcc L_FE97
        clc
        inc Temporary + 3
        bne L_FE97
    L_FEA4:  ; 4040: Store
        pha
        ldx FirstStreamEnd
        lda Temporary + 3
        sta FileNameTrack,x
        pla
        sta FileNameSector,x
        rts
.endproc

;; 1, 10, 100: the decimal places.
PlaceValues:
    .byte 1, 10, 100

;; TODO
.proc BlockFree
        jsr CheckBlock
        jsr Bam::MarkFree
        jmp Finish
.endproc

;; TODO
.proc BlockAllocate
        jsr CheckBlock
        ldx DriveNumber
        lda BamPages,x
        sta BamPointer + 1
    L_FEC5:  ; 4040: NextTrack
        jsr Bam::LoadTrack
    L_FEC8:  ; 4040: Search
        jsr Bam::LoadTrack::L_E587
        bcs L_FEF2
        ldx Sector
        inx
        stx Sector
        stx PendingError
        cpx SectorLimit
        bcc L_FEC8
        lda #$00
        sta Sector
        ldx Track
        inx
        stx Track
        cpx #TRACK_LIMIT
        bcs L_FEEB
        jsr CheckBlock::L_FFC9
        bcc L_FEC5
    L_FEEB:  ; 4040: Taken
        sta Track
    L_FEED:  ; 4040: NoBlock
        lda #ERROR_NO_BLOCK
        jmp Errors::Abort
    L_FEF2:  ; 4040: Free
        ldx PendingError
        bne L_FEED
        jsr Bam::MarkUsed
        jmp Finish
.endproc

;; TODO
.proc FetchBlock
        jsr CheckChannelBlock
        jmp Jobs::ReadTrackSector
.endproc

;; TODO
.proc PeekByte
        jsr Files::BufferIndexes
        lda (BufferPositions,x)
        rts
.endproc

;; TODO
.proc BlockRead
        jsr FetchBlock
        lda #$00
        jsr Files::SetPointer
        jsr PeekByte
        jsr SetLastByte
        jsr Files::NextByte::L_ED2C
        jmp Finish
.endproc

;; TODO
.proc SetLastByte
        sta a:ChannelLastByte,y
        lda #CHANNEL_RANDOM
        sta ChannelByte,y
        rts
.endproc

;; TODO
.proc UserRead
        jsr BlockParameters
        jsr FetchBlock
        ldy Channel
        lda a:ChannelLastByte,y
        sta ChannelByte,y
        lda #$FF
        jsr SetLastByte
        lda #$00
        jsr Files::SetPointer
        jmp Finish
.endproc

;; TODO
.proc BlockWrite
        jsr CheckChannelBlock
        jsr Files::GetPointer
        tay
        dey
        cmp #$02
        bcs L_FF4F
        ldy #$01
    L_FF4F:  ; 4040: SetCount
        lda #$00
        jsr Files::SetPointer
        tya
        jsr Files::PutByte
        txa
        pha
        jsr Jobs::WriteTrackSector
        pla
        tax
        jsr Files::NextByte::L_ED2E
        jmp Finish
.endproc

;; TODO
.proc UserWrite
        jsr BlockParameters
        jsr CheckChannelBlock
        jsr Jobs::WriteTrackSector
        jmp Finish
.endproc

;; TODO
.proc BlockExecute
        jsr FetchBlock
        lda #$00
        sta Temporary
        ldx JobNumber
        lda BufferPages,x
        sta Temporary + 1
        jsr L_FF85
        jmp Finish
    L_FF85:  ; 4040: Call
        jmp (Temporary)
.endproc

;; TODO
.proc SetBufferPosition
        jsr FindBlockChannel
        lda JobNumber
        asl a
        tax
        ldy FileNameSector + 1
        dey
        sty BufferPositions,x
        jsr Files::NextByte::L_ED1A
        jmp Finish
.endproc

;; TODO
.proc FindBlockChannel
        ldx NameIndex
        inc NameIndex
        lda FileNameSector,x
        tay
        dey
        dey
        cpy #COMMAND_SECONDARY - 2
        bcc L_FFAC
    L_FFA7:  ; 4040: NoChannel
        lda #ERROR_NO_CHANNEL
        jmp Fail
    L_FFAC:  ; 4040: Valid
        sta SecondaryAddress
        jsr Files::FindReadChannel
        bcs L_FFA7
        jsr Files::GetActiveBuffer
        sta JobNumber
        rts
.endproc

;; TODO
.proc CheckBlock
        ldx NameIndex
        lda FileNameSector,x
        and #$01
        sta DriveNumber
        lda FileNameSector + 2,x
        sta Sector
        lda FileNameSector + 1,x
        sta Track
    L_FFC9:
        lda Track
        tax
        dex
        cpx #TRACK_LIMIT - 1
        bcs L_FFDF
        jsr SectorsOnTrack
        sta SectorLimit
        lda Sector
        cmp SectorLimit
        bcs L_FFDF
        jmp Bam::TurnOnActivityLed
    L_FFDF:
        lda #$22
        jmp Errors::Abort
.endproc

;; TODO
.proc CheckChannelBlock
        jsr FindBlockChannel
        jmp CheckBlock
.endproc

.endscope

;; The U commands' table, which <Commands::UserVectorsPointer> points to: U1 to U9, then U: and U;, each the word at
;; the byte offset twice the digit less one. U1 and U2 read and write a block, U3 to U5 jump into buffer 2, U6 to U8
;; into the expansion ROM, and the last three words are the 6502's NMI, reset and IRQ vectors.
UserCommandVectors:
    .word Commands::UserRead
    .word Commands::UserWrite

    ; U3 to U5: three bytes apart in buffer 2, room for a JMP each.
    .word Buffers + $200
    .word Buffers + $200 + 3
    .word Buffers + $200 + 6

    ; U6 to U8: the expansion ROM's entries.
    .word ExpansionRomUser6
    .word ExpansionRomUser6 + 3
    .word ExpansionRomUser6 + 6

    ; The 6502's vectors: NMI, RESET and IRQ, which ATN's interrupt is.
    .assert * = $FFFA, "The processor's vectors end the user commands' table."
    .word ExpansionRomNmi
    .word Startup::Reset
    .word Ieee::AtnInterrupt
