; rom: $FC00-$FDFF sha256=98d92233b8da26670ca5a8bc51d5f88c4ba564eb3a6312f024effbe8aa95672c
; data: $FCE4-$FCFF
; data: $FD2A-$FD2A
; data: $FDD2-$FDD2
; data: $FDE1-$FDFF
;; The names of the Altair 8800's HDBL PROM, $FC00-$FDFF
;;
;; Each routine and table with its address, how to call it and its historical names. It assembles to nothing: the
;; ROM comes from a file, or from a full source where there is one.

.cpu I8080

;; Reads the sector in the low byte, whose bits 5 to 7 are the head, into the buffer in bits 8 and 9.
;; Also: CRDSEC (HDTBL13)
READ_SECTOR = 48

;; Set in a text's last character.
LAST_CHARACTER = 128

;; Where the system goes, and where it starts.
;; Also: LDADDR (HDTBL13)
LoadAddress = $00

;; Its status, read, and its control register, written.
AciaStatus = $10

;; Its data.
AciaData = $11

;; Port 0, section A's control register, whose bit 7 the controller sets when it is ready.
;; Also: CTLRDY (HDTBL13)
ReadyControl = $A0

;; Port 0, section A: the last command's errors. Reading them clears the ready bit.
;; Also: ERRFLG (HDTBL13)
Errors = $A1

;; Port 0, section B's control register, whose bit 7 the controller sets when it has a command.
;; Also: CTLACK (HDTBL13)
CommandControl = $A2

;; Port 0, section B: a command's high byte, written, which starts it. Reading it clears the bit that says the
;; controller has it.
;; Also: CMDHI (HDTBL13), RESACK (HDTBL13)
CommandHigh = $A3

;; Port 1, section A's control register, whose bit 7 the controller sets when it has data to read.
;; Also: CDSRDY (HDTBL13)
DataControl = $A4

;; Port 1, section A: a buffer's data.
;; Also: DDATA (HDTBL13)
DiskData = $A5

;; Port 1, section B's control register.
LowControl = $A6

;; Port 1, section B: a command's low byte.
;; Also: CMDLO (HDTBL13)
CommandLow = $A7

;; The stack's top.
;; Also: STACK (HDTBL13)
StackTop = $C000

;; Sets the boards up and boots the hard disk.
;; Also: HDTBL1 (HDTBL13)
DiskLoader = $FC00

.scope DiskLoader

;; Boots the hard disk. The monitor's L comes here.
;; Also: DOLCMD (HDTBL13)
Load = $FC06

;; Reads the system's first page and its count of pages from page 0.
;; Also: GPARMS (HDTBL13)
ReadPageZero = $FC15

;; Passes over the bytes before them.
;; Also: OFFLP (HDTBL13)
SkipByte = $FC1D

;; Passes over the rest of the page.
;; Also: EATLP (HDTBL13)
SkipRest = $FC32

;; Reads page HL to DE. The pages left are on the stack.
;; Also: PAGELP (HDTBL13)
NextPage = $FC41

;; Stores a byte of the page.
;; Also: BYTELP (HDTBL13)
NextByte = $FC46

;; Runs the system. HL, the pages left, is 0, which is <LoadAddress>.
;; Also: XEQUTE (HDTBL13)
Run = $FC5A

.endscope


;; Has the controller read a page and send it, for 256 reads of <DiskData>.
;; In: HL = the page
;; Keeps: B, C, D, E, H, L
;; Also: GTPAGE (HDTBL13)
ReadPage = $FC5B

.scope ReadPage

;; Works out a bit of the cylinder.
;; Also: DIV1 (HDTBL13)
NextBit = $FC63

;; Keeps what is left for the next bit.
;; Also: DIV2 (HDTBL13)
KeepRemainder = $FC6C

;; Reads the sector into the controller's buffer 0.
;; Also: RDSECT (HDTBL13)
Read = $FC89

;; Waits for the first byte.
;; Also: RDYWAT (HDTBL13)
WaitForData = $FC9F

.endscope


;; Waits for the controller to finish a command. If it has an error, shows it and goes to the monitor, whose stack then
;; still has what the loader put there.
;; Keeps: B, C, D, E, H, L
;; Also: WATRDY (HDTBL13)
WaitUntilReady = $FCA9

;; Sets up the 88-4PIO the hard disk's controller is on: its section As receive and its section Bs send.
;; Keeps: B, C, D, E, H, L
;; Also: HDINIT (HDTBL13)
SetUpDisk = $FCC3

;; Sets the boards up and takes commands from the terminal.
;; Also: HDTBL2 (HDTBL13)
Monitor = $FD00

.scope Monitor

;; Shows a period and takes a command.
;; Also: MAIN (HDTBL13)
NextCommand = $FD06

;; J: runs the program at the address typed.
Jump = $FD20

;; M: shows memory from the address typed, a byte at a time, and takes a new value for each or a space to leave
;; it. It ends at a character that is neither, or at memory that does not keep what was typed.
;; Also: DOMCMD (HDTBL13)
Modify = $FD24

;; Goes on to the next address.
;; Also: NXTADR (HDTBL13)
NextAddress = $FD2B

;; Shows a question mark and takes another command. What the stack has stays on it, so many mistakes would run it
;; into what is under it.
;; Also: BADINP (HDTBL13)
Mistake = $FD4C

.endscope


;; Reads an address of four digits. A space in place of either byte's digits is taken as $20.
;; Out: HL = the address
;; Keeps: B, D, E
;; Also: GTADDR (HDTBL13)
ReadAddress = $FD54

;; Reads a byte of two digits, or a space.
;; Out: carry = set for a space, and A = the byte, or the space
;; Keeps: B, D, E, H, L
;; Also: GTBYTE (HDTBL13)
ReadByte = $FD5D

;; Makes a hexadecimal digit a number. Anything else is a <Monitor::Mistake>.
;; In: A = the character
;; Out: A = the number, carry = clear
;; Keeps: B, C, D, E, H, L
;; Also: HX2BIN (HDTBL13)
ToDigit = $FD74

.scope ToDigit

;; Leaves the digit's own bits.
;; Also: H2BDON (HDTBL13)
Done = $FD8C

.endscope


;; Shows a byte as two digits.
;; In: A = the byte
;; Keeps: B, C, D, E, H, L
;; Also: PRBYTE (HDTBL13)
ShowByte = $FD8F

;; Shows a digit.
;; In: A = the digit, in its low four bits
;; Keeps: B, C, D, E, H, L
;; Also: PRNIBL (HDTBL13)
ShowDigit = $FD98

.scope ShowDigit

;; Shows it as a character.
;; Also: NIBDON (HDTBL13)
Show = $FDA1

.endscope


;; Sets the terminal's ACIA and the hard disk's 88-4PIO up.
;; Keeps: B, C, D, E, H, L
;; Also: INIT (HDTBL13)
SetUp = $FDA6

;; Shows a text.
;; In: DE = the text, whose last character has <LAST_CHARACTER> set
;; Out: DE = the address after it
;; Keeps: A, B, C, H, L, carry, zero, negative, parity, half-carry
;; Also: PRINTF (HDTBL13)
ShowText = $FDB1

.scope ShowText

;; Shows a character.
;; Also: PFLOOP (HDTBL13)
NextCharacter = $FDB2

.endscope


;; Goes to the start of a new line.
;; Keeps: B, C, D, E, H, L
;; Also: PCRLF (HDTBL13)
ShowNewLine = $FDBE

;; Waits for a character from the terminal, and shows it.
;; Out: A = the character
;; Keeps: B, C, D, E, H, L
;; Also: GETCHR (HDTBL13)
ReadCharacter = $FDC8

;; Shows a space.
;; Keeps: B, C, D, E, H, L
;; Also: PSPACE (HDTBL13)
ShowSpace = $FDD3

;; Shows a character, once the terminal can take it.
;; In: A = the character
;; Keeps: A, B, C, D, E, H, L, carry, zero, negative, parity, half-carry
;; Also: PRINTA (HDTBL13)
ShowCharacter = $FDD5

.scope ShowCharacter

;; Waits for the last character to be on its way.
;; Also: PAWAIT (HDTBL13)
Wait = $FDD6

.endscope


;; Asks for the controller to be reset, by its switch.
;; Also: RSTSTR (HDTBL13)
ResetText = $FDE1

;; Says that the system is being read.
;; Also: LODSTR (HDTBL13)
LoadingText = $FDEC

;; Comes before a command's errors.
;; Also: LERSTR (HDTBL13)
ErrorText = $FDF5

