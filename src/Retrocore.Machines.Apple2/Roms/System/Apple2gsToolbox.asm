; retrocore: style=strict
;; The Apple IIgs's Toolbox (bank $FE)
;;
;; The calls that programs make from native mode through `$E10000` assemble byte-identically from these files, in
;; address order. The tool sets that ROM 01 has in bank $FF (memory, sound and the Apple Desktop Bus) have sources of
;; their own.
;;
;; - Apple2gsToolbox/Dispatcher.asm, $0000-$012E: <StartRomTools> and <DispatchTool>.
;; - Apple2gsToolbox/Tables.asm, $012F-$01F2: <RomToolSets>, the table of the tool sets.
;; - Apple2gsToolbox/Locator.asm, $01F3-$06FC: the Tool Locator, with <SetTSPtr> and <GetWAP>.
;;
;; QuickDraw II, tool set 4:
;;
;; - `Apple2gsToolbox/QuickDrawFunctions.asm`, $06FD-$0A64: the function pointer table.
;; - Apple2gsToolbox/QuickDrawStart.asm, $0A65-$1134: <QDStartUp>, <QDShutDown> and <FindProcedures>.
;; - Apple2gsToolbox/QuickDrawScreen.asm, $1135-$12E3: <GrafOn>, the color tables and the scan line control bytes.
;; - Apple2gsToolbox/QuickDrawPorts.asm, $12E4-$1AD8: <OpenPort>, <SetOrigin>, the pen and the patterns.
;; - Apple2gsToolbox/QuickDrawRectangles.asm, $1AD9-$1E7C: <SetRect>, <SectRect>, <Random> and <GetPixel>.
;; - Apple2gsToolbox/QuickDrawSlabs.asm, $1E7D-$224A: <DrawCopy> and the other modes, <ChooseSlab> and `DrawShape`.
;; - Apple2gsToolbox/QuickDrawShapes.asm, $224B-$26A8: <FrameRect>, <FillBox> and <LineTo>.
;; - Apple2gsToolbox/QuickDrawPixelSlabs.asm, $26A9-$314C: <CopyShiftedForward> and the other ways to copy a line.
;; - Apple2gsToolbox/QuickDrawPixels.asm, $314D-$3485 and $38DE-$3BBC: `PPToPort` and <CopyPixels>, and between them
;; - Apple2gsToolbox/QuickDrawScrollRect.asm, $3486-$3681: <ScrollRect>.
;; - Apple2gsToolbox/QuickDrawPaintPixels.asm, $3682-$3737: <PaintPixels>.
;; - Apple2gsToolbox/QuickDrawPixelBytes.asm, $3738-$3808: <FindPixelBytes>.
;; - Apple2gsToolbox/QuickDrawPixelSlabChoice.asm, $3809-$38DD: <ChoosePixelSlab>.
;; - Apple2gsToolbox/QuickDrawCursor.asm, $3BBD-$4249: <SetCursor>, <PutCursor> and <TakeCursorAway>.
;; - Apple2gsToolbox/QuickDrawRegions.asm, $424A-$523A: <PaintRgn>, <CopyRgn> and <NextRegionLine>.
;; - Apple2gsToolbox/QuickDrawRegionTests.asm, $523B-$5603: <PtInRgn>, <RectInRgn> and <AddLineToRegion>.
;; - Apple2gsToolbox/QuickDrawRegionMaker.asm, $5604-$6244: <PointsToRegion>, <CombineRegions> and <InsetRgn>.
;; - Apple2gsToolbox/QuickDrawMapping.asm, $6245-$64CC: <MapRgn>, <MapRect> and <MapPt>.
;; - Apple2gsToolbox/QuickDrawText.asm, $64CD-$6DCD: <DrawString>, <StringBounds> and <ReadFont>.
;; - Apple2gsToolbox/QuickDrawTextBuffer.asm, $6DCE-$72F5: <AddCharacter>, <EmboldenText> and <UnderlineText>.
;; - Apple2gsToolbox/QuickDrawTextSlabs.asm, $72F6-$77DF: <DrawTextBuffer> and the modes of text.
;; - Apple2gsToolbox/QuickDrawFont.asm, $77E0-$8063: the font Shaston 8, `SystemFontImage`.
;; - Apple2gsToolbox/QuickDrawOvals.asm, $8064-$84BC: <FrameOval>, <PaintRRect>, <FillArc> and `AngleToSlope`.
;; - Apple2gsToolbox/QuickDrawArcs.asm, $84BD-$8B9F: <StepOval> and `FillArcShape`.
;; - Apple2gsToolbox/QuickDrawPolygons.asm, $8BA0-$9009: <OpenPoly>, <PaintPoly> and <AddToPolygon>.
;;
;; The Miscellaneous Tool Set, tool set 3:
;;
;; - Apple2gsToolbox/Miscellaneous.asm, $900A-$91D6: its start, and the battery RAM's <ReadBParam>.
;; - Apple2gsToolbox/Clock.asm, $91D7-$967B: <ReadTimeHex>, <WriteTimeHex> and <ReadAsciiTime>.
;; - Apple2gsToolbox/HeartBeat.asm, $967C-$98F9: <SetVector> and <SetHeartBeat>.
;; - Apple2gsToolbox/SystemFailure.asm, $98FA-$9963: <SysFailMgr> and <GetAddr>.
;; - Apple2gsToolbox/MouseCalls.asm, $9964-$9D51: <ReadMouse> and <SetMouse>.
;; - Apple2gsToolbox/Identifiers.asm, $9D52-$A0EF: <GetNewID> and <IntSource>.
;; - Apple2gsToolbox/Packing.asm, $A0F0-$A4BB: <PackBytes> and <UnPackBytes>.
;; - Apple2gsToolbox/TextReplacement.asm, $A4BC-$A746: <Munger> and `SysBeep`.
;;
;; The Text Tool Set, tool set 12:
;;
;; - Apple2gsToolbox/TextTools.asm, $A747-$A9A7: <SetOutputDevice> and <InitTextDev>.
;; - Apple2gsToolbox/TextCharacters.asm, $A9A8-$AB6E: <WriteString> and <ReadLine>.
;; - Apple2gsToolbox/TextDrivers.asm, $AB6F-$AD16: <CallDriver>.
;;
;; The Desk Manager, tool set 5:
;;
;; - Apple2gsToolbox/DeskManager.asm, $AD17-$AFCA: <ShowAccessories> and <SaveScrn>.
;; - Apple2gsToolbox/DeskState.asm, $AFCB-$B4E3: <SaveAll> and <RestAll>.
;; - Apple2gsToolbox/DeskMenu.asm, $B4E4-$BAA5: <ChooseCDA> and <InstallCDA>.
;;
;; The Event Manager, tool set 6:
;;
;; - Apple2gsToolbox/EventStart.asm, $BAA6-$BECF: <EMStartUp>.
;; - Apple2gsToolbox/Events.asm, $BED0-$C206: <GetNextEvent> and <WaitMouseUp>.
;; - Apple2gsToolbox/EventQueue.asm, $C207-$C58C: <PostEvent> and <GetOSEvent>.
;; - Apple2gsToolbox/EventInterrupts.asm, $C58D-$C726: <KeyboardInterrupt> and <MouseTask>.
;;
;; The Integer Math Tool Set, tool set 11:
;;
;; - Apple2gsToolbox/IntegerMath.asm, $C727-$CA89: <Multiply>, <LongDivide> and <FixRatio>.
;; - Apple2gsToolbox/MathConversions.asm, $CA8A-$CF1A: `FracSqrt`, `FracCos` and `FixATan2`.
;; - Apple2gsToolbox/IntegerMathStrings.asm, $CF1B-$D2BA: <Int2Dec> and <Hex2Long>.
;;
;; The Standard Apple Numerics Environment, tool set 10:
;;
;; - Apple2gsToolbox/SaneStart.asm, $D2BB-$D4C8: `SANEFP816` and what it knows of each format.
;; - Apple2gsToolbox/SaneOperations.asm, $D4C9-$D84D: `CompareNumbers`, `ClassifyNumber` and `NextAfter`.
;; - Apple2gsToolbox/SaneNumbers.asm, $D84E-$DC92: `UnpackNumber` and `RoundResult`.
;; - Apple2gsToolbox/SaneArithmetic.asm, $DC93-$E0EE: `AddNumbers`, `DivideNumbers` and `FindSquareRoot`.
;; - Apple2gsToolbox/SaneDecimal.asm, $E0EF-$E946: `BinaryToDecimal` and back.
;; - Apple2gsToolbox/SaneText.asm, $E947-$EF14: `SANEDecStr816`.
;; - Apple2gsToolbox/SaneElementary.asm, $EF15-$F3A8: `SANEElems816` and `EvaluatePolynomial`.
;; - Apple2gsToolbox/SaneLogarithms.asm, $F3A9-$F941: `Logarithm`, `Exponential`, `PowerOfNumber` and `Annuity`.
;; - Apple2gsToolbox/SaneConstants.asm, $F942-$FCA7: the numbers that the functions need.
;; - Apple2gsToolbox/SaneAngles.asm, $FCA8-$FF1E: `Sine`, `Tangent`, `Arctangent` and `NextRandom`.
;;
;; And for all of them:
;;
;; - Apple2gsToolbox/Returns.asm, $FF1F-$FFFF: <Return4> and the others, which end a call.
;;
;; ROM 00 has these files, which have its addresses at the top, in place of ROM 01's code. It has no
;; Apple2gsToolbox/MathConversions.asm, QuickDrawOvals.asm, QuickDrawArcs.asm or Returns.asm.
;;
;; - Apple2gsToolbox/ReturnsRom00.asm: <Return4>.
;; - Apple2gsToolbox/QuickDrawPortFieldsRom00.asm: <GetFont> and the other fields of a port.
;; - Apple2gsToolbox/QuickDrawRectanglesRom00.asm: <FrameRect> and the other calls for rectangles.
;; - Apple2gsToolbox/QuickDrawRegionDrawingRom00.asm: <FrameRgn> and <PaintRgn>.
;; - Apple2gsToolbox/QuickDrawOvalLinesRom00.asm: <StepOval>.
;; - Apple2gsToolbox/QuickDrawOvalsRom00.asm: <FrameOval>, <PaintRRect> and <FillArc>, which draw rectangles.
;; - Apple2gsToolbox/IdentifiersRom00.asm: <GetNewID>.
;; - Apple2gsToolbox/SchedulerRom00.asm: the Scheduler, tool set 7, `SchAddTask`.
;;
;; ROM 03 has these files too:
;;
;; - Apple2gsToolbox/LocatorRom03.asm: `LoadTools`, `LoadOneTool` and `PlayCreditsSound`.
;; - Apple2gsToolbox/QuickDrawFastFont.asm: `LoadFastFont`.
;; - Apple2gsToolbox/QuickDrawFastText.asm: `DrawFastImage`.
;; - Apple2gsToolbox/QuickDrawBoxRom03.asm: `FillPlainBox`.
;; - Apple2gsToolbox/QuickDrawLinesPlainRom03.asm: `DrawPlainLine`.
;; - Apple2gsToolbox/KeyTranslationRom03.asm: `TranslateKey`.
;; - Apple2gsToolbox/EventKeysRom03.asm: `SetAutoKeyLimit` and `SetKeyTranslation`.
;; - Apple2gsToolbox/NewAccessoriesRom03.asm: `SystemEvent`, `InstallNDA` and `OpenNDA`.
;;
;; and these in place of ROM 01's code:
;;
;; - Apple2gsToolbox/QuickDrawLinesRom03.asm: <DrawCopy> and the other modes.
;; - Apple2gsToolbox/MouseCallsRom03.asm: <ReadMouse> and <SetMouse>.
;; - Apple2gsToolbox/DeskStartRom03.asm: `DeskStartUp`.
;; - Apple2gsToolbox/DeskAccessoriesRom03.asm: <InstallCDA> and <ShowAccessories>.
;; - Apple2gsToolbox/DeskMenuRom03.asm: <ChooseCDA>.
;; - Apple2gsToolbox/ReturnsRom03.asm: <Return4>.
;;
;; It has other parts of the Toolbox elsewhere: SANE, the Scheduler with the font, and the function table of QuickDraw
;; II in bank $FC, in Apple2gsSane.asm, Apple2gsScheduler.asm and Apple2gsToolCalls.asm, and more of the Tool Locator in
;; bank $FD, in Apple2gsToolLocator.asm. Apple2gsToolSetSource.cs lists the sources of the tool sets that ROM 01 does
;; not have.
;;
;; A call has its number in X: the tool set in the low byte, and the function in the high byte. The parameters are on
;; the stack, and space for the result under them. The *Apple IIgs Toolbox Reference* has the calls, and the names of
;; the functions here are its own. Other names are Retrocore's.
;;
;; The source assembles in bank $00, and <FIRMWARE_BANK> is in the addresses that need the bank.
;;
;; `ROM_VERSION` picks the ROM: 0, 1 (the default) or 3. The address ranges here and at the top of the files are ROM
;; 01's, but in the files that only another ROM has. ROM 00 and ROM 03 have this in bank $FE too, with zeros after it.
;;
;; Maintained by hand. Apple2gsSourceTests checks that every build assembles byte-identically.

.ifndef ROM_VERSION
ROM_VERSION = 1
.endif
; Only the builds the digest tests check.
.assert ROM_VERSION = 0 || ROM_VERSION = 1 || ROM_VERSION = 3, "ROM_VERSION is 0, 1 or 3."
.cpu W65C816

; The tool sets run in native mode with 16-bit registers.
.a16
.i16

.include "Apple2gsToolbox/Equates.asm"
.if ROM_VERSION != 3
.include "Apple2gsToolbox/SaneEquates.asm"
.endif

.org $0000

.include "Apple2gsToolbox/Dispatcher.asm"
.include "Apple2gsToolbox/Tables.asm"
.include "Apple2gsToolbox/Locator.asm"
.if ROM_VERSION = 3
.include "Apple2gsToolbox/LocatorRom03.asm"
.elseif ROM_VERSION = 0
.include "Apple2gsToolbox/ReturnsRom00.asm"
.endif
.include "Apple2gsToolbox/QuickDrawStart.asm"
.if ROM_VERSION = 3
.include "Apple2gsToolbox/QuickDrawFastFont.asm"
.endif
.include "Apple2gsToolbox/QuickDrawScreen.asm"
.include "Apple2gsToolbox/QuickDrawPorts.asm"
.include "Apple2gsToolbox/QuickDrawRectangles.asm"
.include "Apple2gsToolbox/QuickDrawSlabs.asm"
.include "Apple2gsToolbox/QuickDrawShapes.asm"
.include "Apple2gsToolbox/QuickDrawPixelSlabs.asm"
.include "Apple2gsToolbox/QuickDrawPixels.asm"
.include "Apple2gsToolbox/QuickDrawCursor.asm"
.include "Apple2gsToolbox/QuickDrawRegions.asm"
.include "Apple2gsToolbox/QuickDrawRegionTests.asm"
.include "Apple2gsToolbox/QuickDrawRegionMaker.asm"
.include "Apple2gsToolbox/QuickDrawMapping.asm"
.include "Apple2gsToolbox/QuickDrawText.asm"
.include "Apple2gsToolbox/QuickDrawTextBuffer.asm"
.include "Apple2gsToolbox/QuickDrawTextSlabs.asm"
.if ROM_VERSION != 3
.include "Apple2gsToolbox/QuickDrawFont.asm"
.endif
.if ROM_VERSION = 0
.include "Apple2gsToolbox/QuickDrawOvalsRom00.asm"
.else
.include "Apple2gsToolbox/QuickDrawOvals.asm"
.include "Apple2gsToolbox/QuickDrawArcs.asm"
.endif
.include "Apple2gsToolbox/QuickDrawPolygons.asm"
.include "Apple2gsToolbox/Miscellaneous.asm"
.include "Apple2gsToolbox/Clock.asm"
.include "Apple2gsToolbox/HeartBeat.asm"
.include "Apple2gsToolbox/SystemFailure.asm"
.include "Apple2gsToolbox/MouseCalls.asm"
.include "Apple2gsToolbox/Identifiers.asm"
.include "Apple2gsToolbox/Packing.asm"
.include "Apple2gsToolbox/TextReplacement.asm"
.include "Apple2gsToolbox/TextTools.asm"
.include "Apple2gsToolbox/TextCharacters.asm"
.include "Apple2gsToolbox/TextDrivers.asm"
.include "Apple2gsToolbox/DeskManager.asm"
.include "Apple2gsToolbox/DeskState.asm"
.include "Apple2gsToolbox/DeskMenu.asm"
.include "Apple2gsToolbox/EventStart.asm"
.include "Apple2gsToolbox/Events.asm"
.include "Apple2gsToolbox/EventQueue.asm"
.include "Apple2gsToolbox/EventInterrupts.asm"
.if ROM_VERSION = 0
.include "Apple2gsToolbox/SchedulerRom00.asm"
.endif
.include "Apple2gsToolbox/IntegerMath.asm"
.if ROM_VERSION != 0
.include "Apple2gsToolbox/MathConversions.asm"
.endif
.include "Apple2gsToolbox/IntegerMathStrings.asm"
.if ROM_VERSION != 3
.include "Apple2gsToolbox/SaneStart.asm"
.include "Apple2gsToolbox/SaneOperations.asm"
.include "Apple2gsToolbox/SaneNumbers.asm"
.include "Apple2gsToolbox/SaneArithmetic.asm"
.include "Apple2gsToolbox/SaneDecimal.asm"
.include "Apple2gsToolbox/SaneText.asm"
.include "Apple2gsToolbox/SaneElementary.asm"
.include "Apple2gsToolbox/SaneLogarithms.asm"
.include "Apple2gsToolbox/SaneConstants.asm"
.include "Apple2gsToolbox/SaneAngles.asm"
.endif
.if ROM_VERSION = 3
.include "Apple2gsToolbox/ReturnsRom03.asm"
.elseif ROM_VERSION = 1
.include "Apple2gsToolbox/Returns.asm"
.else

;; The rest of the bank: zeros.
BankEnd:
    .res $FFFF - * + 1, 0
.endif
