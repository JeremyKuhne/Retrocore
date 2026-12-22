;; SOS .CONSOLE DRIVER 1.00
;;
;; The first release of the Apple III's console driver for SOS, of 1980, from the disks of SOS 1.0's time: its System
;; Utilities and Business BASIC 1.0. The keyboard and the text screen are one character device, .CONSOLE.
;;
;; Later releases, whose source is ../Console/Console.asm, put the same routines in another order, and wrote about a
;; third of the code again. ConsEqu.asm has what the two sources share. The names are Apple's, from its 1.31 listing,
;; for the routines and most of the data that 1.31 has too; the others, and the comments, are our own.
;;
;; The requests (<CREQSW>) are 1.31's: read, write, status, control, open, close and initialize. The main ways
;; release 1.12 differs from this one:
;;
;; - The keys that copy a character, delete one and delete the line are fixed. Here they are in the console state table,
;;   with defaults, and status 12, 13 and 14 give them (<CHCPYCHR>).
;; - It has control and status 18, the viewport's contents, and Control-5, which turns the video off and on.
;; - Its console state table ends with the saved screen state, which control code $01 fills. Here the saved state is not
;;   in the table (<SCRSTSAV>).
;; - Alpha Lock is the keyboard layout's to define. Here the driver makes capitals of a to z (<KIHXFORM>).
;; - A read turns the video on, and one in keyboard mode goes on to the next bank (<KYBDRDY>).
;; - Control 0 also drops a control code half collected, and ends the showing of control characters (<CCNTL00>).
;; - Status 1 gives the hardware mode of 80 columns as $82. Here it is 2, and <COLUMN80> has the flag.
;; - In 40 columns a shift right of two or more columns can go wrong. Here it works (<SHIFT1>).
;; - Deleting a character erases it from the screen when the delete key's own flag says so. Here <ECHO>'s bit 6 does it
;;   (<BACKSP>).
;; - A write stops when its output is being thrown away. Here it goes on through the bytes (<CNSLWRIT>).
;; - Control code $16 waits for vertical blanking to start. Here it waits for its end (<CF_SYN>), and the cursor
;;   stays off.
;; - It turns the video on or off in the environment register. Here the driver changes the copy that SOS puts back as it
;;   returns to the program (<VERIFY>).
;;
;; Maintained by hand; SOS driver tests check it assembles byte-identically to Apple's .CONSOLE 1.00.

.cpu Mos6502

DEVTYPE = $61                       ;; the device type in the DIB: a character device, the console
SUBTYPE = $01                       ;; the device subtype in the DIB
APPLE = $01                         ;; the manufacturer in the DIB: Apple
RELEASE = $1000                     ;; the driver's version in the DIB, in BCD: 1.00

    .include "../Console/ConsEqu.asm"
    .include "ConsData.asm"
    .include "ConsMain.asm"
    .include "ConsRead.asm"
    .include "ConsStat.asm"
    .include "ConsCntl.asm"
    .include "ConsDnld.asm"
    .include "ConsMisc.asm"
    .include "ConsWrit.asm"
    .include "ConsFctn.asm"
    .include "ConsUtil.asm"
