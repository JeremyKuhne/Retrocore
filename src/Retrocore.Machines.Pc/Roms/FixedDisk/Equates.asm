; retrocore: style=strict

;; The ports, the memory and the parameters that the fixed disk adapter's ROM uses.

;; The address of the ROM. A label less this is its offset in the ROM.
ROM_BASE = $C8000

; The controller's ports. Those of a second, third and fourth controller are 4, 8 and 12 more, which <PortOffset> has.

;; The controller's data: a command's bytes, and what it answers.
;; Also: HF_PORT (XTTR83)
DiskData = $0320

;; Read: bit 0, the controller wants or gives a byte; 1, it gives one; 2, the byte is part of a command or ends one, and
;; isn't data; 3, busy; 4, it asks for DMA; 5, it interrupts. Any write resets it.
DiskStatus = $0321

;; Read: the switches, which <FindParameters> has the meaning of. Any write selects the controller.
DiskSwitches = $0322

;; Bit 0 lets the controller's DMA through, and bit 1 its interrupt.
DiskEnable = $0323

;; In <DiskStatus>: the controller wants a byte or gives one.
;; Also: R1_REQ (XTTR83)
STATUS_REQUEST = %00000001

;; In <DiskStatus>: it gives one. In the byte that ends a command: there was an error.
;; Also: R1_IOMODE (XTTR83)
STATUS_GIVES = %00000010

;; In <DiskStatus>: it interrupts.
STATUS_INTERRUPT = %00100000

;; In <DiskStatus>, of bits 0 to 3: busy, and wants the first byte of a command.
WANTS_COMMAND = %00001101

;; For <DiskEnable>: DMA and the interrupt.
ENABLE_BOTH = %00000011

;; For <DiskEnable>: the interrupt alone.
ENABLE_INTERRUPT = %00000010

; The controller's commands, the first byte of <Command>.

;; See whether the drive is ready.
;; Also: TST_RDY_CMD (XTTR83)
COMMAND_TEST_READY = $00

;; Go to cylinder 0.
;; Also: RECAL_CMD (XTTR83)
COMMAND_RECALIBRATE = $01

;; Give four bytes about the last error.
;; Also: SENSE_CMD (XTTR83)
COMMAND_SENSE = $03

;; Format the drive from a track on.
;; Also: FMTDRV_CMD (XTTR83)
COMMAND_FORMAT_DRIVE = $04

;; Read sectors and only check them.
;; Also: CHK_TRK_CMD (XTTR83)
COMMAND_VERIFY = $05

;; Format a track.
;; Also: FMTTRK_CMD (XTTR83)
COMMAND_FORMAT_TRACK = $06

;; Format a track and mark it as bad.
;; Also: FMTBAD_CMD (XTTR83)
COMMAND_FORMAT_BAD_TRACK = $07

;; Read sectors.
;; Also: READ_CMD (XTTR83)
COMMAND_READ = $08

;; Write sectors.
;; Also: WRITE_CMD (XTTR83)
COMMAND_WRITE = $0A

;; Go to a cylinder.
;; Also: SEEK_CMD (XTTR83)
COMMAND_SEEK = $0B

;; Take a drive's parameters.
;; Also: INIT_DRV_CMD (XTTR83)
COMMAND_SET_PARAMETERS = $0C

;; Give the length of an error that was corrected, in bits.
;; Also: RD_ECC_CMD (XTTR83)
COMMAND_READ_ERROR_LENGTH = $0D

;; Read the controller's sector buffer.
;; Also: RD_BUFF_CMD (XTTR83)
COMMAND_READ_BUFFER = $0E

;; Write the controller's sector buffer.
;; Also: WR_BUFF_CMD (XTTR83)
COMMAND_WRITE_BUFFER = $0F

;; Test the controller's memory.
;; Also: RAM_DIAG_CMD (XTTR83)
COMMAND_TEST_MEMORY = $E0

;; Test the drive.
;; Also: CHK_DRV_CMD (XTTR83)
COMMAND_TEST_DRIVE = $E3

;; Test the controller.
;; Also: CNTLR_DIAG_CMD (XTTR83)
COMMAND_TEST_CONTROLLER = $E4

;; Read sectors with their four bytes of check.
;; Also: RD_LONG_CMD (XTTR83)
COMMAND_READ_LONG = $E5

;; Write sectors with their four bytes of check.
;; Also: WR_LONG_CMD (XTTR83)
COMMAND_WRITE_LONG = $E6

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
;; Also: DMA_HIGH (XTTR83)
DmaPage3 = $82

;; For <DmaMode>: channel 3 writes a disk's bytes to memory.
;; Also: DMA_READ (XTTR83)
DMA_DISK_READ = $47

;; For <DmaMode>: channel 3 reads memory for a disk.
;; Also: DMA_WRITE (XTTR83)
DMA_DISK_WRITE = $4B

;; For <DmaMask>: channel 3 on.
CHANNEL_3_ON = $03

;; For <DmaMask>: channel 3 off.
CHANNEL_3_OFF = $07

;; The interrupt controller's commands.
;; Also: INT_CTL_PORT (XTTR83)
InterruptControl = $20

;; A 1 for each interrupt that is held off: bit 0, the timer; 5, the fixed disk.
InterruptMask = $21

;; For <InterruptControl>: the interrupt is dealt with, and the next may come.
;; Also: EOI (XTTR83)
END_OF_INTERRUPT = $20

;; In <InterruptMask>: the fixed disk.
MASK_DISK = %00100000

;; Bit 0 turns the expansion unit on.
ExpansionEnable = $0213

; The interrupts' vectors in segment 0, an offset and a segment each.

;; Interrupt $0D, IRQ 5.
;; Also: HDISK_INT (XTTR83)
Irq5Vector = $0D*4

;; Interrupt $13, the disks' services.
;; Also: ORG_VECTOR (XTTR83)
DiskVector = $13*4

;; Interrupt $19, which starts the system.
;; Also: BOOT_VEC (XTTR83)
BootVector = $19*4

;; Interrupt $1E, the diskette drives' table.
;; Also: DISKETTE_PARM (XTTR83)
DisketteTableVector = $1E*4

;; Interrupt $40: the diskettes' services, which were interrupt $13 before.
;; Also: DISK_VECTOR (XTTR83)
DisketteVector = $40*4

;; Interrupt $41: the drives' parameters, which a program may put a table of its own in the place of.
;; Also: HF_TBL_VEC (XTTR83)
DriveTableVector = $41*4

;; Where a disk's first sector goes, and starts.
;; Also: BOOT_LOCN (XTTR83)
BootSector = $7C00

;; The last word of a sector.
SECTOR_MARK = $01FE

;; In <SECTOR_MARK>, and at the start of an adapter's ROM.
BOOT_MARK = $AA55

; The BIOS's variables, as offsets in their segment.

;; The segment of the BIOS's variables.
;; Also: DATA (XTTR83)
BIOS_DATA = $0040

;; The six bytes of a command for the controller, and later the first of the four bytes that say what went wrong. It is
;; where the diskettes' services have the diskette controller's status. Here the command.
;; Also: CMD_BLOCK (XTTR83), HD_ERROR (XTTR83)
Command = $0042

;; Of <Command>'s block: bit 5, the drive; bits 0 to 4, the head.
DriveAndHead = $0043

;; Of <Command>'s block: bits 0 to 5, the sector, from 0; bits 6 and 7, the cylinder's bits 8 and 9.
SectorNumber = $0044

;; Of <Command>'s block: the cylinder's low eight bits.
CylinderNumber = $0045

;; Of <Command>'s block: how many sectors, or for a format the interleave.
SectorCount = $0046

;; Of <Command>'s block: the drive's <DriveControl>.
ControlNow = $0047

;; The low word of the timer's ticks, of which there are 18.2 a second.
;; Also: TIMER_LOW (XTTR83)
Ticks = $006C

;; <WARM_START> here means that the machine starts without a test of the memory.
;; Also: RESET_FLAG (XTTR83)
RestartFlag = $0072

;; How the last operation ended: 0, or one of the codes from <ERROR_COMMAND> on.
;; Also: DISK_STATUS (XTTR83)
DiskResult = $0074

;; How many fixed disks there are.
;; Also: HF_NUM (XTTR83)
DriveCount = $0075

;; The <DriveControl> of the drive that got its parameters last.
;; Also: CONTROL_BYTE (XTTR83)
DriveControlNow = $0076

;; What the controller's ports are from <DiskData> on: 0, 4, 8 or 12.
;; Also: PORT_OFF (XTTR83)
PortOffset = $0077

;; In <RestartFlag>: no test of the memory.
WARM_START = $1234

; What ended an operation, in <DiskResult>.

;; There is no such function.
;; Also: BAD_CMD (XTTR83)
ERROR_COMMAND = $01

;; There is no address mark.
;; Also: BAD_ADDR_MARK (XTTR83)
ERROR_NO_MARK = $02

;; The sector isn't on the track.
;; Also: RECORD_NOT_FND (XTTR83)
ERROR_NO_SECTOR = $04

;; The controller didn't reset.
;; Also: BAD_RESET (XTTR83)
ERROR_RESET = $05

;; The controller didn't take the parameters, or there is no such drive.
;; Also: INIT_FAIL (XTTR83)
ERROR_PARAMETERS = $07

;; The data would cross a boundary of 64K, which the DMA controller can't, or are too many sectors.
;; Also: DMA_BOUNDARY (XTTR83)
ERROR_64K = $09

;; The track is marked as bad.
;; Also: BAD_TRACK (XTTR83)
ERROR_BAD_TRACK = $0B

;; The data doesn't match its check.
;; Also: BAD_ECC (XTTR83)
ERROR_DATA = $10

;; The data didn't match its check, and the controller put it right.
;; Also: DATA_CORRECTED (XTTR83)
ERROR_CORRECTED = $11

;; The controller failed.
;; Also: BAD_CNTLR (XTTR83)
ERROR_CONTROLLER = $20

;; The heads didn't get to their cylinder.
;; Also: BAD_SEEK (XTTR83)
ERROR_SEEK = $40

;; The controller or the drive didn't answer.
;; Also: TIME_OUT (XTTR83)
ERROR_TIME_OUT = $80

;; An error that has no code here.
;; Also: UNDEF_ERR (XTTR83)
ERROR_UNKNOWN = $BB

;; The controller didn't tell of its error.
;; Also: SENSE_FAIL (XTTR83)
ERROR_SENSE = $FF

; A drive's parameters in <DriveTable>, 16 bytes of which the last four are 0.

;; The cylinders, a word.
Cylinders = 0

;; The heads.
Heads = 2

;; The first cylinder that is written with less current, a word.
LowCurrent = 3

;; The first cylinder with precompensation, a word.
Precompensation = 5

;; The longest error that is corrected, in bits.
ErrorLength = 7

;; Bits 0 to 2, the step rate; bit 6, no second try after an error in the data; bit 7, no tries again.
DriveControl = 8

;; How long an operation may take, in rounds of 65,536 looks at <DiskStatus>.
TimeLimit = 9

;; How long the format of a drive may take.
FormatTimeLimit = 10

;; How long the test of a drive may take.
TestTimeLimit = 11

;; The sectors on a track.
SECTORS = 17
