; retrocore: style=strict ignore=unlinked-name:PAL -- the television standard in prose
; COMMODORE 64 KERNAL: THE VERSION BYTE, THE JUMP TABLE AND THE PROCESSOR'S VECTORS ($FF80-$FFFF IN 901227-02 AND
; -03, $FF5B-$FFFF IN -01, WHOSE $FF5B-$FF80 ARE THE UNUSED BYTES' FILL)

; The jump table: a JMP for each kernal call, at addresses that stay the same in every revision of the kernal (and in
; the VIC-20's and the PET's for the calls they share), so that a program calls the kernal here and not at its
; routines. The calls from $FFC0 to $FFD2 and from $FFE1 to $FFE7 jump through the RAM vectors, and LOAD and SAVE
; reach theirs after taking their addresses, so a program can replace them; each entry takes the contract of the
; routine it reaches, or of the vector's default routine. The 64 adds three calls the VIC-20 lacks, at $FF81-$FF89,
; for a cartridge that starts the 64 itself; the VIC-20's table starts at $FF8A.

.if REVISION = 1
    ; 901227-01 has no version byte: the chip is unused up to the jump table.
    .res $FF81 - *, $AA
.endif
.if REVISION >= 2

.assert * = $FF80, "The version byte is at $FF80."
;; The kernal's release number, at $FF80: 0 in 901227-02 and 3 in -03, so that a program can tell them apart.
;; 901227-01 has $AA, the unused bytes' fill, there.
KernalVersion:
.endif
.if REVISION = 2
    .byte 0
.endif
.if REVISION = 3
    .byte 3
.endif

.assert * = $FF81, "CINT is at $FF81."
.if REVISION = 1
;; $FF81: sets the screen editor up, and clears the screen.
;; Inherit: <Editor::Initialize> In, Out, Errors, Keeps
;; Also: CINT (M64, M64C, C64PRG)
KernalInitializeEditor:
    jmp Editor::Initialize
.endif
.if REVISION >= 2
;; $FF81: sets the screen editor up, clears the screen, finds whether the 64 is a PAL or an NTSC one, and sets the
;; jiffy timer for it.
;; Inherit: <Startup::InitializeEditor> In, Out, Errors, Keeps
;; Also: CINT (M64, M64C, C64PRG)
KernalInitializeEditor:
    jmp Startup::InitializeEditor
.endif

.assert * = $FF84, "IOINIT is at $FF84."
;; $FF84: sets the CIAs, the SID and the 6510's port up, and starts the jiffy interrupt.
;; Inherit: <Startup::InitializeIo> In, Out, Errors, Keeps
;; Also: IOINIT (M64, M64C, C64PRG)
KernalInitializeIo:
    jmp Startup::InitializeIo

.assert * = $FF87, "RAMTAS is at $FF87."
;; $FF87: clears the system's pages and finds the top of the RAM, for BASIC.
;; Inherit: <Startup::TestMemory> In, Out, Errors, Keeps
;; Also: RAMTAS (M64, M64C, C64PRG)
KernalTestMemory:
    jmp Startup::TestMemory

.assert * = $FF8A, "RESTOR is at $FF8A."
;; $FF8A: puts every RAM vector back to the kernal's own routine.
;; Inherit: <Startup::RestoreVectors> In, Out, Errors, Keeps
;; Also: RESTOR (M64, M64C, C64PRG)
KernalRestoreVectors:
    jmp Startup::RestoreVectors

.assert * = $FF8D, "VECTOR is at $FF8D."
;; $FF8D: reads the RAM vectors into a 32-byte table at X/Y, with carry set, or sets them from one, with carry clear.
;; Inherit: <Startup::RestoreVectors::Copy> In, Out, Errors, Keeps
;; Also: VECTOR (M64, M64C, C64PRG)
KernalCopyVectors:
    jmp Startup::RestoreVectors::Copy

.assert * = $FF90, "SETMSG is at $FF90."
;; $FF90: sets which messages the kernal prints, from A's bits 7 (control) and 6 (errors).
;; Inherit: <Channels::ReadStatus::SetMessages> In, Out, Errors, Keeps
;; Also: SETMSG (M64, M64C, C64PRG)
KernalSetMessages:
    jmp Channels::ReadStatus::SetMessages

.assert * = $FF93, "SECOND is at $FF93."
;; $FF93: sends a secondary address to the device told to listen.
;; Inherit: <Serial::SendSecondary> In, Out, Errors, Keeps
;; Also: SECOND (M64, M64C, C64PRG)
KernalSendSecondary:
    jmp Serial::SendSecondary

.assert * = $FF96, "TKSA is at $FF96."
;; $FF96: sends a secondary address to the device told to talk, and lets it talk.
;; Inherit: <Serial::SendTalkSecondary> In, Out, Errors, Keeps
;; Also: TKSA (M64, M64C, C64PRG)
KernalSendTalkSecondary:
    jmp Serial::SendTalkSecondary

.assert * = $FF99, "MEMTOP is at $FF99."
;; $FF99: reads the top of BASIC's RAM into X/Y, with carry set, or sets it from X/Y, with carry clear.
;; Inherit: <Startup::MemoryTop> In, Out, Errors, Keeps
;; Also: MEMTOP (M64, M64C, C64PRG)
KernalMemoryTop:
    jmp Startup::MemoryTop

.assert * = $FF9C, "MEMBOT is at $FF9C."
;; $FF9C: reads the bottom of BASIC's RAM into X/Y, with carry set, or sets it from X/Y, with carry clear.
;; Inherit: <Startup::MemoryBottom> In, Out, Errors, Keeps
;; Also: MEMBOT (M64, M64C, C64PRG)
KernalMemoryBottom:
    jmp Startup::MemoryBottom

.assert * = $FF9F, "SCNKEY is at $FF9F."
;; $FF9F: scans the keyboard once and buffers the key, for a program that runs with the jiffy interrupt off.
;; Inherit: <Editor::ScanKeyboard> In, Out, Errors, Keeps
;; Also: SCNKEY (M64, M64C, C64PRG)
KernalScanKeyboard:
    jmp Editor::ScanKeyboard

.assert * = $FFA2, "SETTMO is at $FFA2."
;; $FFA2: sets the IEEE-488 timeout switch, a leftover of the PET that the 64 never reads.
;; Inherit: <Serial::SetTimeout> In, Out, Errors, Keeps
;; Also: SETTMO (M64, M64C, C64PRG)
KernalSetTimeout:
    jmp Serial::SetTimeout

.assert * = $FFA5, "ACPTR is at $FFA5."
;; $FFA5: receives a byte from the device talking on the serial bus.
;; Inherit: <Serial::ReceiveByte> In, Out, Errors, Keeps
;; Also: ACPTR (M64, M64C, C64PRG)
KernalReceiveByte:
    jmp Serial::ReceiveByte

.assert * = $FFA8, "CIOUT is at $FFA8."
;; $FFA8: sends a byte to the devices listening on the serial bus.
;; Inherit: <Serial::SendByte> In, Out, Errors, Keeps
;; Also: CIOUT (M64, M64C)
KernalSendByte:
    jmp Serial::SendByte

.assert * = $FFAB, "UNTLK is at $FFAB."
;; $FFAB: tells the device talking on the serial bus to stop.
;; Inherit: <Serial::Untalk> In, Out, Errors, Keeps
;; Also: UNTLK (M64, M64C, C64PRG)
KernalUntalk:
    jmp Serial::Untalk

.assert * = $FFAE, "UNLSN is at $FFAE."
;; $FFAE: tells the devices listening on the serial bus to stop, after the last byte, sent with EOI.
;; Inherit: <Serial::Unlisten> In, Out, Errors, Keeps
;; Also: UNLSN (M64, M64C, C64PRG)
KernalUnlisten:
    jmp Serial::Unlisten

.assert * = $FFB1, "LISTEN is at $FFB1."
;; $FFB1: tells device A on the serial bus to listen.
;; Inherit: <Serial::Listen> In, Out, Errors, Keeps
;; Also: LISTEN (M64, M64C, C64PRG)
KernalListen:
    jmp Serial::Listen

.assert * = $FFB4, "TALK is at $FFB4."
;; $FFB4: tells device A on the serial bus to talk.
;; Inherit: <Serial::Talk> In, Out, Errors, Keeps
;; Also: TALK (M64, M64C, C64PRG)
KernalTalk:
    jmp Serial::Talk

.assert * = $FFB7, "READST is at $FFB7."
;; $FFB7: returns the status of the last input or output in A.
;; Inherit: <Channels::ReadStatus> In, Out, Errors, Keeps
;; Also: READST (M64, M64C, C64PRG)
KernalReadStatus:
    jmp Channels::ReadStatus

.assert * = $FFBA, "SETLFS is at $FFBA."
;; $FFBA: sets the logical file number, the device and the secondary address for OPEN, LOAD and SAVE.
;; Inherit: <Channels::SetFile> In, Out, Errors, Keeps
;; Also: SETLFS (M64, M64C, C64PRG)
KernalSetFile:
    jmp Channels::SetFile

.assert * = $FFBD, "SETNAM is at $FFBD."
;; $FFBD: sets the file name for OPEN, LOAD and SAVE.
;; Inherit: <Channels::SetFileName> In, Out, Errors, Keeps
;; Also: SETNAM (M64, M64C, C64PRG)
KernalSetFileName:
    jmp Channels::SetFileName

.assert * = $FFC0, "OPEN is at $FFC0."
;; $FFC0: opens the logical file SETLFS and SETNAM described, through <OpenVector>.
;; Inherit: <Channels::Open> In, Out, Errors
;; Also: OPEN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalOpen:
    jmp (OpenVector)

.assert * = $FFC3, "CLOSE is at $FFC3."
;; $FFC3: closes logical file A, through <CloseVector>.
;; Inherit: <Channels::Close> In, Out, Errors
;; Also: CLOSE (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalClose:
    jmp (CloseVector)

.assert * = $FFC6, "CHKIN is at $FFC6."
;; $FFC6: makes logical file X the input channel, through <SelectInputVector>.
;; Inherit: <Channels::SelectInput> In, Out, Errors
;; Also: CHKIN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalSelectInput:
    jmp (SelectInputVector)

.assert * = $FFC9, "CHKOUT is at $FFC9."
;; $FFC9: makes logical file X the output channel, through <SelectOutputVector>.
;; Inherit: <Channels::SelectOutput> In, Out, Errors
;; Also: CKOUT (K64R1, K64R2, K64R3), CHKOUT (M64, M64C, C64PRG)
KernalSelectOutput:
    jmp (SelectOutputVector)

.assert * = $FFCC, "CLRCHN is at $FFCC."
;; $FFCC: puts input back to the keyboard and output to the screen, through <ResetChannelsVector>.
;; Inherit: <Channels::ResetChannels> In, Out, Errors
;; Also: CLRCH (K64R1, K64R2, K64R3), CLRCHN (M64, M64C, C64PRG)
KernalResetChannels:
    jmp (ResetChannelsVector)

.assert * = $FFCF, "CHRIN is at $FFCF."
;; $FFCF: reads a character from the input channel, through <CharacterInVector>.
;; Inherit: <Channels::CharacterIn> In, Out, Errors
;; Also: BASIN (K64R1, K64R2, K64R3), CHRIN (M64, M64C, C64PRG)
KernalCharacterIn:
    jmp (CharacterInVector)

.assert * = $FFD2, "CHROUT is at $FFD2."
;; $FFD2: writes the character in A to the output channel, through <CharacterOutVector>.
;; Inherit: <Channels::CharacterOut> In, Out, Errors
;; Also: BSOUT (K64R1, K64R2, K64R3), CHROUT (M64, M64C, C64PRG)
KernalCharacterOut:
    jmp (CharacterOutVector)

.assert * = $FFD5, "LOAD is at $FFD5."
;; $FFD5: loads, or verifies, a file into memory: <Channels::LoadToAddress> keeps the address in X/Y, then goes through
;; <LoadVector>.
;; Inherit: <Channels::LoadToAddress> In, Out, Errors
;; Also: LOAD (M64, M64C, C64PRG)
KernalLoad:
    jmp Channels::LoadToAddress

.assert * = $FFD8, "SAVE is at $FFD8."
;; $FFD8: saves memory to a file: <Channels::SaveRange> keeps the range, from the address in the zero-page pair A points
;; at to X/Y, then goes through <SaveVector>.
;; Inherit: <Channels::SaveRange> In, Out, Errors
;; Also: SAVE (M64, M64C, C64PRG)
KernalSave:
    jmp Channels::SaveRange

.assert * = $FFDB, "SETTIM is at $FFDB."
;; $FFDB: sets the jiffy clock.
;; Inherit: <Clock::Set> In, Out, Errors, Keeps
;; Also: SETTIM (M64, M64C, C64PRG)
KernalSetClock:
    jmp Clock::Set

.assert * = $FFDE, "RDTIM is at $FFDE."
;; $FFDE: reads the jiffy clock.
;; Inherit: <Clock::Read> In, Out, Errors, Keeps
;; Also: RDTIM (M64, M64C, C64PRG)
KernalReadClock:
    jmp Clock::Read

.assert * = $FFE1, "STOP is at $FFE1."
;; $FFE1: tells whether the STOP key is down, through <TestStopKeyVector>.
;; Inherit: <Channels::TestStopKey> In, Out, Errors
;; Also: STOP (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalTestStopKey:
    jmp (TestStopKeyVector)

.assert * = $FFE4, "GETIN is at $FFE4."
;; $FFE4: gets a character from the input channel without waiting for one, through <GetInputVector>.
;; Inherit: <Channels::GetInput> In, Out, Errors
;; Also: GETIN (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalGetInput:
    jmp (GetInputVector)

.assert * = $FFE7, "CLALL is at $FFE7."
;; $FFE7: forgets every open file and resets the channels, through <CloseAllFilesVector>.
;; Inherit: <Channels::CloseAll> In, Out, Errors
;; Also: CLALL (K64R1, K64R2, K64R3, M64, M64C, C64PRG)
KernalCloseAll:
    jmp (CloseAllFilesVector)

.assert * = $FFEA, "UDTIM is at $FFEA."
;; $FFEA: counts a jiffy on the clock and reads the STOP key's column, for a program that takes the IRQ over.
;; Inherit: <Clock::Tick> In, Out, Errors, Keeps
;; Also: UDTIM (M64, M64C, C64PRG)
KernalTickClock:
    jmp Clock::Tick

.assert * = $FFED, "SCREEN is at $FFED."
;; $FFED: returns the screen's size, its columns in X and its rows in Y.
;; Inherit: <Editor::ScreenSize> In, Out, Errors, Keeps
;; Also: JSCROG (K64R1, K64R2, K64R3), SCREEN (M64, M64C, C64PRG)
KernalScreenSize:
    jmp Editor::ScreenSize

.assert * = $FFF0, "PLOT is at $FFF0."
;; $FFF0: reads the cursor's row and column into X and Y, with carry set, or moves the cursor there, with carry
;; clear.
;; Inherit: <Editor::Plot> In, Out, Errors, Keeps
;; Also: JPLOT (K64R1, K64R2, K64R3), PLOT (M64, M64C, C64PRG)
KernalPlot:
    jmp Editor::Plot

.assert * = $FFF3, "IOBASE is at $FFF3."
;; $FFF3: returns the I/O's address, CIA 1's at $DC00, in X/Y.
;; Inherit: <Editor::IoBase> In, Out, Errors, Keeps
;; Also: JIOBAS (K64R1, K64R2, K64R3), IOBASE (M64, M64C, C64PRG)
KernalIoBase:
    jmp Editor::IoBase

    ; RRBY: four bytes no listing has and no code reads, in all three chips. They are commonly taken to be the
    ; initials of Robert Russell and Bob Yannes, two of the engineers who developed the 64.
    .byte "RRBY"

; The 6502's vectors, which the processor reads: the NMI's at $FFFA, the reset's at $FFFC and the IRQ's (BRK's too)
; at $FFFE.
.assert * = $FFFA, "The processor's vectors start at $FFFA."
    .word Interrupts::Nmi                   ; $FFFA: NMI, RS-232 and the RESTORE key
    .word Startup::Reset                    ; $FFFC: reset
    .word Interrupts::Irq                   ; $FFFE: IRQ and BRK
