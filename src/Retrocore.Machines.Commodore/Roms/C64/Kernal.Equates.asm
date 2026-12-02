; retrocore: style=strict ignore=unlinked-name:PAL -- the television standard in prose
; COMMODORE 64 KERNAL: THE EQUATES

; Zero page. $00 and $01 are the 6510's port (<ProcessorPortDirection> and <ProcessorPort>, below). $02-$8F are
; BASIC's: the PET monitor's registers the listings still declare at $02-$0A (PCH, PCL, FLGS, ACC, XR, YR, SP, INVH
; and INVL) are not used in the 64. $FB-$FE (the listings' FREKZP) are left free for programs, and $FF (BASZPT) is
; BASIC's. The kernal's own bytes from $90 to $FA are here, or in the families' scopes below where one family uses a
; byte for itself.

;; The status of the last input or output: BASIC's ST. The serial bus, the tape and LOAD set its bits (the STATUS_*
;; constants) through <Channels::ReadStatus::SetStatus>, and READST returns it.
;; Also: STATUS (K64R1, K64R2, K64R3)
IoStatus = $0090

;; The keyboard's rows in STOP's column, as the jiffy interrupt last read them.
;;
;; <Clock::Tick::ReadStopRow> reads them each jiffy, with the keyboard scan having left column 7 driven: $7F while STOP
;; is down, which <Channels::TestStopKey> tests, and $FF while no key in the column is. While STOP is down with a key in
;; column 1 or 6 (either SHIFT among them), it leaves the byte as it was.
;; Also: STKEY (K64R1, K64R2, K64R3)
StopKeyRow = $0091

;; 0 for LOAD, 1 for VERIFY: the tape's and the serial bus's load routines compare the bytes with memory instead of
;; storing them.
;; Also: VERCK (K64R1, K64R2, K64R3)
VerifyFlag = $0093

;; A byte the kernal keeps a register in while it calls another routine: GETIN keeps Y here across RS-232's read,
;; and CHRIN keeps X across the tape's.
;; Also: XSAV (K64R1, K64R2, K64R3)
SavedX = $0097

;; How many files are open: the entries in <FileNumbers>, <FileDevices> and <FileSecondaryAddresses>, at most ten.
;; Also: LDTND (K64R1, K64R2, K64R3)
OpenFileCount = $0098

;; The device CHRIN and GETIN read from: 0 the keyboard, 1 the tape, 2 RS-232, 3 the screen, 4-31 the serial bus.
;;
;; CHKIN sets it, and CLRCHN puts it back to 0.
;; Also: DFLTN (K64R1, K64R2, K64R3)
InputDevice = $0099

;; The device CHROUT writes to, numbered as <InputDevice>'s: CHKOUT sets it, and CLRCHN puts it back to 3, the
;; screen.
;; Also: DFLTO (K64R1, K64R2, K64R3)
OutputDevice = $009A

;; Which messages the kernal prints: bit 7 its control messages (SEARCHING, LOADING), bit 6 its I/O error messages.
;;
;; SETMSG sets it. BASIC turns bit 7 on in direct mode and off while a program runs.
;; Also: MSGFLG (K64R1, K64R2, K64R3)
MessageMode = $009D

;; A temporary of the channel routines, RS-232's and the tape's file routines: a character on its way to the tape
;; buffer or RS-232's output buffer, or a header's type while the tape's header is built.
;; Also: T1 (K64R1, K64R2, K64R3)
Temporary1 = $009E

;; The time of day in jiffies, sixtieths of a second, in three bytes from the highest: BASIC's TI.
;;
;; The jiffy interrupt counts it, and puts it back to 0 after 24 hours.
;; Also: TIME (K64R1, K64R2, K64R3)
JiffyClock = $00A0

;; The address being loaded or saved, which steps through the memory; the screen editor uses the pair as a pointer
;; when it moves rows.
;; Also: SAL (K64R1, K64R2, K64R3)
StartAddress = $00AC

;; <StartAddress>'s high byte.
;; Also: SAH (K64R1, K64R2, K64R3)
StartAddressHigh = $00AD

;; The end of the memory being loaded or saved; the screen editor uses the pair as a second pointer, into the colour
;; RAM.
;; Also: EAL (K64R1, K64R2, K64R3)
EndAddress = $00AE

;; <EndAddress>'s high byte.
;; Also: EAH (K64R1, K64R2, K64R3)
EndAddressHigh = $00AF

;; A pointer to the tape buffer, <TapeBufferArea>, which <Startup::TestMemory> sets: the tape routines reach the buffer
;; through it.
;; Also: TAPE1 (K64R1, K64R2, K64R3)
TapeBuffer = $00B2

;; The current file name's length, which SETNAM sets; 0 for no name.
;; Also: FNLEN (K64R1, K64R2, K64R3)
FileNameLength = $00B7

;; The current logical file number, which SETLFS sets.
;; Also: LA (K64R1, K64R2, K64R3)
LogicalFile = $00B8

;; The current secondary address, which SETLFS sets: $FF for none.
;; Also: SA (K64R1, K64R2, K64R3)
SecondaryAddress = $00B9

;; The current device number, which SETLFS sets, numbered as <InputDevice>'s.
;; Also: FA (K64R1, K64R2, K64R3)
Device = $00BA

;; A pointer to the current file name, which SETNAM sets.
;; Also: FNADR (K64R1, K64R2, K64R3)
FileName = $00BB

;; Non-zero while a tape routine runs the cassette's motor; 0 lets the jiffy interrupt run it by the Datasette's
;; keys. The jiffy interrupt stops the motor and puts this back to 0 whenever no key is down on the Datasette.
;; Also: CAS1 (K64R1, K64R2, K64R3)
CassetteMotorMode = $00C0

;; The address LOAD was given in X and Y; a tape program saved to load at a fixed address replaces it with that
;; address from its header.
;; Also: MEMUSS (K64R1, K64R2, K64R3)
LoadAddress = $00C3

;; How many characters are waiting in <KeyboardBuffer>, 0 to <KeyboardBufferSize>.
;; Also: NDX (K64R1, K64R2, K64R3)
KeyboardBufferCount = $00C6

; Page 2.

;; The 89-byte buffer BASIC reads a typed line into. The kernal only uses its page, in <Tape::BufferAddress>, as the
;; lowest a tape buffer may be.
;; Also: BUF (K64R1, K64R2, K64R3)
InputBuffer = $0200

;; Each open file's logical file number, ten entries.
;; Also: LAT (K64R1, K64R2, K64R3)
FileNumbers = $0259

;; Each open file's device number, beside its entry in <FileNumbers>.
;; Also: FAT (K64R1, K64R2, K64R3)
FileDevices = $0263

;; Each open file's secondary address, beside its entry in <FileNumbers>.
;; Also: SAT (K64R1, K64R2, K64R3)
FileSecondaryAddresses = $026D

;; The ten-character keyboard buffer: the keyboard scan adds to its end, and GETIN and CHRIN take from its start.
;; Also: KEYD (K64R1, K64R2, K64R3)
KeyboardBuffer = $0277

;; The bottom of the RAM for BASIC, which <Startup::TestMemory> sets to $0800, after the screen. MEMBOT reads and sets
;; it.
;; Also: MEMSTR (K64R1, K64R2, K64R3)
MemoryStart = $0281

;; The top of the RAM for BASIC, plus one: the first byte from $0400 up that <Startup::TestMemory> cannot write and read
;; back, $A000 on a 64 without a cartridge, where reads find BASIC's ROM over the RAM.
;;
;; MEMTOP reads and sets it, and OPEN and CLOSE move it down and back up for RS-232's buffers.
;; Also: MEMSIZ (K64R1, K64R2, K64R3)
MemoryEnd = $0283

;; The colour the screen editor gives each character it prints, 0 to 15 (the COLOUR_* constants): light blue, 14,
;; from start-up. The colour keys set it.
;; Also: COLOR (K64R1, K64R2, K64R3)
TextColour = $0286

;; The page the screen starts at, which <Startup::TestMemory> sets to $04, for <ScreenMemory>.
;; Also: HIBASE (K64R1, K64R2, K64R3)
ScreenPage = $0288

;; The most characters <KeyboardBuffer> may hold, 10 from start-up.
;; Also: XMAX (K64R1, K64R2, K64R3)
KeyboardBufferSize = $0289

;; Which keys repeat while held: bit 7 set, every key; bit 6 set, none; both clear, as at start-up, only space,
;; INST/DEL and the cursor keys.
;; Also: RPTFLG (K64R1, K64R2, K64R3)
KeyRepeat = $028A

;; The shift keys down at the last scan: bit 0 SHIFT, bit 1 the Commodore key, bit 2 CTRL.
;; Also: SHFLAG (K64R1, K64R2, K64R3)
ShiftKeys = $028D

;; The vector of the routine that picks the keyboard table for the shift keys down, <Editor::SelectKeyTable> from
;; start-up; a program can put its own here.
;; Also: KEYLOG (K64R1, K64R2, K64R3)
KeyTableSetup = $028F

;; Whether SHIFT with the Commodore key may switch the character set: 0 lets it, $80 locks it. Printing CHR$(8)
;; locks it and CHR$(9) unlocks it.
;; Also: MODE (K64R1, K64R2, K64R3)
CaseSwitchLock = $0291

.if REVISION >= 2
;; 1 on a PAL 64, 0 on an NTSC one, which <Startup::InitializeEditor> finds at start-up from whether the VIC-II reached
;; raster line 311: only a PAL VIC-II draws that many lines. The jiffy timer's count and RS-232's bit times are chosen
;; by it, for the PAL 64's slower processor clock (985,248 Hz against NTSC's 1,022,727 Hz). 901227-01 has no such byte,
;; and times both standards as if the processor ran at 1 MHz.
;; Also: PALNTS (K64R2, K64R3)
PalSystem = $02A6
.endif

; The RAM vectors, $0314-$0333: the interrupts and most of the jump table go through them, so a program can point one at
; its own routine. <Startup::RestoreVectors> sets all 16 back from <Startup::DefaultVectors>. The 14th, $032E (the
; listings' USRCMD), is not used by the kernal; start-up points it at the same routine as BRK's.

;; The IRQ's RAM vector, <Interrupts::Jiffy> from start-up; the tape routines point it at their own interrupt routines
;; while they run.
;; Also: CINV (K64R1, K64R2, K64R3)
IrqVector = $0314

;; The BRK instruction's RAM vector, <Interrupts::NmiHandler::Break> from start-up, which puts the vectors, the I/O and
;; the screen back and starts BASIC warm, as STOP-RESTORE does.
;; Also: CBINV (K64R1, K64R2, K64R3)
BreakVector = $0316

;; The NMI's RAM vector, <Interrupts::NmiHandler> from start-up: the RESTORE key, and CIA 2's interrupts for RS-232.
;; Also: NMINV (K64R1, K64R2, K64R3)
NmiVector = $0318

;; OPEN's RAM vector, which <KernalOpen> goes through: <Channels::Open> from start-up.
;; Also: IOPEN (K64R1, K64R2, K64R3)
OpenVector = $031A

;; CLOSE's RAM vector, which <KernalClose> goes through: <Channels::Close> from start-up.
;; Also: ICLOSE (K64R1, K64R2, K64R3)
CloseVector = $031C

;; CHKIN's RAM vector, which <KernalSelectInput> goes through: <Channels::SelectInput> from start-up.
;; Also: ICHKIN (K64R1, K64R2, K64R3)
SelectInputVector = $031E

;; CHKOUT's RAM vector, which <KernalSelectOutput> goes through: <Channels::SelectOutput> from start-up.
;; Also: ICKOUT (K64R1, K64R2, K64R3)
SelectOutputVector = $0320

;; CLRCHN's RAM vector, which <KernalResetChannels> goes through: <Channels::ResetChannels> from start-up.
;; Also: ICLRCH (K64R1, K64R2, K64R3)
ResetChannelsVector = $0322

;; CHRIN's RAM vector, which <KernalCharacterIn> goes through: <Channels::CharacterIn> from start-up.
;; Also: IBASIN (K64R1, K64R2, K64R3)
CharacterInVector = $0324

;; CHROUT's RAM vector, which <KernalCharacterOut> goes through: <Channels::CharacterOut> from start-up.
;; Also: IBSOUT (K64R1, K64R2, K64R3)
CharacterOutVector = $0326

;; STOP's RAM vector, which <KernalTestStopKey> goes through: <Channels::TestStopKey> from start-up.
;; Also: ISTOP (K64R1, K64R2, K64R3)
TestStopKeyVector = $0328

;; GETIN's RAM vector, which <KernalGetInput> goes through: <Channels::GetInput> from start-up.
;; Also: IGETIN (K64R1, K64R2, K64R3)
GetInputVector = $032A

;; CLALL's RAM vector, which <KernalCloseAll> goes through: <Channels::CloseAll> from start-up.
;; Also: ICLALL (K64R1, K64R2, K64R3)
CloseAllFilesVector = $032C

;; LOAD's RAM vector, which <Channels::LoadThroughVector> goes through once <Channels::LoadToAddress> has kept the
;; address: <Channels::Load> from start-up.
;; Also: ILOAD (K64R1, K64R2, K64R3)
LoadVector = $0330

;; SAVE's RAM vector, which <Channels::SaveThroughVector> goes through once <Channels::SaveRange> has kept the range:
;; <Channels::Save> from start-up.
;; Also: ISAVE (K64R1, K64R2, K64R3)
SaveVector = $0332

; The tape buffer.

;; The tape buffer, 192 bytes from $033C: a file's header, or a data file's block, on its way to or from the tape.
;; <TapeBuffer> points at it.
;; Also: TBUFFR (K64R1, K64R2, K64R3)
TapeBufferArea = $033C

; The screen and colour memory.

;; The screen, 1000 bytes from $0400, a row of 40 after another; <ScreenPage> says which page it starts at, and the
;; editor makes its table of the rows' low bytes from this address. The listings' RAMLOC, $0800, the first byte after
;; the screen's kilobyte, is declared but not used: <Startup::TestMemory> sets <MemoryStart> to it by number.
;; Also: VICSCN (K64R1, K64R2, K64R3)
ScreenMemory = $0400

;; The colour RAM, $D800-$DBFF, four bits for each screen byte: a character's colour is at this address plus the
;; character's place in the screen. The editor makes a row's colour pointer from the row's screen address, keeping its
;; low ten bits.
;; Also: VICCOL (K64R1, K64R2, K64R3)
ColourMemory = $D800

; The rows' addresses on the screen, from which the editor's table of the rows' low bytes is made.

;; The address of the screen's row 0, the top one.
;; Also: LINZ0 (K64R1, K64R2, K64R3)
ScreenRow0 = ScreenMemory + 0 * SCREEN_COLUMNS

;; The address of the screen's row 1.
;; Also: LINZ1 (K64R1, K64R2, K64R3)
ScreenRow1 = ScreenMemory + 1 * SCREEN_COLUMNS

;; The address of the screen's row 2.
;; Also: LINZ2 (K64R1, K64R2, K64R3)
ScreenRow2 = ScreenMemory + 2 * SCREEN_COLUMNS

;; The address of the screen's row 3.
;; Also: LINZ3 (K64R1, K64R2, K64R3)
ScreenRow3 = ScreenMemory + 3 * SCREEN_COLUMNS

;; The address of the screen's row 4.
;; Also: LINZ4 (K64R1, K64R2, K64R3)
ScreenRow4 = ScreenMemory + 4 * SCREEN_COLUMNS

;; The address of the screen's row 5.
;; Also: LINZ5 (K64R1, K64R2, K64R3)
ScreenRow5 = ScreenMemory + 5 * SCREEN_COLUMNS

;; The address of the screen's row 6.
;; Also: LINZ6 (K64R1, K64R2, K64R3)
ScreenRow6 = ScreenMemory + 6 * SCREEN_COLUMNS

;; The address of the screen's row 7.
;; Also: LINZ7 (K64R1, K64R2, K64R3)
ScreenRow7 = ScreenMemory + 7 * SCREEN_COLUMNS

;; The address of the screen's row 8.
;; Also: LINZ8 (K64R1, K64R2, K64R3)
ScreenRow8 = ScreenMemory + 8 * SCREEN_COLUMNS

;; The address of the screen's row 9.
;; Also: LINZ9 (K64R1, K64R2, K64R3)
ScreenRow9 = ScreenMemory + 9 * SCREEN_COLUMNS

;; The address of the screen's row 10.
;; Also: LINZ10 (K64R1, K64R2, K64R3)
ScreenRow10 = ScreenMemory + 10 * SCREEN_COLUMNS

;; The address of the screen's row 11.
;; Also: LINZ11 (K64R1, K64R2, K64R3)
ScreenRow11 = ScreenMemory + 11 * SCREEN_COLUMNS

;; The address of the screen's row 12.
;; Also: LINZ12 (K64R1, K64R2, K64R3)
ScreenRow12 = ScreenMemory + 12 * SCREEN_COLUMNS

;; The address of the screen's row 13.
;; Also: LINZ13 (K64R1, K64R2, K64R3)
ScreenRow13 = ScreenMemory + 13 * SCREEN_COLUMNS

;; The address of the screen's row 14.
;; Also: LINZ14 (K64R1, K64R2, K64R3)
ScreenRow14 = ScreenMemory + 14 * SCREEN_COLUMNS

;; The address of the screen's row 15.
;; Also: LINZ15 (K64R1, K64R2, K64R3)
ScreenRow15 = ScreenMemory + 15 * SCREEN_COLUMNS

;; The address of the screen's row 16.
;; Also: LINZ16 (K64R1, K64R2, K64R3)
ScreenRow16 = ScreenMemory + 16 * SCREEN_COLUMNS

;; The address of the screen's row 17.
;; Also: LINZ17 (K64R1, K64R2, K64R3)
ScreenRow17 = ScreenMemory + 17 * SCREEN_COLUMNS

;; The address of the screen's row 18.
;; Also: LINZ18 (K64R1, K64R2, K64R3)
ScreenRow18 = ScreenMemory + 18 * SCREEN_COLUMNS

;; The address of the screen's row 19.
;; Also: LINZ19 (K64R1, K64R2, K64R3)
ScreenRow19 = ScreenMemory + 19 * SCREEN_COLUMNS

;; The address of the screen's row 20.
;; Also: LINZ20 (K64R1, K64R2, K64R3)
ScreenRow20 = ScreenMemory + 20 * SCREEN_COLUMNS

;; The address of the screen's row 21.
;; Also: LINZ21 (K64R1, K64R2, K64R3)
ScreenRow21 = ScreenMemory + 21 * SCREEN_COLUMNS

;; The address of the screen's row 22.
;; Also: LINZ22 (K64R1, K64R2, K64R3)
ScreenRow22 = ScreenMemory + 22 * SCREEN_COLUMNS

;; The address of the screen's row 23.
;; Also: LINZ23 (K64R1, K64R2, K64R3)
ScreenRow23 = ScreenMemory + 23 * SCREEN_COLUMNS

;; The address of the screen's row 24.
;; Also: LINZ24 (K64R1, K64R2, K64R3)
ScreenRow24 = ScreenMemory + 24 * SCREEN_COLUMNS

; The 6510's port: the 64's processor is a 6502 with a six-bit I/O port at $00 and $01, which maps the ROMs and the
; I/O in and out and drives the Datasette.

;; The port's direction register: a bit set makes the line an output. Start-up writes %00101111, so that of the six
;; lines only the cassette's switch sense, bit 4, is an input.
;; Also: D6510 (K64R1, K64R2, K64R3)
ProcessorPortDirection = $0000

;; The port's lines: bits 0-2 pick what the processor sees at $A000, $D000 and $E000 (the PORT_* constants), bit 3
;; is the cassette's write line, bit 4 its switch sense and bit 5 its motor. Start-up writes %11100111: BASIC, the
;; I/O and the kernal in, and the motor off.
;; Also: R6510 (K64R1, K64R2, K64R3)
ProcessorPort = $0001

; The VIC-II, the 6567 (NTSC) or 6569 (PAL) video interface chip: its 47 registers at $D000-$D02E. The kernal sets
; them all from the editor's table, and then uses only a few: the display switch while the tape runs, the character
; set for the case switch, and, from 901227-02, the raster to tell PAL from NTSC.

;; The VIC-II's first register, which the editor's start-up table is loaded into, all 47 at once.
;; Also: VICREG (K64R1, K64R2, K64R3)
VicRegisters = $D000

;; The eight sprites' positions, two bytes each: sprite n's X (its low eight bits) at this address plus 2n, and its Y
;; at plus 2n + 1.
VicSpritePositions = $D000

;; Bit n: bit 8 of sprite n's X.
VicSpritesXHigh = $D010

;; Bits 0-2: the vertical scroll; bit 3: 25 rows, not 24; bit 4: the display on (clear shows only the border's
;; colour, and the VIC-II takes no cycles from the processor for the screen, which the tape routines need while they
;; run); bit 5: bitmap mode; bit 6: extended background colour mode; bit 7: bit 8 of the raster line, read, or of the
;; raster interrupt's line, written.
VicControl1 = $D011

;; Read, bits 0-7 of the line the VIC-II is drawing; written, bits 0-7 of the line that raises the raster interrupt.
VicRaster = $D012

;; The light pen's horizontal position, in steps of 2 pixels, read only.
VicLightPenX = $D013

;; The light pen's vertical position, read only.
VicLightPenY = $D014

;; Bit n: sprite n shown.
VicSpritesOn = $D015

;; Bits 0-2: the horizontal scroll; bit 3: 40 columns, not 38; bit 4: multicolour mode.
VicControl2 = $D016

;; Bit n: sprite n twice as tall.
VicSpritesTall = $D017

;; Bits 1-3: where the character patterns are in the VIC-II's 16K, in steps of 2K; bits 4-7: where the screen is, in
;; steps of 1K. Start-up writes $14, the screen at $0400 and the upper case and graphics set; bit 1 switches to the
;; lower and upper case set.
VicMemorySetup = $D018

;; The interrupt flags: bit 0 the raster line, bit 1 a sprite meeting the foreground, bit 2 two sprites meeting, bit
;; 3 the light pen; bit 7 set while an enabled one is. Writing a bit as 1 clears it.
VicInterruptFlags = $D019

;; The interrupt enable bits, as <VicInterruptFlags>'s bits 0-3, whose sources make IRQs. The kernal leaves them off.
VicInterruptEnable = $D01A

;; Bit n: sprite n behind the foreground.
VicSpritesBehind = $D01B

;; Bit n: sprite n in multicolour.
VicSpritesMulticolour = $D01C

;; Bit n: sprite n twice as wide.
VicSpritesWide = $D01D

;; Bit n: sprite n has met another sprite; reading clears it.
VicSpriteCollisions = $D01E

;; Bit n: sprite n has met the foreground; reading clears it.
VicSpriteForegroundCollisions = $D01F

;; The border's colour, light blue (14) from start-up.
VicBorderColour = $D020

;; The background's colour, blue (6) from start-up.
VicBackgroundColour = $D021

;; The first other background colour, for multicolour and extended background colour modes.
VicBackgroundColour1 = $D022

;; The second other background colour.
VicBackgroundColour2 = $D023

;; The third other background colour, for extended background colour mode.
VicBackgroundColour3 = $D024

;; The first colour all multicolour sprites share.
VicSpriteMulticolour0 = $D025

;; The second colour all multicolour sprites share.
VicSpriteMulticolour1 = $D026

;; The eight sprites' own colours, sprite n's at this address plus n.
VicSpriteColours = $D027

; The SID, the 6581 sound interface device: three voices of seven registers each, then the filter, the volume and four
; registers to read, at $D400-$D41C. The kernal only turns the volume down at start-up.

;; A SID voice's seven registers, all written only.
.struct SidVoice
    FREQUENCY .word ;; The frequency, 16 bits.
    PULSE_WIDTH .word ;; The pulse waveform's width, 12 bits.
    CONTROL .byte ;; Bit 0 the gate, bits 1-3 sync, ring and test, bits 4-7 the waveforms.
    ATTACK_DECAY .byte ;; Bits 4-7 the attack, bits 0-3 the decay.
    SUSTAIN_RELEASE .byte ;; Bits 4-7 the sustain level, bits 0-3 the release.
.endstruct

;; The SID's first register, its first voice's.
;; Also: SIDREG (K64R1, K64R2, K64R3)
SidRegisters = $D400

;; The first voice's registers, a <SidVoice>.
SidVoice1 = $D400

;; The second voice's registers, a <SidVoice>.
SidVoice2 = $D407

;; The third voice's registers, a <SidVoice>.
SidVoice3 = $D40E

;; Bits 0-2 of the filter's cutoff frequency.
SidFilterCutoff = $D415

;; Bits 3-10 of the filter's cutoff frequency.
SidFilterCutoffHigh = $D416

;; Bits 0-2 and 3: the voices and the external input that go through the filter; bits 4-7: its resonance.
SidFilterRouting = $D417

;; Bits 0-3: the volume, which start-up sets to 0; bits 4-6: the filter's low-pass, band-pass and high-pass modes; bit
;; 7: the third voice off.
SidVolume = $D418

;; The first paddle's position, read only.
SidPaddleX = $D419

;; The second paddle's position, read only.
SidPaddleY = $D41A

;; The top eight bits of the third voice's waveform, read only.
SidVoice3Output = $D41B

;; The third voice's envelope, read only.
SidVoice3Envelope = $D41C

; CIA 1, the 6526 at $DC00: the keyboard, the joysticks, the cassette's read line, the jiffy interrupt, and the timing
; of the tape's pulses and the serial bus's timeouts. Its interrupts are IRQs. The time-of-day clock and the shift
; register are not used.

;; CIA 1's port A: the keyboard's columns out, and joystick 2's lines in (bits 0-4, clear while pressed).
;; Also: D1PRA (K64R1, K64R2, K64R3)
Cia1PortA = $DC00

;; CIA 1's port A by its job in the keyboard scan: the columns, one driven low at a time.
;; Inherit: <Cia1PortA>
;; Also: COLM (K64R1, K64R2, K64R3)
KeyboardColumns = $DC00

;; CIA 1's port B: the keyboard's rows in, and joystick 1's lines (bits 0-4, clear while pressed).
;; Also: D1PRB (K64R1, K64R2, K64R3)
Cia1PortB = $DC01

;; CIA 1's port B by its job in the keyboard scan: the rows, a bit clear for each key down in the driven columns.
;; Inherit: <Cia1PortB>
;; Also: ROWS (K64R1, K64R2, K64R3)
KeyboardRows = $DC01

;; CIA 1's port A direction register: every bit an output, for the keyboard's columns.
;; Also: D1DDRA (K64R1, K64R2, K64R3)
Cia1DirectionA = $DC02

;; CIA 1's port B direction register: every bit an input, for the keyboard's rows.
;; Also: D1DDRB (K64R1, K64R2, K64R3)
Cia1DirectionB = $DC03

;; CIA 1's timer A, low byte: the jiffy interrupt, 60 times a second, and while the tape reads its pulse timeouts.
;; Reading gives the count; writing sets the latch it is loaded from.
;; Also: D1T1L (K64R1, K64R2, K64R3)
Cia1TimerA = $DC04

;; CIA 1's timer A, high byte.
;; Also: D1T1H (K64R1, K64R2, K64R3)
Cia1TimerAHigh = $DC05

;; CIA 1's timer B, low byte: the tape's reading measures the time between pulses on it, and its writing times each
;; pulse with it; the serial bus times its timeouts with it.
;; Also: D1T2L (K64R1, K64R2, K64R3)
Cia1TimerB = $DC06

;; CIA 1's timer B, high byte.
;; Also: D1T2H (K64R1, K64R2, K64R3)
Cia1TimerBHigh = $DC07

;; CIA 1's time-of-day clock, tenths of a second in BCD; not used.
;; Also: D1TOD1 (K64R1, K64R2, K64R3)
Cia1TimeOfDayTenths = $DC08

;; CIA 1's time-of-day clock, seconds in BCD; not used.
;; Also: D1TODS (K64R1, K64R2, K64R3)
Cia1TimeOfDaySeconds = $DC09

;; CIA 1's time-of-day clock, minutes in BCD; not used.
;; Also: D1TODM (K64R1, K64R2, K64R3)
Cia1TimeOfDayMinutes = $DC0A

;; CIA 1's time-of-day clock, hours in BCD with bit 7 for PM; not used.
;; Also: D1TODH (K64R1, K64R2, K64R3)
Cia1TimeOfDayHours = $DC0B

;; CIA 1's serial data register, its shift register; not used.
;; Also: D1SDR (K64R1, K64R2, K64R3)
Cia1SerialData = $DC0C

;; CIA 1's interrupt control register. Read, the flags (the CIA_INTERRUPT_* bits: timer A, timer B, and FLAG, the
;; cassette's read line), with bit 7 set while an enabled one is; reading clears them. Written, it turns sources on
;; or off.
;; Also: D1ICR (K64R1, K64R2, K64R3)
Cia1InterruptControl = $DC0D

;; CIA 1's control register A: timer A's start, one-shot and load bits (the CIA_TIMER_* constants), and bit 7, the
;; time-of-day clock's 50 Hz input.
;; Also: D1CRA (K64R1, K64R2, K64R3)
Cia1ControlA = $DC0E

;; CIA 1's control register B: timer B's start, one-shot and load bits.
;; Also: D1CRB (K64R1, K64R2, K64R3)
Cia1ControlB = $DC0F

; CIA 2, the 6526 at $DD00: the serial bus, the VIC-II's bank, and RS-232 on the user port. Its interrupts are NMIs,
; which only RS-232 turns on. The time-of-day clock and the shift register are not used.

;; CIA 2's port A: bits 0-1 the VIC-II's 16K bank, bit 2 RS-232's sent data, bits 3-5 the serial bus's ATN, CLK and
;; DATA out, bits 6-7 its CLK and DATA in (the CIA2_* constants).
;; Also: D2PRA (K64R1, K64R2, K64R3)
Cia2PortA = $DD00

;; CIA 2's port B: the user port's eight lines, which RS-232 uses for its received data (bit 0) and its handshake
;; signals: RTS (bit 1) and DTR (bit 2) out, and RI (bit 3), DCD (bit 4), CTS (bit 6) and DSR (bit 7) in.
;; Also: D2PRB (K64R1, K64R2, K64R3)
Cia2PortB = $DD01

;; CIA 2's port A direction register: start-up makes bits 0-5 outputs and the bus's two inputs inputs.
;; Also: D2DDRA (K64R1, K64R2, K64R3)
Cia2DirectionA = $DD02

;; CIA 2's port B direction register: every line an input from start-up; RS-232 makes RTS and DTR outputs.
;; Also: D2DDRB (K64R1, K64R2, K64R3)
Cia2DirectionB = $DD03

;; CIA 2's timer A, low byte: RS-232's bit timer for sending.
;; Also: D2T1L (K64R1, K64R2, K64R3)
Cia2TimerA = $DD04

;; CIA 2's timer A, high byte.
;; Also: D2T1H (K64R1, K64R2, K64R3)
Cia2TimerAHigh = $DD05

;; CIA 2's timer B, low byte: RS-232's bit timer for receiving.
;; Also: D2T2L (K64R1, K64R2, K64R3)
Cia2TimerB = $DD06

;; CIA 2's timer B, high byte.
;; Also: D2T2H (K64R1, K64R2, K64R3)
Cia2TimerBHigh = $DD07

;; CIA 2's time-of-day clock, tenths of a second in BCD; not used.
;; Also: D2TOD1 (K64R1, K64R2, K64R3)
Cia2TimeOfDayTenths = $DD08

;; CIA 2's time-of-day clock, seconds in BCD; not used.
;; Also: D2TODS (K64R1, K64R2, K64R3)
Cia2TimeOfDaySeconds = $DD09

;; CIA 2's time-of-day clock, minutes in BCD; not used.
;; Also: D2TODM (K64R1, K64R2, K64R3)
Cia2TimeOfDayMinutes = $DD0A

;; CIA 2's time-of-day clock, hours in BCD with bit 7 for PM; not used.
;; Also: D2TODH (K64R1, K64R2, K64R3)
Cia2TimeOfDayHours = $DD0B

;; CIA 2's serial data register, its shift register; not used.
;; Also: D2SDR (K64R1, K64R2, K64R3)
Cia2SerialData = $DD0C

;; CIA 2's interrupt control register, as <Cia1InterruptControl>: RS-232's timer A (sending), timer B (receiving)
;; and FLAG (a start bit's edge on the received data). The RESTORE key's NMI does not come through it, so the NMI
;; handler tells the two apart by bit 7.
;; Also: D2ICR (K64R1, K64R2, K64R3)
Cia2InterruptControl = $DD0D

;; CIA 2's control register A, as <Cia1ControlA>.
;; Also: D2CRA (K64R1, K64R2, K64R3)
Cia2ControlA = $DD0E

;; CIA 2's control register B, as <Cia1ControlB>.
;; Also: D2CRB (K64R1, K64R2, K64R3)
Cia2ControlB = $DD0F

; The cartridge's and BASIC's start vectors.

;; A cartridge's cold-start address, its first word at $8000: the reset jumps through it when <Startup::FindCartridge>
;; finds the cartridge's signature.
CartridgeColdStart = $8000

;; A cartridge's warm-start address, its second word: the NMI handler jumps through it for the RESTORE key when the
;; cartridge's signature is there.
CartridgeWarmStart = $8002

;; Where a cartridge has the five bytes of its signature, `CBM` with the letters' high bits set and then `80`, after
;; its two start addresses.
CartridgeSignatureArea = $8004

;; BASIC's cold-start address, the first word of its ROM: the reset starts BASIC through it.
BasicColdStart = $A000

;; BASIC's warm-start address, the second word of its ROM, which STOP-RESTORE and BRK start BASIC through.
BasicWarmStart = $A002

; Constants. The listings also declare LLEN2 (80, a two-row line's columns), which the code does not use by name.

;; The 6502's BIT absolute opcode: as a data byte it makes the next two bytes its operand, so it skips the
;; instruction they hold, as the error entries and the serial bus's and RS-232's error codes use it.
OPCODE_BIT = $2C

;; RETURN, the character that ends a line, in PETSCII and the screen editor's input.
;; Also: CR (K64R1, K64R2, K64R3)
CARRIAGE_RETURN = $0D

; The devices, as <InputDevice>, <OutputDevice> and <Device> number them.

;; The keyboard, device 0.
DEVICE_KEYBOARD = 0

;; The Datasette, device 1.
DEVICE_TAPE = 1

;; RS-232 on the user port, device 2.
DEVICE_RS232 = 2

;; The screen, device 3; devices 4 to 31 are on the serial bus.
DEVICE_SCREEN = 3

; The tape: a header's type, the first byte of a header block, and the buffer's size.

;; A header's type: a program that loads where BASIC's program starts, wherever it was saved from.
;; Also: BLF (K64R1, K64R2, K64R3)
TAPE_PROGRAM = 1

;; A data file's block: the first byte of each block of data after a data file's header.
;; Also: BDF (K64R1, K64R2, K64R3)
TAPE_DATA = 2

;; A header's type: a program that loads at the address it was saved from.
;; Also: PLF (K64R1, K64R2, K64R3)
TAPE_PROGRAM_FIXED = 3

;; A header's type: a data file's header, which its data blocks follow.
;; Also: BDFH (K64R1, K64R2, K64R3)
TAPE_DATA_HEADER = 4

;; A header's type: the end of the tape, which a search stops at.
;; Also: EOT (K64R1, K64R2, K64R3)
TAPE_END_OF_TAPE = 5

;; The tape buffer's size, 192 bytes.
;; Also: BUFSZ (K64R1, K64R2, K64R3)
TAPE_BUFFER_SIZE = 192

; The screen.

;; The screen's columns, 40 to a row.
;; Also: LLEN (K64R1, K64R2, K64R3)
SCREEN_COLUMNS = 40

;; The screen's rows, 25.
;; Also: NLINES (K64R1, K64R2, K64R3)
SCREEN_ROWS = 25

;; The most characters in a logical line, 80: two rows.
;; Also: MAXCHR (K64R1, K64R2, K64R3)
LONGEST_LINE = 80

;; The most rows a logical line takes, 2.
;; Also: NWRAP (K64R1, K64R2, K64R3)
ROWS_PER_LINE = 2

; The colours, as the colour RAM and the VIC-II's colour registers number them.

;; Black, colour 0.
COLOUR_BLACK = 0

;; White, colour 1: 901227-01 gives a cleared row's colour RAM this colour, where -02 gives it the background's and
;; -03 <TextColour>.
;; Also: WHITE (K64R1, K64R2, K64R3)
COLOUR_WHITE = 1

;; Red, colour 2.
COLOUR_RED = 2

;; Cyan, colour 3.
COLOUR_CYAN = 3

;; Purple, colour 4.
COLOUR_PURPLE = 4

;; Green, colour 5.
COLOUR_GREEN = 5

;; Blue, colour 6: the background's from start-up.
;; Also: BLUE (K64R1, K64R2, K64R3)
COLOUR_BLUE = 6

;; Yellow, colour 7.
COLOUR_YELLOW = 7

;; Orange, colour 8.
COLOUR_ORANGE = 8

;; Brown, colour 9.
COLOUR_BROWN = 9

;; Light red, colour 10.
COLOUR_LIGHT_RED = 10

;; Dark grey, colour 11.
COLOUR_DARK_GREY = 11

;; Grey, colour 12.
COLOUR_GREY = 12

;; Light green, colour 13.
COLOUR_LIGHT_GREEN = 13

;; Light blue, colour 14: the border's and the characters' from start-up.
COLOUR_LIGHT_BLUE = 14

;; Light grey, colour 15.
COLOUR_LIGHT_GREY = 15

; The bits of <IoStatus>.

;; <IoStatus>: the serial bus's listener did not take a byte in time (the bus's write timeout sets this bit and the
;; next).
STATUS_WRITE_TIMEOUT = $01

;; <IoStatus>: the serial bus's talker sent nothing in time, a read timeout.
STATUS_READ_TIMEOUT = $02

;; <IoStatus>: a tape block that ended early.
;; Also: SBERR (K64R1, K64R2, K64R3)
STATUS_SHORT_BLOCK = 4

;; <IoStatus>: a tape block longer than it should be.
;; Also: LBERR (K64R1, K64R2, K64R3)
STATUS_LONG_BLOCK = 8

;; <IoStatus>: bytes that both copies of a tape block had wrong, or that VERIFY found different.
;; Also: SPERR (K64R1, K64R2, K64R3)
STATUS_SECOND_PASS_ERROR = 16

;; <IoStatus>: a tape block whose checksum does not match its bytes.
;; Also: CKERR (K64R1, K64R2, K64R3)
STATUS_CHECKSUM_ERROR = 32

;; <IoStatus>: the end of the file, the serial bus's EOI or a tape data file's last byte.
STATUS_END_OF_FILE = $40

;; <IoStatus>: no device answered on the serial bus.
STATUS_DEVICE_NOT_PRESENT = $80

; RS-232.

;; About the clock cycles the NMI takes from a start bit's edge to starting CIA 2's timer B: the baud rate tables'
;; half bit times are this much shorter, so that the bits are sampled near their middles, and OPEN adds it back twice
;; for a whole bit's time.
;; Also: CBIT (K64R1, K64R2, K64R3)
START_BIT_LATENCY = 100

; The kernal's errors: the numbers the jump table's routines return in A, with carry set, and print as I/O ERROR #n
; when <MessageMode>'s bit 6 is set.

;; Error 1, `TOO MANY FILES`: ten files are open already.
KERNAL_ERROR_TOO_MANY_FILES = 1

;; Error 2, `FILE OPEN`: the logical file number is in use.
KERNAL_ERROR_FILE_OPEN = 2

;; Error 3, `FILE NOT OPEN`: no open file has the logical file number.
KERNAL_ERROR_FILE_NOT_OPEN = 3

;; Error 4, `FILE NOT FOUND`: the tape or the serial bus has no file of the name.
KERNAL_ERROR_FILE_NOT_FOUND = 4

;; Error 5, `DEVICE NOT PRESENT`: no device answered on the serial bus.
KERNAL_ERROR_DEVICE_NOT_PRESENT = 5

;; Error 6, `NOT INPUT FILE`: the file was opened for output.
KERNAL_ERROR_NOT_INPUT_FILE = 6

;; Error 7, `NOT OUTPUT FILE`: the file was opened for input.
KERNAL_ERROR_NOT_OUTPUT_FILE = 7

;; Error 8, `MISSING FILE NAME`: the operation needs a file name and was given none.
KERNAL_ERROR_MISSING_FILE_NAME = 8

;; Error 9, `ILLEGAL DEVICE NUMBER`: the device cannot do what was asked, such as LOAD from the screen.
KERNAL_ERROR_ILLEGAL_DEVICE = 9

; The 6510's port: the bits of <ProcessorPort>.

;; <ProcessorPort>, bit 0: set, with bit 1, puts BASIC's ROM at $A000-$BFFF; clear, the RAM there.
PORT_BASIC_ROM = %00000001

;; <ProcessorPort>, bit 1: set puts the kernal's ROM at $E000-$FFFF; clear, the RAM there.
PORT_KERNAL_ROM = %00000010

;; <ProcessorPort>, bit 2: set puts the I/O at $D000-$DFFF; clear, the character ROM (while bit 0 or 1 is set).
PORT_IO = %00000100

;; <ProcessorPort>, bit 3: the cassette's write line.
PORT_CASSETTE_WRITE = %00001000

;; <ProcessorPort>, bit 4: the cassette's switch sense, an input, clear while a key is down on the Datasette.
PORT_CASSETTE_SWITCH = %00010000

;; <ProcessorPort>, bit 5: set stops the cassette's motor, clear runs it.
PORT_CASSETTE_MOTOR_OFF = %00100000

; The VIC-II.

;; <VicControl1>, bit 4: the display on; the tape routines clear it while they run.
VIC_DISPLAY_ON = %00010000

;; <VicMemorySetup>, bit 1: the lower and upper case character set, not the upper case and graphics one.
VIC_LOWER_CASE = %00000010

;; <VicInterruptFlags>, bit 0: the raster reached the line written to <VicRaster>.
VIC_INTERRUPT_RASTER = %00000001

; The CIAs.

;; An interrupt control register's bit 7, written: set, the bits written as 1 turn their sources on; clear, they turn
;; them off. Read, it is set while an enabled source's flag is.
CIA_INTERRUPTS_ON = $80

;; Every source in an interrupt control register, bits 0-4 and the two unused above them: written alone, with bit 7
;; clear, it turns them all off.
CIA_INTERRUPTS_ALL = $7F

;; An interrupt bit: timer A has run out (the jiffy's on CIA 1, RS-232's sending on CIA 2).
CIA_INTERRUPT_TIMER_A = $01

;; An interrupt bit: timer B has run out (the tape's writing and the serial bus's timeouts on CIA 1, RS-232's
;; receiving on CIA 2).
CIA_INTERRUPT_TIMER_B = $02

;; An interrupt bit: an edge on the FLAG line (the cassette's read line on CIA 1, RS-232's received data on CIA 2).
CIA_INTERRUPT_FLAG = $10

;; A control register's bit 0: the timer counts.
CIA_TIMER_START = %00000001

;; A control register's bit 3: the timer stops when it runs out, instead of reloading and counting on.
CIA_TIMER_ONE_SHOT = %00001000

;; A control register's bit 4, written: the timer is loaded from its latch at once.
CIA_TIMER_LOAD = %00010000

;; A control register's value: the timer loaded and started, to run out once. The serial bus starts CIA 1's timer B
;; with it for its timeouts.
;; Also: TIMRB (K64R1, K64R2, K64R3)
CIA_TIMER_ONE_SHOT_START = CIA_TIMER_LOAD | CIA_TIMER_ONE_SHOT | CIA_TIMER_START

;; Timer A's control register's bit 7: the time of day clock counts a 50 Hz mains signal rather than a 60 Hz one. In
;; timer B's register the same bit makes writes to the clock set its alarm instead.
CIA_TOD_50_HZ = %10000000

;; A direction register's value: every line an input.
CIA_ALL_INPUTS = %00000000

;; A direction register's value: every line an output.
CIA_ALL_OUTPUTS = %11111111

;; <Cia2PortA>, bits 0-1: the VIC-II's 16K bank, inverted: %11 is the first, $0000-$3FFF, as at start-up.
CIA2_VIDEO_BANK = %00000011

;; <Cia2PortA>, bit 2: RS-232's sent data.
CIA2_RS232_SEND = %00000100

;; <Cia2PortA>, bit 3: the serial bus's ATN output (set pulls ATN low).
CIA2_SERIAL_ATN = %00001000

;; <Cia2PortA>, bit 4: the serial bus's CLK output (set pulls CLK low).
CIA2_SERIAL_CLOCK_OUT = %00010000

;; <Cia2PortA>, bit 5: the serial bus's DATA output (set pulls DATA low).
CIA2_SERIAL_DATA_OUT = %00100000

;; <Cia2PortA>, bit 6: the serial bus's CLK input (clear while the line is low).
CIA2_SERIAL_CLOCK_IN = %01000000

;; <Cia2PortA>, bit 7: the serial bus's DATA input (clear while the line is low).
CIA2_SERIAL_DATA_IN = %10000000

; The jiffy clock.

.if REVISION = 1
;; CIA 1's timer A count for the jiffy interrupt: 16667 in 901227-01, a sixtieth of a second at 1 MHz. Neither
;; standard's processor runs at 1 MHz, so the jiffy comes about 61.4 times a second on an NTSC 64 and 59.1 on a PAL
;; one; -02 and -03 count 17045 on NTSC and 16421 on PAL.
;; Also: SIXTY (K64R1)
JIFFY_TIMER_COUNT = 16667
.else
;; CIA 1's timer A count for 60 jiffy interrupts a second on an NTSC 64, whose processor runs at 1,022,727 Hz: 17045
;; (901227-01 counted 16667 on both standards).
;; Also: SIXTY (K64R2, K64R3)
JIFFY_TIMER_COUNT = 17045

;; CIA 1's timer A count for 60 jiffy interrupts a second on a PAL 64, whose processor runs at 985,248 Hz: 16421,
;; used when <PalSystem> is set.
;; Also: SIXTYP (K64R2, K64R3)
JIFFY_TIMER_COUNT_PAL = 16421
.endif

;; The Datasette's routines: the headers, the buffer, the motor, and the interrupt routines that read and write the
;; tape's pulses. Most of its variables share bytes with the serial bus's and RS-232's, since only one device runs at a
;; time.
.scope Tape

; Zero page.

;; Reading: how far the last dipole's time was from what it should be, which moves <Tape::TimeCorrection>.
;; Also: SVXT (K64R1, K64R2, K64R3)
TimingAdjust = $0092

;; Reading: the count of zeros, 16 or more, once a block's leader has been found; the byte marker that starts the
;; data clears it.
;; Also: SYNO (K64R1, K64R2, K64R3)
BlockSync = $0096

;; The parity of the byte being read or written, bit 0, from each bit as it goes.
;; Also: PRTY (K64R1, K64R2, K64R3)
Parity = $009B

;; Reading: set by a byte marker, so that the next pulse finishes the byte and starts the next.
;; Also: DPSW (K64R1, K64R2, K64R3)
ByteMarkerSeen = $009C

;; Reading: the index in <Tape::BadBytes> of its next entry: two bytes for each byte the first copy of a block had
;; wrong, at most 31 (to $013D).
;; Also: PTR1 (K64R1, K64R2, K64R3)
FirstPassErrors = $009E

;; Reading: how far the second copy of a block has come through <Tape::BadBytes>, correcting the logged bytes.
;; Also: PTR2 (K64R1, K64R2, K64R3)
SecondPassErrors = $009F

;; A temporary of the tape's file routines: the index in the tape buffer while a file name is copied into a header
;; or compared with one. The listings' TMPC, a third name for the byte, is not used.
;; Also: T2 (K64R1, K64R2, K64R3)
Temporary2 = $009F

;; Reading and writing: the bits left of the byte, then the parity bit (negative once the byte's bits are done).
;; Also: PCNTR (K64R1, K64R2, K64R3)
BitCount = $00A3

;; Reading and writing: which half of the bit's dipole is being timed, 0 or 1.
;; Also: FIRT (K64R1, K64R2, K64R3)
Dipole = $00A4

;; Writing: the countdown bytes still to write before a block's data, from 9.
;; Also: CNTDN (K64R1, K64R2, K64R3)
SyncCountdown = $00A5

;; The index of the next byte in the tape buffer, for the character reads and writes of a data file.
;; Also: BUFPT (K64R1, K64R2, K64R3)
BufferIndex = $00A6

;; Writing: the short pulses still to write in a leader or trailer, low byte. Reading, the same byte is
;; <Tape::CopiesLeft>.
;; Also: SHCNL (K64R1, K64R2, K64R3)
ShortCountLow = $00A7

;; Reading: the block's copies still to read, which steers the byte handler.
;; The listings' name for the byte, SHCNL, is <Tape::ShortCountLow>'s.
CopiesLeft = $00A7

;; Reading: set when a pulse goes wrong in the byte being read. Writing, the same byte is
;; <Tape::MarkerLongWritten>.
;; Also: RER (K64R1, K64R2, K64R3)
ReadError = $00A8

;; Writing: set once the byte marker's long half is written.
;; The listings' name for the byte, RER, is <Tape::ReadError>'s.
MarkerLongWritten = $00A8

;; Reading: the zeros counted less the ones, for finding a leader. Writing, the same byte is
;; <Tape::MarkerOneWritten>.
;; Also: REZ (K64R1, K64R2, K64R3)
ZeroesCount = $00A9

;; Writing: set once the byte marker's second half is written.
;; The listings' name for the byte, REZ, is <Tape::ZeroesCount>'s.
MarkerOneWritten = $00A9

;; Reading: what the byte handler does with each byte: $80 ignores bytes to the next leader, $40 loads them, 1-15
;; counts the countdown down, and 0 waits for the countdown.
;; Also: RDFLG (K64R1, K64R2, K64R3)
ReadMode = $00AA

;; Writing: the leader's short pulses still to write, high byte. Reading, the same byte is <Tape::LoadChecksum>.
;; Also: SHCNH (K64R1, K64R2, K64R3)
ShortCountHigh = $00AB

;; Reading: the exclusive or of a block's bytes, checked against the checksum at the block's end. Writing keeps its
;; checksum in <Editor::Character>'s byte.
;; The listings' name for the byte, SHCNH, is <Tape::ShortCountHigh>'s.
LoadChecksum = $00AB

;; Reading: the correction to the pulses' expected lengths, which follows the tape's speed.
;; Also: CMP0 (K64R1, K64R2, K64R3)
TimeCorrection = $00B0

;; Reading and writing: a temporary of the pulse timing.
;; Also: TEMP (K64R1, K64R2, K64R3)
Temporary = $00B1

;; Reading: set once the block's byte sync has been found, so that bytes are assembled.
;; Also: SNSW1 (K64R1, K64R2, K64R3)
SyncFound = $00B4

;; Reading: <Tape::BlockSync> as the last byte marker found it, for the byte handler.
;; Also: DIFF (K64R1, K64R2, K64R3)
BlockSyncSaved = $00B5

;; Reading: the byte's error flag and zero count together; non-zero means the byte was read wrong.
;; Also: PRP (K64R1, K64R2, K64R3)
ByteErrors = $00B6

;; Reading: the byte just finished, for the byte handler. Writing: the byte being written.
;; Also: OCHAR (K64R1, K64R2, K64R3)
OutputCharacter = $00BD

;; Reading and writing: the copies of the block still to come, 2, 1, then 0.
;; Also: FSBLK (K64R1, K64R2, K64R3)
BlockCount = $00BE

;; Reading: the byte being put together from the bits, shifted in from the top.
;; Also: MYCH (K64R1, K64R2, K64R3)
ByteBuffer = $00BF

;; The address a save starts from, which <Channels::SaveRange> sets for every device, or a tape program loads at, low
;; byte.
;; Also: STAL (K64R1, K64R2, K64R3)
LoadAddress = $00C1

;; <Tape::LoadAddress>'s high byte.
;; Also: STAH (K64R1, K64R2, K64R3)
LoadAddressHigh = $00C2

; The stack page and page 2.

;; Reading: the log of the bytes the first copy of a block had wrong, two bytes each, at the bottom of the stack page.
;; Also: BAD (K64R1, K64R2, K64R3)
BadBytes = $0100

;; The IRQ vector the tape routines keep while they have the interrupt, put back when they finish.
;; Also: IRQTMP (K64R1, K64R2, K64R3)
SavedIrq = $029F

;; The value the tape routines write to <Cia1ControlA> to start timer A for a bit's timeout: loaded, started and
;; reloading, with the time-of-day clock's 50 Hz bit kept as <Tape::Run> found it.
;; Also: CASTON (K64R1, K64R2, K64R3)
TimerAControl = $02A2

;; Reading: <Cia1InterruptControl>'s flags as the read interrupt found them at the last pulse. Reading the register
;; clears them, so they are kept here for the test of bit 0, timer A's timeout.
;; Also: KIKA26 (K64R1, K64R2, K64R3)
InterruptFlags = $02A3

;; Reading: non-zero from when <Tape::SetTimeout> starts timer A until a pulse handles its timeout. The read interrupt
;; goes on to the timeout's handling when <Tape::InterruptFlags> shows that timer A has run out, or when this is 0.
;; Also: STUPID (K64R1, K64R2, K64R3)
TimeoutPending = $02A4

.endscope

;; The serial bus, which the disk drives and printers are on: its lines, the commands under ATN, and the bytes sent
;; and received with the bus's handshake.
.scope Serial

; Zero page.

;; Bit 7 set while a character waits in <Serial::BufferedCharacter>: each is sent when the next comes, so that the
;; last can go with EOI.
;; Also: C3P0 (K64R1, K64R2, K64R3)
CharacterWaiting = $0094

;; The character, or the command, waiting to be sent on the bus.
;; Also: BSOUR (K64R1, K64R2, K64R3)
BufferedCharacter = $0095

;; Bit 7 set to send the next byte with EOI, as the last of the file.
;; Also: R2D2 (K64R1, K64R2, K64R3)
EndOfFile = $00A3

;; The byte coming in on the bus, a bit at a time.
;; Also: BSOUR1 (K64R1, K64R2, K64R3)
ReceivedByte = $00A4

;; The bits left to send or receive, and the count of timeouts while waiting for a byte.
;; Also: COUNT (K64R1, K64R2, K64R3)
BitCount = $00A5

; Page 2.

;; The PET's IEEE-488 timeout switch, which SETTMO sets; the 64's serial routines never read it.
;; Also: TIMOUT (K64R1, K64R2, K64R3)
TimeoutFlag = $0285

.endscope

;; RS-232 on the user port, done in software: the NMI times each bit with CIA 2's timers, and OPEN gives the input and
;; output buffers 256 bytes each below the top of memory.
.scope Rs232

; Zero page.

;; Receiving: the last bit sampled from the line.
;; Also: INBIT (K64R1, K64R2, K64R3)
ReceivedBit = $00A7

;; Receiving: the bits still to come in the word.
;; Also: BITCI (K64R1, K64R2, K64R3)
ReceiveBitCount = $00A8

;; Receiving: set while waiting for a start bit.
;; Also: RINONE (K64R1, K64R2, K64R3)
WaitingForStart = $00A9

;; Receiving: the byte the bits are shifted into.
;; Also: RIDATA (K64R1, K64R2, K64R3)
ReceivedByte = $00AA

;; Receiving: the parity of the bits received so far.
;; Also: RIPRTY (K64R1, K64R2, K64R3)
ReceivedParity = $00AB

;; Sending: the bits still to go out.
;; Also: BITTS (K64R1, K64R2, K64R3)
SendBitCount = $00B4

;; Sending: the next bit to put on the line.
;; Also: NXTBIT (K64R1, K64R2, K64R3)
NextBit = $00B5

;; Sending: the byte being shifted out.
;; Also: RODATA (K64R1, K64R2, K64R3)
SendByte = $00B6

;; Sending: the parity of the bits sent so far.
;; Also: ROPRTY (K64R1, K64R2, K64R3)
SendParity = $00BD

;; A pointer to the 256-byte input buffer, which OPEN takes from the top of memory; a high byte of 0 means none.
;; Also: RIBUF (K64R1, K64R2, K64R3)
InputBuffer = $00F7

;; A pointer to the 256-byte output buffer, taken the same way.
;; Also: ROBUF (K64R1, K64R2, K64R3)
OutputBuffer = $00F9

; Page 2.

;; Like a 6551's control register, the first byte of OPEN's file name: bits 0-3 the baud rate (0 for the rate in
;; <Rs232::HalfBitTime>), bits 5-6 the word length (8 to 5 bits), bit 7 two stop bits.
;; Also: M51CTR (K64R1, K64R2, K64R3)
Control = $0293

;; Like a 6551's command register, the second byte of OPEN's file name: bit 0 the full handshake, bit 4 half duplex,
;; bits 5-7 the parity.
;; Also: M51CDR (K64R1, K64R2, K64R3)
Command = $0294

;; Half a bit's time in clock cycles less <START_BIT_LATENCY>, two bytes: the count CIA 2's timer B starts from at a
;; start bit's edge, so that it runs out near the middle of the start bit.
;;
;; For a user-defined baud rate, 0 in <Rs232::Control>, it is the third and fourth bytes of OPEN's file name. In
;; 901227-01 the standard rates take their counts from the baud rate table instead, and only the user-defined rate
;; uses this; -02 and -03 fill it from the table for the standard rates too (from the PAL table on a PAL 64), and work
;; out <Rs232::BitTime> from it for every rate.
;; Also: M51AJB (K64R1, K64R2, K64R3)
HalfBitTime = $0295

;; RS-232's status: bit 0 a parity error, bit 1 a framing error, bit 2 a byte lost to a full input buffer, bit 3 the
;; input buffer empty, bit 4 CTS missing, bit 6 DSR missing, bit 7 a break. READST clears it.
;; Also: RSSTAT (K64R1, K64R2, K64R3)
Status = $0297

;; The word's data bits plus one, 6 to 9, which OPEN works out from <Rs232::Control>: the count each byte starts from.
;; Also: BITNUM (K64R1, K64R2, K64R3)
WordBits = $0298

;; A bit's time in clock cycles for the baud rate, two bytes, which OPEN works out: twice a half bit's time from the
;; table or <Rs232::HalfBitTime>, plus twice <START_BIT_LATENCY>.
;; Also: BAUDOF (K64R1, K64R2, K64R3)
BitTime = $0299

;; The index in the input buffer where the next byte received goes.
;; Also: RIDBE (K64R1, K64R2, K64R3)
InputEnd = $029B

;; The index in the input buffer of the next byte to read.
;; Also: RIDBS (K64R1, K64R2, K64R3)
InputStart = $029C

;; The index in the output buffer of the next byte to send.
;; Also: RODBS (K64R1, K64R2, K64R3)
OutputStart = $029D

;; The index in the output buffer where the next byte to send goes.
;; Also: RODBE (K64R1, K64R2, K64R3)
OutputEnd = $029E

;; The CIA 2 interrupts RS-232 has on, with bit 7 set to write to <Cia2InterruptControl>: bit 0 timer A (sending),
;; bit 1 timer B (receiving a byte's bits), bit 4 FLAG (waiting for a start bit). The 6526's mask cannot be read
;; back, as the VIC-20's 6522 could, so the routines keep it here; 0 once RS-232 is closed or paused for the tape.
;; Also: ENABL (K64R1, K64R2, K64R3)
EnabledInterrupts = $02A1

.endscope

;; Start-up: the reset, the RAM test that sets the memory's top and bottom, the RAM vectors' defaults, the CIAs' and
;; the 6510's port's set-up, and the calls that read and set the memory's top and bottom.
.scope Startup

;; The RAM test's pointer, the byte being tested. <Tape::LoadAddress> is the same byte.
;; Also: TMP0 (K64R1, K64R2, K64R3)
Pointer = $00C1

;; <Startup::RestoreVectors::Copy>'s pointer to the caller's 32 bytes of vectors. <::LoadAddress> (MEMUSS) is the same
;; byte.
;; Also: TMP2 (K64R1, K64R2, K64R3)
Temporary = $00C3

.endscope

;; The screen editor and the keyboard: printing to the screen and its control characters, logical lines of up to two
;; rows, reading a line back from the screen for input, and the keyboard scan.
.scope Editor

; Zero page.

;; The keyboard matrix's code of the key down at the last scan, 64 for none: a key the same as it repeats.
;; Also: LSTX (K64R1, K64R2, K64R3)
LastKey = $00C5

;; Non-zero while characters print reversed, after RVS ON.
;; Also: RVS (K64R1, K64R2, K64R3)
Reverse = $00C7

;; The column of the last character of the line being read back from the screen.
;; Also: INDX (K64R1, K64R2, K64R3)
LineEnd = $00C8

;; The row the cursor was on when keyboard input started, so that the line read back starts there; the scroll moves
;; it up with the screen.
;; Also: LSXP (K64R1, K64R2, K64R3)
InputRow = $00C9

;; The column the cursor was at when keyboard input started.
;; Also: LSTP (K64R1, K64R2, K64R3)
InputColumn = $00CA

;; The matrix code of the key this scan found, 64 for none.
;; Also: SFDX (K64R1, K64R2, K64R3)
KeyDown = $00CB

;; 0 while the cursor blinks: input sets it from <KeyboardBufferCount>, so it blinks while no key waits.
;; Also: BLNSW (K64R1, K64R2, K64R3)
BlinkOff = $00CC

;; Jiffies until the cursor next blinks, counted down from 20.
;; Also: BLNCT (K64R1, K64R2, K64R3)
BlinkCountdown = $00CD

;; The character the cursor covers, put back when it stops blinking.
;; Also: GDBLN (K64R1, K64R2, K64R3)
CharacterUnderCursor = $00CE

;; 1 while the cursor's reversed phase shows.
;; Also: BLNON (K64R1, K64R2, K64R3)
CursorShown = $00CF

;; Non-zero while CHRIN reads a line back from the screen; 0 while it waits for keys.
;; Also: CRSW (K64R1, K64R2, K64R3)
InputFromScreen = $00D0

;; A pointer to the start of the cursor's logical line in screen memory.
;; Also: PNT (K64R1, K64R2, K64R3)
Line = $00D1

;; The cursor's column in its logical line, 0 to 79.
;; Also: PNTR (K64R1, K64R2, K64R3)
Column = $00D3

;; Non-zero inside quotes, where the cursor and colour keys print as reversed characters instead of acting.
;; Also: QTSW (K64R1, K64R2, K64R3)
QuoteMode = $00D4

;; The logical line's last column: 39 or 79.
;; Also: LNMX (K64R1, K64R2, K64R3)
LineLength = $00D5

;; The cursor's row, 0 to 24.
;; Also: TBLX (K64R1, K64R2, K64R3)
Row = $00D6

;; The character being printed; the tape routines use the byte for theirs too (a dipole's first half, or the
;; checksum being written).
;; Also: DATA (K64R1, K64R2, K64R3)
Character = $00D7

;; How many inserted spaces are still open: until they are filled, the cursor and colour keys print as characters.
;; Also: INSRT (K64R1, K64R2, K64R3)
Inserts = $00D8

;; The rows' links, one for each row and one more, 26 bytes to $F2.
;;
;; A link's bit 7 is set on a row that starts a logical line, clear on one that continues the row above; its low
;; bits, with <ScreenPage>'s, are the high byte of the row's address. The screen clear writes $FF after the links,
;; as the VIC-20's does to end them, but on the 64 that byte, $F3, is <Editor::ColourLine>'s low byte, which the
;; clear sets again as it clears the rows.
;; Also: LDTB1 (K64R1, K64R2, K64R3)
LineLinks = $00D9

;; A pointer to the cursor's logical line in the colour RAM.
;; Also: USER (K64R1, K64R2, K64R3)
ColourLine = $00F3

;; A pointer to the keyboard table for the shift keys down: unshifted, SHIFT, the Commodore key or CTRL.
;; Also: KEYTAB (K64R1, K64R2, K64R3)
KeyTable = $00F5

; Page 2.

;; The colour of the character the cursor covers, put back with it.
;; Also: GDCOL (K64R1, K64R2, K64R3)
ColourUnderCursor = $0287

;; Jiffies between the repeats of a held key, counted down from 4.
;; Also: KOUNT (K64R1, K64R2, K64R3)
RepeatInterval = $028B

;; Jiffies before a held key starts to repeat: 16 from each new key.
;; Also: DELAY (K64R1, K64R2, K64R3)
RepeatDelay = $028C

;; The shift keys at the last scan, so that holding SHIFT with the Commodore key switches the character set once.
;; Also: LSTSHF (K64R1, K64R2, K64R3)
LastShiftKeys = $028E

;; Non-zero, as once input has a key to echo (it is 0 while input waits for one), lets a line that grows past its
;; row push the rows below it down; 0, as for output from a program, makes it take the row below instead. Despite its
;; name, non-zero is the one that scrolls.
;; Also: AUTODN (K64R1, K64R2, K64R3)
ScrollDownOff = $0292

;; A row the scroll and the line insert keep while they move rows and their links. The VIC-20 keeps it in zero page;
;; the 64's longer links take that byte.
;; Also: LINTMP (K64R1, K64R2, K64R3)
LinkSave = $02A5

.endscope

; The channels', the clock's and the interrupts' scopes are opened here, empty, so that the later files can continue
; them: their first pieces are in Kernal.Channels.asm and Kernal.Interrupts.asm.
.scope Channels
.endscope
.scope Clock
.endscope
.scope Interrupts
.endscope
