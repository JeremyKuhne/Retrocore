; retrocore: style=strict
;; The routines and tables of the Macintosh Plus's ROM that its source doesn't have yet
;;
;; Each moves to its own module as the source reaches it.

;; Sets up the SCSI Manager, and starts the disks' drivers.
InitScsi = $41FFC0

;; The driver for the AppleTalk Transaction Protocol.
AtpDriver = $419DA0

;; The driver for AppleTalk's lower protocols.
MppDriver = $41A6FA

;; The drivers for the serial ports.
SerialDrivers = $41B6D0

;; The menus' definition procedure.
MenuDefinition = $41BF40

;; The windows' definition procedure.
WindowDefinition = $41C346

;; The package for numbers as text.
DecimalPackage = $41C9E0

;; The package for elementary functions.
ElementaryPackage = $41CF2E

;; The package for floating-point numbers.
FloatingPointPackage = $41DF94

;; The cursor for selecting graphics.
CrossCursor = $41F154

;; The cursor for selecting parts.
PlusCursor = $41F1A0

;; The cursor for text.
TextCursor = $41F1EC

;; The cursor for a wait.
WatchCursor = $41F238

;; The name of the system font's family.
ChicagoFamily = $41F284

;; The system's font of 12 points.
Chicago12 = $41F28C
