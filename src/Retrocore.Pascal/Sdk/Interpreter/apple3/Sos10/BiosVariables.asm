; retrocore: style=strict
;; The BIOS's variables in the first interpreter, where it starts and restarts, and the names of the SOS devices it
;; looks for.

    .res 45

;; Where <Start> goes: finds the devices, sets the console up and starts the interpreter.
StartJump:
    jmp FindDevices

;; Starts the interpreter again, leaving SOS's prefix and the screen as they are: what <XIT at Pcodes::ExitSystem>
;; does.
.proc Restart
    jmp FindDevices::KeepPrefix
.endproc

;; `.CONSOLE`'s SOS device number, or 0 for none. So it is for each device below.
ConsoleDevice:
    .byte 0

;; `.PRINTER`'s device number.
PrinterDevice:
    .byte 0

;; `.GRFX`'s device number.
GraphicsDevice:
    .byte 0

;; The disk drives' numbers, `.D1` first: units 4, 5 and 9 to 12.
DiskDevices:
    .res MAX_DISKS

;; The device number for reading the remote line: `.RS232`'s.
RemoteInDevice:
    .byte 0

;; The device number for writing the remote line: `.RS232`'s too.
RemoteOutDevice:
    .byte 0

;; How many devices <FindDevices> found no unit for. It counts those that <AttachedDevices> has no room for too.
AttachedCount:
    .byte 0

;; The other devices' numbers: units 128 up.
AttachedDevices:
    .res MAX_ATTACHED

;; The address of <DeviceName>.
DeviceNameAddress:
    .word DeviceName

;; <NO_LIST>, for the calls that take a list and need none.
NoListAddress:
    .word NO_LIST

;; The BIOS's SOS parameter list. Its first byte is the number of parameters.
SosParameters:
    .byte 0

;; <SosParameters>' first parameter, and the bytes of those after it, which each call lays out its own way.
SosParameter:
    .res 9

;; The console's name.
ConsoleName:
    .byte .strlen(".CONSOLE"), ".CONSOLE"

;; The graphics screen's name. SOS's own driver is `.GRAFIX`, which this does not find.
GraphicsName:
    .byte .strlen(".GRFX"), ".GRFX"

;; The printer's name.
PrinterName:
    .byte .strlen(".PRINTER"), ".PRINTER"

;; The remote line's name.
RemoteName:
    .byte .strlen(".RS232"), ".RS232"
