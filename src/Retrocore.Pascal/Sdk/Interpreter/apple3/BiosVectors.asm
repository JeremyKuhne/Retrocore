; retrocore: style=strict
;; The start of the interpreter: the BIOS's vectors, a JMP to each of its routines.
;;
;; The BIOS is the part that turns the p-machine's units into SOS devices. Before 1.1 the interpreter calls it
;; through these vectors, and from 1.1 the calls go straight to its routines: see <Bios>.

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

;; The BIOS's routines, as the unit calls, messages and segments call them: through the vectors before 1.1, and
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
