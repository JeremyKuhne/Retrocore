; retrocore: style=strict

;; THE KANJI DRIVER OF PANASONIC'S MSX2+ AND MSX TURBO R ($4000-$BFFF)
;;
;; The 32K ROM that gives BASIC a screen, a keyboard and a printer for kanji, with `CALL KANJI`, in two versions: that
;; of the FS-A1WX (1988), an MSX2+, and that of the FS-A1ST (1990), an MSX turbo R. This file assembles either from the
;; modules below, in the order of their addresses, which are given for the FS-A1WX.
;;
;; <MODEL> says which: <MODEL_FSA1WX>, which it is by default, or <MODEL_FSA1ST>. Most of what differs is that the
;; FS-A1ST has an `EI` and a `NOP` where the FS-A1WX has an `EI`, has the `EI` after the second of two writes to the
;; video chip and not just before it, starts an MSX-JE only when it is turned on, and has no logo.
;;
;; The driver works by the hooks of the BIOS. Once it is on, the characters that BASIC and programs print come here, and
;; so do the keys and the lines that are edited:
;;
;; - <StatementHandler> does the `CALL` statements, and <ExtendedBiosHandler> what programs ask for.
;; - <PutCharacter> prints, <DrawHalf> draws, and <EditLine> is the editor. The text is a picture; the characters are
;;   kept in video RAM below it.
;; - <ScanKeys> reads the keyboard. Hiragana go into the BIOS's buffer as two bytes of shift JIS.
;; - <ConvertNext> gets the characters that BASIC reads through an MSX-JE, an input method in another ROM, or through
;;   <ConvertKanji>, which finds single kanji in the <DictionaryA> of this ROM with <RunConverter>.
;;
;; The modules:
;;
;; - `Constants.asm`, `WorkArea.asm`, `BiosCalls.asm`, `BasicCalls.asm` and `Kanji/Equates.asm`: ports, variables,
;;   hooks and entries, and the driver's own data.
;; - `Kanji/Start.asm` ($4000), `Statements.asm` ($41AB) and `Screen.asm` ($4503): the hooks, the statements and the
;;   modes.
;; - `Kanji/Console.asm` ($4737), `Editor.asm` ($4CD6) and `Keyboard.asm` ($5377).
;; - `Kanji/Characters.asm` ($585A), `Scrolling.asm` ($5D13), `Fonts.asm` ($620D) and `PatternScreens.asm` ($63A6): the
;;   picture.
;; - `Kanji/Input.asm` ($67F0): kanji from an MSX-JE.
;; - `Kanji/Printer.asm` ($6BCF).
;; - `Kanji/Strings.asm` ($6CAD): the statements for strings with kanji, and `CALL PALETTE`.
;; - `Kanji/Tables.asm` ($7234).
;; - `Kanji/Conversion.asm` ($7454), `Converter.asm` ($8000) and `Dictionary.asm` ($8C80): single kanji.
;; - `Logo.asm` ($7A00): the FS-A1WX's logo.
;;
;; The names here are ours, and say what each does. The few that documents give, of the BIOS, the variables and the
;; hooks, are under `Also:`.

.ifndef MODEL
MODEL = 4
.endif

.cpu Z80
.org $4000

.include "Constants.asm"
.assert MODEL = MODEL_FSA1WX || MODEL = MODEL_FSA1ST, "MODEL is 4 or 5, for the FS-A1WX or the FS-A1ST."
.include "WorkArea.asm"
.include "BiosCalls.asm"
.include "BasicCalls.asm"
.include "Kanji/Equates.asm"
.include "Kanji/Start.asm"
.include "Kanji/Statements.asm"
.include "Kanji/Screen.asm"
.include "Kanji/Console.asm"
.include "Kanji/Editor.asm"
.include "Kanji/Keyboard.asm"
.include "Kanji/Characters.asm"
.include "Kanji/Scrolling.asm"
.include "Kanji/Fonts.asm"
.include "Kanji/PatternScreens.asm"
.include "Kanji/Input.asm"
.include "Kanji/Printer.asm"
.include "Kanji/Strings.asm"
.include "Kanji/Tables.asm"
.include "Kanji/Conversion.asm"
.if MODEL = MODEL_FSA1WX
.include "Logo.asm"
.endif
.include "Kanji/Converter.asm"
.include "Kanji/Dictionary.asm"
