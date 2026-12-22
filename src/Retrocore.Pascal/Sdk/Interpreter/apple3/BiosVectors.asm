; retrocore: style=strict
;; The start of the interpreter: the BIOS's vectors, a JMP to each of its routines, then its variables and the names of
;; the SOS devices it looks for.
;;
;; The BIOS is the part that turns the p-machine's units into SOS devices. 1.0's builds call it through these
;; vectors, and from 1.1 the calls go straight to its routines: see <Bios>.

;; Where SOS starts the interpreter, its first byte.
.proc Start
    jmp StartJump
.endproc

;; The BIOS's <ConsoleRead>.
BiosConsoleRead:
    jmp ConsoleRead

;; The BIOS's <ConsoleWrite>.
BiosConsoleWrite:
    jmp ConsoleWrite

;; The BIOS's <ConsoleInit>.
BiosConsoleInit:
    jmp ConsoleInit

;; The BIOS's <ConsoleStatus>.
BiosConsoleStatus:
    jmp ConsoleStatus

;; The BIOS's <GraphicsRead>.
BiosGraphicsRead:
    jmp GraphicsRead

;; The BIOS's <GraphicsWrite>.
BiosGraphicsWrite:
    jmp GraphicsWrite

;; The BIOS's <GraphicsInit>.
BiosGraphicsInit:
    jmp GraphicsInit

;; The BIOS's <GraphicsStatus>.
BiosGraphicsStatus:
    jmp GraphicsStatus

;; The BIOS's <PrinterRead>.
BiosPrinterRead:
    jmp PrinterRead

;; The BIOS's <PrinterWrite>.
BiosPrinterWrite:
    jmp PrinterWrite

;; The BIOS's <PrinterInit>.
BiosPrinterInit:
    jmp PrinterInit

;; The BIOS's <PrinterStatus>.
BiosPrinterStatus:
    jmp PrinterStatus

;; The BIOS's <DiskRead>.
BiosDiskRead:
    jmp DiskRead

;; The BIOS's <DiskWrite>.
BiosDiskWrite:
    jmp DiskWrite

;; The BIOS's <DiskInit>.
BiosDiskInit:
    jmp DiskInit

;; The BIOS's <DiskStatus>.
BiosDiskStatus:
    jmp DiskStatus

;; The BIOS's <RemoteRead>.
BiosRemoteRead:
    jmp RemoteRead

;; The BIOS's <RemoteWrite>.
BiosRemoteWrite:
    jmp RemoteWrite

;; The BIOS's <RemoteInit>.
BiosRemoteInit:
    jmp RemoteInit

;; The BIOS's <RemoteStatus>.
BiosRemoteStatus:
    jmp RemoteStatus

;; The BIOS's <AttachedRead>.
BiosAttachedRead:
    jmp AttachedRead

;; The BIOS's <AttachedWrite>.
BiosAttachedWrite:
    jmp AttachedWrite

;; The BIOS's <AttachedInit>.
BiosAttachedInit:
    jmp AttachedInit

;; The BIOS's <AttachedStatus>.
BiosAttachedStatus:
    jmp AttachedStatus

;; The BIOS's <DiskReadToBank>.
BiosDiskReadToBank:
    jmp DiskReadToBank

;; The BIOS's <DeviceTable>.
BiosDeviceTable:
    jmp DeviceTable

;; The BIOS's routines, as the unit calls, messages and segments call them: through the vectors in 1.0's builds, and
;; straight from 1.1.
.scope Bios
.if VERSION < 110
;; <ConsoleRead>.
ConsoleRead = BiosConsoleRead

;; <ConsoleWrite>.
ConsoleWrite = BiosConsoleWrite

;; <ConsoleInit>.
ConsoleInit = BiosConsoleInit

;; <ConsoleStatus>.
ConsoleStatus = BiosConsoleStatus

;; <GraphicsRead>.
GraphicsRead = BiosGraphicsRead

;; <GraphicsWrite>.
GraphicsWrite = BiosGraphicsWrite

;; <GraphicsInit>.
GraphicsInit = BiosGraphicsInit

;; <GraphicsStatus>.
GraphicsStatus = BiosGraphicsStatus

;; <PrinterRead>.
PrinterRead = BiosPrinterRead

;; <PrinterWrite>.
PrinterWrite = BiosPrinterWrite

;; <PrinterInit>.
PrinterInit = BiosPrinterInit

;; <PrinterStatus>.
PrinterStatus = BiosPrinterStatus

;; <DiskRead>.
DiskRead = BiosDiskRead

;; <DiskWrite>.
DiskWrite = BiosDiskWrite

;; <DiskInit>.
DiskInit = BiosDiskInit

;; <DiskStatus>.
DiskStatus = BiosDiskStatus

;; <RemoteRead>.
RemoteRead = BiosRemoteRead

;; <RemoteWrite>.
RemoteWrite = BiosRemoteWrite

;; <RemoteInit>.
RemoteInit = BiosRemoteInit

;; <RemoteStatus>.
RemoteStatus = BiosRemoteStatus

;; <AttachedRead>.
AttachedRead = BiosAttachedRead

;; <AttachedWrite>.
AttachedWrite = BiosAttachedWrite

;; <AttachedInit>.
AttachedInit = BiosAttachedInit

;; <AttachedStatus>.
AttachedStatus = BiosAttachedStatus

;; <DiskReadToBank>.
DiskReadToBank = BiosDiskReadToBank

;; <DeviceTable>.
DeviceTable = BiosDeviceTable
.else
;; <ConsoleRead>.
ConsoleRead = ::ConsoleRead

;; <ConsoleWrite>.
ConsoleWrite = ::ConsoleWrite

;; <ConsoleInit>.
ConsoleInit = ::ConsoleInit

;; <ConsoleStatus>.
ConsoleStatus = ::ConsoleStatus

;; <GraphicsRead>.
GraphicsRead = ::GraphicsRead

;; <GraphicsWrite>.
GraphicsWrite = ::GraphicsWrite

;; <GraphicsInit>.
GraphicsInit = ::GraphicsInit

;; <GraphicsStatus>.
GraphicsStatus = ::GraphicsStatus

;; <PrinterRead>.
PrinterRead = ::PrinterRead

;; <PrinterWrite>.
PrinterWrite = ::PrinterWrite

;; <PrinterInit>.
PrinterInit = ::PrinterInit

;; <PrinterStatus>.
PrinterStatus = ::PrinterStatus

;; <DiskRead>.
DiskRead = ::DiskRead

;; <DiskWrite>.
DiskWrite = ::DiskWrite

;; <DiskInit>.
DiskInit = ::DiskInit

;; <DiskStatus>.
DiskStatus = ::DiskStatus

;; <RemoteRead>.
RemoteRead = ::RemoteRead

;; <RemoteWrite>.
RemoteWrite = ::RemoteWrite

;; <RemoteInit>.
RemoteInit = ::RemoteInit

;; <RemoteStatus>.
RemoteStatus = ::RemoteStatus

;; <AttachedRead>.
AttachedRead = ::AttachedRead

;; <AttachedWrite>.
AttachedWrite = ::AttachedWrite

;; <AttachedInit>.
AttachedInit = ::AttachedInit

;; <AttachedStatus>.
AttachedStatus = ::AttachedStatus

;; <DiskReadToBank>.
DiskReadToBank = ::DiskReadToBank

;; <DeviceTable>.
DeviceTable = ::DeviceTable
.endif
.endscope

; The BIOS's variables.

.if VERSION >= 110
    ; Two addresses in the BIOS: the search for the disks from `.D1` on, and the page the file's header is in. Nothing
    ; reads them.
    .word FindDevices::Disks
    .word Start - FILE_HEADER_SIZE
.else
    .res 4
.endif
    .res 8

    ; The release: 1, then 1 and the number after Pascal's `1.`. Nothing reads them.
    .byte 1, 1, (VERSION - 100) / 10

;; A SOS device's name, its length first: where <OpenDevice> and <FindDevices> have SOS put one.
DeviceName:
    .res 16

;; The address of <DeviceName>.
DeviceNameAddress:
    .word DeviceName

.if VERSION >= 110

; SOS's prefix.

;; How many characters <Prefix> has room for.
PREFIX_SIZE = 80

;; The pathname <SetEmptyPrefix> gives SOS, its length first: always empty.
Prefix:
    .res 1 + PREFIX_SIZE

;; The address of <Prefix>.
PrefixAddress:
    .word Prefix
.endif

;; <NO_LIST>, for the calls that take a list and need none.
NoListAddress:
    .word NO_LIST

    .res 10

;; Where <Start> goes: finds the devices, empties SOS's prefix and starts the interpreter.
StartJump:
    jmp FindDevices

;; Starts the interpreter again, leaving SOS's prefix as it is: what <XIT at Pcodes::ExitSystem> does.
.proc Restart
    jmp FindDevices::KeepPrefix
.endproc

;; How many block devices <DiskDevices> has.
DiskCount:
    .byte 0

;; How many devices <AttachedDevices> has.
AttachedCount:
    .byte 0

;; `.CONSOLE`'s SOS device number, or 0 for none. So it is for each device below.
ConsoleDevice:
    .byte 0

;; `.PRINTER`'s device number, or that of the first other printer.
PrinterDevice:
    .byte 0

;; `.GRAFIX`'s device number.
GraphicsDevice:
    .byte 0

;; The block devices' numbers, `.D1` first: units 4, 5 and 9 to 12.
DiskDevices:
    .res MAX_DISKS

;; The device number for reading the remote line: `.RS232`'s.
RemoteInDevice:
    .byte 0

;; The device number for writing the remote line: `.RS232`'s too.
RemoteOutDevice:
    .byte 0

;; The other devices' numbers: units 128 up.
AttachedDevices:
    .res MAX_ATTACHED

;; The BIOS's SOS parameter list. Its first byte is the number of parameters.
SosParameters:
    .byte 0

;; <SosParameters>' first parameter, and the bytes of those after it, which each call lays out its own way.
SosParameter:
    .res 6

;; What SOS tells of a device: its slot, its unit, and its type.
DeviceInfoList:
    .res DeviceInformation::TYPE

;; The device's type, from <DEVICE_CONSOLE> or the constants beside it.
DeviceType:
    .res 3

;; The address of <DeviceInfoList>.
DeviceInfoListAddress:
    .word DeviceInfoList

;; The console's name.
ConsoleName:
    .byte .strlen(".CONSOLE"), ".CONSOLE"

;; The graphics screen's name.
GraphicsName:
    .byte .strlen(".GRAFIX"), ".GRAFIX"

;; The printer's name.
PrinterName:
    .byte .strlen(".PRINTER"), ".PRINTER"

;; The remote line's name.
RemoteName:
    .byte .strlen(".RS232"), ".RS232"

;; A disk drive's name. <FindDevices> puts the drive's digit at its end.
DiskName:
    .byte .strlen(".D?"), ".D"

;; <DiskName>'s last character.
DiskDigit:
    .byte "?"

;; The address of <ConsoleName>.
ConsoleNameAddress:
    .word ConsoleName

;; The address of <GraphicsName>.
GraphicsNameAddress:
    .word GraphicsName

;; The address of <PrinterName>.
PrinterNameAddress:
    .word PrinterName

;; The address of <RemoteName>.
RemoteNameAddress:
    .word RemoteName

;; The address of <DiskName>.
DiskNameAddress:
    .word DiskName
