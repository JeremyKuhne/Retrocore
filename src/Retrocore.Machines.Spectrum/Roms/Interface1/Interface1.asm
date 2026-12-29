; retrocore: style=strict

;; THE ZX INTERFACE 1'S ROM ($0000-$1FFF)
;;
;; The 8K ROM of Sinclair's ZX Interface 1 for the ZX Spectrum (1983), which works the Microdrives, the network and the
;; serial port, and adds their statements to Sinclair BASIC. This file assembles both versions of it, by `VERSION`, from
;; the modules below.
;;
;; The hardware puts it in the place of the Spectrum's ROM at an instruction at $0008 or $1708, and takes it out after
;; one at $0700. The Spectrum's ROM goes to $0008 with any error, so with a statement that it doesn't know too:
;;
;; - <HandleEntry> finds out why <Entry08> was called. An error, an <ErrorCode>, goes to <TakeError>, and what a program
;;   asks for with a <HookCode> to <RunHookCode>.
;; - <FindStatement> finds the statement that had the error, and goes to this ROM's routine for it. The routine reads
;;   the statement's operands into the variables from <Drive> on, checks them, does the work, and goes back at
;;   <FinishStatement>.
;; - <CallMain> calls a routine in the Spectrum's ROM. It goes there by a few instructions in RAM, at <MainRomCall>,
;;   with $0008 on the stack to come back to.
;; - A channel of this ROM has <Entry08> for the addresses that the Spectrum's ROM calls, and its own routines after
;;   them. The channels are <MicrodriveChannel>, <NetworkChannel> and, for the serial port, <SerialChannel>.
;; - `CLOSE #` comes in at $1708, <EntryClose>.
;;
;; The interface's variables, from <InterfaceFlags> on, are between BASIC's and the channels. The ROM makes them at the
;; first error, or when a program ends. A Microdrive's map, of its free sectors, is after them, while the drive has a
;; channel. IY has the address of <ErrorNumber>, as in the Spectrum's ROM.
;;
;; The modules, in the order of the second version's addresses:
;;
;; - `Interface1Versions.asm`, `../Constants.asm`, `../SystemVariables.asm`, `Interface1Constants.asm`,
;;   `Interface1Variables.asm`, `Interface1Channels.asm` and `MainRom.asm`: the names of all that isn't in this ROM.
;; - `Interface1Restarts.asm` ($0000), `FindStatement.asm` ($0114) and `Interface1Errors.asm` ($0260).
;; - `StatementSyntax.asm` ($0486), `FileSyntax.asm` ($0700) and `FileStatements.asm` ($082F).
;; - `SerialPort.asm` ($0ACD), `ChannelInput.asm` ($0D5A) and `Network.asm` ($0DA9).
;; - `MicrodriveChannels.asm` ($10A5), `PrintBytes.asm` ($14D6) and `MicrodriveTape.asm` ($1532).
;; - `CloseStream.asm` ($16DA), `MoveStatement.asm` ($17F5) and `MicrodriveFiles.asm` ($18CB).
;; - `RunMicrodriveStatements.asm` ($1AAB), `MicrodriveStatements.asm` ($1ACC) and `HookCodes.asm` ($1E71).
;; - `OldChecksums.asm`, which only the first version has.
;;
;; The names here are ours, and say what each does. The old ones, from Logan's book (SPECMD), are under `Also:`.

.cpu Z80
.org $0000

.ifndef VERSION
;; The version of the ROM, one of the `VERSION_` numbers of `Interface1Versions.asm`: 2, the last, if nothing else gives
;; it.
VERSION = 2
.endif

.include "Interface1Versions.asm"
.include "../Constants.asm"
.include "../SystemVariables.asm"
.include "Interface1Constants.asm"
.include "Interface1Variables.asm"
.include "Interface1Channels.asm"
.include "MainRom.asm"
.include "Interface1Restarts.asm"
.include "FindStatement.asm"
.include "Interface1Errors.asm"
.include "StatementSyntax.asm"
.include "FileSyntax.asm"
.include "FileStatements.asm"
.include "SerialPort.asm"
.include "ChannelInput.asm"
.include "Network.asm"
.include "MicrodriveChannels.asm"
.if VERSION = VERSION_1
.include "MoveStatement.asm"
.include "MicrodriveFiles.asm"
.include "CloseStream.asm"
.include "MicrodriveTape.asm"
.include "OldChecksums.asm"
.include "HookCodes.asm"
.include "MicrodriveStatements.asm"
.include "RunMicrodriveStatements.asm"
.include "PrintBytes.asm"
.else
.include "PrintBytes.asm"
.include "MicrodriveTape.asm"
.include "CloseStream.asm"
.include "MoveStatement.asm"
.include "MicrodriveFiles.asm"
.include "RunMicrodriveStatements.asm"
.include "MicrodriveStatements.asm"
.include "HookCodes.asm"
.endif

    .res $2000 - *,$FF                  ; not used
