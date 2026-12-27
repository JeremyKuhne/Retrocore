; retrocore: style=strict

;; The questions about disks, which ROM 0 asks for +3DOS.

;; Asks what to do about an error, for <SetMessage>.
;; In: HL = the text, DE = the keys
;; Out: A = the key
.proc AskAboutError
    XOR A                               ; zero = set: DE has the keys
    CallEditor EditorRom::DosMessageEntry
    RET
.endproc

;; Asks for a disk to be put in drive A for the other drive, for <MapDriveB>.
;; In: HL = the text, A = the drive's letter
.proc AskForDisk
    OR A                                ; zero = clear: any key will do
    CallEditor EditorRom::DosMessageEntry
    RET
.endproc
