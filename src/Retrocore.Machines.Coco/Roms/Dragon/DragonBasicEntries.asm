;; DRAGON BASIC ENTRY POINTS, FOR THE SOURCES THAT CALL DRAGON BASIC
;;
;; The Dragon BASIC routines and tables that DragonDOS uses, as equates at their addresses, which are the same in every
;; Dragon's first ROM, but for the 200-E's sign-on at $9FF5. DragonBasic.asm defines and documents each of them as a
;; label, so it does not include this file; each definition here inherits its documentation. The places within a routine
;; that DragonDOS enters have a line of their own instead.

;; Inherit: <DragonBasic:ERRTAB>
ERRTAB = $82A9

;; Inherit: <DragonBasic:MOVEUP>
MOVEUP = $831C

;; Inherit: <DragonBasic:GETSTK>
GETSTK = $8331

;; Inherit: <DragonBasic:OMERR>
OMERR = $8342

;; Inherit: <DragonBasic:ERROR>
ERROR = $8344

ERROR_SHOW = $835E                  ;; prints the error whose name is at X+B, and stops

;; Inherit: <DragonBasic:OKPRMT>
OKPRMT = $8371

MAINLP_LINE = $837D                 ;; where <LINEIN> returns to in the direct-mode loop

;; Inherit: <DragonBasic:LINKLN>
LINKLN = $83ED

;; Inherit: <DragonBasic:FINDLN>
FINDLN = $83FF

;; Inherit: <DragonBasic:CLRVAR>
CLRVAR = $841F

CLRHOOK = $8424                     ;; <CLRSTR> by way of its hook

;; Inherit: <DragonBasic:RSTSTK>
RSTSTK = $8434

;; Inherit: <DragonBasic:NEWSTT>
NEWSTT = $849F

GONE_NEWSTT = $84DA                 ;; the statement loop's return from a statement

GONE_DISPATCH = $84ED               ;; calls the routine for the command in A, from the table at X

;; Inherit: <DragonBasic:RESTORE>
RESTORE = $8514

;; Inherit: <DragonBasic:ISCNTC>
ISCNTC = $851B

ISCNTC_PAUSE = $852B                ;; <ISCNTC>'s wait for a key, after SHIFT-@

;; Inherit: <DragonBasic:RUN>
RUN = $85A5

GOTO_START = $85E7                  ;; GOTO's search from the program's start, for the line in <BINVAL>

;; Inherit: <DragonBasic:SETPTR>
SETPTR = $85EE

;; Inherit: <DragonBasic:LINGET>
LINGET = $869A

;; Inherit: <DragonBasic:INPRD>
INPRD = $877A

INPRD_ITEM = $879A                  ;; <INPRD> with its next item just past X

;; Inherit: <DragonBasic:CKNUM>
CKNUM = $8874

;; Inherit: <DragonBasic:CKSTR>
CKSTR = $8877

;; Inherit: <DragonBasic:TMERR>
TMERR = $8882

;; Inherit: <DragonBasic:FRMEVL>
FRMEVL = $8887

;; Inherit: <DragonBasic:SYNCOM>
SYNCOM = $89AA

;; Inherit: <DragonBasic:SYNCHR>
SYNCHR = $89AC

;; Inherit: <DragonBasic:SNERR>
SNERR = $89B4

;; Inherit: <DragonBasic:PTRGET>
PTRGET = $8A94

;; Inherit: <DragonBasic:FCERR>
FCERR = $8B8D

;; Inherit: <DragonBasic:GIVABF>
GIVABF = $8C37

;; Inherit: <DragonBasic:STRSPA>
STRSPA = $8C52

;; Inherit: <DragonBasic:GETSPA>
GETSPA = $8CB3

;; Inherit: <DragonBasic:GARBAG>
GARBAG = $8CD7

;; Inherit: <DragonBasic:FRESTR>
FRESTR = $8D9A

;; Inherit: <DragonBasic:FRETMP>
FRETMP = $8D9F

;; Inherit: <DragonBasic:FIRSTC>
FIRSTC = $8DEA

;; Inherit: <DragonBasic:GETBYT>
GETBYT = $8E51

;; Inherit: <DragonBasic:COMBYT>
COMBYT = $8E7E

;; Inherit: <DragonBasic:GETADR>
GETADR = $8E83

;; Inherit: <DragonBasic:PRINT>
PRINT = $903D

;; Inherit: <DragonBasic:PRNTCR>
PRNTCR = $90A1

;; Inherit: <DragonBasic:STROUT1>
STROUT1 = $90E5

;; Inherit: <DragonBasic:OUTSPC>
OUTSPC = $90F5

;; Inherit: <DragonBasic:OUTQST>
OUTQST = $90F8

;; Inherit: <DragonBasic:NORMAL>
NORMAL = $9165

;; Inherit: <DragonBasic:LINPRT>
LINPRT = $957A

;; Prints the number in <FP0EXP> and the bytes after it, without the space before it that PRINT shows.
LINPRT_FOUT = $9582

;; Inherit: <DragonBasic:FOUT>
FOUT = $9587

;; Inherit: <DragonBasic:NODIRECT>
NODIRECT = $9C76

;; Inherit: <DragonBasic:XIRQSV>
XIRQSV = $9D3D

LINEINPUT_VARIABLE = $9DD9          ;; LINE INPUT, once its line is in <LINBUF>: puts it in the variable

;; Inherit: <DragonBasic:PIXMASK2>
PIXMASK2 = $A66B

GRINIT_PAGES = $AA87                ;; <GRINIT> with the graphics pages at the page in A

;; Inherit: <DragonBasic:WARMCK>
WARMCK = $B39B

;; Inherit: <DragonBasic:BAWMST>
BAWMST = $B44F

;; Inherit: <DragonBasic:SIGNON>
SIGNON = $B4B3

;; Inherit: <DragonBasic:INCHR>
INCHR = $B505

;; Inherit: <DragonBasic:PUTCHR>
PUTCHR = $B54A

;; Inherit: <DragonBasic:LINEIN>
LINEIN = $B5C6

LINEIN_READ = $B5D3                 ;; LINEIN with a character in A and one more than its count in B

;; Inherit: <DragonBasic:CLSONE>
CLSONE = $B663

;; Inherit: <DragonBasic:MOVEXU>
MOVEXU = $B7CC

;; Inherit: <DragonBasic:COMDEV>
COMDEV = $B7D4

;; Inherit: <DragonBasic:SETDEV>
SETDEV = $B7E0

SETDEV_HOOKED = $B7EE               ;; where <SETDEV> goes on after its hook

;; Inherit: <DragonBasic:EOF>
EOF = $B800

;; Inherit: <DragonBasic:OPEN>
OPEN = $B828

OPEN_NAME = $B835                   ;; OPEN from its file's name on, with the mode on the stack

;; Inherit: <DragonBasic:FMERR>
FMERR = $B848

;; Inherit: <DragonBasic:DNERR>
DNERR = $B851

;; Inherit: <DragonBasic:CLRSCN>
CLRSCN = $BA77

;; Inherit: <DragonBasic:SNDOFF>
SNDOFF = $BAC3

AUDIO_SELECT = $BAED                ;; selects the sound's source in B and turns the sound on

;; Inherit: <DragonBasic:MOTORSTOP>
MOTORSTOP = $BDDC

;; Inherit: <DragonBasic:SNDBYTE>
SNDBYTE = $BE12
