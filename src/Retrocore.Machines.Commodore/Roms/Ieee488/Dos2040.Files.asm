; retrocore: style=strict
; COMMODORE 2040 DOS 1.2: CHANNELS, BUFFERS AND THE JOB QUEUE ($E813-$EF27)
    L_E813:  ; 4040: Direct
        lda DataByte
        jsr PutByte
        ldy Channel
        jmp NextByte::L_ED2E
    L_E81D:  ; 4040: ToCommand
        lda #COMMAND_CHANNEL
        sta Channel
        jsr GetPointer
        cmp #COMMAND_LENGTH_MAX + 1
        beq L_E82D
        lda DataByte
        jsr PutByte
    L_E82D:  ; 4040: CheckEnd
        lda MoreBytes
        beq L_E832
        rts
    L_E832:
        lda SecondaryCommand
        bpl L_E839
        jmp Open
    L_E839:
        inc CommandWaiting
        rts
.endproc

.endscope

.scope Jobs continued

;; TODO
.proc Poll
        lda JobQueue,x
        bmi L_E855
        beq L_E857
        cmp #$01
        beq L_E857
        dec ErrorCounts,x
        bpl L_E84F
        jmp Errors::JobError
    L_E84F:
        lda LastJobs,x
        sta JobQueue,x
    L_E855:
        sec
        rts
    L_E857:
        clc
        rts
.endproc

;; TODO
.proc Wait
        jsr Poll
        bcs Wait
        rts
.endproc

;; TODO
.proc WaitAll
        ldx #BAM_BUFFER + 1
    L_E861:
        jsr Wait
        dex
        bpl L_E861
        rts
.endproc

;; TODO
.proc SetHeader
        jsr Files::GetActiveBuffer
    L_E86B:
        tax
        asl a
        asl a
        asl a
        tay
        lda Track
        sta JobHeaders + 2,y
        lda Sector
        sta JobHeaders + 3,y
        lda DriveNumber
        asl a
        tax
        lda DiskId,x
        sta JobHeaders,y
        lda DiskId + 1,x
        sta JobHeaders + 1,y
        rts
.endproc

.endscope

.scope Files continued

;; TODO
.proc PutByte
        pha
        jsr GetActiveBuffer
        bpl L_E895
        pla
        lda #ERROR_FILE_NOT_OPEN
        jmp Commands::Fail
    L_E895:  ; 4040: IntoBuffer
        asl a
        tax
        pla
        sta (BufferPositions,x)
        inc BufferPositions,x
        rts
.endproc

;; TODO
.proc GetActiveBuffer
        lda Channel
        asl a
        tax
        lda ChannelBuffer,x
        bpl L_E8A7
        lda ChannelSecondBuffer,x
    L_E8A7:
        rts
.endproc

.endscope

.scope Commands continued

;; TODO
.proc Initialize
        jsr ParseDriveOnly
        jsr Bam::InitializeDrive
        lda Structure
        bpl L_E8BE
        jsr Directory::ToggleDrive
        jsr Bam::TurnOnActivityLed
        jsr Bam::InitializeDrive
        jsr Directory::ToggleDrive
    L_E8BE:  ; 4040: Done
        jmp Finish
.endproc

.endscope

.scope Bam continued

;; TODO
.proc InitializeDrive
        jsr Files::FreeDriveChannels
        lda DriveNumber
        clc
        adc #BAM_BUFFER
        sta JobNumber
        tax
        lda #$01
        sta JobTracks,x
        lda DriveNumber
        ora #JOB_BUMP
        jsr Jobs::Run
        lda #Directory::DIRECTORY_TRACK
        ldx JobNumber
        sta JobTracks,x
        lda DriveNumber
        ora #JOB_SEEK
        jsr Jobs::Run
        lda JobNumber
        tax
        asl a
        asl a
        asl a
        tay
        lda #$00
        sta JobHeaders + 3,y
        lda DriveNumber
        ora #JOB_READ
        jsr Jobs::Run
        lda DriveNumber
        asl a
        tax
        lda JobHeaders,y
        sta DiskId,x
        lda JobHeaders + 1,y
        sta DiskId + 1,x
        rts
.endproc

.endscope

.scope Jobs continued

;; TODO
.proc Run
        sta JobCommand
    L_E90A:
        lda #10
        sta ErrorCounts,x
        lda JobTracks,x
        beq L_E932
        cmp #TRACK_LIMIT
        bcs L_E932
    L_E918:
        lda JobCommand
        sta JobQueue,x
        sta LastJobs,x
    L_E920:
        lda JobQueue,x
        bmi L_E920
        cmp #$01
        beq L_E931
        dec ErrorCounts,x
        bne L_E918
        jmp Errors::JobError
    L_E931:
        rts
    L_E932:
        sta Track
        txa
        asl a
        asl a
        asl a
        tax
        lda JobHeaders + 3,x
        sta Sector
        lda #$20
        jmp Errors::Abort
.endproc

.endscope

.scope Files continued

;; TODO
.proc StartDoubleRead
        jsr GetActiveBuffer
        jsr Jobs::SetHeader
        jsr ReadFileBlock
        jsr Jobs::Wait
        jsr GetByte
        sta Track
        jsr GetByte
        sta Sector
        lda Track
        bne L_E95E
        rts
    L_E95E:  ; 4040: ReadNext
        jsr SwapBuffers
        jsr Jobs::SetHeader
        jsr ReadFileBlock
        jmp SwapBuffers
.endproc

;; TODO
.proc ReadFileBlock
        lda #JOB_READ
        bne WriteFileBlock::L_E970
.endproc

;; TODO
.proc WriteFileBlock
        lda #JOB_WRITE
    L_E970:
        sta JobCommand
        jsr GetActiveBuffer
        tax
        asl a
        asl a
        asl a
        tay
        lda JobHeaders + 2,y
        beq Jobs::Run::L_E932
        cmp #TRACK_LIMIT
        bcs Jobs::Run::L_E932
        sta JobTracks,x
        lda #10
        sta Jobs::ErrorCounts,x
        lda LastJobs,x
        and #$01
        ora JobCommand
        sta LastJobs,x
        sta JobQueue,x
        txa
        pha
        asl a
        tax
        lda #$00
        sta BufferPositions,x
        lda Channel
        asl a
        tax
        inc ChannelBlocks,x
        bne L_E9AA
        inc ChannelBlocksHigh,x
    L_E9AA:  ; 4040: Done
        pla
        tax
        rts
.endproc

;; TODO
.proc FindWriteChannel
        sec
        bcs FindReadChannel::L_E9B1
.endproc

;; TODO
.proc FindReadChannel
        clc
    L_E9B1:
        php
        lda SecondaryAddress
        cmp #LAST_SECONDARY + 1
        bcc L_E9BA
        and #$0F
    L_E9BA:
        asl a
        plp
        adc #$00
        tax
        lda SecondaryChannels,x
        sta Channel
        tax
        cmp #$FF
        beq L_E9CA
        rts
    L_E9CA:
        sec
        rts
.endproc

;; TODO
.proc BufferIndexes
        jsr GetActiveBuffer
        asl a
        tax
        ldy Channel
        rts
.endproc

;; TODO
.proc GetByte
        jsr BufferIndexes
        lda a:ChannelLastByte,y
        beq L_E9EE
        lda (BufferPositions,x)
        pha
        lda BufferPositions,x
        cmp a:ChannelLastByte,y
        bne L_E9EA
        lda #$FF
        sta BufferPositions,x
    L_E9EA:  ; 4040: Next
        pla
        inc BufferPositions,x
        rts
    L_E9EE:  ; 4040: NotLastBlock
        lda (BufferPositions,x)
        inc BufferPositions,x
        rts
.endproc

;; TODO
.proc ReadByte
        jsr GetByte
        bne L_EA29
        sta DataByte
        lda a:ChannelLastByte,y
        beq L_EA07
        lda #CHANNEL_TALK_LAST
        sta a:ChannelStatus,y
        lda DataByte
        rts
    L_EA07:  ; 4040: NextBlock
        jsr SwapBuffers
        jsr GetByte
        cmp #$00
        beq L_EA2A
        sta Track
        jsr GetByte
        sta Sector
        jsr SwapBuffers
        jsr SetDriveFromBuffer
        jsr Jobs::SetHeader
        jsr ReadFileBlock
        jsr SwapBuffers
        lda DataByte
    L_EA29:  ; 4040: Done
        rts
    L_EA2A:  ; 4040: LastBlock
        jsr GetByte
        ldy Channel
        sta a:ChannelLastByte,y
        lda DataByte
        rts
.endproc

;; TODO
.proc WriteByte
        jsr PutByte
        beq L_EA3B
        rts
    L_EA3B:  ; 4040: NextBlock
        jsr SetDriveFromBuffer
        jsr Bam::AllocateNext
        lda Track
        jsr PutByte
        lda Sector
        jsr PutByte
        jsr WriteFileBlock
        lda #$02
        jsr SetPointer
        jsr SwapBuffers
        jmp Jobs::SetHeader
.endproc

;; TODO
.proc AdvancePointer
        sta Temporary
        jsr GetPointer
        clc
        adc Temporary
        sta BufferPositions,x
        sta BufferPointer
        rts
.endproc

;; TODO
.proc SetDriveFromBuffer
        jsr GetActiveBuffer
        tax
        lda LastJobs,x
        and #$01
        sta DriveNumber
        rts
.endproc

;; TODO
.proc OpenReadChannel
        lda #$02
        jsr GetReadChannel
        jsr SetDriveOfBuffers
        jsr StartDoubleRead
        ldx Channel
        lda #CHANNEL_TALK
        sta ChannelStatus,x
        lda #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
        sta ChannelFileType,x
        lda Track
        bne L_EA8F
        lda Sector
        sta ChannelLastByte,x
    L_EA8F:
        jsr ReadByte
        ldx Channel
        sta ChannelByte,x
        rts
.endproc

;; TODO
.proc SetDriveOfBuffers
        lda Channel
        asl a
        tax
        lda DriveNumber
        ldy ChannelBuffer,x
        sta LastJobs,y
        ldy ChannelSecondBuffer,x
        sta LastJobs,y
        sta JobQueue,y
        lda ChannelBuffer,x
        asl a
        tay
        lda #$02
        sta a:BufferPositions,y
        lda ChannelSecondBuffer,x
        ora #$80
        sta ChannelSecondBuffer,x
        asl a
        tay
        lda #$02
        sta a:BufferPositions,y
        lda #$00
        sta ChannelBlocks,x
        sta ChannelBlocksHigh,x
        ldx Channel
        lda #$00
        sta ChannelLastByte,x
        rts
.endproc

;; TODO
.proc OpenWriteChannel
        jsr Bam::AllocateFirst
        lda #$02
        jsr GetWriteChannel
        ldx Channel
        lda #TYPE_SEQUENTIAL + TYPE_SEQUENTIAL
        sta ChannelFileType,x
        lda #CHANNEL_LISTEN
        sta ChannelStatus,x
        jsr SetDriveOfBuffers
        jmp Jobs::SetHeader
.endproc

;; TODO
.proc GetWriteChannel
        sta Temporary
        jsr FindWriteChannel
        bcs L_EAF0
        jsr FreeWriteChannel
    L_EAF0:
        sec
        bcs GetReadChannel::L_EAFE
.endproc

;; TODO
.proc GetReadChannel
        sta Temporary
        jsr FindReadChannel
        bcs L_EAFD
        jsr FreeReadChannel
    L_EAFD:
        clc
    L_EAFE:
        php
        jsr AllocateChannel
        sta Channel
        lda SecondaryAddress
        asl a
        plp
        adc #$00
        tax
        lda Channel
        sta SecondaryChannels,x
    L_EB10:
        asl a
        tay
        lda #$FF
        sta a:ChannelBuffer,y
        sta a:ChannelSecondBuffer,y
    L_EB1A:  ; 4040: First
        dec Temporary
        bmi L_EB31
        jsr GetBuffer
        bpl L_EB2B
        jsr ReleaseBuffers
        lda #ERROR_NO_CHANNEL
        jmp Commands::Fail
    L_EB2B:  ; 4040: Second
        sta a:ChannelBuffer,y
        iny
        bne L_EB1A
    L_EB31:
        rts
.endproc

;; TODO
.proc FreeChannel
        lda SecondaryAddress
        cmp #COMMAND_SECONDARY
        bne L_EB39
        rts
    L_EB39:
        jsr FreeReadChannel
        jmp FreeWriteChannel
.endproc

;; TODO
.proc FreeChannelEntry
        lda SecondaryChannels,x
        cmp #$FF
        beq L_EB5E
        sta Channel
        lda #$FF
        sta SecondaryChannels,x
        jsr ReleaseBuffers
        ldx Channel
        lda #$01
    L_EB54:
        dex
        bmi L_EB5A
        asl a
        bne L_EB54
    L_EB5A:
        ora FreeChannels
        sta FreeChannels
    L_EB5E:
        rts
.endproc

;; TODO
.proc FreeReadChannel
        lda SecondaryAddress
        asl a
        tax
        jmp FreeChannelEntry
.endproc

;; TODO
.proc FreeWriteChannel
        lda SecondaryAddress
        asl a
        tax
        inx
        jmp FreeChannelEntry
.endproc

;; TODO
.proc ReleaseBuffers
        lda Channel
        asl a
        tax
        lda ChannelBuffer,x
        cmp #$FF
        beq L_EB7B
        jsr FreeBuffer
    L_EB7B:
        lda Channel
        asl a
        tax
        lda ChannelSecondBuffer,x
        cmp #$FF
        beq FreeChannelEntry::L_EB5E
        jmp FreeBuffer
.endproc

;; TODO
.proc GetBuffer
        lda #$FF
        sta Temporary + 1
        ldx #$0F
    L_EB8E:
        rol BuffersInUse
        rol BuffersInUse + 1
        bcs L_EB99
        stx Temporary + 1
        sec
        bcs L_EBA7
    L_EB99:  ; 4040: InUse
        dex
        bpl L_EB8E
    L_EB9C:  ; 4040: Take
        ldx Temporary + 1
        bmi L_EBA5
        lda #$00
        sta JobQueue,x
    L_EBA5:
        txa
        rts
    L_EBA7:
        rol BuffersInUse
        rol BuffersInUse + 1
        dex
        bpl L_EBA7
        bmi L_EB9C
.endproc

;; TODO
.proc FreeBuffer
        and #$0F
        tay
        iny
        ldx #$10
    L_EBB6:
        ror BuffersInUse + 1
        ror BuffersInUse
        dey
        bne L_EBBE
        clc
    L_EBBE:  ; 4040: Next
        dex
        bpl L_EBB6
        rts
.endproc

;; TODO
.proc FreeAllChannels
        lda #COMMAND_SECONDARY - 1
        sta SecondaryAddress
    L_EBC6:  ; 4040: Loop
        jsr FreeChannel
        dec SecondaryAddress
        bne L_EBC6
        rts
.endproc

;; TODO
.proc FreeDriveChannels
        lda #COMMAND_SECONDARY * 2 - 1
        sta Temporary + 3
    L_EBD2:  ; 4040: Next
        ldx Temporary + 3
        lda SecondaryChannels,x
        cmp #$FF
        beq L_EBF1
        sta Channel
        txa
        lsr a
        sta SecondaryAddress
        jsr GetActiveBuffer
        tax
        lda LastJobs,x
        and #$01
        cmp DriveNumber
        bne L_EBF1
        jsr FreeChannel
    L_EBF1:  ; 4040: Skip
        dec Temporary + 3
        bpl L_EBD2
        rts
.endproc

;; TODO
.proc AllocateChannel
        ldy #$00
        lda #$01
    L_EBFA:
        bit FreeChannels
        bne L_EC07
        iny
        asl a
        bne L_EBFA
        lda #ERROR_NO_CHANNEL
        jmp Commands::Fail
    L_EC07:  ; 4040: Found
        eor #$FF
        and FreeChannels
        sta FreeChannels
        tya
        rts
.endproc

;; TODO
.proc Close
        lda SecondaryAddress
        beq L_EC50
        cmp #COMMAND_SECONDARY
        beq L_EC32
        jsr FindWriteChannel
        bcs L_EC2F
        ldx Channel
        lda ChannelFileType,x
        and #TYPE_MASK
        cmp #TYPE_DIRECT + TYPE_DIRECT
        beq L_EC2C
        jsr CloseWrite
        jsr Directory::CloseEntry
    L_EC2C:
        jsr Bam::WriteForChannel
    L_EC2F:
        jmp FreeChannel
    L_EC32:
        lda #$00
        sta SecondaryAddress
    L_EC36:
        jsr FindWriteChannel
        bcs L_EC44
        jsr CloseWrite
        jsr Directory::CloseEntry
        jsr Bam::WriteForChannel
    L_EC44:
        jsr FreeChannel
        inc SecondaryAddress
        lda SecondaryAddress
        cmp #COMMAND_SECONDARY
        bne L_EC36
        rts
    L_EC50:
        lda #$00
        sta ListingActive
        jsr FreeChannel
        lda #INTERNAL_SECONDARY
        sta SecondaryAddress
        jmp FreeChannel
.endproc

;; TODO
.proc CloseWrite
        jsr GetPointer
        cmp #$02
        bne L_EC6C
        lda #CARRIAGE_RETURN
        jsr PutByte
        lda #$03
    L_EC6C:
        sta Temporary
        dec Temporary
        jsr GetActiveBuffer
        asl a
        tax
        lda #$00
        sta BufferPositions,x
        sta (BufferPositions,x)
        inc BufferPositions,x
        lda Temporary
        sta (BufferPositions,x)
        jsr WriteFileBlock
        jmp Jobs::Wait
.endproc

.endscope

.scope Bam continued

;; TODO
.proc WriteForChannel
        jsr Files::GetActiveBuffer
        tax
        lda LastJobs,x
        and #$01
        pha
        tax
        lda #$00
        sta Sector
        lda BamPages,x
        sta Temporary + 5
        lda #$00
        sta Temporary + 4
        lda #$01
        sta Track
    L_ECA3:  ; 4040: CheckTrack
        lda Track
        asl a
        asl a
        tay
        lda (Temporary + 4),y
        sta Temporary + 3
        iny
        lda (Temporary + 4),y
        sta Temporary
        iny
        lda (Temporary + 4),y
        sta Temporary + 1
        iny
        lda (Temporary + 4),y
        sta Temporary + 2
        jsr CheckTrackCount
        inc Track
        lda Track
        cmp #TRACK_LIMIT
        bne L_ECA3
        lda #Directory::DIRECTORY_TRACK
        sta Track
        pla
        tay
        clc
        adc #BAM_BUFFER
        tax
        tya
        ora #JOB_WRITE
        jmp Jobs::Run
.endproc

.endscope

.scope Files continued

;; TODO
.proc NextByte
        ldx Channel
        lda ChannelStatus,x
        and #CHANNEL_MORE
        bne L_ECF1
        lda ChannelFileType,x
        eor #TYPE_DIRECT + TYPE_DIRECT
        lsr a
        bne L_ECEC
        lda #CHANNEL_RANDOM
        sta ChannelStatus,x
        jmp L_ED1A
    L_ECEC:  ; 4040: NotReady
        lda #CHANNEL_NOT_READY
        sta ChannelStatus,x
        rts
    L_ECF1:  ; 4040: More
        lda SecondaryAddress
        beq L_ED49
        cmp #COMMAND_SECONDARY
        bne L_ED12
        jsr GetByte
        bne L_ED43
        sta DataByte
        lda #<ErrorBuffer
        jsr SetPointer
        lda Riot2PortB
        and #255 - LED_ERROR
        sta Riot2PortB
        lda DataByte
        jmp L_ED43
    L_ED12:
        ldx Channel
        lda ChannelFileType,x
        eor #TYPE_DIRECT + TYPE_DIRECT
        bne L_ED40
    L_ED1A:
        jsr GetActiveBuffer
        asl a
        tax
        ldy Channel
        lda BufferPositions,x
        cmp a:ChannelLastByte,y
        bne L_ED2C
        lda #$00
        sta BufferPositions,x
    L_ED2C:  ; 4040: NextRandom
        inc BufferPositions,x
    L_ED2E:  ; 4040: RandomAtPointer
        lda (BufferPositions,x)
        sta ChannelByte,y
        lda BufferPositions,x
        cmp a:ChannelLastByte,y
        bne L_ED3F
        lda #CHANNEL_RANDOM_LAST
        sta a:ChannelStatus,y
    L_ED3F:  ; 4040: RandomDone
        rts
    L_ED40:  ; 4040: Sequential
        jsr ReadByte
    L_ED43:  ; 4040: Store
        ldx Channel
        sta ChannelByte,x
        rts
    L_ED49:
        lda ListingActive
        beq L_ED12
        jsr Directory::NextListingByte
        jmp L_ED43
.endproc

.endscope

.scope Directory continued

;; TODO
.proc CloseEntry
        ldx Channel
        stx WriteChannel
        lda SecondaryAddress
        pha
        lda ChannelEntry,x
        pha
        and #$1F
        sta Sector
        pla
        and #$E0
        ora #$02
        sta EntryOffset
        lda ChannelFileType,x
        and #$01
        sta DriveNumber
        lda #DIRECTORY_TRACK
        sta Track
        jsr Files::GetBuffer
        pha
        sta JobNumber
        jsr Jobs::ReadTrackSector
        ldy #$00
        lda BufferPages,x
        sta EntryPointer + 1
        lda EntryOffset
        sta EntryPointer
        lda (EntryPointer),y
        bpl L_EDB1
        and #$8F
        sta (EntryPointer),y
        iny
        lda (EntryPointer),y
        sta Track
        sty Temporary + 2
        ldy #$1B
        lda (EntryPointer),y
        pha
        dey
        lda (EntryPointer),y
        ldy Temporary + 2
        sta (EntryPointer),y
        iny
        lda (EntryPointer),y
        sta Sector
        pla
        sta (EntryPointer),y
        jsr Bam::FreeChain
        jmp L_EDB5
    L_EDB1:
        ora #$80
        sta (EntryPointer),y
    L_EDB5:
        lda WriteChannel
        asl a
        tax
        ldy #$1C
        lda ChannelBlocks,x
        sta (EntryPointer),y
        iny
        lda ChannelBlocksHigh,x
        sta (EntryPointer),y
        pla
        tax
        lda #JOB_WRITE
        ora DriveNumber
        jsr Jobs::Run
        txa
        jsr Files::FreeBuffer
        pla
        sta SecondaryAddress
        rts
.endproc

.endscope

.scope Startup continued

;; TODO
.proc SetBufferPointers
        ldx #$00
        ldy #$00
    L_EDDA:
        lda #$00
        sta BufferPositions,x
        inx
        lda BufferPages,y
        sta BufferPositions,x
        inx
        iny
        cmp #>Drive1Bam
        bne L_EDDA
        lda #<ErrorBuffer
        sta CommandPointer + 2
        lda #>ErrorBuffer
        sta CommandPointer + 3
        rts
.endproc

.endscope

.scope Files continued

;; TODO
.proc FollowLink
        jsr GetActiveBuffer
        asl a
        tax
        lda #$00
        sta BufferPositions,x
        lda (BufferPositions,x)
        beq L_EE05
        dec BufferPositions,x
        jmp ReadByte
    L_EE05:  ; 4040: Done
        rts
.endproc

;; TODO
.proc GetChannelBlock
        jsr FindReadChannel
        jsr GetActiveBuffer
        sta JobNumber
        asl a
        asl a
        asl a
        tax
        lda JobHeaders + 3,x
        sta Sector
        lda JobHeaders + 2,x
        sta Track
        rts
.endproc

.endscope

.scope Jobs continued

;; TODO
.proc ReadTrackSector
        lda #JOB_READ
        bne WriteTrackSector::L_EE23
.endproc

;; TODO
.proc WriteTrackSector
        lda #JOB_WRITE
    L_EE23:
        ora DriveNumber
        sta JobCommand
        lda JobNumber
        jsr SetHeader::L_E86B
        ldx JobNumber
        lda Track
        sta JobTracks,x
        jmp Run::L_E90A
.endproc

.endscope

.scope Files continued

;; TODO
.proc OpenInternalRead
        lda #INTERNAL_SECONDARY
        sta SecondaryAddress
        jsr OpenReadChannel
        lda #$02
        jmp SetPointer
.endproc

;; TODO
.proc OpenInternalWrite
        lda #INTERNAL_SECONDARY
        sta SecondaryAddress
        jmp OpenWriteChannel
.endproc

.endscope

.scope Directory continued

;; TODO
.proc NewBlock
        jsr Files::GetChannelBlock
        jsr Files::GetActiveBuffer
        sta NewBlockBuffer
        lda #$01
        sta Temporary
        lda SectorInterleave
        pha
        lda #$03
        sta SectorInterleave
        jsr Bam::AllocateNext::L_E491
        pla
        sta SectorInterleave
        lda #$00
        jsr Files::SetPointer
        lda Track
        jsr Files::PutByte
        lda Sector
        jsr Files::PutByte
        jsr Files::WriteFileBlock
        jsr Jobs::Wait
        lda #$00
        jsr Files::SetPointer
    L_EE7C:  ; 4040: Clear
        jsr Files::PutByte
        bne L_EE7C
        jsr Files::PutByte
        lda #$FF
        jmp Files::PutByte
.endproc

.endscope

.scope Files continued

;; TODO
.proc SetPointer
        sta Temporary
        jsr GetActiveBuffer
        asl a
        tax
        lda BufferPositions + 1,x
        sta BufferPointer + 1
        lda Temporary
        sta BufferPositions,x
        sta BufferPointer
        rts
.endproc

;; TODO
.proc GetMessageBuffers
        sta Temporary
        lda #MESSAGE_CHANNEL
        sta Channel
        jsr ReleaseBuffers
        lda Channel
        jmp GetReadChannel::L_EB10
.endproc

;; TODO
.proc FreeInternalChannels
        lda #INTERNAL_SECONDARY
        sta SecondaryAddress
        jmp FreeChannel
.endproc

;; TODO
.proc GetPointer
        jsr GetActiveBuffer
        asl a
        tax
        lda BufferPositions + 1,x
        sta BufferPointer + 1
        lda BufferPositions,x
        sta BufferPointer
        rts
.endproc

;; TODO
.proc PeekByte
        sta Temporary + 2
        jsr GetActiveBuffer
        tax
        lda BufferPages,x
        sta Temporary + 3
        ldy #$00
        lda (Temporary + 2),y
        rts
.endproc

.endscope

;; Each buffer's page, 15 of them: the data buffers 0-12, then the BAMs' (<Drive0Bam>, <Drive1Bam>).
BufferPages:
    .byte >Buffers, >Buffers + 1, >Buffers + 2
    .byte $20, $21, $22, $23
    .byte $30, $31, $32, $33
    .byte $40, $41
    .byte >Drive0Bam, >Drive1Bam
    .assert * = BufferPages + BAM_BUFFER + 2, "A page for each data buffer and each BAM."

.scope Bam continued

;; TODO
.proc MarkFree
        jsr SetPointer
        lda Track
        asl a
        asl a
        sta Temporary
        tay
        lda (BamPointer),y
        tax
        inx
        txa
        sta (BamPointer),y
        lda Sector
        lsr a
        lsr a
        lsr a
        clc
        adc Temporary
        tay
        iny
        lda Sector
        and #$07
        tax
        lda #$01
    L_EEFF:
        dex
        bmi L_EF05
        asl a
        bcc L_EEFF
    L_EF05:
        ora (BamPointer),y
        sta (BamPointer),y
        rts
.endproc

;; TODO
.proc TurnOnActivityLed
        lda #255 - LED_DRIVE1 - LED_DRIVE0
        and Riot2PortB
        sta Riot2PortB
        lda DriveNumber
        beq L_EF1F
        lda #LED_DRIVE1
        ora Riot2PortB
        sta Riot2PortB
        rts
    L_EF1F:
        lda #LED_DRIVE0
        ora Riot2PortB
        sta Riot2PortB
        rts
.endproc

.endscope
