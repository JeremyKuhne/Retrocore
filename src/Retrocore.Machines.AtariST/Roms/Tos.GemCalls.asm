; retrocore: style=strict
;; TOS: THE CALLS THROUGH THE INSTRUCTIONS $F000 TO $FFFF
;;
;; Up to TOS 1.04, the AES and the Desktop call most of their routines by a single word, which the 68000 takes for an
;; instruction of a coprocessor that it doesn't have. It then goes to the routine at <LineFVector>, a copy of
;; `GemCallTrap` that the AES makes when it starts, and that jumps through a table, <GemCalls>. An odd word is the end
;; of a routine: it takes back the registers, gives up the room for the variables, and returns. A call takes two bytes
;; in place of six, and an end two in place of up to ten. From TOS 1.06 on, the macros below make usual calls and ends.
;; Tos.asm describes the system as a whole.

.if TOS_VERSION < $102
.include "Tos.FirstGemCalls.asm"
.elseif TOS_VERSION < $104
.include "Tos.EarlyGemCalls.asm"
.else
;; The routines that <CallGem> calls, in TOS 1.04 through <GemCalls>, by the places of their entries in it, as
;; distances from its start. The table has two or more entries for some routines, and the calls use this one or that:
;; where more than one has a name, those of the later ones end with 2 and 3.
.enum GemCall
    ;; <CallVdiWithWord>.
    CallVdiWithWord = $000
    ;; <FillWithPattern>.
    FillWithPattern = $004
    ;; <FitText>.
    FitText = $008
    ;; <PlaceText>.
    PlaceText = $00C
    ;; <DrawLettersAt>.
    DrawLettersAt = $010
    ;; <SetColors>.
    SetColors = $014
    ;; <CopyPixels>.
    CopyPixels = $018
    ;; <HideMouse>.
    HideMouse = $01C
    ;; <ShrinkRectangle>.
    ShrinkRectangle = $020
    ;; <DrawEdge>.
    DrawEdge = $024
    ;; <ShowMouse>.
    ShowMouse = $028
    ;; <VdiClip>.
    VdiClip = $02C
    ;; <VdiPolyline>.
    VdiPolyline = $030
    ;; <RunVdiCall>.
    RunVdiCall = $038
    ;; <VdiCopyTransparent>.
    VdiCopyTransparent = $040
    ;; <VdiCopyOpaque>.
    VdiCopyOpaque = $044
    ;; <VdiConvertForm>.
    VdiConvertForm = $04C
    ;; <CallVdi>.
    CallVdi = $050
    ;; <VdiTextHeight>.
    VdiTextHeight = $054
    ;; <VdiLineWidth>.
    VdiLineWidth = $05C
    ;; <VdiFill>.
    VdiFill = $064
    ;; <TextToWords>.
    TextToWords = $068
    ;; <CloseAccessories>.
    CloseAccessories = $078
    ;; <PassMessage>.
    PassMessage = $07C
    ;; <LetOthersRun>.
    LetOthersRun = $080
    ;; <GiveWay>.
    GiveWay = $084
    ;; <WaitForEvents>.
    WaitForEvents = $088
    ;; <WaitForButton>.
    WaitForButton = $08C
    ;; <SetClickSpeed>.
    SetClickSpeed = $090
    ;; <ShowBusy>.
    ShowBusy = $094
    ;; <RunDialog>.
    RunDialog = $098
    ;; <PrepareDialog>.
    PrepareDialog = $09C
    ;; <ShowAlert>.
    ShowAlert = $0A0
    ;; <ShowGemdosError>.
    ShowGemdosError = $0A4
    ;; <CenterDialog>.
    CenterDialog = $0A8
    ;; <HideMouse>, again.
    HideMouse2 = $0AC
    ;; <FindResource>.
    FindResource = $0B0
    ;; <SetMouseShape>.
    SetMouseShape = $0B4
    ;; <ChangeObjectState>.
    ChangeObjectState = $0B8
    ;; <ShowMenuBar>.
    ShowMenuBar = $0BC
    ;; <SetDrawingArea>.
    SetDrawingArea = $0C0
    ;; <ChangeObject>.
    ChangeObject = $0C4
    ;; <FreeResource>.
    FreeResource = $0C8
    ;; <GetWindowField>.
    GetWindowField = $0CC
    ;; <SetWindowField>.
    SetWindowField = $0D0
    ;; <FindWindowSize>.
    FindWindowSize = $0D4
    ;; <AskGemdos>.
    AskGemdos = $0D8
    ;; <ShowDesktopAlert>.
    ShowDesktopAlert = $0DC
    ;; <FindResourceAndYield>.
    FindResourceAndYield = $0E0
    ;; <ShowPlainText>.
    ShowPlainText = $0E4
    ;; <ShowGemdosErrorAndYield>.
    ShowGemdosErrorAndYield = $0E8
    ;; <AskXbios>.
    AskXbios = $0EC
    ;; <AskBios>.
    AskBios = $0F0
    ;; <ShowSystemAlert>.
    ShowSystemAlert = $0F4
    ;; <AskForMore>.
    AskForMore = $0F8
    ;; <FindProgramNumber>.
    FindProgramNumber = $0FC
    ;; <PlayEvents>.
    PlayEvents = $100
    ;; <RecordEvents>.
    RecordEvents = $104
    ;; <WaitForKey>.
    WaitForKey = $108
    ;; <WaitForPlace>.
    WaitForPlace = $10C
    ;; <WaitForMessage>.
    WaitForMessage = $110
    ;; <WaitForTime>.
    WaitForTime = $114
    ;; <CopyText>.
    CopyText = $118
    ;; <RegisterAccessory>.
    RegisterAccessory = $11C
    ;; <AddObject>.
    AddObject = $120
    ;; <RemoveObject>.
    RemoveObject = $124
    ;; <DrawObjects>.
    DrawObjects = $128
    ;; <FindObject>.
    FindObject = $12C
    ;; <FindObjectPlace>.
    FindObjectPlace = $130
    ;; <ReorderObject>.
    ReorderObject = $134
    ;; <EditField>.
    EditField = $138
    ;; <HandleDialogKey>.
    HandleDialogKey = $13C
    ;; <HandleDialogButton>.
    HandleDialogButton = $140
    ;; <DragRubberBox>.
    DragRubberBox = $144
    ;; <DragBox>.
    DragBox = $148
    ;; <MoveBox>.
    MoveBox = $14C
    ;; <WatchObject>.
    WatchObject = $150
    ;; <DragObject>.
    DragObject = $154
    ;; <TakePointer>.
    TakePointer = $158
    ;; <ReadMouseState>.
    ReadMouseState = $15C
    ;; <GetScrapPath>.
    GetScrapPath = $160
    ;; <SetScrapPath>.
    SetScrapPath = $164
    ;; <RunFileSelector>.
    RunFileSelector = $168
    ;; <CreateWindow>.
    CreateWindow = $16C
    ;; <OpenWindow>.
    OpenWindow = $170
    ;; <CloseWindow>.
    CloseWindow = $174
    ;; <DeleteWindow>.
    DeleteWindow = $178
    ;; <FindWindowAt>.
    FindWindowAt = $17C
    ;; <LockScreen>.
    LockScreen = $180
    ;; <ResetWindows>.
    ResetWindows = $184
    ;; <LoadResource>.
    LoadResource = $188
    ;; <SetResource>.
    SetResource = $18C
    ;; <FixObject>.
    FixObject = $190
    ;; <ReadProgramToRun>.
    ReadProgramToRun = $194
    ;; <SetProgramToRun>.
    SetProgramToRun = $198
    ;; <GetDesktopText>.
    GetDesktopText = $19C
    ;; <PutDesktopText>.
    PutDesktopText = $1A0
    ;; <FindProgramFile>.
    FindProgramFile = $1A4
    ;; <FindVariable>.
    FindVariable = $1A8
    ;; <CopyWordsDown>.
    CopyWordsDown = $1AC
    ;; <RunGemCall>.
    RunGemCall = $1B0
    ;; <ChooseSteps>.
    ChooseSteps = $1B8
    ;; <MoveBox>, again.
    MoveBox2 = $1BC
    ;; <DrawDottedCorners>.
    DrawDottedCorners = $1C0
    ;; <DrawDottedBox>.
    DrawDottedBox = $1C4
    ;; <DrawBoxes>.
    DrawBoxes = $1C8
    ;; <PrepareInverting>.
    PrepareInverting = $1CC
    ;; <GetObjectArea>.
    GetObjectArea = $1D4
    ;; <IsSameRectangle>.
    IsSameRectangle = $1EC
    ;; <HoldMouse>.
    HoldMouse = $1F0
    ;; <MeasureToMouse>.
    MeasureToMouse = $200
    ;; <HoldBox>.
    HoldBox = $204
    ;; <GetMousePlace>.
    GetMousePlace = $218
    ;; <KeepInRectangle>.
    KeepInRectangle = $21C
    ;; <GetObjectPlace>.
    GetObjectPlace = $22C
    ;; <DragBox>, again.
    DragBox2 = $230
    ;; <ScaleRounded>.
    ScaleRounded = $234
    ;; <SetForm>.
    SetForm = $238
    ;; <CallMfree>.
    CallMfree = $240
    ;; <MeasureScreen>.
    MeasureScreen = $244
    ;; <MeasureText>.
    MeasureText = $24C
    ;; <CopyRectangle>.
    CopyRectangle = $250
    ;; <GetDrawingArea>.
    GetDrawingArea = $254
    ;; <CallWithRequest>.
    CallWithRequest = $258
    ;; <TakeObjectDetails>.
    TakeObjectDetails = $25C
    ;; <IsInClip>.
    IsInClip = $264
    ;; <CopyBytesDown>.
    CopyBytesDown = $268
    ;; <SplitColors>.
    SplitColors = $26C
    ;; <DrawFrame>.
    DrawFrame = $270
    ;; <FillArea>.
    FillArea = $274
    ;; <FillTemplate>.
    FillTemplate = $278
    ;; <DrawTextIn>.
    DrawTextIn = $27C
    ;; <DrawIcon>.
    DrawIcon = $280
    ;; <CallOwnDrawing>.
    CallOwnDrawing = $284
    ;; <DrawStraightLine>.
    DrawStraightLine = $288
    ;; <FindParent>.
    FindParent = $28C
    ;; <FindObjectPlace>, again.
    FindObjectPlace2 = $290
    ;; <VisitObjects>.
    VisitObjects = $294
    ;; <MakeRectangle>.
    MakeRectangle = $298
    ;; <IsInRectangle>.
    IsInRectangle = $29C
    ;; <FindObjectBefore>.
    FindObjectBefore = $2A0
    ;; <RemoveObject>, again.
    RemoveObject2 = $2A4
    ;; <DrawObject>.
    DrawObject = $2A8
    ;; <SetFieldText>.
    SetFieldText = $2AC
    ;; <FindSelected>.
    FindSelected = $2B0
    ;; <FindObjectAndYield>.
    FindObjectAndYield = $2B4
    ;; <IsOnIcon>.
    IsOnIcon = $2B8
    ;; <PlaceInGrid>.
    PlaceInGrid = $2BC
    ;; <RedrawPlace>.
    RedrawPlace = $2C0
    ;; <SetMouseShapeAndYield>.
    SetMouseShapeAndYield = $2C4
    ;; <DrawOutline>.
    DrawOutline = $2C8
    ;; <DrawOutlines>.
    DrawOutlines = $2CC
    ;; <WaitForEventsAndYield>.
    WaitForEventsAndYield = $2D0
    ;; <FindAreaOfPoints>.
    FindAreaOfPoints = $2D4
    ;; <SetColors>, again.
    SetColors2 = $2D8
    ;; <ReadMouseStateAndYield>.
    ReadMouseStateAndYield = $2DC
    ;; <KeepInRectangle>, again.
    KeepInRectangle2 = $2E0
    ;; <HoldOutlines>.
    HoldOutlines = $2E4
    ;; <FindWindowAtAndYield>.
    FindWindowAtAndYield = $2E8
    ;; <FindDesktopWindow>.
    FindDesktopWindow = $2EC
    ;; <FindIconAt>.
    FindIconAt = $2F0
    ;; <SetIconState>.
    SetIconState = $2F4
    ;; <FindItemOfObject>.
    FindItemOfObject = $2F8
    ;; <IntersectRectangles>.
    IntersectRectangles = $2FC
    ;; <ChangeObjectAndYield>.
    ChangeObjectAndYield = $300
    ;; <UniteRectangles>.
    UniteRectangles = $304
    ;; <SetIconsInArea>.
    SetIconsInArea = $308
    ;; <DragRubberBoxAndYield>.
    DragRubberBoxAndYield = $30C
    ;; <DragOutlines>.
    DragOutlines = $310
    ;; <MoveDesktopIcons>.
    MoveDesktopIcons = $314
    ;; <WaitForButtonAndYield>.
    WaitForButtonAndYield = $318
    ;; <ReadHexDigit>.
    ReadHexDigit = $31C
    ;; <MakeHexDigit>.
    MakeHexDigit = $320
    ;; <ReadName>.
    ReadName = $324
    ;; <ReadHexNumber>.
    ReadHexNumber = $328
    ;; <ReadNameAt>.
    ReadNameAt = $32C
    ;; <GetSmaller>.
    GetSmaller = $330
    ;; <GetDesktopTextAndYield>.
    GetDesktopTextAndYield = $334
    ;; <ReadDrives>.
    ReadDrives = $338
    ;; <CallFopen>.
    CallFopen = $33C
    ;; <CallFread>.
    CallFread = $340
    ;; <CallFclose>.
    CallFclose = $344
    ;; <ChooseResource>.
    ChooseResource = $348
    ;; <FindCartridgePrograms>.
    FindCartridgePrograms = $34C
    ;; <TakeItemRecord>.
    TakeItemRecord = $350
    ;; <ReadInstalledItem>.
    ReadInstalledItem = $354
    ;; <FillMemory>.
    FillMemory = $358
    ;; <WriteName>.
    WriteName = $35C
    ;; <WriteHexNumber>.
    WriteHexNumber = $360
    ;; <ReverseItems>.
    ReverseItems = $364
    ;; <PutDesktopTextAndYield>.
    PutDesktopTextAndYield = $368
    ;; <CopyTextToEnd>.
    CopyTextToEnd = $36C
    ;; <CallFcreate>.
    CallFcreate = $370
    ;; <CheckGemdosAnswer>.
    CheckGemdosAnswer = $374
    ;; <CallFwrite>.
    CallFwrite = $378
    ;; <CallFdelete>.
    CallFdelete = $37C
    ;; <RefreshPath>.
    RefreshPath = $380
    ;; <CallDsetdrv>.
    CallDsetdrv = $384
    ;; <StartItems>.
    StartItems = $388
    ;; <TakeItem>.
    TakeItem = $38C
    ;; <CopyCountedBytes>.
    CopyCountedBytes = $390
    ;; <KeepDriveBits>.
    KeepDriveBits = $394
    ;; <FitsPattern>.
    FitsPattern = $398
    ;; <IsSameText>.
    IsSameText = $39C
    ;; <CenterDialogAndYield>.
    CenterDialogAndYield = $3A0
    ;; <PrepareDialogAndYield>.
    PrepareDialogAndYield = $3A4
    ;; <DrawObjectsAndYield>.
    DrawObjectsAndYield = $3A8
    ;; <FindObjectPlaceAndYield>.
    FindObjectPlaceAndYield = $3AC
    ;; <FindLastSlash>.
    FindLastSlash = $3B0
    ;; <SplitFileName>.
    SplitFileName = $3B4
    ;; <MeasureFreeMemory>.
    MeasureFreeMemory = $3B8
    ;; <ShowPlainAlert>.
    ShowPlainAlert = $3BC
    ;; <CallMalloc>.
    CallMalloc = $3C0
    ;; <PutIntoDialog>.
    PutIntoDialog = $3C4
    ;; <SetDialogText>.
    SetDialogText = $3C8
    ;; <ShowDialog>.
    ShowDialog = $3CC
    ;; <RunDialogAndYield>.
    RunDialogAndYield = $3D0
    ;; <TakeSelection>.
    TakeSelection = $3D4
    ;; <StartFileWork>.
    StartFileWork = $3D8
    ;; <PutFolderIntoPath>.
    PutFolderIntoPath = $3DC
    ;; <WorkOnFolder>.
    WorkOnFolder = $3E0
    ;; <LeaveFolder>.
    LeaveFolder = $3E4
    ;; <WorkOnFile>.
    WorkOnFile = $3E8
    ;; <HideDialog>.
    HideDialog = $3EC
    ;; <CallMfree>, again.
    CallMfree2 = $3F0
    ;; <CallFsetdta>.
    CallFsetdta = $3F4
    ;; <PutNameIntoPath>.
    PutNameIntoPath = $3F8
    ;; <CallFsfirst>.
    CallFsfirst = $3FC
    ;; <AskForNewName>.
    AskForNewName = $400
    ;; <AppendText>.
    AppendText = $404
    ;; <IsOutside>.
    IsOutside = $408
    ;; <ShowProgress>.
    ShowProgress = $40C
    ;; <CallDcreate>.
    CallDcreate = $410
    ;; <CallFsnext>.
    CallFsnext = $414
    ;; <CallDdelete>.
    CallDdelete = $418
    ;; <CallFrename>.
    CallFrename = $41C
    ;; <CallFdatime>.
    CallFdatime = $420
    ;; <PutPatternIntoPath>.
    PutPatternIntoPath = $424
    ;; <GetFormName>.
    GetFormName = $428
    ;; <GetDialogText>.
    GetDialogText = $42C
    ;; <JoinFileName>.
    JoinFileName = $430
    ;; <SplitPath>.
    SplitPath = $434
    ;; <ShowProgressObject>.
    ShowProgressObject = $438
    ;; <ShowDialogObject>.
    ShowDialogObject = $43C
    ;; <RedrawObject>.
    RedrawObject = $440
    ;; <ClearSelection>.
    ClearSelection = $444
    ;; <FormatWholeDisk>.
    FormatWholeDisk = $448
    ;; <CopyWholeDisk>.
    CopyWholeDisk = $44C
    ;; <AskXbios>, again.
    AskXbios2 = $450
    ;; <MoveBar>.
    MoveBar = $454
    ;; <TransferOrAsk>.
    TransferOrAsk = $458
    ;; <GetLarger>.
    GetLarger = $45C
    ;; <MarkBadCluster>.
    MarkBadCluster = $460
    ;; <MeasureDisk>.
    MeasureDisk = $464
    ;; <StartListing>.
    StartListing = $468
    ;; <CallDgetdrv>.
    CallDgetdrv = $46C
    ;; <TakeFolderRecord>.
    TakeFolderRecord = $470
    ;; <MakePath>.
    MakePath = $474
    ;; <FreeFiles>.
    FreeFiles = $478
    ;; <CompareTexts>.
    CompareTexts = $47C
    ;; <FindCharacter>.
    FindCharacter = $480
    ;; <CompareFiles>.
    CompareFiles = $484
    ;; <FindFirstCartridge>.
    FindFirstCartridge = $488
    ;; <TakeFileRecord>.
    TakeFileRecord = $48C
    ;; <FindNextCartridge>.
    FindNextCartridge = $490
    ;; <SortFiles>.
    SortFiles = $494
    ;; <FormatText>.
    FormatText = $498
    ;; <ShowAlertAndYield>.
    ShowAlertAndYield = $49C
    ;; <SendMessageAndYield>.
    SendMessageAndYield = $4A0
    ;; <FindWindowByOrder>.
    FindWindowByOrder = $4A4
    ;; <RefreshWindow>.
    RefreshWindow = $4A8
    ;; <ReadFolder>.
    ReadFolder = $4AC
    ;; <SelectWindow>.
    SelectWindow = $4B0
    ;; <MakeInfoLine>.
    MakeInfoLine = $4B4
    ;; <SetWindowFieldAndYield>.
    SetWindowFieldAndYield = $4B8
    ;; <GetWindowArea>.
    GetWindowArea = $4BC
    ;; <SendWindowMessage>.
    SendWindowMessage = $4C0
    ;; <RunDialogBox>.
    RunDialogBox = $4C4
    ;; <RefreshSameFolder>.
    RefreshSameFolder = $4C8
    ;; <WorkOnFiles>.
    WorkOnFiles = $4CC
    ;; <CanCopyTo>.
    CanCopyTo = $4D0
    ;; <GetObjectDetails>.
    GetObjectDetails = $4D4
    ;; <DoFileWork>.
    DoFileWork = $4D8
    ;; <FindInstalledItem>.
    FindInstalledItem = $4DC
    ;; <DropOnItem>.
    DropOnItem = $4E0
    ;; <CanUseDrive>.
    CanUseDrive = $4E4
    ;; <MakeFolderRecord>.
    MakeFolderRecord = $4E8
    ;; <CopyIntoPath>.
    CopyIntoPath = $4EC
    ;; <FreeFolderRecord>.
    FreeFolderRecord = $4F0
    ;; <DropDriveOnto>.
    DropDriveOnto = $4F4
    ;; <FindNextSelected>.
    FindNextSelected = $4F8
    ;; <RunDiskDialog>.
    RunDiskDialog = $4FC
    ;; <DropFilesOnIcon>.
    DropFilesOnIcon = $500
    ;; <DropIconsIntoWindow>.
    DropIconsIntoWindow = $504
    ;; <DropIconsOnIcon>.
    DropIconsOnIcon = $508
    ;; <PutTwoDigits>.
    PutTwoDigits = $50C
    ;; <PutDate>.
    PutDate = $510
    ;; <PutTime>.
    PutTime = $514
    ;; <GetDrawingArea>, again.
    GetDrawingArea2 = $518
    ;; <WriteFileLine>.
    WriteFileLine = $51C
    ;; <DrawLettersAt>, again.
    DrawLettersAt2 = $520
    ;; <HandleMessage>.
    HandleMessage = $524
    ;; <SetDialogState>.
    SetDialogState = $528
    ;; <CountForDialog>.
    CountForDialog = $52C
    ;; <PutFileDetails>.
    PutFileDetails = $530
    ;; <CallFattrib>.
    CallFattrib = $534
    ;; <ReadDiskLabel>.
    ReadDiskLabel = $538
    ;; <RunDialogWithOneButton>.
    RunDialogWithOneButton = $53C
    ;; <FindSelected>, again.
    FindSelected2 = $540
    ;; <SetNextResolution>.
    SetNextResolution = $544
    ;; <ToCapital>.
    ToCapital = $548
    ;; <FreeItemRecord>.
    FreeItemRecord = $54C
    ;; <CopyTextUpTo>.
    CopyTextUpTo = $550
    ;; <AddObjectAndYield>.
    AddObjectAndYield = $554
    ;; <GoToFolder>.
    GoToFolder = $558
    ;; <SetProgramToRunAndYield>.
    SetProgramToRunAndYield = $55C
    ;; <GrowFromIcon>.
    GrowFromIcon = $560
    ;; <PlaceFiles>.
    PlaceFiles = $564
    ;; <AlignPlace>.
    AlignPlace = $568
    ;; <GetPlaceInTree>.
    GetPlaceInTree = $56C
    ;; <GrowBoxAndYield>.
    GrowBoxAndYield = $570
    ;; <OpenWindowAndYield>.
    OpenWindowAndYield = $574
    ;; <CloseWindowAndYield>.
    CloseWindowAndYield = $578
    ;; <ShrinkBoxAndYield>.
    ShrinkBoxAndYield = $57C
    ;; <IsSameRectangle>, again.
    IsSameRectangle2 = $580
    ;; <FindTopWindow>.
    FindTopWindow = $584
    ;; <MakeTitle>.
    MakeTitle = $588
    ;; <PutWindowOnTop>.
    PutWindowOnTop = $58C
    ;; <SwitchScreen>.
    SwitchScreen = $590
    ;; <TypeFile>.
    TypeFile = $594
    ;; <SetProgram>.
    SetProgram = $598
    ;; <TakeWindow>.
    TakeWindow = $59C
    ;; <OpenPath>.
    OpenPath = $5A0
    ;; <ShowFolder>.
    ShowFolder = $5A4
    ;; <FreeWindow>.
    FreeWindow = $5A8
    ;; <TakePathApart>.
    TakePathApart = $5AC
    ;; <OpenListedFile>.
    OpenListedFile = $5B0
    ;; <GoToFolderInWindow>.
    GoToFolderInWindow = $5B4
    ;; <OpenDrive>.
    OpenDrive = $5B8
    ;; <ShowFileInfo>.
    ShowFileInfo = $5BC
    ;; <ShowDiskInfo>.
    ShowDiskInfo = $5C0
    ;; <GetIconName>.
    GetIconName = $5C4
    ;; <GetWindowFieldAndYield>.
    GetWindowFieldAndYield = $5C8
    ;; <ShrinkWindow>.
    ShrinkWindow = $5CC
    ;; <CloseFolderWindow>.
    CloseFolderWindow = $5D0
    ;; <GoUpInWindow>.
    GoUpInWindow = $5D4
    ;; <AskBios>, again.
    AskBios2 = $5D8
    ;; <FindFileName>.
    FindFileName = $5DC
    ;; <EnableMenuItemAndYield>.
    EnableMenuItemAndYield = $5E0
    ;; <EnableItems>.
    EnableItems = $5E4
    ;; <OpenSelected>.
    OpenSelected = $5E8
    ;; <ShowInfo>.
    ShowInfo = $5EC
    ;; <MakeNewFolder>.
    MakeNewFolder = $5F0
    ;; <CloseFolder>.
    CloseFolder = $5F4
    ;; <FormatDisk>.
    FormatDisk = $5F8
    ;; <CheckMenuItemAndYield>.
    CheckMenuItemAndYield = $5FC
    ;; <SetView>.
    SetView = $600
    ;; <InstallDrive>.
    InstallDrive = $604
    ;; <PlaceDesktopIcons>.
    PlaceDesktopIcons = $608
    ;; <InstallProgram>.
    InstallProgram = $60C
    ;; <HandleKey>.
    HandleKey = $610
    ;; <ChoosePreferences>.
    ChoosePreferences = $614
    ;; <KeepSettings>.
    KeepSettings = $618
    ;; <WriteDesktopFile>.
    WriteDesktopFile = $61C
    ;; <PrintGemScreen>.
    PrintGemScreen = $620
    ;; <ClickIcon>.
    ClickIcon = $624
    ;; <DragIcons>.
    DragIcons = $628
    ;; <DropIcons>.
    DropIcons = $62C
    ;; <ChooseFromFile>.
    ChooseFromFile = $630
    ;; <UpdateMenu>.
    UpdateMenu = $634
    ;; <RenewDisk>.
    RenewDisk = $638
    ;; <StartRainbow>.
    StartRainbow = $63C
    ;; <StopRainbow>.
    StopRainbow = $640
    ;; <ChooseFromView>.
    ChooseFromView = $644
    ;; <RefreshAllWindows>.
    RefreshAllWindows = $648
    ;; <ChooseFromOptions>.
    ChooseFromOptions = $64C
    ;; <SetMenuTitleAndYield>.
    SetMenuTitleAndYield = $650
    ;; <HandleMenu>.
    HandleMenu = $654
    ;; <ChangeWindowSize>.
    ChangeWindowSize = $658
    ;; <StepWindow>.
    StepWindow = $65C
    ;; <MoveSlider>.
    MoveSlider = $660
    ;; <SetClickSpeedAndYield>.
    SetClickSpeedAndYield = $664
    ;; <StartDesktopGlobals>.
    StartDesktopGlobals = $668
    ;; <LockScreenAndYield>.
    LockScreenAndYield = $66C
    ;; <FindWindowSizeAndYield>.
    FindWindowSizeAndYield = $670
    ;; <ReadDesktopFile>.
    ReadDesktopFile = $674
    ;; <LeaveGem>.
    LeaveGem = $678
    ;; <StartObjects>.
    StartObjects = $67C
    ;; <StartFolders>.
    StartFolders = $680
    ;; <ShowMenuBarAndYield>.
    ShowMenuBarAndYield = $684
    ;; <UseSettings>.
    UseSettings = $688
    ;; <HandleClick>.
    HandleClick = $68C
    ;; <SetStartDrive>.
    SetStartDrive = $690
    ;; <TakeWindowObject>.
    TakeWindowObject = $694
    ;; <CreateWindowAndYield>.
    CreateWindowAndYield = $698
    ;; <DeleteWindowAndYield>.
    DeleteWindowAndYield = $69C
    ;; <ReorderObjectAndYield>.
    ReorderObjectAndYield = $6A0
    ;; <PlanFiles>.
    PlanFiles = $6A4
    ;; <FindKindOfFile>.
    FindKindOfFile = $6A8
    ;; <CopyOnScreen>.
    CopyOnScreen = $6AC
    ;; <ScrollWindow>.
    ScrollWindow = $6B0
    ;; <MarkEvent>.
    MarkEvent = $6B4
    ;; <AwaitOne>.
    AwaitOne = $6B8
    ;; <FindProcess>.
    FindProcess = $6BC
    ;; <SetFirstVdiAddress>.
    SetFirstVdiAddress = $6C0
    ;; <CallVdi>, again.
    CallVdi2 = $6C4
    ;; <GetSecondVdiAddress>.
    GetSecondVdiAddress = $6C8
    ;; <AddPendingCall>.
    AddPendingCall = $6CC
    ;; <LockInterrupts>.
    LockInterrupts = $6D0
    ;; <UnlockInterrupts>.
    UnlockInterrupts = $6D4
    ;; <UseQueue>.
    UseQueue = $6D8
    ;; <AwaitLock>.
    AwaitLock = $6DC
    ;; <TakeTypedKey>.
    TakeTypedKey = $6E0
    ;; <FinishEvent>.
    FinishEvent = $6E4
    ;; <AddEvent>.
    AddEvent = $6E8
    ;; <MatchButtons>.
    MatchButtons = $6EC
    ;; <DropEvent>.
    DropEvent = $6F0
    ;; <MakeProcessMemory>.
    MakeProcessMemory = $6F4
    ;; <LoadProgramFile>.
    LoadProgramFile = $6F8
    ;; <StartProcess>.
    StartProcess = $6FC
    ;; <LoadCartridgeAccessories>.
    LoadCartridgeAccessories = $700
    ;; <CallDsetpath>.
    CallDsetpath = $704
    ;; <LoadAccessory>.
    LoadAccessory = $708
    ;; <PrepareProcess>.
    PrepareProcess = $70C
    ;; <SendMessage>.
    SendMessage = $710
    ;; <BuildBorders>.
    BuildBorders = $714
    ;; <GetWindowPlace>.
    GetWindowPlace = $718
    ;; <SplitRectangle>.
    SplitRectangle = $71C
    ;; <DragCorner>.
    DragCorner = $720
    ;; <WaitTicks>.
    WaitTicks = $724
    ;; <SendWhenReleased>.
    SendWhenReleased = $728
    ;; <HandleWindowClick>.
    HandleWindowClick = $72C
    ;; <TrackMenu>.
    TrackMenu = $730
    ;; <TellMousePlace>.
    TellMousePlace = $734
    ;; <TellButtons>.
    TellButtons = $738
    ;; <GiveTopWindowMouse>.
    GiveTopWindowMouse = $73C
    ;; <HandleBorderClick>.
    HandleBorderClick = $740
    ;; <HandleMenuBar>.
    HandleMenuBar = $744
    ;; <KeepMouseShape>.
    KeepMouseShape = $748
    ;; <CallVdiWithWord>, again.
    CallVdiWithWord2 = $74C
    ;; <RestoreMouseShape>.
    RestoreMouseShape = $750
    ;; <GiveMouse>.
    GiveMouse = $754
    ;; <SaveContext>.
    SaveContext = $758
    ;; <AppendProcess>.
    AppendProcess = $75C
    ;; <RunPendingCalls>.
    RunPendingCalls = $760
    ;; <ReadKeyboard>.
    ReadKeyboard = $764
    ;; <RestoreContext>.
    RestoreContext = $768
    ;; <StartEvent>.
    StartEvent = $76C
    ;; <AwaitEvents>.
    AwaitEvents = $770
    ;; <TakeEvent>.
    TakeEvent = $774
    ;; <TellMouse>.
    TellMouse = $778
    ;; <TestPlace>.
    TestPlace = $77C
    ;; <CancelEvents>.
    CancelEvents = $780
    ;; <AnswerEvent>.
    AnswerEvent = $784
    ;; <TryLock>.
    TryLock = $788
    ;; <ParseAlertPart>.
    ParseAlertPart = $78C
    ;; <SetObjectPlace>.
    SetObjectPlace = $790
    ;; <ParseAlert>.
    ParseAlert = $794
    ;; <LayOutAlert>.
    LayOutAlert = $798
    ;; <SaveUnderDialog>.
    SaveUnderDialog = $79C
    ;; <RestoreUnderDialog>.
    RestoreUnderDialog = $7A0
    ;; <FindField>.
    FindField = $7A4
    ;; <GetObjectState>.
    GetObjectState = $7A8
    ;; <TakeMouse>.
    TakeMouse = $7AC
    ;; <DropKeys>.
    DropKeys = $7B0
    ;; <GrowBox>.
    GrowBox = $7B4
    ;; <ShrinkBox>.
    ShrinkBox = $7B8
    ;; <DrawDesktop>.
    DrawDesktop = $7BC
    ;; <RedrawWindows>.
    RedrawWindows = $7C0
    ;; <FindSystemText>.
    FindSystemText = $7C4
    ;; <ShowLines>.
    ShowLines = $7C8
    ;; <FindPathEnd>.
    FindPathEnd = $7CC
    ;; <ShowSelectorFolder>.
    ShowSelectorFolder = $7D0
    ;; <CallDgetpath>.
    CallDgetpath = $7D4
    ;; <GetMousePlace>, again.
    GetMousePlace2 = $7D8
    ;; <ReadSelectorFolder>.
    ReadSelectorFolder = $7DC
    ;; <SetSelectorText>.
    SetSelectorText = $7E0
    ;; <SortNames>.
    SortNames = $7E4
    ;; <DisableInterrupts>.
    DisableInterrupts = $7E8
    ;; <TakeGemTrap>.
    TakeGemTrap = $7EC
    ;; <EnableInterrupts>.
    EnableInterrupts = $7F0
    ;; <StartScreenManager>.
    StartScreenManager = $7F4
    ;; <CopyResources>.
    CopyResources = $7F8
    ;; <LoadAccessories>.
    LoadAccessories = $7FC
    ;; <ReadStartSettings>.
    ReadStartSettings = $800
    ;; <OpenGemScreen>.
    OpenGemScreen = $804
    ;; <ConvertPicture>.
    ConvertPicture = $808
    ;; <TakeErrorRoutine>.
    TakeErrorRoutine = $80C
    ;; <SwitchToGraphics>.
    SwitchToGraphics = $810
    ;; <SetVdiRoutine>.
    SetVdiRoutine = $814
    ;; <StartWindows>.
    StartWindows = $818
    ;; <RunShell>.
    RunShell = $81C
    ;; <FreeResources>.
    FreeResources = $820
    ;; <FreeMenuSave>.
    FreeMenuSave = $824
    ;; <GiveBackErrorRoutine>.
    GiveBackErrorRoutine = $828
    ;; <FreeAccessories>.
    FreeAccessories = $82C
    ;; <CloseGemScreen>.
    CloseGemScreen = $830
    ;; <GiveBackGemTrap>.
    GiveBackGemTrap = $834
    ;; <GiveKey>.
    GiveKey = $838
    ;; <CountClickTime>.
    CountClickTime = $83C
    ;; <DrawPointerAt>.
    DrawPointerAt = $840
    ;; <MatchPlace>.
    MatchPlace = $844
    ;; <GetObjectArea>, again.
    GetObjectArea2 = $848
    ;; <CopyUnderMenu>.
    CopyUnderMenu = $84C
    ;; <SetMousePlace>.
    SetMousePlace = $850
    ;; <GetMouseButtons>.
    GetMouseButtons = $854
    ;; <ChangeSelected>.
    ChangeSelected = $858
    ;; <OpenMenu>.
    OpenMenu = $85C
    ;; <DrawStraightLine>, again.
    DrawStraightLine2 = $860
    ;; <SetProcessName>.
    SetProcessName = $864
    ;; <GetCharacterArea>.
    GetCharacterArea = $868
    ;; <IsInRanges>.
    IsInRanges = $86C
    ;; <FindPlace>.
    FindPlace = $870
    ;; <FillTemplate>, again.
    FillTemplate2 = $874
    ;; <GetTypedPart>.
    GetTypedPart = $878
    ;; <DrawFieldPart>.
    DrawFieldPart = $87C
    ;; <DeleteCharacter>.
    DeleteCharacter = $880
    ;; <IsAllowed>.
    IsAllowed = $884
    ;; <InsertCharacter>.
    InsertCharacter = $888
    ;; <FindInTemplate>.
    FindInTemplate = $88C
    ;; <IsProcess>.
    IsProcess = $890
    ;; <TakeProcessRecord>.
    TakeProcessRecord = $894
    ;; <PushStart>.
    PushStart = $898
    ;; <MoveQueueBytes>.
    MoveQueueBytes = $89C
    ;; <AttachResource>.
    AttachResource = $8A0
    ;; <FitResource>.
    FitResource = $8A4
    ;; <ScaleCoordinate>.
    ScaleCoordinate = $8A8
    ;; <GetResourceAddress>.
    GetResourceAddress = $8AC
    ;; <GetTableEntry>.
    GetTableEntry = $8B0
    ;; <FixPlace>.
    FixPlace = $8B4
    ;; <FixOne>.
    FixOne = $8B8
    ;; <ChooseOwner>.
    ChooseOwner = $8BC
    ;; <CallFseek>.
    CallFseek = $8C0
    ;; <FixTrees>.
    FixTrees = $8C4
    ;; <FixTexts>.
    FixTexts = $8C8
    ;; <FixKind>.
    FixKind = $8CC
    ;; <FixObjects>.
    FixObjects = $8D0
    ;; <ReadResource>.
    ReadResource = $8D4
    ;; <TakeTrapAndErrors>.
    TakeTrapAndErrors = $8D8
    ;; <SetScreenKind>.
    SetScreenKind = $8DC
    ;; <MakeMenuSave>.
    MakeMenuSave = $8E0
    ;; <ForceMouse>.
    ForceMouse = $8E4
    ;; <HideMouse>, again.
    HideMouse3 = $8E8
    ;; <DrawTitleObject>.
    DrawTitleObject = $8EC
    ;; <TryFile>.
    TryFile = $8F0
    ;; <FindPathEntry>.
    FindPathEntry = $8F4
    ;; <SwitchToText>.
    SwitchToText = $8F8
    ;; <RunCartridgeProgram>.
    RunCartridgeProgram = $8FC
    ;; <RunDesktop>.
    RunDesktop = $900
    ;; <RunProgramNow>.
    RunProgramNow = $904
    ;; <FindWindowPlace>.
    FindWindowPlace = $908
    ;; <AppendObject>.
    AppendObject = $90C
    ;; <PlaceBorder>.
    PlaceBorder = $910
    ;; <DrawInWindow>.
    DrawInWindow = $914
    ;; <DrawWindow>.
    DrawWindow = $918
    ;; <PlaceInBar>.
    PlaceInBar = $91C
    ;; <PlaceSlider>.
    PlaceSlider = $920
    ;; <ClearTree>.
    ClearTree = $924
    ;; <BuildBar>.
    BuildBar = $928
    ;; <UnitePieces>.
    UnitePieces = $92C
    ;; <CutAtLeft>.
    CutAtLeft = $930
    ;; <SendRedraw>.
    SendRedraw = $934
    ;; <SetWindowPlace>.
    SetWindowPlace = $938
    ;; <VisitObjects>, again.
    VisitObjects2 = $93C
    ;; <MoveOnScreen>.
    MoveOnScreen = $940
    ;; <TakePiece>.
    TakePiece = $944
    ;; <StartWindowRecord>.
    StartWindowRecord = $948
    ;; <ChangeWindow>.
    ChangeWindow = $94C
    ;; <ShowWindow>.
    ShowWindow = $950
    ;; <GetNextPiece>.
    GetNextPiece = $954
    ;; <GetMenuMemory>.
    GetMenuMemory = $958
    ;; <SetWindowText>.
    SetWindowText = $95C
    ;; <GiveUpLock>.
    GiveUpLock = $960
    ;; <MakePiece>.
    MakePiece = $964
    ;; <SplitPiece>.
    SplitPiece = $968
    ;; <NextCartridgeProgram>.
    NextCartridgeProgram = $96C
.endenum
.endif

;; Calls a routine of the AES or the Desktop, with its arguments on the stack: through <GemCalls>, or from TOS 1.06 on
;; with `jsr`.
;; Parameters:
;; - name = the routine, a member of <GemCall>
;; - entry = the member whose entry the call uses from TOS 1.02 on, when that isn't the routine's first
.macro CallGem name, entry
    .if TOS_VERSION >= $106
        jsr [name]
    .elseif TOS_VERSION < $102
        .dbyt $F000 | GemCall::name
    .else
        .ifblank entry
            .dbyt $F000 | GemCall::name
        .else
            .dbyt $F000 | GemCall::entry
        .endif
    .endif
.endmacro

;; <CallGem> for a routine that was compiled together with the caller, which TOS 1.06 and later call with `bsr`.
;; Parameters:
;; - name = the routine, a member of <GemCall>
;; - entry = the member whose entry the call uses from TOS 1.02 on, when that isn't the routine's first
.macro CallNear name, entry
    .if TOS_VERSION >= $106
        bsr.w name
    .elseif TOS_VERSION < $102
        .dbyt $F000 | GemCall::name
    .else
        .ifblank entry
            .dbyt $F000 | GemCall::name
        .else
            .dbyt $F000 | GemCall::entry
        .endif
    .endif
.endmacro

;; <CallNear> for a routine that is at most 128 bytes away, whose `bsr` is a word shorter.
;; Parameters:
;; - name = the routine, a member of <GemCall>
.macro CallNearest name
    .if TOS_VERSION >= $106
        bsr name
    .else
        .dbyt $F000 | GemCall::name
    .endif
.endmacro

;; A branch over <CallGem> and its kind: a word longer from TOS 1.06 on, whose calls make the way too long for a byte.
;; Parameters:
;; - branch = the instruction, such as `bne`
;; - target = the label to branch to
.macro BranchOver branch, target
    .if TOS_VERSION >= $106
        branch.w target
    .else
        branch target
    .endif
.endmacro

;; Ends a routine that started with `link a6`: skips the long that was kept free for the calls' last arguments, takes
;; back the registers, and returns. With 0 it only gives up the frame and returns.
;; Parameters:
;; - registers = the registers to take back, from <SAVED_D3> to <SAVED_A5>, or 0
.macro ReturnGem registers
    .if TOS_VERSION >= $106
        .if (registers) != 0
            tst.l [a7]+
            movem.l [a7]+,#(registers) << 2
        .endif
        unlk a6
        rts
    .else
        .dbyt $F001 | (registers)
    .endif
.endmacro

;; Takes arguments off the stack: `adda.l`, or from TOS 2.05 on `adda.w`, which is a word shorter.
;; Parameters:
;; - count = their bytes
.macro DropArguments count
    .if TOS_VERSION >= $200
        adda.w #count,a7
    .else
        adda.l #count,a7
    .endif
.endmacro

;; Calls a routine as <CallGem> does, but in TOS 1.00 with `bsr.w`.
;; Parameters:
;; - name = the routine, a member of <GemCall>
.macro CallDirectly name
    .if TOS_VERSION < $102
        bsr.w name
    .else
        CallGem name
    .endif
.endmacro

;; Takes arguments off the stack where TOS 1.04 has an `adda.w` already, and TOS 1.00 and 1.02 the `adda.l` of
;; <DropArguments>.
;; Parameters:
;; - count = their bytes
.macro DropFewArguments count
    .if TOS_VERSION >= $104
        adda.w #count,a7
    .else
        adda.l #count,a7
    .endif
.endmacro

;; Adds an offset to an address: `adda.l`, or from TOS 2.05 on `adda.w`, which is a word shorter.
;; Parameters:
;; - offset = the offset
;; - register = the address register
.macro AddOffset offset, register
    .if TOS_VERSION >= $200
        adda.w #offset,register
    .else
        adda.l #offset,register
    .endif
.endmacro

;; Loads an offset into an address register: `movea.l`, or from TOS 2.05 on `movea.w`, which is a word shorter.
;; Parameters:
;; - offset = the offset
;; - register = the address register
.macro LoadOffset offset, register
    .if TOS_VERSION >= $200
        movea.w #offset,register
    .else
        movea.l #offset,register
    .endif
.endmacro
