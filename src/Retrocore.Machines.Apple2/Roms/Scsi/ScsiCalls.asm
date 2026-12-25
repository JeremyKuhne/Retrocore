; retrocore: style=strict
;; THE CALLS FROM ONE BANK OF THE SCSI CARD'S FIRMWARE TO ANOTHER
;;
;; Each value is what `CallBank` takes in A: the bank in the lower half, and in the upper half the place of the
;; routine in that bank's table. Each bank asserts that its table has the routine there.

; Bank 0: ScsiProDos.asm.

;; Takes the bus, selects the disk and sends the command in <CommandBlock>.
CALL_START_COMMAND = $00

;; Sends the command that is ready in <CommandBlock>, takes its data if it gives some, and ends the call.
CALL_RUN_READ = $10

;; Sends the command that is ready in <CommandBlock>, gives it a block of data, and ends the call.
CALL_RUN_WRITE = $20

;; `TakeStatus`, with the timer already running.
CALL_WAIT_FOR_STATUS = $30

;; Waits for the disk's data, takes it, and ends the call.
CALL_TAKE_DATA_AND_STATUS = $40

;; Gives the disk a block of data, and ends the call.
CALL_GIVE_DATA_AND_STATUS = $50

;; Ends the call with the error in <ErrorCode>, from however deep: every bank's `Fail` comes here.
CALL_ABORT = $60

;; Starts BASIC, after a startup that failed.
CALL_GO_TO_BASIC = $70

;; Goes on with the startup scan at the next lower slot.
CALL_GO_ON_WITH_SCAN = $80

;; Reads a block for ProDOS, or for the startup.
CALL_READ_BLOCK = $90

;; Takes the status and the message that end a command.
CALL_TAKE_STATUS = $A0

;; `StartCommand`, where the bus is known to be clear.
CALL_START_COMMAND_NOW = $B0

; Bank 1: ScsiTransfer.asm.

;; Takes a command's data, as <TransferMode> says: a block by DMA requests, or as many bytes as come by hand.
CALL_RECEIVE_DATA = $01

;; Gives a command its data, as <TransferMode> says.
CALL_SEND_DATA = $11

;; Has the disk put another block in the place of the one in the last command.
CALL_REPLACE_BAD_BLOCK = $21

;; Takes the status and the message bytes that end a command, and resets the chip.
CALL_FINISH_BUS = $31

;; Makes a READ of the block in <DiskBlock>.
CALL_MAKE_DISK_READ = $41

;; Makes a WRITE of the block in <DiskBlock>.
CALL_MAKE_DISK_WRITE = $51

;; Has the chip take a block with DMA requests.
CALL_START_DMA_IN = $61

;; Has the chip give a block with DMA requests, and waits for the disk to be in its data phase.
CALL_START_DMA_OUT = $71

;; Takes a block, with the chip already set for it.
CALL_TAKE_BLOCK = $81

; Bank 2: ScsiSmartPort.asm.

;; Serves a SmartPort call: reads the command and the parameters' address behind the caller's JSR, moves the return
;; address past them, and runs the command.
CALL_RUN_SMART_PORT = $02

;; Puts back the bytes the firmware used.
CALL_END_CALL = $12

;; Goes on to `ShowBootError`, for bank 5.
CALL_RELAY_BOOT_ERROR = $22

;; Counts the timer down.
CALL_COUNT_DOWN = $42

;; Reads a block call's buffer and block number, and fills in the command after its first byte: one block, at its
;; number on the disk.
CALL_READ_BLOCK_PARAMETERS = $62

; Bank 3: ScsiCommands.asm.

;; Has the disk put other blocks in the place of those in the call's list.
CALL_REASSIGN_BLOCKS = $03

;; An entry that nothing calls.
CALL_DO_NOTHING = $13

;; Reads the device's settings.
CALL_MODE_SENSE = $23

;; Keeps the device for this computer.
CALL_RESERVE = $33

;; Gives a kept device up.
CALL_RELEASE = $43

;; Reads the list of bad blocks.
CALL_READ_DEFECTS = $53

;; Has the device test itself.
CALL_SEND_DIAGNOSTIC = $63

;; Keeps the volumes' timeouts in <WorkList>, and empties <VolumeTable>, before the disks are found again.
CALL_KEEP_TIMEOUTS = $73

;; Puts back the volumes' timeouts, in the order they had.
CALL_RESTORE_TIMEOUTS = $83

;; Asks the device what it is.
CALL_INQUIRE = $93

;; Asks the disk whether it is ready.
CALL_TEST_READY = $A3

;; Asks the disk what went wrong with the last command.
CALL_REQUEST_SENSE = $B3

;; Asks the disk how many blocks it has, and their size.
CALL_READ_CAPACITY = $C3

;; Formats the disk, however long it takes.
CALL_FORMAT_DEVICE = $D3

;; Resets everything on the bus, and looks whether the disk is ready again.
CALL_RESET_BUS = $E3

;; REQUEST SENSE, as `RequestSense`, but to the address that <BufferPointer> has.
CALL_READ_SENSE = $F3

; Bank 4: ScsiStatus.asm.

;; Takes a byte with REQ and ACK, in the phase that <TargetCommand> has.
CALL_RECEIVE_BYTE = $04

;; Gives the disk the command in <CommandBlock>.
CALL_SEND_COMMAND = $14

;; A SmartPort status call: runs the status code's routine.
CALL_STATUS = $24

;; Asks the disk whether it is ready, and takes any answer.
CALL_POLL_DISK = $44

;; Has the chip expect a block with DMA requests, but doesn't start it.
CALL_PREPARE_DMA_IN = $54

;; Has the chip expect to give a block with DMA requests, but doesn't start it.
CALL_PREPARE_DMA_OUT = $64

;; Reads a control call's byte count and block number.
CALL_READ_CONTROL_BLOCK = $74

;; Points <BufferPointer> to ProDOS's buffer.
CALL_USE_PRO_DOS_BUFFER = $84

;; Puts back the caller's page zero bytes and the IIgs's speed.
CALL_RESTORE_CALLER = $94

;; Points <EntryPointer> to the volume's entry in <VolumeTable>.
CALL_FIND_ENTRY = $A4

;; Takes whole pages to a four-byte pointer.
CALL_RECEIVE_LONG_PAGES = $B4

; Bank 5: ScsiVolumes.asm.

;; Finds the disks on the bus, from ID 6 down, and their volumes.
CALL_FIND_DISKS = $05

;; Loads the volume and the block's number on its disk, and reads the device's kind.
CALL_PREPARE_UNIT = $15

;; Finds the volume of ProDOS's unit, and loads its size.
CALL_SELECT_PRO_DOS_UNIT = $25

;; Loads what the volume's entry says: its block size, its first block, its disk and its timeout.
CALL_LOAD_VOLUME = $35

;; Ends a startup that found nothing to start: goes on with the scan if this is one, or says so.
CALL_BOOT_FAILED = $45

;; Takes as many bytes as a device that has no blocks gives.
CALL_RECEIVE_DEVICE_PAGES = $55

;; Gives a device that has no blocks as many bytes as it takes.
CALL_SEND_DEVICE_PAGES = $65

;; Finds the volume of <UnitNumber>, and loads its size.
CALL_SELECT_UNIT = $75

;; Loads the size of the volume that <EntryPointer> points to, and keeps a IIgs's speed.
CALL_LOAD_UNIT = $85

;; Adds the volumes of a disk that answered: the ProDOS partitions of its map, or the whole disk if it has none.
CALL_ADD_DISK = $95

;; Finds the disks, even if it has been done.
CALL_FIND_DISKS_AGAIN = $A5

;; Takes a block, with the kind of pointer the call has.
CALL_RECEIVE_BLOCK_FOR_CALL = $B5

; Bank 6: ScsiFormat.asm.

;; Formats the volume.
CALL_FORMAT_DISK = $06

;; Finds out what a disk's CHECK CONDITION on a read means, and mends it if it can.
CALL_HANDLE_CHECK = $16

;; Looks whether the disk has a partition map.
CALL_LOOK_FOR_MAP = $26

;; Takes the bus, selects the disk and asks it whether it is ready.
CALL_TRY_DISK = $36

;; Looks whether there is a disk with the ID in <TargetId>, in two tries.
CALL_REACH_DISK = $46

;; Waits for the disk to be ready, up to 255 tries.
CALL_WAIT_UNTIL_READY = $56

;; Ends the call with what the disk's sense code says: that the disk was changed, or that it isn't there.
CALL_CHECK_DISK = $66

; Bank 7: ScsiPartitions.asm.

;; READ and WRITE for a device without blocks, such as a tape drive or a scanner: moves the bytes that the device
;; gives or takes.
CALL_TRANSFER_BYTES = $07

;; Looks for the disk's ProDOS partitions, and adds each to <VolumeTable>.
CALL_FIND_VOLUMES = $37

;; Looks for a partition map: `ER` in block 0 and `PM` in block 1.
CALL_CHECK_FOR_MAP = $47

;; Points <EntryPointer> to the first free entry of <VolumeTable>.
CALL_FIND_FREE_ENTRY = $57

;; Keeps <ParameterPointer>'s address.
CALL_KEEP_PARAMETER_POINTER = $67

;; Puts back what `KeepParameterPointer` kept.
CALL_RESTORE_PARAMETER_POINTER = $77

; Bank 9: ScsiReadWrite.asm.

;; READ: as many bytes as the call asks for, from the block it gives.
CALL_READ_BYTES = $09

;; WRITE: as many bytes as the call gives, from the block it gives, in whole blocks.
CALL_WRITE_BYTES = $19

;; Moves a transfer's bytes, and resets the chip.
CALL_MOVE_ALL = $29

;; Asks what went wrong.
CALL_CHECK_SENSE = $39

;; Asks the disk what went wrong with the last command.
CALL_ASK_SENSE = $49

;; Sets the disk to blocks of 512 bytes.
CALL_USE_SMALL_BLOCKS = $59

;; Sets the disk to blocks of 2,048 bytes.
CALL_USE_LARGE_BLOCKS = $69

; Bank 10: ScsiDeviceStatus.asm.

;; Gives a call the volume's device information block, with its status as it is now.
CALL_GIVE_INFORMATION_BLOCK = $0A

;; Gives a call the volume's status byte, as it is now, and its size.
CALL_GIVE_VOLUME_STATUS = $1A

;; Goes on to `ClearBus`, for the banks 0 and 6.
CALL_RELAY_CLEAR_BUS = $3A

;; Control code $13: changes the disk's block size, and finds the disks again.
CALL_SET_BLOCK_SIZE = $4A

;; Control code $08: changes the device's settings.
CALL_MODE_SELECT = $5A

;; Puts the volume's status byte and size at <BufferPointer>, as the entry has them.
CALL_READ_DEVICE_STATUS = $6A

;; Copies the volume's device information block to the call's buffer: 25 bytes, or 26 in an extended call, whose size
;; has four bytes.
CALL_COPY_INFORMATION_BLOCK = $7A

;; Copies the status byte and the size from the entry to the buffer.
CALL_COPY_STATUS = $8A

;; Works the volume's status byte out anew, from what the disk answers now: whether it is there, was changed or is
;; write-protected.
CALL_UPDATE_STATUS = $9A

;; Has the disk use blocks of <NewBlockSize> bytes: reads its settings with MODE SENSE, and gives them back with MODE
;; SELECT and the new size.
CALL_CHANGE_BLOCK_SIZE = $AA

; Bank 11: ScsiDeviceControl.asm.

;; Reads the parameters of a READ or a WRITE: the buffer, how many bytes, and the first block, which it makes the
;; disk's own.
CALL_READ_TRANSFER_PARAMETERS = $0B

;; Control code $14: sets how long the volume's commands may take.
CALL_SET_TIMEOUT = $1B

;; Divides the bytes of a transfer by the block size.
CALL_DIVIDE_BY_BLOCK_SIZE = $3B

;; Waits for BSY, which tells that the selected disk is there.
CALL_WAIT_FOR_BUSY = $4B

;; Control codes $16 to $1E: a SCSI command each, but for $1E, which calls `ControlHook`.
CALL_DEVICE_CONTROL = $5B

;; Calls the third of the three hooks in the card's RAM, for OPEN and CLOSE.
CALL_CALL_OPEN_HOOK = $6B

;; Reads the address of the control list from the call's parameter list.
CALL_LOAD_LIST_POINTER = $8B

; Bank 12: ScsiBlocks.asm.

;; Finds the disks again, and puts back the volumes' timeouts.
CALL_RESCAN = $0C

;; Makes the call's block number the disk's own: adds the volume's first block.
CALL_FIND_DISK_BLOCK = $1C

;; Gives the disk bytes for a command that was left waiting for data, until it goes: a 0, and then $40 each time.
CALL_FEED_ZEROS = $2C

;; Takes 512 bytes to a four-byte pointer, at the IIgs's fast speed.
CALL_RECEIVE_LONG_BLOCK = $3C

;; Gives the disk a block from a four-byte pointer, at the IIgs's fast speed.
CALL_SEND_LONG_BLOCK = $4C

;; Gives a WRITE its bytes from a four-byte pointer, at the IIgs's fast speed.
CALL_SEND_LONG_PAGES = $5C

;; Gives a WRITE its bytes from a two-byte pointer, as long as the disk takes them.
CALL_SEND_PAGES = $6C

;; Ends the call with an error if a read or a write is of a block that `CheckRange` refuses.
CALL_CHECK_BLOCK = $7C

;; Finds out whether the computer is a IIgs: its slot register keeps what is written to it.
CALL_DETECT_GS = $8C

;; Points <EntryPointer> to the volume's entry in <VolumeTable>, and loads its size.
CALL_RELOAD_UNIT = $9C

; Bank 13: ScsiDeviceEntry.asm.

;; Fills the volume's entry in <DeviceTable>: its size, and from INQUIRY's answer its name, type and status.
CALL_MAKE_ENTRY = $0D

;; Loads the volume for a ProDOS status call, looks whether its disk is there, and gives 65,535 blocks for a larger
;; volume.
CALL_CHECK_FOR_PRO_DOS = $1D

;; Takes a block as fast as the IIgs goes.
CALL_FAST_TRANSFER_BLOCK = $2D

;; Sets <TransferMode> for blocks, after a transfer by hand.
CALL_RESTORE_TRANSFER_MODE = $3D

;; Asks the device what it is.
CALL_INQUIRE_FOR_ENTRY = $4D

;; Keeps <TransferMode>, has the data move by hand, and points to bank 0 for <BlockBuffer>.
CALL_SET_BY_HAND = $5D

; Bank 14: ScsiCdControl.asm.

;; Gets whether a map entry's type is ProDOS's, in capitals or small letters.
CALL_CHECK_PARTITION_TYPE = $0E

;; Control codes $20 to $2A: AppleCD's own commands, and a format.
CALL_CD_CONTROL = $1E

;; Control codes $04 and $26: ejects the disc.
CALL_EJECT_DISC = $2E

;; Takes the status, and as long as it says that the disk is busy, asks again.
CALL_WAIT_WHILE_BUSY = $3E

; Bank 15: ScsiBus.asm.

;; Makes the partition map's entry for the ProDOS partition in the block buffer.
CALL_MAKE_PRO_DOS_ENTRY = $0F

;; Clears the disk's identification in block 0, and gives it a device type and ID of 1.
CALL_FINISH_DRIVER_MAP = $1F

;; Makes the partition map's entry for the map itself in the block buffer.
CALL_MAKE_MAP_ENTRY = $2F

;; Takes whole pages as fast as the IIgs goes, by a loop on the stack like `FastTransferBlock`'s.
CALL_FAST_RECEIVE_PAGES = $3F

;; Clears the screen, writes that the startup failed, and goes to BASIC, whose first new line scrolls the text off the
;; top.
CALL_SHOW_BOOT_ERROR = $4F

;; Takes and throws away the data of a command that was left waiting, until the disk leaves the bus.
CALL_THROW_DATA_AWAY = $5F

;; Makes the volume's entry in <DeviceTable> again if its disk was changed, and gives the call its status.
CALL_GIVE_NEW_STATUS = $6F

;; Makes the volume's entry in <DeviceTable> again if its disk was changed, and gives the call its device information
;; block.
CALL_GIVE_NEW_INFORMATION = $7F

;; Takes the status and the message of a command that was left on the bus.
CALL_END_LEFT_COMMAND = $8F

;; Takes the message of a command that was left on the bus.
CALL_END_LEFT_MESSAGE = $9F

;; Ends whatever command was left on the bus, in the phase it is in, so that a new one can start.
CALL_CLEAR_BUS = $AF

;; Ends the call with <ERROR_OFFLINE> unless the disk is there.
CALL_CHECK_ONLINE = $BF
