; retrocore: style=strict
;; The Atari ST's system variables
;;
;; The variables of TOS's BIOS that Atari's *A Hitchhiker's Guide to the BIOS* (March 5, 1990) promises to keep where
;; they are, by its names and at its addresses but for one misprint, with those it lists as new in TOS 1.02 and later,
;; and where a crash leaves the processor's state. The descriptions are Retrocore's. A program reads them in supervisor
;; mode.

.cpu M68000

;; $12345678 when a crash has left the processor's state in the variables that follow: a long.
proc_lives = $0380

;; D0 to D7 at the crash: eight longs.
proc_dregs = $0384

;; A0 to A7 at the crash, A7 being the supervisor stack pointer: eight longs.
proc_aregs = $03A4

;; The number of the exception that crashed, such as 2 for a bus error: a byte.
proc_enum = $03C4

;; The user stack pointer at the crash: a long.
proc_usp = $03C8

;; The top of the supervisor stack at the crash: 16 words.
proc_stk = $03CC

;; The vector of the system timer, which GEMDOS takes 50 times a second: a long.
etv_timer = $0400

;; The vector of the critical error handler, which GEMDOS calls when a disk fails: a long.
etv_critic = $0404

;; The vector called as a program ends: a long.
etv_term = $0408

;; Room for five more logical vectors, which TOS leaves unused: five longs.
etv_xtra = $040C

;; $752019F3 once the memory controller has been set up; `memval2` must be right too: a long.
memvalid = $0420

;; What the memory controller's configuration register was set to, in the low four bits: a byte.
memcntlr = $0424

;; $31415926 when a reset is to go through `resvector`: a long.
resvalid = $0426

;; Where a reset jumps early on, before it touches any hardware, when `resvalid` says so: a long. It gets its return
;; address in A6.
resvector = $042A

;; The end of RAM: the first address past it: a long.
phystop = $042E

;; The start of the memory that programs can use: a long.
_membot = $0432

;; The end of the memory that programs can use: a long.
_memtop = $0436

;; $237698AA once the memory controller has been set up; `memvalid` must be right too: a long.
memval2 = $043A

;; Not zero while a program uses the DMA chip, which keeps the vertical blanking interrupt away from that chip: a word.
flock = $043E

;; The floppy drives' step rate, read only at startup: 0 is 6 ms, 1 is 12 ms, 2 is 2 ms and 3 is 3 ms: a word.
seekrate = $0440

;; The milliseconds between two ticks of the system timer: 20: a word.
_timr_ms = $0442

;; Not zero when each write to a floppy disk is read back: a word.
_fverify = $0444

;; The number of the drive the system started from: a word.
_bootdev = $0446

;; Not zero when the color picture has 50 frames a second, and zero when it has 60: a word.
palmode = $0448

;; The resolution to take when a color monitor replaces a monochrome one: a byte.
defshiftmd = $044A

;; A copy of the Shifter's resolution: 0 is 320 by 200, 1 is 640 by 200 and 2 is 640 by 400: a word,
;; whose first byte has it.
sshiftmd = $044C

;; The address of the screen that TOS draws on: a long.
_v_bas_ad = $044E

;; 1 to let the vertical blanking interrupt do its work, and 0 to stop it: a word.
vblsem = $0452

;; How many longs `_vblqueue` has, 8 after a reset: a word.
nvbls = $0454

;; The address of the table of routines to call at each vertical blanking: a long.
_vblqueue = $0456

;; The address of 16 colors to load at the next vertical blanking, or zero for none: a long.
colorptr = $045A

;; The address of the screen to show from the next vertical blanking on, or zero to keep the one shown: a long.
screenpt = $045E

;; How many vertical blanking interrupts `vblsem` let through: a long. The guide's list of variables has this and
;; <_frclock> the other way round, but not its chapter on the interrupt. Every TOS from 1.00 to 2.06, and the boot ROM
;; before them, counts here only those it goes on with.
_vbclock = $0462

;; How many vertical blanking interrupts there have been, let through or not: a long.
_frclock = $0466

;; The vector that prepares the disk drives: a long.
hdv_init = $046A

;; The vector called when a monochrome monitor is plugged in or out, which restarts the system unless a program changes
;; it: a long.
swv_vec = $046E

;; The vector that finds a drive's BIOS parameter block, as `Getbpb` does: a long.
hdv_bpb = $0472

;; The vector that reads and writes a drive's sectors, as `Rwabs` does: a long.
hdv_rw = $0476

;; The vector that starts the system from a disk: a long.
hdv_boot = $047A

;; The vector that says whether a drive's disk was changed, as `Mediach` does: a long.
hdv_mediach = $047E

;; Not zero to run COMMAND.PRG from the disk in place of the desktop, which a boot sector can ask for: a word.
_cmdload = $0482

;; The console's options: bit 0 is the key click, bit 1 the key repeat, bit 2 the bell, and bit 3 adds the shift keys
;; to what `Bconin` returns: a byte.
conterm = $0484

;; The memory descriptor that `Getmpb` fills in for GEMDOS: four longs.
themd = $048E

;; The address where the BIOS and XBIOS calls save the registers: a long.
savptr = $04A2

;; How many floppy drives there are: 0, 1 or 2: a word.
_nflops = $04A6

;; The address where the processor's state is saved: a long.
sav_context = $04AE

;; The addresses of GEMDOS's two lists of buffers: the first for the file allocation table and the root directories,
;; and the second for the other directories and data: two longs.
_bufl = $04B2

;; How many times the 200 Hz system clock has ticked: a long.
_hz_200 = $04BA

;; The default environment string: four bytes.
the_env = $04BE

;; Which drives there are, with drive A in bit 0: a long. The guide prints $4C4, where this long would run into
;; `_dskbufp`; TOS has it here.
_drvbits = $04C2

;; The address of a 1024-byte buffer for the disks, which some drawing uses too: a long.
_dskbufp = $04C6

;; -1, then one more each time Alt and Help are pressed: 0 prints the screen, and more stops it: a word.
_prt_cnt = $04EE

;; The address of the operating system's header, in ROM or RAM: a long.
_sysbase = $04F2

;; The address of what the shell keeps for itself: a long.
_shell_p = $04F6

;; The end of the low memory that the operating system uses: a long.
end_os = $04FA

;; The address of the shell that the BIOS starts once it is ready, which is the AES: a long.
exec_os = $04FE

;; The address of the routine that prints the screen, from TOS 1.02 on: a long.
scr_dump = $0502

;; The address of the routine that says whether the parallel printer is ready, for printing the screen, from TOS 1.02
;; on: a long.
prv_lsto = $0506

;; The address of the routine that sends a character to the parallel printer, for printing the screen, from TOS 1.02
;; on: a long.
prv_lst = $050A

;; The address of the routine that says whether the serial printer is ready, for printing the screen, from TOS 1.02 on:
;; a long.
prv_auxo = $050E

;; The address of the routine that sends a character to the serial printer, for printing the screen, from TOS 1.02 on:
;; a long.
prv_aux = $0512

;; The address of the hard disk driver's own data, from TOS 1.02 on: a long.
pun_ptr = $0516

;; A third mark that the memory has been set up, from TOS 1.02 on: a long.
memval3 = $051A

;; The addresses of the routines that say whether each character device has input, from TOS 1.02 on: eight longs. The
;; devices are the printer, the serial port, the console, the MIDI port, the keyboard and the raw console.
xconstat = $051E

;; The addresses of the routines that read a character from each device, from TOS 1.02 on: eight longs.
xconin = $053E

;; The addresses of the routines that say whether each device is ready for a character, from TOS 1.02 on: eight longs.
;; Device 3 is the keyboard here, and device 4 the MIDI port.
xcostat = $055E

;; The addresses of the routines that send a character to each device, from TOS 1.02 on: eight longs.
xconout = $057E

;; Not zero when the processor's exceptions push long frames, which a 68000's don't: a word.
longframe = $059E

;; The address of the cookie jar, the list of what the machine has, or zero when there is none: a long.
p_cookies = $05A0

;; The end of the TT's fast memory, from TOS 1.06 on, or zero when there is none: a long, right when <ramvalid> is
;; <RAM_VALID>.
ramtop = $05A4

;; <RAM_VALID> when <ramtop> is right: a long.
ramvalid = $05A8

;; <ramvalid>: <ramtop> is right.
RAM_VALID = $1357BD13

;; The address of the routine that rings the bell, from TOS 1.06 on: a long. It may use D0 to D2 and A0 to A2.
bell_hook = $05AC

;; The address of the routine that makes the sound of a key, from TOS 1.06 on: a long. It gets the key's scan code in
;; D0, and may use D0 to D2 and A0 to A2.
kcl_hook = $05B0
