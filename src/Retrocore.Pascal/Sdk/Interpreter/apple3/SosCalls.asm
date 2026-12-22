; retrocore: style=strict
;; SOS: the calls the interpreter makes, the errors it looks for, and SOS's device types and console requests. The SOS
;; Reference Manual and Apple's Standard Device Drivers Manual describe them.

; Calls. SOS's own name for each is in its summary.

;; `REQUEST_SEG`: takes a memory segment at an address.
SOS_REQUEST_SEGMENT = $40

;; `FIND_SEG`: finds free memory for a segment, and takes it.
SOS_FIND_SEGMENT = $41

;; `RELEASE_SEG`: gives a segment back, or all of them.
SOS_RELEASE_SEGMENT = $45

;; `D_READ`: reads from a device.
SOS_DEVICE_READ = $80

;; `D_WRITE`: writes to a device.
SOS_DEVICE_WRITE = $81

;; `D_STATUS`: asks a device's driver for its status.
SOS_DEVICE_STATUS = $82

;; `D_CONTROL`: gives a device's driver a control request.
SOS_DEVICE_CONTROL = $83

;; `GET_DEV_NUM`: finds a device by its name.
SOS_GET_DEVICE_NUMBER = $84

;; `D_INFO`: tells a device's name and type.
SOS_DEVICE_INFORMATION = $85

;; `SET_PREFIX`: sets the prefix for names without a volume.
SOS_SET_PREFIX = $C6

;; `GET_PREFIX`: gives the prefix.
SOS_GET_PREFIX = $C7

;; `OPEN`: opens a file.
SOS_OPEN = $C8

;; Where the calls that take a list and need none say it is: SOS wants an address in the interpreter's memory, and a
;; length of 0 has it read nothing there.
NO_LIST = $5000

;; The longest pathname SOS takes, in characters.
MAX_PATHNAME = 80

;; `READ`: reads from an open file.
SOS_READ = $CA

;; `CLOSE`: closes a file, or every one.
SOS_CLOSE = $CC

;; `SET_MARK`: moves to a place in a file.
SOS_SET_MARK = $CE

;; `SET_LEVEL`: sets the level that files opened from then on have.
SOS_SET_LEVEL = $D2

; Errors.

;; SOS's `BADSCNUM`: no such call.
SOS_ERROR_BAD_CALL = $01

;; SOS's `BADCZPAGE`: the caller's zero page is not the interpreter's.
SOS_ERROR_BAD_ZERO_PAGE = $02

;; SOS's `BADXBYTE`: a pointer's X-byte is wrong.
SOS_ERROR_BAD_X_BYTE = $03

;; SOS's `BADSCPCNT`: a wrong number of parameters.
SOS_ERROR_BAD_PARAMETER_COUNT = $04

;; SOS's `BADSCBNDS`: a pointer out of bounds.
SOS_ERROR_BAD_ADDRESS = $05

;; SOS's `DNFERR`: no device of that name.
SOS_ERROR_NO_DEVICE = $10

;; SOS's `BADDNUM`: no device of that number.
SOS_ERROR_BAD_DEVICE_NUMBER = $11

;; SOS's `BADCTL`: a control or status code the driver does not take.
SOS_ERROR_BAD_CONTROL_CODE = $21

;; SOS's `NOTOPEN`: a character device that is not open.
SOS_ERROR_NOT_OPEN = $23

;; SOS's `BADOP`: a request the device cannot do.
SOS_ERROR_BAD_OPERATION = $26

;; SOS's `IOERROR`: the device failed.
SOS_ERROR_IO = $27

;; SOS's `NODRIVE`: the drive is not connected.
SOS_ERROR_NO_DRIVE = $28

;; SOS's `NOWRITE`: the disk is write-protected.
SOS_ERROR_WRITE_PROTECTED = $2B

;; SOS's `DISKSW`: the disk has been changed.
SOS_ERROR_DISK_SWITCHED = $2E

;; SOS's `BADPATH`: a pathname that is not one.
SOS_ERROR_BAD_PATH = $40

;; SOS's `VNFERR`: no such volume.
SOS_ERROR_VOLUME_NOT_FOUND = $45

;; SOS's `FNFERR`: no such file.
SOS_ERROR_FILE_NOT_FOUND = $46

;; SOS's `DUPERR`: a file of that name is there already.
SOS_ERROR_DUPLICATE_FILE = $47

;; SOS's `OVRERR`: the volume is full.
SOS_ERROR_DISK_FULL = $48

;; SOS's `NOTBLKDEV`: a character device where a block device is needed.
SOS_ERROR_NOT_BLOCK_DEVICE = $58

; Devices.

;; What <SOS_DEVICE_INFORMATION> tells of a device, as far as the interpreter asks.
.struct DeviceInformation
    SLOT .byte                      ;; The device's slot, 0 for none.
    UNIT .byte                      ;; Its number among the driver's devices.
    TYPE .byte                      ;; Its type, with bit 7 set for a block device.
.endstruct

;; The type of a printer.
DEVICE_PRINTER = $41

;; The type of a console.
DEVICE_CONSOLE = $61

;; The type of a graphics screen.
DEVICE_GRAPHICS = $62

;; The control code that resets any device.
CONTROL_RESET = 0

;; `.CONSOLE`'s control code for whether reads end at a character, and which.
CONSOLE_CONTROL_NEW_LINE = 2

;; `.CONSOLE`'s control code for its keyboard mode: a byte for each key, or two.
CONSOLE_CONTROL_KEYBOARD_MODE = 3

;; `.CONSOLE`'s control code that drops the keys typed ahead.
CONSOLE_CONTROL_FLUSH_KEYS = 5

;; `.CONSOLE`'s control code that has a key send an event.
CONSOLE_CONTROL_ATTENTION = 6

;; `.CONSOLE`'s control code for reads that do not wait for keys.
CONSOLE_CONTROL_NO_WAIT = 10

;; `.CONSOLE`'s control code for echoing what is read.
CONSOLE_CONTROL_ECHO = 11

;; `.CONSOLE`'s control code for the key that copies a character from the screen.
CONSOLE_CONTROL_CHARACTER_COPY = 12

;; `.CONSOLE`'s control code for the key that deletes a character.
CONSOLE_CONTROL_CHARACTER_DELETE = 13

;; `.CONSOLE`'s control code for the key that deletes the line.
CONSOLE_CONTROL_LINE_DELETE = 14

;; `.CONSOLE`'s control code for the keys after Escape that move the cursor.
CONSOLE_CONTROL_ESCAPE = 15

; What characters written to `.CONSOLE` do.

;; Saves the screen's state, and makes the viewport the whole screen.
SCREEN_WHOLE_VIEWPORT = $01

;; Shows the cursor.
SCREEN_SHOW_CURSOR = $05

;; Hides the cursor.
SCREEN_HIDE_CURSOR = $06

;; Sets how the cursor moves, from the byte after it.
SCREEN_SET_MOTION = $15

;; Moves the cursor to the column and row in the two bytes after it.
SCREEN_MOVE_CURSOR = $1A

;; Clears the viewport.
SCREEN_CLEAR = $1C

;; Clears from the cursor to the end of the line.
SCREEN_CLEAR_LINE_END = $1F

;; What the interpreter gives <SCREEN_SET_MOTION>: the screen scrolls, a full line goes on to the next, and each
;; character moves the cursor, but Return does not move it down.
SCREEN_MOTION = $0D

;; The break key's event priority, the highest.
BREAK_PRIORITY = $FF
