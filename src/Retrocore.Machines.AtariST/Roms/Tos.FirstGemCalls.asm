; retrocore: style=strict
;; TOS 1.00: THE NUMBERS OF GEM'S CALLS
;;
;; <GemCall> for TOS 1.00, whose table <GemCalls> has another order than those of the later versions.

;; The routines that <CallGem> calls through <GemCalls>, by the places of their entries in it, as distances from its
;; start. Each has one entry only.
.enum GemCall
    ;; <CallVdiWithWord>.
    CallVdiWithWord = $000
    ;; <FillWithPattern>.
    FillWithPattern = $004
    ;; <FitText>.
    FitText = $008
    ;; <CopyRectangle>.
    CopyRectangle = $00C
    ;; <PlaceText>.
    PlaceText = $010
    ;; <DrawLettersAt>.
    DrawLettersAt = $014
    ;; <CopyPixels>.
    CopyPixels = $018
    ;; <FillArea>.
    FillArea = $01C
    ;; <SetColors>.
    SetColors = $020
    ;; <DrawTextIn>.
    DrawTextIn = $024
    ;; <MakeRectangle>.
    MakeRectangle = $028
    ;; <HideMouse>.
    HideMouse = $02C
    ;; <ShrinkRectangle>.
    ShrinkRectangle = $030
    ;; <DrawEdge>.
    DrawEdge = $034
    ;; <ShowMouse>.
    ShowMouse = $038
    ;; <SplitRectangle>.
    SplitRectangle = $03C
    ;; <VdiClip>.
    VdiClip = $040
    ;; <DrawDottedLines>.
    DrawDottedLines = $044
    ;; <VdiPolyline>.
    VdiPolyline = $048
    ;; <RunVdiCall>.
    RunVdiCall = $04C
    ;; <SetOutlinePoints>.
    SetOutlinePoints = $050
    ;; <SetForm>.
    SetForm = $054
    ;; <VdiCopyOpaque>.
    VdiCopyOpaque = $058
    ;; <VdiCopyTransparent>.
    VdiCopyTransparent = $05C
    ;; <VdiConvertForm>.
    VdiConvertForm = $060
    ;; <CallVdi>.
    CallVdi = $064
    ;; <VdiTextHeight>.
    VdiTextHeight = $068
    ;; <VdiLineWidth>.
    VdiLineWidth = $06C
    ;; <VdiFill>.
    VdiFill = $070
    ;; <GetFontWidth>.
    GetFontWidth = $074
    ;; <GetFontHeight>.
    GetFontHeight = $078
    ;; <TextToWords>.
    TextToWords = $07C
    ;; <GetSmaller>.
    GetSmaller = $080
    ;; <FindObjectAndYield>.
    FindObjectAndYield = $084
    ;; <IsOnIcon>.
    IsOnIcon = $088
    ;; <WaitForEventsAndYield>.
    WaitForEventsAndYield = $08C
    ;; <PlaceInGrid>.
    PlaceInGrid = $090
    ;; <RedrawPlace>.
    RedrawPlace = $094
    ;; <SetMouseShapeAndYield>.
    SetMouseShapeAndYield = $098
    ;; <DrawOutline>.
    DrawOutline = $09C
    ;; <DrawOutlines>.
    DrawOutlines = $0A0
    ;; <IsButtonHeld>.
    IsButtonHeld = $0A4
    ;; <FindAreaOfPoints>.
    FindAreaOfPoints = $0A8
    ;; <MakePlacesRelative>.
    MakePlacesRelative = $0AC
    ;; <SetDrawingArea>.
    SetDrawingArea = $0B0
    ;; <ReadMouseStateAndYield>.
    ReadMouseStateAndYield = $0B4
    ;; <KeepInRectangle>.
    KeepInRectangle = $0B8
    ;; <HoldOutlines>.
    HoldOutlines = $0BC
    ;; <FindWindowAtAndYield>.
    FindWindowAtAndYield = $0C0
    ;; <FindDesktopWindow>.
    FindDesktopWindow = $0C4
    ;; <FindIconAt>.
    FindIconAt = $0C8
    ;; <SetIconState>.
    SetIconState = $0CC
    ;; <FindItemOfObject>.
    FindItemOfObject = $0D0
    ;; <IntersectRectangles>.
    IntersectRectangles = $0D4
    ;; <ChangeObjectAndYield>.
    ChangeObjectAndYield = $0D8
    ;; <UniteRectangles>.
    UniteRectangles = $0DC
    ;; <SetIconsInArea>.
    SetIconsInArea = $0E0
    ;; <DragRubberBoxAndYield>.
    DragRubberBoxAndYield = $0E4
    ;; <CollectIconPlaces>.
    CollectIconPlaces = $0E8
    ;; <DragOutlines>.
    DragOutlines = $0EC
    ;; <MoveDesktopIcons>.
    MoveDesktopIcons = $0F0
    ;; <WaitForButtonAndYield>.
    WaitForButtonAndYield = $0F4
    ;; <ReadHexDigit>.
    ReadHexDigit = $0F8
    ;; <MakeHexDigit>.
    MakeHexDigit = $0FC
    ;; <ReadHexNumber>.
    ReadHexNumber = $100
    ;; <ReadNameAt>.
    ReadNameAt = $104
    ;; <FindResourceAndYield>.
    FindResourceAndYield = $108
    ;; <CopyBytesDown>.
    CopyBytesDown = $10C
    ;; <ConvertPicture>.
    ConvertPicture = $110
    ;; <CopyTextToEnd>.
    CopyTextToEnd = $114
    ;; <CallFopen>.
    CallFopen = $118
    ;; <CallFcreate>.
    CallFcreate = $11C
    ;; <ChooseResource>.
    ChooseResource = $120
    ;; <CopyCountedBytes>.
    CopyCountedBytes = $124
    ;; <GetLarger>.
    GetLarger = $128
    ;; <CallMalloc>.
    CallMalloc = $12C
    ;; <CopyWordsDown>.
    CopyWordsDown = $130
    ;; <ConvertStoredPicture>.
    ConvertStoredPicture = $134
    ;; <GetDesktopTextAndYield>.
    GetDesktopTextAndYield = $138
    ;; <ReadDrives>.
    ReadDrives = $13C
    ;; <OpenSettingsFile>.
    OpenSettingsFile = $140
    ;; <CallFread>.
    CallFread = $144
    ;; <CallFclose>.
    CallFclose = $148
    ;; <FindCartridgePrograms>.
    FindCartridgePrograms = $14C
    ;; <TakeItemRecord>.
    TakeItemRecord = $150
    ;; <ReadInstalledItem>.
    ReadInstalledItem = $154
    ;; <LoadIconPictures>.
    LoadIconPictures = $158
    ;; <FillMemory>.
    FillMemory = $15C
    ;; <WriteHexNumber>.
    WriteHexNumber = $160
    ;; <ReverseItems>.
    ReverseItems = $164
    ;; <WriteName>.
    WriteName = $168
    ;; <PutDesktopTextAndYield>.
    PutDesktopTextAndYield = $16C
    ;; <GoToStartFolder>.
    GoToStartFolder = $170
    ;; <CheckGemdosAnswer>.
    CheckGemdosAnswer = $174
    ;; <GoBackToFolder>.
    GoBackToFolder = $178
    ;; <CallFwrite>.
    CallFwrite = $17C
    ;; <FindTopWindow>.
    FindTopWindow = $180
    ;; <RefreshSameFolder>.
    RefreshSameFolder = $184
    ;; <CallDgetdrv>.
    CallDgetdrv = $188
    ;; <CallDgetpath>.
    CallDgetpath = $18C
    ;; <SetStartDrive>.
    SetStartDrive = $190
    ;; <CallDsetpath>.
    CallDsetpath = $194
    ;; <CallDsetdrv>.
    CallDsetdrv = $198
    ;; <SetWindowObject>.
    SetWindowObject = $19C
    ;; <AskXbios>.
    AskXbios = $1A0
    ;; <TakeItem>.
    TakeItem = $1A4
    ;; <KeepDriveBits>.
    KeepDriveBits = $1A8
    ;; <FitsPattern>.
    FitsPattern = $1AC
    ;; <CenterDialogAndYield>.
    CenterDialogAndYield = $1B0
    ;; <DrawObjectsAndYield>.
    DrawObjectsAndYield = $1B4
    ;; <ShowBusy>.
    ShowBusy = $1B8
    ;; <RedrawDialog>.
    RedrawDialog = $1BC
    ;; <ShowDialog>.
    ShowDialog = $1C0
    ;; <RunDialogAndYield>.
    RunDialogAndYield = $1C4
    ;; <ChangeObject>.
    ChangeObject = $1C8
    ;; <PrepareDialogAndYield>.
    PrepareDialogAndYield = $1CC
    ;; <FindObjectPlaceAndYield>.
    FindObjectPlaceAndYield = $1D0
    ;; <AppendText>.
    AppendText = $1D4
    ;; <SplitFileName>.
    SplitFileName = $1D8
    ;; <ShowGemdosErrorAndYield>.
    ShowGemdosErrorAndYield = $1DC
    ;; <CallFdelete>.
    CallFdelete = $1E0
    ;; <GetFormName>.
    GetFormName = $1E4
    ;; <SetDialogText>.
    SetDialogText = $1E8
    ;; <ShowNameConflict>.
    ShowNameConflict = $1EC
    ;; <TakeSelection>.
    TakeSelection = $1F0
    ;; <GetDialogText>.
    GetDialogText = $1F4
    ;; <IsSameText>.
    IsSameText = $1F8
    ;; <JoinFileName>.
    JoinFileName = $1FC
    ;; <PutPatternIntoPath>.
    PutPatternIntoPath = $200
    ;; <PutNameIntoPath>.
    PutNameIntoPath = $204
    ;; <ShowDesktopAlert>.
    ShowDesktopAlert = $208
    ;; <DeleteOneFile>.
    DeleteOneFile = $20C
    ;; <CallFdatime>.
    CallFdatime = $210
    ;; <CallFsetdta>.
    CallFsetdta = $214
    ;; <CallFsfirst>.
    CallFsfirst = $218
    ;; <CallDdelete>.
    CallDdelete = $21C
    ;; <FormatText>.
    FormatText = $220
    ;; <ShowDialogObject>.
    ShowDialogObject = $224
    ;; <LeaveFolder>.
    LeaveFolder = $228
    ;; <PutFolderIntoPath>.
    PutFolderIntoPath = $22C
    ;; <CallDcreate>.
    CallDcreate = $230
    ;; <CopyFile>.
    CopyFile = $234
    ;; <CallFsnext>.
    CallFsnext = $238
    ;; <MeasureText>.
    MeasureText = $23C
    ;; <CutNextPart>.
    CutNextPart = $240
    ;; <MeasureFreeMemory>.
    MeasureFreeMemory = $244
    ;; <WorkOnFolder>.
    WorkOnFolder = $248
    ;; <CallMfree>.
    CallMfree = $24C
    ;; <HideDialog>.
    HideDialog = $250
    ;; <StartFileRecords>.
    StartFileRecords = $254
    ;; <StartFolderRecords>.
    StartFolderRecords = $258
    ;; <FindRecordBefore>.
    FindRecordBefore = $25C
    ;; <FreeFiles>.
    FreeFiles = $260
    ;; <TakeFolderRecord>.
    TakeFolderRecord = $264
    ;; <MakePath>.
    MakePath = $268
    ;; <FreeFolderRecord>.
    FreeFolderRecord = $26C
    ;; <CompareTexts>.
    CompareTexts = $270
    ;; <FindCharacter>.
    FindCharacter = $274
    ;; <CompareFiles>.
    CompareFiles = $278
    ;; <CompareFoldersFirst>.
    CompareFoldersFirst = $27C
    ;; <FindFirstCartridge>.
    FindFirstCartridge = $280
    ;; <TakeFileRecord>.
    TakeFileRecord = $284
    ;; <FindNextCartridge>.
    FindNextCartridge = $288
    ;; <FreeFileRecord>.
    FreeFileRecord = $28C
    ;; <SortFiles>.
    SortFiles = $290
    ;; <ShowAlertAndYield>.
    ShowAlertAndYield = $294
    ;; <SendMessageAndYield>.
    SendMessageAndYield = $298
    ;; <FindWindowByOrder>.
    FindWindowByOrder = $29C
    ;; <ReadFolder>.
    ReadFolder = $2A0
    ;; <SelectWindow>.
    SelectWindow = $2A4
    ;; <MakeInfoLine>.
    MakeInfoLine = $2A8
    ;; <SetWindowFieldAndYield>.
    SetWindowFieldAndYield = $2AC
    ;; <GetWindowArea>.
    GetWindowArea = $2B0
    ;; <SendWindowMessage>.
    SendWindowMessage = $2B4
    ;; <CanCopyTo>.
    CanCopyTo = $2B8
    ;; <WorkOnFiles>.
    WorkOnFiles = $2BC
    ;; <GetObjectDetails>.
    GetObjectDetails = $2C0
    ;; <DoFileWork>.
    DoFileWork = $2C4
    ;; <CopyIntoPath>.
    CopyIntoPath = $2C8
    ;; <ClearSelection>.
    ClearSelection = $2CC
    ;; <FindInstalledItem>.
    FindInstalledItem = $2D0
    ;; <DropOnItem>.
    DropOnItem = $2D4
    ;; <MakeFolderRecord>.
    MakeFolderRecord = $2D8
    ;; <FreeFolder>.
    FreeFolder = $2DC
    ;; <DropDriveOnto>.
    DropDriveOnto = $2E0
    ;; <FindNextSelected>.
    FindNextSelected = $2E4
    ;; <GetProgramName>.
    GetProgramName = $2E8
    ;; <KeepProgramToRun>.
    KeepProgramToRun = $2EC
    ;; <SetProgram>.
    SetProgram = $2F0
    ;; <DropFilesOnWindow>.
    DropFilesOnWindow = $2F4
    ;; <DropFilesOnIcon>.
    DropFilesOnIcon = $2F8
    ;; <DropIconsIntoWindow>.
    DropIconsIntoWindow = $2FC
    ;; <DropIconsOnIcon>.
    DropIconsOnIcon = $300
    ;; <FreeResourceAndYield>.
    FreeResourceAndYield = $304
    ;; <CloseAccessories>.
    CloseAccessories = $308
    ;; <PassMessage>.
    PassMessage = $30C
    ;; <LetOthersRun>.
    LetOthersRun = $310
    ;; <GiveWay>.
    GiveWay = $314
    ;; <WaitForEvents>.
    WaitForEvents = $318
    ;; <WaitForButton>.
    WaitForButton = $31C
    ;; <SetClickSpeed>.
    SetClickSpeed = $320
    ;; <RunDialog>.
    RunDialog = $324
    ;; <PrepareDialog>.
    PrepareDialog = $328
    ;; <ShowAlert>.
    ShowAlert = $32C
    ;; <ShowGemdosError>.
    ShowGemdosError = $330
    ;; <CenterDialog>.
    CenterDialog = $334
    ;; <FindResource>.
    FindResource = $338
    ;; <SetMouseShape>.
    SetMouseShape = $33C
    ;; <DragRubberBox>.
    DragRubberBox = $340
    ;; <ReadMouseState>.
    ReadMouseState = $344
    ;; <GrowBox>.
    GrowBox = $348
    ;; <ShrinkBox>.
    ShrinkBox = $34C
    ;; <ChangeObjectState>.
    ChangeObjectState = $350
    ;; <ShowMenuBar>.
    ShowMenuBar = $354
    ;; <FindObjectPlace>.
    FindObjectPlace = $358
    ;; <ReorderObject>.
    ReorderObject = $35C
    ;; <FindObject>.
    FindObject = $360
    ;; <AddObject>.
    AddObject = $364
    ;; <DrawObjects>.
    DrawObjects = $368
    ;; <FreeResource>.
    FreeResource = $36C
    ;; <SetProgramToRun>.
    SetProgramToRun = $370
    ;; <GetDesktopText>.
    GetDesktopText = $374
    ;; <PutDesktopText>.
    PutDesktopText = $378
    ;; <CloseWindow>.
    CloseWindow = $37C
    ;; <DeleteWindow>.
    DeleteWindow = $380
    ;; <FindWindowAt>.
    FindWindowAt = $384
    ;; <LockScreen>.
    LockScreen = $388
    ;; <CreateWindow>.
    CreateWindow = $38C
    ;; <OpenWindow>.
    OpenWindow = $390
    ;; <GetWindowField>.
    GetWindowField = $394
    ;; <SetWindowField>.
    SetWindowField = $398
    ;; <FindWindowSize>.
    FindWindowSize = $39C
    ;; <PutTwoDigits>.
    PutTwoDigits = $3A0
    ;; <PutDate>.
    PutDate = $3A4
    ;; <PutTime>.
    PutTime = $3A8
    ;; <WriteFileLine>.
    WriteFileLine = $3AC
    ;; <GetDrawingArea>.
    GetDrawingArea = $3B0
    ;; <DrawFileText>.
    DrawFileText = $3B4
    ;; <RunDialogBox>.
    RunDialogBox = $3B8
    ;; <PutIntoDialog>.
    PutIntoDialog = $3BC
    ;; <PutFileDetails>.
    PutFileDetails = $3C0
    ;; <SetDialogState>.
    SetDialogState = $3C4
    ;; <CallFrename>.
    CallFrename = $3C8
    ;; <CallFattrib>.
    CallFattrib = $3CC
    ;; <CountForDialog>.
    CountForDialog = $3D0
    ;; <RunDialogWithOneButton>.
    RunDialogWithOneButton = $3D4
    ;; <MeasureDisk>.
    MeasureDisk = $3D8
    ;; <ReadDiskLabel>.
    ReadDiskLabel = $3DC
    ;; <FindSelected>.
    FindSelected = $3E0
    ;; <SetNextResolution>.
    SetNextResolution = $3E4
    ;; <ToCapital>.
    ToCapital = $3E8
    ;; <FreeItemRecord>.
    FreeItemRecord = $3EC
    ;; <AddObjectAndYield>.
    AddObjectAndYield = $3F0
    ;; <SetProgramWithBusyShape>.
    SetProgramWithBusyShape = $3F4
    ;; <GrowFromIcon>.
    GrowFromIcon = $3F8
    ;; <SetProgramToRunAndYield>.
    SetProgramToRunAndYield = $3FC
    ;; <CopyText>.
    CopyText = $400
    ;; <PlaceFiles>.
    PlaceFiles = $404
    ;; <AlignPlace>.
    AlignPlace = $408
    ;; <GetPlaceInTree>.
    GetPlaceInTree = $40C
    ;; <GrowBoxAndYield>.
    GrowBoxAndYield = $410
    ;; <OpenWindowAndYield>.
    OpenWindowAndYield = $414
    ;; <CloseWindowAndYield>.
    CloseWindowAndYield = $418
    ;; <ShrinkBoxAndYield>.
    ShrinkBoxAndYield = $41C
    ;; <IsSameRectangle>.
    IsSameRectangle = $420
    ;; <MakeTitle>.
    MakeTitle = $424
    ;; <PutWindowOnTop>.
    PutWindowOnTop = $428
    ;; <OpenPath>.
    OpenPath = $42C
    ;; <AskForParameters>.
    AskForParameters = $430
    ;; <TakeWindow>.
    TakeWindow = $434
    ;; <CanUseDrive>.
    CanUseDrive = $438
    ;; <ShowFolder>.
    ShowFolder = $43C
    ;; <FreeWindow>.
    FreeWindow = $440
    ;; <TakePathApart>.
    TakePathApart = $444
    ;; <OpenListedFile>.
    OpenListedFile = $448
    ;; <GoToFolderInWindow>.
    GoToFolderInWindow = $44C
    ;; <OpenDrive>.
    OpenDrive = $450
    ;; <ShowFileInfo>.
    ShowFileInfo = $454
    ;; <ShowFolderInfo>.
    ShowFolderInfo = $458
    ;; <ShowDiskInfo>.
    ShowDiskInfo = $45C
    ;; <GetIconName>.
    GetIconName = $460
    ;; <ShrinkWindow>.
    ShrinkWindow = $464
    ;; <CloseFolderWindow>.
    CloseFolderWindow = $468
    ;; <GoUpInWindow>.
    GoUpInWindow = $46C
    ;; <AskBios>.
    AskBios = $470
    ;; <ShowErrorAlert>.
    ShowErrorAlert = $474
    ;; <FindFileOfObject>.
    FindFileOfObject = $478
    ;; <EnableMenuItemAndYield>.
    EnableMenuItemAndYield = $47C
    ;; <EnableItems>.
    EnableItems = $480
    ;; <OpenSelected>.
    OpenSelected = $484
    ;; <ShowInfo>.
    ShowInfo = $488
    ;; <MakeNewFolder>.
    MakeNewFolder = $48C
    ;; <CloseFolder>.
    CloseFolder = $490
    ;; <FormatDisk>.
    FormatDisk = $494
    ;; <CheckMenuItemAndYield>.
    CheckMenuItemAndYield = $498
    ;; <SetView>.
    SetView = $49C
    ;; <InstallDrive>.
    InstallDrive = $4A0
    ;; <PlaceDesktopIcons>.
    PlaceDesktopIcons = $4A4
    ;; <InstallProgram>.
    InstallProgram = $4A8
    ;; <PlaceAllFiles>.
    PlaceAllFiles = $4AC
    ;; <RefreshAllWindows>.
    RefreshAllWindows = $4B0
    ;; <ChoosePreferences>.
    ChoosePreferences = $4B4
    ;; <KeepSettings>.
    KeepSettings = $4B8
    ;; <WriteDesktopFile>.
    WriteDesktopFile = $4BC
    ;; <PrintGemScreen>.
    PrintGemScreen = $4C0
    ;; <ClickIcon>.
    ClickIcon = $4C4
    ;; <DragIcons>.
    DragIcons = $4C8
    ;; <DropIcons>.
    DropIcons = $4CC
    ;; <ChooseFromFile>.
    ChooseFromFile = $4D0
    ;; <UpdateMenu>.
    UpdateMenu = $4D4
    ;; <ChooseFromDesk>.
    ChooseFromDesk = $4D8
    ;; <ChooseFromView>.
    ChooseFromView = $4DC
    ;; <SortWindows>.
    SortWindows = $4E0
    ;; <ChooseFromOptions>.
    ChooseFromOptions = $4E4
    ;; <SetMenuTitleAndYield>.
    SetMenuTitleAndYield = $4E8
    ;; <HandleMenu>.
    HandleMenu = $4EC
    ;; <ChangeWindowSize>.
    ChangeWindowSize = $4F0
    ;; <StepWindow>.
    StepWindow = $4F4
    ;; <MoveSlider>.
    MoveSlider = $4F8
    ;; <SetClickSpeedAndYield>.
    SetClickSpeedAndYield = $4FC
    ;; <StartDesktopGlobals>.
    StartDesktopGlobals = $500
    ;; <LockScreenAndYield>.
    LockScreenAndYield = $504
    ;; <FindWindowSizeAndYield>.
    FindWindowSizeAndYield = $508
    ;; <UseDesktopResource>.
    UseDesktopResource = $50C
    ;; <GetDesktopResource>.
    GetDesktopResource = $510
    ;; <ReadDesktopFile>.
    ReadDesktopFile = $514
    ;; <LeaveGem>.
    LeaveGem = $518
    ;; <StartObjects>.
    StartObjects = $51C
    ;; <StartFolders>.
    StartFolders = $520
    ;; <ShowMenuBarAndYield>.
    ShowMenuBarAndYield = $524
    ;; <UseSettings>.
    UseSettings = $528
    ;; <HandleMessage>.
    HandleMessage = $52C
    ;; <HandleKey>.
    HandleKey = $530
    ;; <HandleClick>.
    HandleClick = $534
    ;; <StartItems>.
    StartItems = $538
    ;; <TakeWindowObject>.
    TakeWindowObject = $53C
    ;; <CreateWindowAndYield>.
    CreateWindowAndYield = $540
    ;; <DeleteWindowAndYield>.
    DeleteWindowAndYield = $544
    ;; <ReorderObjectAndYield>.
    ReorderObjectAndYield = $548
    ;; <FindWindowObject>.
    FindWindowObject = $54C
    ;; <PlanFiles>.
    PlanFiles = $550
    ;; <FindKindOfFile>.
    FindKindOfFile = $554
    ;; <ScaleRounded>.
    ScaleRounded = $558
    ;; <CopyOnScreen>.
    CopyOnScreen = $55C
    ;; <ScrollWindow>.
    ScrollWindow = $560
    ;; <StartDiskDialogs>.
    StartDiskDialogs = $564
    ;; <RedrawObject>.
    RedrawObject = $568
    ;; <PrepareBars>.
    PrepareBars = $56C
    ;; <AskXbiosBusily>.
    AskXbiosBusily = $570
    ;; <ShowDiskError>.
    ShowDiskError = $574
    ;; <AskBiosBusily>.
    AskBiosBusily = $578
    ;; <MarkBadCluster>.
    MarkBadCluster = $57C
    ;; <ShowDiskTitle>.
    ShowDiskTitle = $580
    ;; <TakeFreeMemory>.
    TakeFreeMemory = $584
    ;; <TransferTracks>.
    TransferTracks = $588
    ;; <ShowCriticalError>.
    ShowCriticalError = $58C
    ;; <SwapTableBytes>.
    SwapTableBytes = $590
    ;; <DrawTitleObject>.
    DrawTitleObject = $594
    ;; <MarkEvent>.
    MarkEvent = $598
    ;; <AwaitOne>.
    AwaitOne = $59C
    ;; <FindProcess>.
    FindProcess = $5A0
    ;; <WaitForTime>.
    WaitForTime = $5A4
    ;; <AddPendingCall>.
    AddPendingCall = $5A8
    ;; <LockInterrupts>.
    LockInterrupts = $5AC
    ;; <UnlockInterrupts>.
    UnlockInterrupts = $5B0
    ;; <TakeEventBlock>.
    TakeEventBlock = $5B4
    ;; <UseQueue>.
    UseQueue = $5B8
    ;; <StartTimeEvent>.
    StartTimeEvent = $5BC
    ;; <AwaitLock>.
    AwaitLock = $5C0
    ;; <StartKeyEvent>.
    StartKeyEvent = $5C4
    ;; <StartMouseEvent>.
    StartMouseEvent = $5C8
    ;; <StartButtonEvent>.
    StartButtonEvent = $5CC
    ;; <DropEvent>.
    DropEvent = $5D0
    ;; <FindProgramNumber>.
    FindProgramNumber = $5D4
    ;; <PlayEvents>.
    PlayEvents = $5D8
    ;; <RecordEvents>.
    RecordEvents = $5DC
    ;; <WaitForKey>.
    WaitForKey = $5E0
    ;; <WaitForPlace>.
    WaitForPlace = $5E4
    ;; <WaitForMessage>.
    WaitForMessage = $5E8
    ;; <RegisterAccessory>.
    RegisterAccessory = $5EC
    ;; <RemoveObject>.
    RemoveObject = $5F0
    ;; <EditField>.
    EditField = $5F4
    ;; <HandleDialogKey>.
    HandleDialogKey = $5F8
    ;; <HandleDialogButton>.
    HandleDialogButton = $5FC
    ;; <DragBox>.
    DragBox = $600
    ;; <MoveBox>.
    MoveBox = $604
    ;; <WatchObject>.
    WatchObject = $608
    ;; <DragObject>.
    DragObject = $60C
    ;; <GetScrapPath>.
    GetScrapPath = $610
    ;; <SetScrapPath>.
    SetScrapPath = $614
    ;; <RunFileSelector>.
    RunFileSelector = $618
    ;; <LoadResource>.
    LoadResource = $61C
    ;; <SetResource>.
    SetResource = $620
    ;; <FixObject>.
    FixObject = $624
    ;; <ReadProgramToRun>.
    ReadProgramToRun = $628
    ;; <FindProgramFile>.
    FindProgramFile = $62C
    ;; <FindVariable>.
    FindVariable = $630
    ;; <ShowSystemAlert>.
    ShowSystemAlert = $634
    ;; <RunGemCall>.
    RunGemCall = $638
    ;; <HandleGemCall>.
    HandleGemCall = $63C
    ;; <EndTrapCall>.
    EndTrapCall = $640
    ;; <MakeProcessMemory>.
    MakeProcessMemory = $644
    ;; <LoadProgramFile>.
    LoadProgramFile = $648
    ;; <StartProcess>.
    StartProcess = $64C
    ;; <LoadCartridgeAccessories>.
    LoadCartridgeAccessories = $650
    ;; <LoadAccessory>.
    LoadAccessory = $654
    ;; <PrepareProcess>.
    PrepareProcess = $658
    ;; <SendMessage>.
    SendMessage = $65C
    ;; <BuildBorders>.
    BuildBorders = $660
    ;; <GetWindowPlace>.
    GetWindowPlace = $664
    ;; <DragCorner>.
    DragCorner = $668
    ;; <SendWhenReleased>.
    SendWhenReleased = $66C
    ;; <HandleWindowClick>.
    HandleWindowClick = $670
    ;; <IsInRectangle>.
    IsInRectangle = $674
    ;; <TrackMenu>.
    TrackMenu = $678
    ;; <SetMouseArea>.
    SetMouseArea = $67C
    ;; <SetInputOwners>.
    SetInputOwners = $680
    ;; <GiveTopWindowMouse>.
    GiveTopWindowMouse = $684
    ;; <HandleBorderClick>.
    HandleBorderClick = $688
    ;; <HandleMenuBar>.
    HandleMenuBar = $68C
    ;; <AppendProcess>.
    AppendProcess = $690
    ;; <ReadKeyboard>.
    ReadKeyboard = $694
    ;; <SaveContext>.
    SaveContext = $698
    ;; <QueueProcess>.
    QueueProcess = $69C
    ;; <RunPendingCalls>.
    RunPendingCalls = $6A0
    ;; <WaitForReadyProcess>.
    WaitForReadyProcess = $6A4
    ;; <RestoreContext>.
    RestoreContext = $6A8
    ;; <StartEvent>.
    StartEvent = $6AC
    ;; <AwaitEvents>.
    AwaitEvents = $6B0
    ;; <TakeEvent>.
    TakeEvent = $6B4
    ;; <TellMouse>.
    TellMouse = $6B8
    ;; <TakeTypedKey>.
    TakeTypedKey = $6BC
    ;; <MatchButtons>.
    MatchButtons = $6C0
    ;; <TestPlace>.
    TestPlace = $6C4
    ;; <CancelEvents>.
    CancelEvents = $6C8
    ;; <AnswerEvent>.
    AnswerEvent = $6CC
    ;; <TryLock>.
    TryLock = $6D0
    ;; <FinishEvent>.
    FinishEvent = $6D4
    ;; <AddEvent>.
    AddEvent = $6D8
    ;; <ParseAlertPart>.
    ParseAlertPart = $6DC
    ;; <SetObjectPlace>.
    SetObjectPlace = $6E0
    ;; <ParseAlert>.
    ParseAlert = $6E4
    ;; <LayOutAlert>.
    LayOutAlert = $6E8
    ;; <SaveUnderDialog>.
    SaveUnderDialog = $6EC
    ;; <RestoreUnderDialog>.
    RestoreUnderDialog = $6F0
    ;; <GetMouseArea>.
    GetMouseArea = $6F4
    ;; <GetInputOwners>.
    GetInputOwners = $6F8
    ;; <GiveMouse>.
    GiveMouse = $6FC
    ;; <FindFlaggedObject>.
    FindFlaggedObject = $700
    ;; <GetObjectState>.
    GetObjectState = $704
    ;; <FindParent>.
    FindParent = $708
    ;; <TakeMouse>.
    TakeMouse = $70C
    ;; <DropKeys>.
    DropKeys = $710
    ;; <FindField>.
    FindField = $714
    ;; <SoundBell>.
    SoundBell = $718
    ;; <DrawDesktop>.
    DrawDesktop = $71C
    ;; <RedrawWindows>.
    RedrawWindows = $720
    ;; <FindSystemText>.
    FindSystemText = $724
    ;; <InsertCharacter>.
    InsertCharacter = $728
    ;; <FindPathEnd>.
    FindPathEnd = $72C
    ;; <CallCconout>.
    CallCconout = $730
    ;; <SetFieldText>.
    SetFieldText = $734
    ;; <StepFirstLine>.
    StepFirstLine = $738
    ;; <InvertLine>.
    InvertLine = $73C
    ;; <ShowLines>.
    ShowLines = $740
    ;; <GetObjectArea>.
    GetObjectArea = $744
    ;; <ReadSelectorFolder>.
    ReadSelectorFolder = $748
    ;; <GetMousePlace>.
    GetMousePlace = $74C
    ;; <FindPattern>.
    FindPattern = $750
    ;; <ShowSelectorFolder>.
    ShowSelectorFolder = $754
    ;; <ReadDialogText>.
    ReadDialogText = $758
    ;; <ScrollLines>.
    ScrollLines = $75C
    ;; <PrepareInverting>.
    PrepareInverting = $760
    ;; <ChooseSteps>.
    ChooseSteps = $764
    ;; <DrawDottedCorners>.
    DrawDottedCorners = $768
    ;; <DrawDottedBox>.
    DrawDottedBox = $76C
    ;; <DrawDraggedBox>.
    DrawDraggedBox = $770
    ;; <HoldMouse>.
    HoldMouse = $774
    ;; <MeasureToMouse>.
    MeasureToMouse = $778
    ;; <HoldBox>.
    HoldBox = $77C
    ;; <DrawBoxes>.
    DrawBoxes = $780
    ;; <FindMiddle>.
    FindMiddle = $784
    ;; <GetObjectPlace>.
    GetObjectPlace = $788
    ;; <OpenScreenStation>.
    OpenScreenStation = $78C
    ;; <MeasureScreen>.
    MeasureScreen = $790
    ;; <SetMouseRoutines>.
    SetMouseRoutines = $794
    ;; <SwitchScreen>.
    SwitchScreen = $798
    ;; <PutMouseRoutinesBack>.
    PutMouseRoutinesBack = $79C
    ;; <OpenStation>.
    OpenStation = $7A0
    ;; <CopyWithMenuMemory>.
    CopyWithMenuMemory = $7A4
    ;; <SetVdiRoutineAddress>.
    SetVdiRoutineAddress = $7A8
    ;; <GetSecondVdiAddress>.
    GetSecondVdiAddress = $7AC
    ;; <SetVdiAnsweredPoints>.
    SetVdiAnsweredPoints = $7B0
    ;; <SetVdiWords>.
    SetVdiWords = $7B4
    ;; <SetVdiAnswers>.
    SetVdiAnswers = $7B8
    ;; <SetVdiPoints>.
    SetVdiPoints = $7BC
    ;; <SetFirstVdiAddress>.
    SetFirstVdiAddress = $7C0
    ;; <SetSecondVdiAddress>.
    SetSecondVdiAddress = $7C4
    ;; <SetGemAddresses>.
    SetGemAddresses = $7C8
    ;; <DisableInterrupts>.
    DisableInterrupts = $7CC
    ;; <TakeGemTrap>.
    TakeGemTrap = $7D0
    ;; <EnableInterrupts>.
    EnableInterrupts = $7D4
    ;; <StartScreenManager>.
    StartScreenManager = $7D8
    ;; <ReadStartSettings>.
    ReadStartSettings = $7DC
    ;; <LoadAccessories>.
    LoadAccessories = $7E0
    ;; <OpenGemScreen>.
    OpenGemScreen = $7E4
    ;; <TakeErrorRoutine>.
    TakeErrorRoutine = $7E8
    ;; <SwitchToGraphics>.
    SwitchToGraphics = $7EC
    ;; <SetVdiRoutine>.
    SetVdiRoutine = $7F0
    ;; <FitResource>.
    FitResource = $7F4
    ;; <StartWindows>.
    StartWindows = $7F8
    ;; <StartSelector>.
    StartSelector = $7FC
    ;; <RunShell>.
    RunShell = $800
    ;; <FreeMenuSave>.
    FreeMenuSave = $804
    ;; <GiveBackErrorRoutine>.
    GiveBackErrorRoutine = $808
    ;; <FreeAccessories>.
    FreeAccessories = $80C
    ;; <CloseGemScreen>.
    CloseGemScreen = $810
    ;; <GiveBackGemTrap>.
    GiveBackGemTrap = $814
    ;; <TellMousePlace>.
    TellMousePlace = $818
    ;; <TellButtons>.
    TellButtons = $81C
    ;; <GiveKey>.
    GiveKey = $820
    ;; <KeepTypedKey>.
    KeepTypedKey = $824
    ;; <ChooseOwnerOfPlace>.
    ChooseOwnerOfPlace = $828
    ;; <CountClickTime>.
    CountClickTime = $82C
    ;; <MatchPlace>.
    MatchPlace = $830
    ;; <CopyUnderMenu>.
    CopyUnderMenu = $834
    ;; <SetMousePlace>.
    SetMousePlace = $838
    ;; <GetMouseButtons>.
    GetMouseButtons = $83C
    ;; <ChangeSelected>.
    ChangeSelected = $840
    ;; <OpenMenu>.
    OpenMenu = $844
    ;; <DrawStraightLine>.
    DrawStraightLine = $848
    ;; <SetProcessName>.
    SetProcessName = $84C
    ;; <GetCharacterArea>.
    GetCharacterArea = $850
    ;; <IsInRanges>.
    IsInRanges = $854
    ;; <FindPlace>.
    FindPlace = $858
    ;; <GetTextDetails>.
    GetTextDetails = $85C
    ;; <FillTemplate>.
    FillTemplate = $860
    ;; <GetTypedPart>.
    GetTypedPart = $864
    ;; <DrawFieldPart>.
    DrawFieldPart = $868
    ;; <DeleteCharacter>.
    DeleteCharacter = $86C
    ;; <IsAllowed>.
    IsAllowed = $870
    ;; <FindInTemplate>.
    FindInTemplate = $874
    ;; <CallWithRequest>.
    CallWithRequest = $878
    ;; <TakeObjectDetails>.
    TakeObjectDetails = $87C
    ;; <IsInClip>.
    IsInClip = $880
    ;; <SplitColors>.
    SplitColors = $884
    ;; <DrawFrame>.
    DrawFrame = $888
    ;; <DrawIcon>.
    DrawIcon = $88C
    ;; <CallOwnDrawing>.
    CallOwnDrawing = $890
    ;; <VisitObjects>.
    VisitObjects = $894
    ;; <FindObjectBefore>.
    FindObjectBefore = $898
    ;; <DrawObject>.
    DrawObject = $89C
    ;; <IsProcess>.
    IsProcess = $8A0
    ;; <MarkContext>.
    MarkContext = $8A4
    ;; <CopyTextUpTo>.
    CopyTextUpTo = $8A8
    ;; <TakeProcessRecord>.
    TakeProcessRecord = $8AC
    ;; <PushStart>.
    PushStart = $8B0
    ;; <MoveQueueBytes>.
    MoveQueueBytes = $8B4
    ;; <AttachResource>.
    AttachResource = $8B8
    ;; <ScaleCoordinate>.
    ScaleCoordinate = $8BC
    ;; <GetResourceAddress>.
    GetResourceAddress = $8C0
    ;; <GetTableEntry>.
    GetTableEntry = $8C4
    ;; <FixPlace>.
    FixPlace = $8C8
    ;; <FixOne>.
    FixOne = $8CC
    ;; <CountCharacters>.
    CountCharacters = $8D0
    ;; <ChooseOwner>.
    ChooseOwner = $8D4
    ;; <CallFseek>.
    CallFseek = $8D8
    ;; <FixTrees>.
    FixTrees = $8DC
    ;; <FixTexts>.
    FixTexts = $8E0
    ;; <FixKind>.
    FixKind = $8E4
    ;; <FixObjects>.
    FixObjects = $8E8
    ;; <ReadResource>.
    ReadResource = $8EC
    ;; <CapitalizeCommand>.
    CapitalizeCommand = $8F0
    ;; <RunProgramNow>.
    RunProgramNow = $8F4
    ;; <TakeTrapAndErrors>.
    TakeTrapAndErrors = $8F8
    ;; <SetScreenKind>.
    SetScreenKind = $8FC
    ;; <MakeMenuSave>.
    MakeMenuSave = $900
    ;; <ForceMouse>.
    ForceMouse = $904
    ;; <HideGemMouse>.
    HideGemMouse = $908
    ;; <FindFileName>.
    FindFileName = $90C
    ;; <FindPathEntry>.
    FindPathEntry = $910
    ;; <SwitchToText>.
    SwitchToText = $914
    ;; <RunCartridgeProgram>.
    RunCartridgeProgram = $918
    ;; <TakeDesktopMemory>.
    TakeDesktopMemory = $91C
    ;; <RunDesktop>.
    RunDesktop = $920
    ;; <FreeDesktopMemory>.
    FreeDesktopMemory = $924
    ;; <RunBuiltInProgram>.
    RunBuiltInProgram = $928
    ;; <ShowFile>.
    ShowFile = $92C
    ;; <PrintFile>.
    PrintFile = $930
    ;; <FormatWholeDisk>.
    FormatWholeDisk = $934
    ;; <CopyWholeDisk>.
    CopyWholeDisk = $938
    ;; <FindWindowPlace>.
    FindWindowPlace = $93C
    ;; <AppendObject>.
    AppendObject = $940
    ;; <PlaceBorder>.
    PlaceBorder = $944
    ;; <DrawInWindow>.
    DrawInWindow = $948
    ;; <DrawWindow>.
    DrawWindow = $94C
    ;; <PlaceInBar>.
    PlaceInBar = $950
    ;; <PlaceSlider>.
    PlaceSlider = $954
    ;; <ClearTree>.
    ClearTree = $958
    ;; <BuildBar>.
    BuildBar = $95C
    ;; <UnitePieces>.
    UnitePieces = $960
    ;; <CutAtLeft>.
    CutAtLeft = $964
    ;; <SendRedraw>.
    SendRedraw = $968
    ;; <SetWindowPlace>.
    SetWindowPlace = $96C
    ;; <MoveOnScreen>.
    MoveOnScreen = $970
    ;; <FreeAllPieces>.
    FreeAllPieces = $974
    ;; <TakePiece>.
    TakePiece = $978
    ;; <StartWindowRecord>.
    StartWindowRecord = $97C
    ;; <ChangeWindow>.
    ChangeWindow = $980
    ;; <ShowWindow>.
    ShowWindow = $984
    ;; <GetNextPiece>.
    GetNextPiece = $988
    ;; <GetMenuMemory>.
    GetMenuMemory = $98C
    ;; <SetWindowText>.
    SetWindowText = $990
    ;; <GiveUpLock>.
    GiveUpLock = $994
    ;; <MakePiece>.
    MakePiece = $998
    ;; <SplitPiece>.
    SplitPiece = $99C
    ;; <AskGemdos>.
    AskGemdos = $9A0
    ;; <TypeFile>.
    TypeFile = $9A4
    ;; <ShowPages>.
    ShowPages = $9A8
    ;; <ReadFileCharacter>.
    ReadFileCharacter = $9AC
    ;; <CallCrawio>.
    CallCrawio = $9B0
    ;; <PrintFileCharacter>.
    PrintFileCharacter = $9B4
    ;; <ShowScreenful>.
    ShowScreenful = $9B8
    ;; <AskForMore>.
    AskForMore = $9BC
    ;; <ShowLine>.
    ShowLine = $9C0
    ;; <ShowPlainText>.
    ShowPlainText = $9C4
    ;; <StartNewLine>.
    StartNewLine = $9C8
    ;; <CallCprnout>.
    CallCprnout = $9CC
    ;; <LoadCartridgeAccessory>.
    LoadCartridgeAccessory = $9D0
    ;; <NextCartridgeProgram>.
    NextCartridgeProgram = $9D4
.endenum
