; retrocore: style=strict

;; The ports, the memory and the parameters that the hard disk card's ROM uses.

;; The address of the ROM in the first controller's place. A label less this is its offset in the ROM.
ROM_BASE = $C8000

; The controller's ports. Those of a second controller are four more.

;; The controller's data: a command's bytes, the sectors, and what it answers.
DiskData = $0320

;; Read: bit 0, the controller wants or gives a byte; 1, it gives one; 2, the byte is part of a command or ends one,
;; and isn't data; 3, busy; 4, it asks for DMA; 5, it interrupts. Any write resets it.
DiskStatus = $0321

;; Read: the switches, which <ReadSwitches> has the meaning of. Any write selects the controller.
DiskSwitches = $0322

;; Bit 0 lets the controller's DMA through, and bit 1 its interrupt.
DiskEnable = $0323

;; For <DiskEnable>: neither. Only bits 0 and 1 count.
DISK_QUIET = $FC

; The computer's chips.

;; The DMA controller's channel 3: the address, the low byte first.
DmaAddress3 = $06

;; Channel 3's count, less 1.
DmaCount3 = $07

;; Turns a channel, in bits 0 and 1, on, or off with bit 2.
DmaMask = $0A

;; A channel's mode, with the channel in bits 0 and 1.
DmaMode = $0B

;; Any write makes the next byte of an address or count the low one.
DmaByteOrder = $0C

;; Bits 16 to 19 of channel 3's addresses.
DmaPage3 = $82

;; An AT's second DMA controller, that the first one is chained to: its <DmaMask>.
SecondDmaMask = $D4

;; Its <DmaMode>.
SecondDmaMode = $D6

;; For <DmaMode>: channel 3 writes a disk's bytes to memory.
DMA_DISK_READ = $47

;; For <DmaMode>: channel 3 reads memory for a disk.
DMA_DISK_WRITE = $4B

;; For <SecondDmaMode>: channel 4 passes the first controller on.
DMA_CASCADE = $C0

;; For <DmaMask>: channel 3 off.
CHANNEL_3_OFF = $07

;; The interrupt controller's commands.
InterruptControl = $20

;; A 1 for each interrupt that is held off.
InterruptMask = $21

;; For <InterruptControl>: the interrupt is dealt with, and the next may come.
END_OF_INTERRUPT = $20

; The interrupts' vectors, an offset and a segment each. They and the variables are in the segment 0.

;; Interrupt $0A, IRQ 2.
Irq2Vector = $0A*4

;; Interrupt $0D, IRQ 5.
Irq5Vector = $0D*4

;; Interrupt $13, the disks' services.
DiskVector = $13*4

;; Interrupt $19, which starts a disk's system.
BootVector = $19*4

;; Interrupt $40: the diskettes' services, which were interrupt $13 before.
DisketteVector = $40*4

;; Interrupt $41: the drives' parameters. A program or another ROM may put a table of its own here.
DriveTableVector = $41*4

;; Interrupt $46: an AT's second table.
SecondTableVector = $46*4

;; Interrupt $47: the first controller's services, when there is a second one.
FirstServicesVector = $47*4

; The variables.

;; The second controller's variables, as those from <FirstController> on.
SecondController = $0120

;; The command block that goes to the controller, and later the first of four bytes that say what went wrong. Here
;; the command.
Command = $0442

;; Of <Command>'s block: bit 5, the drive; bits 0 to 4, the head.
DriveAndHead = $0443

;; Of <Command>'s block: bits 0 to 4, the sector, from 0; bits 6 and 7, the cylinder's bits 8 and 9.
SectorNumber = $0444

;; Of <Command>'s block: the cylinder's low eight bits.
CylinderNumber = $0445

;; Of <Command>'s block: how many sectors, or for a format the interleave.
SectorCount = $0446

;; Of <Command>'s block: bits 0 to 2, the step rate.
StepRateNow = $0447

;; Counts 18.2 times a second since midnight.
Ticks = $046C

;; <WARM_START> here means that the machine starts without a test of the memory.
RestartFlag = $0472

;; The variables of the first controller: in bits 4 to 7 the number of its first drive, counted from 0, and in bits
;; 0 to 3 what its ports are from $0320 on.
FirstController = $0474

;; From a controller's variables on: how many hard disks there are, up to its last one. In the first controller's
;; variables, at $0475, it is also the BIOS's count of all of them.
DriveCount = $01

;; From a controller's variables on: a byte for the first drive, and the second one's in the next byte. Bits 0 and 1 are
;; bits 8 and 9 of the cylinder that the first drive is split at, 3 says that it isn't split, 4 to 6 are the step
;; rate, and 7 says that the parameters are those of the ROM's table. When it is split the next byte has the
;; cylinder's low bits.
DriveOptions = $02

;; In <RestartFlag>: no test of the memory.
WARM_START = $1234

;; In <DriveOptions>: the drive isn't split into two.
NOT_SPLIT = $08

;; In <DriveOptions>: the drive's first sector has no parameters.
FROM_TABLE = $80

;; Where a disk's first sector goes, and starts.
BootSector = $7C00

;; At the end of a sector that starts.
BOOT_MARK = $AA55

; What <DiskServices> puts on the stack, from BP on: the caller's registers.

CallerEs = 0
CallerDx = 10
CallerCx = 12
CallerBx = 14

; A drive's parameters as <PushParameters> gives them, in 12 bytes from BX on.

;; All cylinders of the drive, a word, or 0.
AllCylinders = 0

;; The longest error that is corrected, in bits.
ErrorLength = 2

;; The step rate, 0 to 7.
StepRate = 3

;; The first cylinder with precompensation, a word.
Precompensation = 4

;; The first cylinder that is written with less current, a word.
LowCurrent = 6

;; The heads.
Heads = 8

;; The cylinders, a word: when the drive is split, those of the first part.
Cylinders = 10

; The same as a kind of <WholeTrackDrives> has them, and as they are on a drive.

;; The cylinders, a word, at 0. Then the heads, a byte.
KindHeads = 2

;; The first cylinder that is written with less current, a word.
KindLowCurrent = 3

;; The first cylinder with precompensation, a word.
KindPrecompensation = 5

;; The longest error that is corrected, in bits, and in the next byte the step rate.
KindErrorLength = 7

;; All cylinders of the drive, a word.
KindAllCylinders = 9

;; On a drive: not 0 if it has parameters.
KindMark = 16

;; Where they are in a drive's first sector, before the table of its partitions.
SavedParameters = $01AD

;; The last word of a sector.
SectorMark = $01FE

;; In <SectorMark>: the formatting program has written this sector, with parameters.
SAVED_MARK = $AABB

;; Tracks of 17 sectors on a drive that has 27 on each: 1588 cylinders for 1000.
CYLINDERS_FOR_1000 = 1588

;; More cylinders than this don't fit into <DiskServices>' registers.
MOST_CYLINDERS = 1024
