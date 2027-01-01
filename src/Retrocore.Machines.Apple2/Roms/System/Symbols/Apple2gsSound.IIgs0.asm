; rom: $3E00-$4AFF sha256=443ce86da8c70294d04622ffe766d78bc9fe8c535619a39947d170e04699443b
; bank: $FF
; gap: $4800-$4AFF
; a16: $3E7B-$3E90
; a16: $3F3F-$3F41
; a16: $3F9B-$3F9D
; a16: $3FE9-$4045
; a16: $40EC-$40EE
; a16: $413E-$4145
; a16: $42AF-$42BB
; a16: $42EE-$42F0
; a16: $4320-$433A
; a16: $4396-$439C
; a16: $4418-$4479
; a16: $45DA-$45F9
; a16: $46C4-$46D3
; i16: $3E55-$43B9
; i16: $448E-$4490
; i16: $463B-$463D
; i16: $46E8-$4712
; data: $3E00-$3E53
; data: $404B-$406E
; data: $40A9-$40E7
; data: $447C-$448B
; data: $4716-$4AFF
;; The names of the Apple IIgs's Sound, ROM 00, $3E00-$4AFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu W65C816

;; The mode that plays a wave from the machine's memory: the Free-Form Synthesizer.
MODE_WAVE = 1

;; Inherit: <Apple2gsSelfTest:OSCILLATOR_HALTED>
OSCILLATOR_HALTED = 1

;; Inherit: <Apple2gsSelfTest:OSCILLATOR_INTERRUPT>
OSCILLATOR_INTERRUPT = 8

;; The count of generators. The last two oscillators are the system's.
GENERATOR_COUNT = 15

;; The mode in <GeneratorMode>.
GENERATOR_MODE = 15

;; The error of <ReportUnclaimedInterrupt>.
SOUND_ERROR_UNCLAIMED = 20

;; Inherit: <Apple2gsSelfTest:OSCILLATORS>
OSCILLATORS = 32

;; Inherit: <Apple2gsSelfTest:SOUND_ADDRESS_STEP>
SOUND_ADDRESS_STEP = 32

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_PITCHES_HIGH>
SOUND_CHIP_PITCHES_HIGH = 32

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_VOLUMES>
SOUND_CHIP_VOLUMES = 64

;; Inherit: <Apple2gsSelfTest:SOUND_MEMORY>
SOUND_MEMORY = 64

;; The bit of <GeneratorMode> for a wave whose last pages are in the buffer.
GENERATOR_LAST_PAGES = 128

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_WAVES>
SOUND_CHIP_WAVES = 128

;; The level of silence in a wave. A 0 stops an oscillator.
SOUND_ZERO = 128

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_CONTROLS>
SOUND_CHIP_CONTROLS = 160

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_WAVE_SIZES>
SOUND_CHIP_WAVE_SIZES = 192

;; Inherit: <Apple2gsFunctions:SOUND_CHIP_INTERRUPT>
SOUND_CHIP_INTERRUPT = 224

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_ENABLE>
SOUND_CHIP_ENABLE = 225

;; `SetVector`, of the Miscellaneous Tools: sets a vector. The stack has its number and the address.
TOOL_SET_VECTOR = 4099

;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = 16711680

;; A block's offset of the mode, in bits 3-0, which is 0 for a generator that is free. The byte after it has the channel
;; in bits 7-4 and the generator's number.
GeneratorMode = $00

;; A block's offset of the address of the wave, 4 bytes.
ParameterWave = $00

;; The offset of the channel and the number.
GeneratorChannel = $01

;; The offset of the address of the wave's next page, 3 bytes.
GeneratorWave = $02

;; The offset of the pages of the wave, a word.
ParameterPages = $04

;; The offset of the pages of the wave that are left, a word.
GeneratorPages = $05

;; The offset of the pitch, a word: the sound chip's step for each sample, which goes with the sample rate.
ParameterPitch = $06

;; The offset of the address of the next wave's parameter block, 3 bytes. It is 0 when there is none.
GeneratorNext = $07

;; The offset of the buffer's address in the sound RAM, a word.
ParameterBuffer = $08

;; The offset of the buffer's address in the sound RAM, a word.
GeneratorBuffer = $0A

;; The offset of the number of the buffer's size, a word: <HalfSizes> has the sizes.
ParameterSize = $0A

;; The offset of the bytes of a half of the buffer, a word.
GeneratorHalfSize = $0C

;; The offset of the address of the next wave's block, 4 bytes, or 0.
ParameterNext = $0C

;; The address of the machine's memory, in the arguments.
CopyAddress = $0D

;; The offset of the volume, which nothing reads.
GeneratorVolume = $0E

;; The offset of the oscillators that <SetOscillator> has to set up yet: bit 0 for the first and bit 1 for the second.
GeneratorHalves = $0F

;; The offset of the volume, a word. 0 leaves the volume as it was.
ParameterVolume = $10

;; The address of the page to copy, 3 bytes.
WaveAddress = $F0

;; The address of the last parameter block that <LoadParameters> took, 3 bytes.
ParameterBlock = $F3

;; The oscillator.
Oscillator = $F6

;; The generator's block, while <SetOscillator> needs X.
GeneratorBlock = $F7

;; The pages of the half of the buffer that are left, a word.
PagesLeft = $F8

;; $FF for a wave that one oscillator plays alone, and 0 for one that both play. When another wave follows in the second
;; half, <LoadWave> leaves the value that it had, which a wave of another generator may have set.
OneOscillator = $FA

;; Inherit: <Apple2gsFunctions:SoundControl>
SoundControl = $C03C

;; Inherit: <Apple2gsFunctions:SoundData>
SoundData = $C03D

;; Inherit: <Apple2gsFunctions:SoundAddress>
SoundAddress = $C03E

;; Inherit: <Apple2gsMonitor:ToolDispatcher>
ToolDispatcher = $E10000

;; Inherit: <Apple2gsFunctions:SoundVolume>
SoundVolume = $E100CA

;; Inherit: <Apple2gsFunctions:SoundInterruptSeen>
SoundInterruptSeen = $E100CC

;; Inherit: <Apple2gsFunctions:FirmwareFlagD6>
FirmwareFlagD6 = $E100D6

;; The same byte: the sound tools take a value other than 0 for a machine without a sound chip.
NoSoundChip = $E100D6

;; A jump to the handler of the interrupts of the last two oscillators. ROM 00 does not use it.
UnclaimedVector = $E10148

;; Inherit: <Apple2gsFunctions:ToolVolume>
ToolVolume = $E11DB0

;; A byte that <StopOscillators> clears, and that nothing reads.
ToolByteDB1 = $E11DB1

;; A bit for each generator that was started and not stopped: bit 0 for generator 0. A wave that has ended leaves its
;; bit.
ActiveGenerators = $E11DB2

;; The generators that <StopGenerators> has to stop yet.
StoppingGenerators = $E11DB4

;; $FF when the tools are started.
ToolsStarted = $E11DB6

;; The address of the page of bank 0 that the tools have.
ToolPage = $E11DB7

;; $FF when <SetMasterHandler> was called.
HandlerSet = $E11DB9

;; A jump to the handler of the generators with a mode other than <MODE_WAVE>.
UserSoundVector = $E11DBD

;; $FF when the tools are started, for <GetSoundStatus>.
ToolStatus = $E11DC1

;; The functions of the Toolbox's Sound Tool Set, tool set 8: the count of entries with this one, and each function's
;; address less one. Functions 7 and 8 have no job.
SoundFunctions = $FF3E00

;; Ends a function: takes its arguments from the stack, and returns to the dispatcher. This entry gives no error, and
;; takes the caller's page zero from the stack.
;; In: Y = the bytes of the arguments
;; Entry:
;;   LeaveGood = for a function that has not put the page on the stack
;;   LeaveWithError = takes the page, and gives the error in X
;;   LeaveWithErrorOnly = gives the error in X, and does not take the page
;; Out: A = 0 or the error, carry = set for an error
LeaveSoundCall = $FF3E54

;; The byte after <SoundFunctions>.
SoundFunctionsEnd = $FF3E54

.scope LeaveSoundCall

;; No error.
LeaveGood = $FF3E55

;; Takes the caller's page zero.
LeaveWithError = $FF3E5A

;; X gets the bytes of the arguments, and Y the error.
LeaveWithErrorOnly = $FF3E5B

.endscope


;; SoundBootInit: fills the sound RAM, clears the tools' memory and stops the oscillators. In ROM 01 and ROM 03
;; <StopSoundTools> goes to `ClearToolMemory` in it, with the caller's flags on the stack.
;; Entry:
;;   LeaveNoArguments = makes A 16 bits wide, and returns from a function without arguments
;;   IgnoreSoundCall = the functions that do nothing
;; Out: A = 0, carry = clear
BootSoundTools = $FF3E8B

.scope BootSoundTools

;; Makes A wide.
LeaveNoArguments = $FF3EAC

;; Returns.
IgnoreSoundCall = $FF3EAE

.endscope


;; Has the sound chip run all its oscillators, stops them, and sends their interrupts to <ReportUnclaimedInterrupt>.
;;
;; ROM 00 does not send them anywhere: it fills the sound RAM here, and goes back into <BootSoundTools>, which ends
;; there.
;; Out: A = 16 bits wide
PrepareSoundChip = $FF3EB4

;; Stops the oscillators and clears their registers and their interrupts. The flags stay. ROM 00 leaves the pitches and
;; the waves' addresses and sizes as they are.
StopOscillators = $FF3EEC

;; Puts A in the registers of a row, one for each oscillator. <SoundAddress> is at the first.
;; In: A = the byte
FillRow = $FF3F30

;; SoundStartUp: gives the tools the page of bank 0 that the caller has for them, and has <HandleSoundInterrupt> take
;; the sound chip's interrupts.
;; The stack has the page's address.
;; Out: A = 0 or the error, carry = set for an error
StartSoundTools = $FF3F3B

;; Stops the machine with <SOUND_ERROR_UNCLAIMED>: nobody handles the sound chip's interrupt.
ReportUnclaimedInterrupt = $FF3FC5

;; Looks whether the tools are started.
;; Out: zero = clear when they are
CheckStarted = $FF3FDB

;; SoundShutDown: gives the page of bank 0 back, and goes on as <BootSoundTools> does. ROM 00 clears the tools' memory
;; here, takes the machine's volume, stops the oscillators, and gives the page back last.
;; Out: A = 0, carry = clear
StopSoundTools = $FF3FE4

;; SoundVersion: puts the version in the caller's result.
;; Out: A = 0, carry = clear
GetSoundVersion = $FF4026

;; SoundReset: stops the oscillators.
;; Out: A = 0, carry = clear
ResetSoundTools = $FF4031

;; GetTableAddress: puts the address of <SoundRoutines> in the caller's result.
;; Out: A = 0, carry = clear
GetRoutineTable = $FF403E

;; The routines and tables that a program can use directly, by the address that <GetRoutineTable> gives. The order is
;; Apple's.
SoundRoutines = $FF404B

;; Reads a register of the sound chip. A program calls it by <SoundRoutines>. <SoundData> gives what the read before it
;; asked for, so it reads twice.
;; In: X = the register
;; Out: A = the byte
;; Entry:
;;   ReadSoundMemory = reads the sound RAM at the address in X
;;   ReadNextSound = reads the next register or byte
ReadSoundRegister = $FF406F

.scope ReadSoundRegister

;; Reads the sound RAM.
ReadSoundMemory = $FF4074

;; Reads the byte that the read before it asked for.
ReadNextSound = $FF407B

.endscope


;; Writes a register of the sound chip.
;; In: A = the byte, X = the register
;; Entry:
;;   WriteSoundMemory = writes the sound RAM at the address in X
;;   WriteNextSound = writes the next register or byte
WriteSoundRegister = $FF4080

.scope WriteSoundRegister

;; Writes the sound RAM.
WriteSoundMemory = $FF4085

;; Writes the byte.
WriteNextSound = $FF4088

.endscope


;; Sets <SoundAddress> for the sound RAM, and has it go up with each byte.
;; In: X = the address
;; Keeps: A
;; Entry:
;;   SelectSoundRegister = does it for the sound chip's register in X
SelectSoundMemory = $FF408D

.scope SelectSoundMemory

;; Does it for a register.
SelectSoundRegister = $FF4097

.endscope


;; The first oscillator of each generator; the second comes after it. The last one is of the system's two oscillators.
GeneratorOscillators = $FF40A9

;; The generator of each oscillator.
OscillatorGenerators = $FF40B9

;; The offset of each generator's block in the tools' page.
GeneratorBlocks = $FF40D9

;; `ReadRamBlock`: copies bytes of the sound RAM to the machine's memory.
;; The stack has the memory's address, the sound RAM's address and the count of bytes. The page zero is on the stack
;; too, so that <CopyAddress> is the argument.
;; Out: A = 0 or the error, carry = set for an error
ReadSoundBlock = $FF40E8

;; `WriteRamBlock`: copies bytes of the machine's memory to the sound RAM.
;; The stack has the arguments of <ReadSoundBlock>.
;; Out: A = 0 or the error, carry = set for an error
WriteSoundBlock = $FF413A

;; SetSoundVolume: sets the volume of a generator, or the machine's for a number from <GENERATOR_COUNT> up.
;; The stack has the volume and the generator.
;; Out: A = 0, carry = clear
ChangeVolume = $FF4188

;; GetSoundVolume: puts a generator's volume, or the machine's, in the low byte of the caller's result. The high byte
;; stays as the caller left it.
;; The stack has the generator.
;; Out: A = 0, carry = clear
ReadVolume = $FF41B1

;; Sets <SoundAddress> to the volume of a generator's first oscillator. The number of the generator is the last argument
;; of the function that calls it.
;; Out: carry = set for the machine's volume, A = 8 bits wide
FindVolume = $FF41CE

;; FFStopSound: stops generators and frees them. In ROM 01 one stays in use when it also has to stop another of the 8
;; generators below it. A generator that is not in <ActiveGenerators> is left alone.
;; The stack has a bit for each generator to stop.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0, carry = clear
StopGenerators = $FF41F0

;; SoundToolStatus: puts $FFFF in the caller's result when the tools are started, and 0 otherwise.
;; Out: A = 0, carry = clear
GetSoundStatus = $FF4291

;; FFSoundStatus: puts <ActiveGenerators> in the caller's result.
;; Out: A = 0, carry = clear
GetActiveGenerators = $FF42A3

;; FFGeneratorStatus: puts the first two bytes of a generator's block in the caller's result, the <GeneratorMode> in the
;; high byte.
;; The stack has the generator.
;; In: A = the tools' page, or 0 when they are not started
;; Out: A = 0 or the error, carry = set for an error
GetGeneratorStatus = $FF42AF

;; SetSoundMIRQV: sets the routine that handles all the sound chip's interrupts.
;; The stack has its address.
;; Out: A = 0 or the error, carry = set for an error
SetMasterHandler = $FF42EA

;; SetUserSoundIRQV: sets the routine that handles the interrupts of generators that do not play a wave by
;; <StartGenerator>, and puts the one before it in the caller's result.
;; The stack has its address.
;; Out: A = 0 or the error, carry = set for an error
SetUserHandler = $FF431C

;; FFStartSound: has a generator play the wave of a parameter block, and those of the blocks that it leads to.
;; The stack has the word for <GeneratorMode> and the block's address.
;; In: A = the tools' page, or 0 when they are not started (only ROM 03 looks at it)
;; Out: A = 0 or the error, carry = set for an error
;; Entry:
;;   LeaveWithError = gives the error in A
StartGenerator = $FF4359

.scope StartGenerator

;; The error is in A.
LeaveWithError = $FF43B5

.endscope


;; Sets up a generator's block for a wave.
;; The stack has the arguments of <StartGenerator>, with 9 bytes between them and the return address.
;; Out: carry = clear, D = the tools' page, X = the generator's block; or carry = set, A = the error
LoadParameters = $FF43BD

;; The bytes of a half of the buffer for each number of <ParameterSize>.
HalfSizes = $FF447C

;; Puts the start of a wave in both halves of a generator's buffer, and sets up its oscillators. When the wave ends in
;; the first half, the wave after it goes in the second, and when there is none, one oscillator plays alone. When the
;; first wave ends in the second half and none comes after it, the second oscillator gets its control register alone: it
;; keeps its pitch, volume and address.
;; In: X = the generator's block
;; Out: OneOscillator = bit 7 set when the second oscillator does not play, clear when it plays the same wave; it stays
;;   as it was when the second oscillator plays the next wave
LoadWave = $FF448C

;; Sets all the registers of an oscillator and leaves it stopped, in swap mode with an interrupt. The pitch, the volume
;; and the buffer's size come from the block that <ParameterBlock> has at the time, whichever generator that was for.
;; In: X = the generator's block, Oscillator = the oscillator
;; Keeps: X
SetOscillator = $FF44EB

;; The handler of the sound chip's interrupts, for the time that the tools are started. It goes on for as long as an
;; oscillator has one.
;; In: SoundInterruptSeen = what the interrupt handler read from <SOUND_CHIP_INTERRUPT>
;; Out: carry = clear, for an interrupt that was handled
HandleSoundInterrupt = $FF457D

;; Goes on with the wave of a generator, one of whose oscillators has played its half of the buffer. The interrupt of a
;; generator that does not play goes nowhere, and that of one with another mode goes to <UserSoundVector>.
;; In: X = the generator's block, Oscillator = the oscillator
;; Entry:
;;   StartNextWave = loads the next wave's parameters, and fills the oscillator's half with it
ServeGenerator = $FF45C2

.scope ServeGenerator

;; Takes the next wave.
StartNextWave = $FF45D8

.endscope


;; Fills an oscillator's half of the generator's buffer with the wave's next pages. When the wave ends there,
;; <GENERATOR_LAST_PAGES> is set in <GeneratorMode>, and zeros after the wave stop the oscillator when it ended before
;; the last page of the half. A wave of 0 pages gets no zeros in a half of one page. When there is no wave after it, the
;; oscillator is set to play once; one that is not set up yet is left that way.
;; In: X = the generator's block, Oscillator = the oscillator
;; Out: A, X, Y = 16 bits wide
FillBuffer = $FF4613

;; Sets an oscillator's control register.
;; In: A = the byte, Oscillator = the oscillator
SetOscillatorControl = $FF46A6

;; FFSoundDoneStatus: puts $FFFF in the caller's result when both of a generator's oscillators are stopped, and 0 when
;; it plays. They swap, so it looks twice.
;; The stack has the generator.
;; Out: A = 0 or the error, carry = set for an error
GetDoneStatus = $FF46C0

