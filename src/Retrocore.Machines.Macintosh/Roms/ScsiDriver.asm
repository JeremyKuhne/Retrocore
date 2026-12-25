; retrocore: style=strict
;; MACINTOSH SCSI DISK DRIVER (Apple's 7.3.5, 9,392 bytes)
;;
;; The driver that Apple's formatting programs write on a hard disk, in the partition `Apple_Driver43`. The ROM's Start
;; Manager loads it from there into memory and calls it, so it runs at any address. It works with the original SCSI
;; Manager, from the Macintosh Plus on, and with the SCSI Manager 4.3, and gives the system a drive for each partition
;; that has a file system.
;;
;; The modules are in the driver's order. *Inside Macintosh* describes what the driver and the system ask of each other:
;; Volumes II to V (INSIDEMAC2, INSIDEMAC3, INSIDEMAC4, INSIDEMAC5), and *Devices* (IMDEVICES) for drivers and both SCSI
;; Managers. No listing of the driver is at hand, so the names of its own routines and variables are this source's. Most
;; of it is from a C compiler: that is why it does some things in a roundabout way.
;;
;; Maintained by hand. MacScsiDriverSourceTests check that it assembles byte-identically to the driver.

.cpu M68000

.include "LowMemory.asm"
.include "ScsiDriver.Definitions.asm"
.include "ScsiDriver.Variables.asm"

.org 0

.include "ScsiDriver.Header.asm"
.include "ScsiDriver.Start.asm"
.include "ScsiDriver.Opening.asm"
.include "ScsiDriver.Transfers.asm"
.include "ScsiDriver.Calls.asm"
.include "ScsiDriver.OldManager.asm"
.include "ScsiDriver.BadBlocks.asm"
.include "ScsiDriver.CatalogFix.asm"
.include "ScsiDriver.Globals.asm"
