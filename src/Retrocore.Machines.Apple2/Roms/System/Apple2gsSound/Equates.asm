; retrocore: style=strict
;; Constants and names of the sound tools.

; The machine.

.if ROM_VERSION = 3
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FC0000
.else
;; The bank that the code runs in, for the addresses that need it: the source assembles in bank $00.
FIRMWARE_BANK = $FF0000
.endif

;; The bank whose switches and memory the tools use.
SLOW_BANK = $E10000

; The registers between the CPU and the sound chip, in bank $E1.

;; Inherit: <Apple2gsFunctions:SoundControl>
SoundControl = $C03C

;; Inherit: <Apple2gsSelfTest:SOUND_MEMORY>
SOUND_MEMORY = %01000000

;; Inherit: <Apple2gsSelfTest:SOUND_ADDRESS_STEP>
SOUND_ADDRESS_STEP = %00100000

;; Inherit: <Apple2gsFunctions:SoundData>
SoundData = $C03D

;; Inherit: <Apple2gsFunctions:SoundAddress>
SoundAddress = $C03E

; The sound chip's registers. Most come in rows with one for each oscillator.

;; The first of the registers for the pitches' low bytes.
SOUND_CHIP_PITCHES = $00

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_PITCHES_HIGH>
SOUND_CHIP_PITCHES_HIGH = $20

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_VOLUMES>
SOUND_CHIP_VOLUMES = $40

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_WAVES>
SOUND_CHIP_WAVES = $80

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_CONTROLS>
SOUND_CHIP_CONTROLS = $A0

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_WAVE_SIZES>
SOUND_CHIP_WAVE_SIZES = $C0

;; Inherit: <Apple2gsFunctions:SOUND_CHIP_INTERRUPT>
SOUND_CHIP_INTERRUPT = $E0

;; Inherit: <Apple2gsSelfTest:SOUND_CHIP_ENABLE>
SOUND_CHIP_ENABLE = $E1

;; Inherit: <Apple2gsSelfTest:OSCILLATORS>
OSCILLATORS = 32

;; Inherit: <Apple2gsSelfTest:OSCILLATOR_HALTED>
OSCILLATOR_HALTED = %00000001

;; The mode in an oscillator's control register that plays the wave once and stops.
OSCILLATOR_ONCE = %00000010

;; The mode that plays the wave once, stops, and starts the other oscillator of the pair.
OSCILLATOR_SWAP = %00000110

;; Inherit: <Apple2gsSelfTest:OSCILLATOR_INTERRUPT>
OSCILLATOR_INTERRUPT = %00001000

;; The bits of an oscillator's control register for the channel, which hardware on the sound connector can use.
OSCILLATOR_CHANNEL = %11110000

;; The level of silence in a wave. A 0 stops an oscillator.
SOUND_ZERO = $80

; A generator: two oscillators that take turns, each with a half of a buffer in the sound RAM.

;; The count of generators. The last two oscillators are the system's.
GENERATOR_COUNT = 15

;; The bytes of a generator's block in the tools' page.
GENERATOR_SIZE = 16

;; A block's offset of the mode, in bits 3-0, which is 0 for a generator that is free. The byte after it has the channel
;; in bits 7-4 and the generator's number.
GeneratorMode = $00

;; The mode in <GeneratorMode>.
GENERATOR_MODE = %00001111

;; The mode that plays a wave from the machine's memory: the Free-Form Synthesizer.
MODE_WAVE = 1

;; The bit of <GeneratorMode> for a wave whose last pages are in the buffer.
GENERATOR_LAST_PAGES = %10000000

;; The offset of the channel and the number.
GeneratorChannel = $01

;; The offset of the address of the wave's next page, 3 bytes.
GeneratorWave = $02

;; The offset of the pages of the wave that are left, a word.
GeneratorPages = $05

;; The offset of the address of the next wave's parameter block, 3 bytes. It is 0 when there is none.
GeneratorNext = $07

;; The offset of the buffer's address in the sound RAM, a word.
GeneratorBuffer = $0A

;; The offset of the bytes of a half of the buffer, a word.
GeneratorHalfSize = $0C

;; The offset of the volume, which nothing reads.
GeneratorVolume = $0E

;; The offset of the oscillators that <SetOscillator> has to set up yet: bit 0 for the first and bit 1 for the second.
GeneratorHalves = $0F

;; Both of them.
GENERATOR_BOTH_HALVES = %00000011

; The parameter block of a wave, which a program makes.

;; A block's offset of the address of the wave, 4 bytes.
ParameterWave = 0

;; The offset of the pages of the wave, a word.
ParameterPages = 4

;; The offset of the pitch, a word: the sound chip's step for each sample, which goes with the sample rate.
ParameterPitch = 6

;; The offset of the buffer's address in the sound RAM, a word.
ParameterBuffer = 8

;; The offset of the number of the buffer's size, a word: <HalfSizes> has the sizes.
ParameterSize = 10

;; The offset of the address of the next wave's block, 4 bytes, or 0.
ParameterNext = 12

;; The offset of the volume, a word. 0 leaves the volume as it was.
ParameterVolume = 16

;; The bits of <ParameterSize> with the number. The sound chip's register gets the others too.
SIZE_NUMBER = %00000111

; The end of the tools' page: what the routines work with.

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

.if ROM_VERSION = 3
;; What a call does, a word: <SOUND_ONE_OSCILLATOR> and <SOUND_START> for a wave, or <CHIP_WRITE>.
SoundFlags = $FA

;; The bit of <SoundFlags> for a wave that one oscillator plays alone. When another wave follows in the second half,
;; <LoadWave> leaves it clear.
SOUND_ONE_OSCILLATOR = $8000

;; The bit of <SoundFlags> to start the wave at once, not to wait for <StartSetGenerators>.
SOUND_START = $4000

;; The bit of <SoundFlags> to write the sound chip's registers, not to read them.
CHIP_WRITE = $8000

;; The high byte of <SoundFlags>.
OneOscillator = $FB
.else
;; $FF for a wave that one oscillator plays alone, and 0 for one that both play. When another wave follows in the second
;; half, <LoadWave> leaves the value that it had, which a wave of another generator may have set.
OneOscillator = $FA
.endif

;; The bits of the control register that stay for a wave with one oscillator: the swap mode turns into the one that
;; plays once.
ONE_OSCILLATOR_CONTROLS = %11111010

;; The last byte of the page that <StartSoundTools> clears.
GENERATOR_PAGE_END = $FA
.if ROM_VERSION = 3

; The block of <ReadChipRegisters> and <WriteChipRegisters>, which a program makes.

;; A block's offset of the word with the oscillators and the generator: bit 15 for the first oscillator,
;; <CHIP_BLOCK_SECOND>, <CHIP_BLOCK_GENERATOR> and <GENERATOR_MODE>.
ChipBlockWord = 0

;; The bit of the word for the second oscillator.
CHIP_BLOCK_SECOND = $4000

;; The bits of the word with the generator.
CHIP_BLOCK_GENERATOR = $0F00

;; The offset of the first oscillator's registers: the pitch's two bytes, the volume, the wave's address, the control
;; and the size. The second one's come after them.
ChipBlockRegisters = 2

;; The offset of the wave's address.
ChipBlockWave = 5

;; The bytes of an oscillator's registers.
CHIP_BLOCK_REGISTERS = 6
.endif

; The page zero of the functions that copy blocks, which is the stack.

;; The address of the machine's memory, in the arguments.
CopyAddress = $0D

; The tools' memory in bank $E1.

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

;; The bytes of the memory, from <ToolVolume>.
.if ROM_VERSION = 0
TOOL_MEMORY_SIZE = 18
.else
TOOL_MEMORY_SIZE = 32
.endif

; The rest of the firmware.

;; Inherit: <Apple2gsFunctions:SoundVolume>
SoundVolume = $E100CA

;; Inherit: <Apple2gsFunctions:SoundInterruptSeen>
SoundInterruptSeen = $E100CC

;; Inherit: <Apple2gsFunctions:FirmwareFlagD6>
FirmwareFlagD6 = $E100D6

;; The same byte: the sound tools take a value other than 0 for a machine without a sound chip.
NoSoundChip = FirmwareFlagD6

;; A jump to the handler of the interrupts of the last two oscillators. ROM 00 does not use it.
UnclaimedVector = $E10148

.if ROM_VERSION = 3
;; A jump to what takes the bytes that have come from the MIDI port. The MIDI tools set it, and until then it returns.
;; Also: MidiInputPoll (IIGSTB3)
MidiPollVector = $E101B2

;; Inherit: <Apple2gsSerial:QueueBuffer>
QueueBuffer = $E11DD8

;; Inherit: <Apple2gsSerial:RTL_OPCODE>
RTL_OPCODE = $6B
.endif

;; Inherit: <Apple2gsMonitor:ToolDispatcher>
ToolDispatcher = $E10000

; The functions of other tool sets.

;; <SetWAP>, of the Tool Locator: gives a tool set the address that it gets in A and Y with every call. The stack has 0
;; for the system's tools, the number of the set and the address.
TOOL_SET_PAGE = $0D01

;; The number of this tool set.
SOUND_TOOLS = 8

;; <SetVector>, of the Miscellaneous Tools: sets a vector. The stack has its number and the address.
TOOL_SET_VECTOR = $1003

;; The number of the vector of the sound chip's interrupt.
VECTOR_SOUND = $000B

;; <SysFailMgr>, of the Miscellaneous Tools: stops the machine with a message. The stack has the error and the message's
;; address.
TOOL_SYSTEM_FAILURE = $1503

;; SetSoundMIRQV, which is <SetMasterHandler>.
TOOL_SET_SOUND_HANDLER = $1208

; The errors.

;; The number of this tool set, in the high byte of its errors.
SOUND_ERRORS = $0800

;; There is no sound chip.
SOUND_ERROR_NO_CHIP = $10

;; The bytes go over the end of the sound RAM.
SOUND_ERROR_RANGE = $11

;; The tools are not started.
SOUND_ERROR_NOT_STARTED = $12

;; The number of the generator is not good.
SOUND_ERROR_GENERATOR = $13

;; The mode is not <MODE_WAVE>.
SOUND_ERROR_MODE = $14

;; The generator is in use.
SOUND_ERROR_IN_USE = $15

;; An error that nothing gives.
SOUND_ERROR_16 = $16

;; No handler was set for the interrupts.
SOUND_ERROR_NO_HANDLER = $17

;; The tools are started already.
SOUND_ERROR_STARTED = $18

;; The error of <ReportUnclaimedInterrupt>.
.if ROM_VERSION = 0
SOUND_ERROR_UNCLAIMED = $14
.else
SOUND_ERROR_UNCLAIMED = $FF
.endif

; Numbers.

.if ROM_VERSION = 3
;; The version of the tool set.
SOUND_VERSION = $0300
.elseif ROM_VERSION = 0
;; The version of the tool set.
SOUND_VERSION = $0100
.else
;; The version of the tool set.
SOUND_VERSION = $0200
.endif

;; The opcode of JML.
JMP_LONG_OPCODE = $5C
