// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Hosting.Roms;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Sol;
using Retrocore.Machines.Ti99;
using Retrocore.Media;
using System.Collections.Concurrent;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;
using Touki;

namespace Retrocore.Desktop;

/// <summary>
///  Runs one machine on its own thread at its clock's speed, and hands its latest frame and sound to the window.
/// </summary>
/// <remarks>
///  <para>
///   Everything that touches the machine holds <see cref="_gate"/>: the run thread, for a few milliseconds of the
///   machine's time at once, and the window, for a key or a setting. The window never waits on the machine for a
///   frame: the run thread renders one when the window asks, into a buffer the window copies from.
///  </para>
/// </remarks>
internal sealed partial class MachineHost : DisposableBase
{
    // The longest the run thread holds the gate in one slice, so a key or a setting waits no longer.
    private const double SliceMilliseconds = 4;

    // Further behind than this, the machine gives up catching up and keeps time from now, as after a pause.
    private const double MaximumLagSeconds = 0.1;

    // The cycles run between looks at the clock.
    private const int BatchCycles = 256;

    // The frames a second taken of a display that doesn't say how many it draws.
    private const double UnknownFramesPerSecond = 60;

    private readonly IDebugTarget _target;
    private readonly Lock _gate = new();
    private readonly Thread _thread;
    private readonly FineTimer _timer = new();
    private readonly SdlAudio _audio;
    private readonly string _keyMapName;
    // The front panel's lights as of the newest frame, under the frame's lock, and its switches.
    private readonly byte[] _panelLevels;
    private volatile int _panelSwitches;
    private volatile bool _panelWanted;
    private volatile bool _started;
    private volatile bool _stopping;

    // Hardware properties cached atomically on build and hardware/restore changes so UI frames and pointer moves need no gate.
    private volatile MachineHardwareCache _hardwareCache = new("Machine", Model: null, MouseSlot: 0, SteppingMouseButtons: 0, LightPen: false, KoalaPad: false, ["off", "speaker"], []);

    // The display the window shows, an index into the target's displays.
    private int _shown;

    // The window's calls waiting for the gate; the run thread steps aside for them between slices, since a lock
    // released and taken straight back can keep them waiting for many slices.
    private int _waiting;
    private volatile bool _frameWanted = true;
    private volatile bool _accelerated;

    // The cycle the run thread stops at and waits, for a measurement to start or end there; MaxValue for none.
    private ulong _holdAt = ulong.MaxValue;
    private readonly ManualResetEventSlim _held = new(initialState: false);
    private readonly AutoResetEvent _wakeRun = new(initialState: false);

    // Pasted keys waiting their turn, and the machine tick the next one goes in at.
    private readonly Queue<int> _typing = new();

    // Whether what waits was pasted fast, whatever the setting, until the last of it is typed.
    private bool _typingFast;
    private ulong _typingDue;

    // Why the CPU stopped, such as a 6502 jammed by an illegal opcode, or null while it runs; Reset clears it.
    private volatile string? _stopped;
    private double _speed = 1;
    private bool _paceAgain = true;
    private long _tapeSkippedAt;
    private long _diskSkippedAt;

    // The newest frame, which the window takes; written only by the run thread, under _frameLock.
    private readonly Lock _frameLock = new();
    private byte[] _frame = [];
    private int _frameWidth;
    private int _frameHeight;
    private long _frameNumber;
    private long _framePublished;
    private volatile bool _frameColor;
    private volatile int _frameLines;
    private volatile bool _frameFiftyHertz;

    // How the picture lingers, as the window asks; the frames it is made of, used only by the run thread; and the
    // machine tick the next one is taken at.
    private volatile PicturePersistence _persistence;
    private readonly PictureAfterglow _afterglow = new();
    private volatile bool _afterglowStale;

    // The scan lines of the last frame that lingers, whose size can differ from the one there is now.
    private int _afterglowLines;
    private double _frameDue;

    // The machine's recovery journal, when it keeps one: held from building the machine to disposing it, taken for a
    // session as the machine starts, and checkpointed while it runs. What it had to say, for the window to tell once.
    private RecoveryJournal? _journal;
    private readonly string? _name;
    private readonly string? _machineFile;
    private readonly MachineHome? _home;
    private JournalCheckpoints? _checkpoints;

    // The machine's recovery id, which names the history of a disk its launch built.
    private string? _recoveryId;
    private bool _journalFailing;

    // Whether the last checkpoint could not write the target's own file (such as the Model 100's RAM image).
    private bool _recordingFailing;
    private readonly ConcurrentQueue<string> _journalNotes = new();
    private string? _finalHistoryFailure;
    private bool _recordingsPreparedForClose;

    // Measured on the run thread over the last second.
    private long _measureStart = Stopwatch.GetTimestamp();
    private ulong _measureCycles;
    private ulong _publishedCycles;

    /// <summary>
    ///  Builds the machine a launch configuration describes, as the debug host's launch does, except that a start file
    ///  that is gone is left out rather than refused (<see cref="MachineCatalog.WithoutGoneMedia"/>).
    /// </summary>
    /// <param name="configuration">The launch arguments, such as <c>{ "machine": "apple2" }</c>.</param>
    /// <param name="saved">
    ///  The saved machine it will be restored to, or null: slot 7's card comes from the launch's image, so one a Save
    ///  As moved builds the machine, while <see cref="Configuration"/> stays the launch's own, the base the saved
    ///  changes are on.
    /// </param>
    /// <param name="recoveryId">
    ///  The recovery journal's id, or null to keep none: the journal is held from here until the host lets it go
    ///  (<see cref="CloseJournal"/>, which disposing it does too), so no other host or debug session takes it meanwhile,
    ///  and a launch image that is gone, of a disk it kept, leaves its drive empty for the kept disk
    ///  (<see cref="Recover"/>), as the extension's off machine has it.
    /// </param>
    /// <param name="name">The machine's name, which the journal's session keeps for a notice about it later.</param>
    /// <param name="machineFile">
    ///  The machine file it was opened from, which the journal's session names, so a crash is offered by its machine
    ///  wherever it is opened; or null.
    /// </param>
    /// <param name="romPlaces">The places to look for its ROMs in, in order, or null for the SDK alone.</param>
    /// <param name="home">The machine's own folder, for its copies of archives' disks, or null for none.</param>
    /// <param name="openAudio">An optional playback device opener for tests.</param>
    /// <param name="romSets">The file the person's own ROM sets are in, or null for none.</param>
    internal MachineHost(JsonObject configuration, JsonObject? saved = null, string? recoveryId = null, string? name = null,
        string? machineFile = null, IReadOnlyList<RomPlace>? romPlaces = null, MachineHome? home = null,
        Func<int, int, IntPtr>? openAudio = null, string? romSets = null)
    {
        _audio = openAudio is null ? new() : new(openAudio);
        Configuration = configuration;
        bool fastPrint = MediaSpeedPolicy.LaunchPrintSpeed(configuration) ?? false;
        _name = name;
        _machineFile = machineFile;
        _home = home;
        FastPaste = MediaSpeedPolicy.LaunchPasteSpeed(configuration) ?? false;
        List<string> problems = [];
        JsonObject launch = LaunchMedia.WithSaved(LaunchMedia.Unpacked(configuration), saved);

        // For the launch alone: the machine's own configuration, which can move to another PC, doesn't name it.
        RomPlaces = [.. romPlaces ?? RomPlace.Read(list: null)];
        launch = (JsonObject)launch.DeepClone();
        LaunchRoms.WithPlaces(launch, RomPlaces);
        LaunchRoms.WithSets(launch, romSets);

        // One whose ROMs are missing is still shown, off, with what is missing; starting it says so.
        LaunchRoms.AllowMissing(launch);

        if (recoveryId is not null)
        {
            try
            {
                // Only looked at until the machine starts, so a session that did not end cleanly stays as it left it.
                _journal = RecoveryJournal.Open(recoveryId, problems, name, claim: false, machineFile);
                if (_journal is null)
                {
                    problems.Add("This machine is also open in another window. "
                        + "Save changed disks and tapes here before you stop it, or the changes are lost.");
                }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                problems.Add($"The recovery journal cannot be kept, so changed disks and tapes are not kept when the machine stops: {exception.Message}");
            }
        }

        try
        {
            if (RecoveryJournal.BlankReplacements(saved) is { } replacements)
            {
                if (_journal is not { } journal)
                {
                    throw new IOException("The recovery journal is unavailable to retire media replaced by a blank image.");
                }

                journal.RetireBlankReplacements(replacements, saved);
            }

            // The journal's kept disks take the drives of their gone images; any other start file that is gone, such as
            // a cartridge moved since the machine was started with it, is left out, so the machine is still built.
            launch = _journal is null ? launch : OffMachine.WithoutGoneImages(launch, _journal, problems);
            _target = OffMachine.Build(LaunchMedia.WithBlockController(MachineCatalog.WithoutGoneMedia(launch, problems), saved));

            // A built disk's history is its drive's in this machine, whether or not it gets the journal.
            _recoveryId = recoveryId;
            MediaActions.MachineOf(_target.Devices.Installed, recoveryId);
            MediaActions.HomeOf(_target.Devices.Installed, home);
        }
        catch
        {
            _journal?.Release();
            throw;
        }

        BuildProblems = problems;
        _keyMapName = MachineCatalog.Kind(configuration["machine"]?.GetValue<string>() ?? "apple2");
        _shown = Math.Max(0, _target.Displays.ToList().IndexOf(_target.StartDisplay));

        _panelLevels = new byte[FrontPanel?.Lights.Count ?? 0];
        _panelSwitches = _target.Devices.Panel?.Switches ?? 0;
        _mediaSpeed = new(_target) { FastPrint = fastPrint };
        _measureCycles = _target.CycleCount;
        RefreshHardwareCache();
        _thread = new(RunThread) { IsBackground = true, Name = "Machine" };
    }

    /// <summary>
    ///  Gets the places its ROMs were looked for in as it was built.
    /// </summary>
    internal IReadOnlyList<RomPlace> RomPlaces { get; }

    /// <summary>
    ///  Gets the folders among <see cref="RomPlaces"/>.
    /// </summary>
    internal IReadOnlyList<string> RomFolders => LaunchRoms.FoldersOf(RomPlaces);

    /// <summary>
    ///  Gets the ROMs of the machine's hardware, or none when they don't come from the ROM library.
    /// </summary>
    internal IReadOnlyList<RomSelection> Roms
    {
        get
        {
            using (Gate()) { return (_target as IRomHost)?.RomSelections ?? []; }
        }
    }

    /// <summary>
    ///  Gets what is said of the ROMs it is missing, or null when it has them all.
    /// </summary>
    internal string? MissingRoms => Roms.Select(roms => roms.Missing()).FirstOrDefault(missing => missing is not null);

    /// <summary>
    ///  Gets whether it has a ROM built from an SDK folder's sources as they are, which may have changed since.
    /// </summary>
    internal bool HasLiveRoms => Roms.Any(roms => roms.Chips.Any(chip => chip.Live is not null));

    /// <summary>
    ///  Gets the known ROMs and sets the machine's come from, or null when they don't come from the ROM library.
    /// </summary>
    internal RomCatalog? RomCatalog => (_target as IRomHost)?.RomCatalog;

    /// <summary>
    ///  Gets the launch configuration the machine was built from.
    /// </summary>
    internal JsonObject Configuration { get; }

    /// <summary>
    ///  Gets the machine's name, as its model row names it, such as <c>Apple IIe</c>, or else as the catalog names it,
    ///  such as <c>Commodore VIC-20</c>.
    /// </summary>
    internal string Name => _hardwareCache.Name;

    /// <summary>
    ///  Gets the catalog's key map name for the machine, as the display panel keys its maps.
    /// </summary>
    internal string KeyMapName => _keyMapName;

    /// <summary>
    ///  Gets the speed the machine keeps to: 1, 2, 4 or 8 times its clock, or 0 for as fast as it can.
    /// </summary>
    internal double Speed
    {
        get => Volatile.Read(ref _speed);
        set
        {
            using (Gate())
            {
                _speed = value;
                _paceAgain = true;
                _audio.Clear();
            }
        }
    }

    /// <summary>
    ///  Gets or sets whether queued paste keys unthrottle the machine.
    /// </summary>
    internal bool FastPaste
    {
        get => _fastPaste;
        set => _fastPaste = value;
    }

    private volatile bool _fastPaste;

    private readonly MediaSpeedPolicy _mediaSpeed;

    /// <summary>
    ///  Gets whether the machine can accelerate printing or serial sends.
    /// </summary>
    internal bool HasPrintOrSerial => _hardwareCache.HasPrintOrSerial;

    /// <summary>
    ///  Gets or sets whether printing and serial sends can run faster than the selected machine speed.
    /// </summary>
    internal bool FastPrint
    {
        get { using (Gate()) { return _mediaSpeed.FastPrint; } }
        set { using (Gate()) { _mediaSpeed.FastPrint = value; } }
    }

    /// <summary>
    ///  Gets whether the machine has a drive of the selected kind.
    /// </summary>
    /// <param name="tape">Whether to look for tape rather than disk.</param>
    /// <returns>Whether the machine has that kind of drive.</returns>
    internal bool HasMedia(bool tape) => tape ? _hardwareCache.HasTape : _hardwareCache.HasDisk;

    /// <summary>
    ///  Gets the requested mode for one kind of media.
    /// </summary>
    /// <param name="tape">Whether to get tape rather than disk speed.</param>
    /// <returns>The requested mode.</returns>
    internal MediaSpeed GetMediaSpeed(bool tape)
    {
        using (Gate()) { return tape ? _mediaSpeed.Tape : _mediaSpeed.Disk; }
    }

    /// <summary>
    ///  Sets the requested mode for one kind of media.
    /// </summary>
    /// <param name="tape">Whether to set tape rather than disk speed.</param>
    /// <param name="speed">The requested mode.</param>
    internal void SetMediaSpeed(bool tape, MediaSpeed speed)
    {
        using (Gate())
        {
            _mediaSpeed.Set(tape, speed);
            if (tape) { _tapeSkippedAt = 0; }
            else { _diskSkippedAt = 0; }
            _paceAgain = true;
        }
    }

    /// <summary>
    ///  Gets whether a busy device cannot run its requested Skip policy.
    /// </summary>
    /// <param name="tape">Whether to check for tape rather than disk activity.</param>
    /// <returns>Whether the operation runs in Fast instead.</returns>
    internal bool MediaSpeedFellBack(bool tape)
    {
        using (Gate())
        {
            return _mediaSpeed.FallBack(tape, hostAllowsSkip: _typing.Count == 0) is not null;
        }
    }

    /// <summary>
    ///  Gets whether a tape transfer was recently skipped.
    /// </summary>
    internal bool TapeRecentlySkipped
    {
        get
        {
            using (Gate())
            {
                return IsRecent(_tapeSkippedAt);
            }
        }
    }

    /// <summary>
    ///  Gets whether the machine is running as fast as it can for a busy drive just now.
    /// </summary>
    internal bool Accelerated => _accelerated;

    /// <summary>
    ///  Gets the sound modes the machine offers: <c>off</c> and <c>speaker</c>, and <c>mockingboard</c> on an Apple II
    ///  with one in slot 4.
    /// </summary>
    internal IReadOnlyList<string> SoundModes => _hardwareCache.SoundModes;

    /// <summary>
    ///  Gets or sets the sound mode. A machine with a sound request of its own, as the Apple II, Apple III and CoCo
    ///  have, changes what it makes, so a machine launched with its sound off can be heard again; on the others the
    ///  host plays or drops the sound.
    /// </summary>
    internal string SoundMode
    {
        get
        {
            using (Gate())
            {
                return SoundRequest() is not null
                    && _target.MainAudio.Mode is { } mode
                        ? mode
                        : SoundOn ? "speaker" : "off";
            }
        }
        set
        {
            using (Gate())
            {
                if (SoundRequest() is { } request)
                {
                    _target.Devices.Requests[request](new JsonObject { ["mode"] = value });
                }

                SoundOn = value != "off";
                _audio.Clear();
            }
        }
    }

    /// <summary>
    ///  Gets whether the machine takes a <c>sound</c> launch option, as those that change what they make do.
    /// </summary>
    internal bool HasSoundOption => SoundRequest() is not null;

    /// <summary>
    ///  Gets or sets whether the machine's sound plays.
    /// </summary>
    internal bool SoundOn { get; set; } = true;

    /// <summary>
    ///  Gets or sets whether game controllers are read, asked as the machine starts.
    /// </summary>
    internal Func<bool> ReadsControllers { get; set; } = () => true;

    /// <summary>
    ///  Gets or sets the sound's volume, 0 to 1.
    /// </summary>
    internal float Volume
    {
        get
        {
            using (Gate()) { return _audio.Volume; }
        }
        set
        {
            // Under the gate, where the run thread opens and replaces the sound stream, so the gain never goes to a
            // stream that has just been destroyed.
            using (Gate()) { _audio.Volume = value; }
        }
    }

    /// <summary>
    ///  Gets the machine's cycles a second over the last second.
    /// </summary>
    internal double MeasuredHertz { get; private set; }

    /// <summary>
    ///  Gets the machine's cycles so far, read without the gate, so it may be a slice behind.
    /// </summary>
    internal ulong CycleCount => Volatile.Read(ref _publishedCycles);

    /// <summary>
    ///  Samples the cycle count, machine time and host timestamp while the machine cannot advance.
    /// </summary>
    /// <returns>The debugger cycles, machine ticks and matching stopwatch timestamp.</returns>
    internal (ulong Cycles, ulong Ticks, long Timestamp) Sample()
    {
        using (Gate()) { return (_target.CycleCount, _target.MachineTicks, Stopwatch.GetTimestamp()); }
    }

    /// <summary>
    ///  Gets the machine's clock in cycles a second.
    /// </summary>
    internal int ClockHertz => _target.ClockHertz;

    /// <summary>
    ///  Gets the machine's real-time tick rate.
    /// </summary>
    internal double MachineHertz => _target.MachineHertz;

    /// <summary>
    ///  Gets the number of times the sound ran dry while the machine ran at its real speed.
    /// </summary>
    internal int AudioUnderruns => _audio.Underruns;

    /// <summary>
    ///  Gets whether the sound device opened.
    /// </summary>
    internal bool AudioOpen => _audio.IsOpen;

    /// <summary>
    ///  Gets or sets the optional smoke measurements, enabled before the run thread starts.
    /// </summary>
    internal SmokeMetrics? Smoke { get; set; }

    /// <summary>
    ///  Gets the names of the machine's displays, the main one first, such as the 128's 40 and 80 columns.
    /// </summary>
    internal IReadOnlyList<string> Displays
    {
        get { using (Gate()) { return [.. _target.Displays.Select(display => display.Name)]; } }
    }

    /// <summary>
    ///  Gets or sets which of <see cref="Displays"/> the window shows, as a monitor is switched between a machine's
    ///  outputs.
    /// </summary>
    internal int ShownDisplay
    {
        get => _shown;
        set
        {
            using (Gate()) { _shown = Math.Clamp(value, 0, _target.Displays.Count - 1); }
            _afterglowStale = true;
            _frameWanted = true;
        }
    }

    /// <summary>
    ///  Gets the monitors the machine's video can be shown on.
    /// </summary>
    internal IReadOnlyList<string> Screens => _hardwareCache.Screens;

    /// <summary>
    ///  Gets or sets the monitor the video is shown on.
    /// </summary>
    internal string Screen
    {
        get { using (Gate()) { return _target.MainDisplay.Monitor; } }
        set
        {
            using (Gate()) { _target.ShowOn(value); }
            _afterglowStale = true;
            _frameWanted = true;
        }
    }

    /// <summary>
    ///  Gets or sets whose colors an Apple IIgs's hi-res has, or null on a machine with no such choice, which ignores it.
    /// </summary>
    internal string? HiresColors
    {
        get { using (Gate()) { return (_target as IHiresColorsTarget)?.HiresColors; } }
        set
        {
            using (Gate())
            {
                if (_target is not IHiresColorsTarget target || value is null) { return; }
                target.HiresColors = value;
            }

            _afterglowStale = true;
            _frameWanted = true;
        }
    }

    /// <summary>
    ///  Gets whether the newest frame is on a color monitor, as <see cref="TakeFrame"/> copies it: false before the first.
    /// </summary>
    internal bool ShowsColor => _frameColor;

    /// <summary>
    ///  Gets the scan lines of the newest frame's picture, or 0 when the display doesn't say.
    /// </summary>
    internal int FrameLines => _frameLines;

    /// <summary>
    ///  Gets whether the machine draws the newest frame's picture 50 times a second, as one for PAL does.
    /// </summary>
    internal bool IsFiftyHertz => _frameFiftyHertz;

    /// <summary>
    ///  Gets whether a monitor shows color, as all but the monochrome ones and the Model 100's panel do.
    /// </summary>
    /// <param name="screen">The monitor, one of <see cref="Screens"/>.</param>
    /// <returns>True when it does.</returns>
    internal static bool IsColor(string screen) => screen is not ("white" or "green" or "amber" or "lcd");

    /// <summary>
    ///  Gets or sets how the picture lingers.
    /// </summary>
    internal PicturePersistence Persistence
    {
        get => _persistence;
        set => _persistence = value;
    }

    /// <summary>
    ///  Gets how many frames a second the shown display draws at the machine's own speed, or 0 when it isn't known.
    /// </summary>
    internal double FramesPerSecond
    {
        get { using (Gate()) { return _target.Displays[_shown].FramesPerSecond; } }
    }

    /// <summary>
    ///  Starts the machine running.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The recovery journal is taken for the machine's session, which says it has not ended cleanly until the host
    ///   closes it (<see cref="CloseJournal"/>), and its changed disks and tapes are kept from then on: every 30
    ///   seconds, and as the machine ejects a disk. A journal that cannot be taken is said once; the machine runs
    ///   without one.
    ///  </para>
    /// </remarks>
    internal void Start()
    {
        if (!_thread.ThreadState.HasFlag(System.Threading.ThreadState.Unstarted)) { return; }
        if (MissingRoms is { } gone) { throw new MissingRomsException(gone); }

        if (_target is LisaDebugTarget lisa) { lisa.CreateMissingProfileImage(); }

        // The machine was built off, which reads no game controllers. Don't wait for device enumeration on the window.
        if (_target is IControllerTarget ports && ReadsControllers() && (Configuration.Bool("controllers") ?? true))
        {
            ports.ReadControllers();
        }

        if (_journal is { } journal)
        {
            try
            {
                journal.Claim(_name, _machineFile);
                _checkpoints = new(journal, UnderMachine, Kept);
                _checkpoints.History.StatusChanged = HistoryStatus;
                using (Gate()) { _checkpoints.History.Look(_target.Devices.Installed); }
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                journal.Release();
                _journal = null;
                LetGoOfJournal = true;
                _journalNotes.Enqueue($"The recovery journal cannot be kept, so changed disks and tapes are not kept when the machine stops: {exception.Message}");
            }
        }

        try
        {
            _started = true;
            _thread.Start();
        }
        catch
        {
            _started = false;
            throw;
        }
    }

    /// <summary>
    ///  Holds the machine still where it is, as it is while the person is asked about its changed disks before
    ///  something sets it up again, so it cannot change a disk after its question.
    /// </summary>
    internal void Pause() => HoldAt(CycleCount);

    /// <summary>
    ///  Gets whether the person paused the machine, which <see cref="Resume"/> then leaves paused.
    /// </summary>
    internal bool Paused { get; private set; }

    /// <summary>
    ///  Pauses the machine for the person, or lets it run on.
    /// </summary>
    internal void TogglePause()
    {
        Paused = !Paused;
        if (Paused) { Pause(); }
        else { Resume(); }
    }

    /// <summary>
    ///  Lets the machine run on after <see cref="Pause"/>, unless the person paused it.
    /// </summary>
    internal void Resume()
    {
        _recordingsPreparedForClose = false;
        if (Paused) { return; }
        HoldAt(ulong.MaxValue);
    }

    /// <summary>
    ///  Gets whether the machine has been started; until then it is built and off, as the extension's off machine is.
    /// </summary>
    internal bool Running => _started;

    /// <summary>
    ///  Types a key on the machine's keyboard. A key pressed while a paste is still typing waits its turn behind it,
    ///  but a key that interrupts goes now and drops the rest of the paste: CONTROL-C, the
    ///  Model II's BREAK, the BREAK of the Model I and Model III, and the TI-99/4A's CLEAR.
    /// </summary>
    /// <param name="code">
    ///  The ASCII code, 0-127, or a machine's own code above it, such as a Kaypro II arrow key's, $F1-$F4, PETSCII up
    ///  to 255, the VIC-20's RESTORE, RUN/STOP with RESTORE, and SHIFT with the Commodore key, 256-258, or the 128's
    ///  own keys, 260-285.
    /// </param>
    internal void Key(int code)
    {
        using (Gate())
        {
            if (code == 3
                || (code == 1 && KeyMapName is "trs80-model1" or "trs80-model3")
                || (code == Ti99Typing.ClearKey && KeyMapName is "ti99-4a"))
            {
                ClearTyping();
            }
            else if (_typing.Count != 0)
            {
                _typing.Enqueue(code);
                return;
            }

            _target.Input.Key(code);
        }
    }

    /// <summary>
    ///  Types text, as pasted, through the keyboard: line endings are RETURN, and characters with no key are left out.
    ///  The keys wait here and go as the machine reaches each one's time, as the debug host's paste does, so a key
    ///  that interrupts can drop the rest. A machine with no typing pace of its own, whose keyboard keeps its own
    ///  queue, takes them at a steady typist's pace.
    /// </summary>
    /// <param name="text">The text.</param>
    /// <param name="fast">
    ///  Whether to unthrottle the machine until all that waits is typed, whatever <see cref="FastPaste"/> says.
    /// </param>
    /// <returns>The keys typed and the characters left out.</returns>
    internal (int Typed, int Skipped) Type(string text, bool fast = false)
    {
        List<int> codes = TypedText.Codes(_target, text, out int skipped);

        using (Gate())
        {
            foreach (int code in codes) { _typing.Enqueue(code); }
            _typingFast |= fast && codes.Count != 0;
        }

        return (codes.Count, skipped);
    }

    /// <summary>
    ///  Gets the machine's model, such as <c>Apple II Plus</c>, or null.
    /// </summary>
    internal string? Model => _hardwareCache.Model;

    /// <summary>
    ///  Gets the slot of the Apple II's mouse card, or 0 without one.
    /// </summary>
    internal int MouseSlot => _hardwareCache.MouseSlot;

    /// <summary>
    ///  Gets whether the machine has the Sol's capacitive keyboard window.
    /// </summary>
    internal bool HasSolKeyboard => _target is SolDebugTarget;

    /// <summary>
    ///  Gets whether the Sol keyboard is the 85-key Sol-20 layout with the arithmetic keypad.
    /// </summary>
    internal bool IsSol20Keyboard => _target is SolDebugTarget { Machine.Configuration.Model: SolModel.Sol20 };

    /// <summary>
    ///  Presses or releases a physical key on the Sol's capacitive keyboard.
    /// </summary>
    /// <param name="key">The physical key.</param>
    /// <param name="down">Whether it is pressed.</param>
    /// <returns>Whether the key triggered a hardware restart (<c>UPPER CASE</c> + <c>REPEAT</c>).</returns>
    internal bool PressSolKey(SolKey key, bool down)
    {
        using (Gate())
        {
            if (_target is not SolDebugTarget sol) { return false; }
            bool restarted = sol.PressKey(key, down);
            if (restarted) { WasReset(); }
            return restarted;
        }
    }

    /// <summary>
    ///  Gets the Sol keyboard's three indicator LEDs.
    /// </summary>
    /// <returns>The states of <c>UPPER CASE</c>, <c>SHIFT LOCK</c> and <c>LOCAL</c>.</returns>
    internal (bool UpperCase, bool ShiftLock, bool Local) SolKeyboardLeds()
    {
        using (Gate())
        {
            return _target is SolDebugTarget sol
                ? (sol.Machine.Keyboard.UpperCase, sol.Machine.Keyboard.ShiftLock, sol.Machine.Keyboard.Local)
                : (false, false, false);
        }
    }

    /// <summary>
    ///  Gets whether the machine has the Apple keys or game-port buttons the Alt keys hold.
    /// </summary>
    internal bool HasButtons => ButtonRequest() is not null;

    /// <summary>
    ///  Holds or lets go of an Apple key or game-port button.
    /// </summary>
    /// <param name="button">0 for Open Apple or button 0, 1 for Closed (or Solid) Apple or button 1.</param>
    /// <param name="pressed">Whether it is down.</param>
    internal void Button(int button, bool pressed)
    {
        using (Gate())
        {
            if (ButtonRequest() is { } request)
            {
                _target.Devices.Requests[request](new JsonObject { ["button"] = button, ["pressed"] = pressed });
            }
        }
    }

    /// <summary>
    ///  Gets whether the machine has keys that are held while they are down, as the Apple IIgs's are, rather than typed.
    /// </summary>
    internal bool HoldsKeys => KeyRequest() is not null;

    /// <summary>
    ///  Presses or lets go of a key of the Apple IIgs's, the Macintosh's, the Atari ST's, the IBM PC's, the PCjr's or
    ///  the Tandy 1000's keyboard, of the Alto's keyset or of the CX5M's music keyboard; nothing on another machine.
    /// </summary>
    /// <param name="code">
    ///  The key's Apple Desktop Bus code, the ST's, the PC's or the Tandy's scan code, or the keyset or music
    ///  key's place, 0 for the left-most.
    /// </param>
    /// <param name="down">Whether it is down.</param>
    internal void HoldKey(byte code, bool down)
    {
        using (Gate())
        {
            if (KeyRequest() is { } key)
            {
                _target.Devices.Requests[key](new JsonObject { ["code"] = code, ["pressed"] = down });
            }
        }
    }

    /// <summary>
    ///  Gets whether the arrow keys and numeric keypad can be a joystick.
    /// </summary>
    internal bool HasKeyJoystick => JoystickPorts != 0;

    /// <summary>
    ///  Gets how many ports the keys can be a joystick in.
    /// </summary>
    internal int JoystickPorts => KeyJoystickPorts.Count;

    /// <summary>
    ///  Gets the ports the keys can be a joystick in, the one most games read first: the 64's and 128's second, which
    ///  the keyboard does not share lines with, and the others' first. A VIC-20 has one, a BBC Micro Model A none, and
    ///  a KoalaPad or a 1351 mouse takes the first of any.
    /// </summary>
    internal IReadOnlyList<int> KeyJoystickPorts => KeyMapName switch
    {
        "vic20" => HasKoalaPad ? [] : [1],
        "c64" or "c128" or "atari800" or "coco" when HasKoalaPad => [2],
        "c64" or "c128" when HasSteppingMouse => [2],
        "c64" or "c128" => [2, 1],
        "atari800" or "atarist" or "ti99-4a" or "msx" or "cpc" or "ibmpc" or "pcjr" or "tandy1000" or "coco" or "dragon" => [1, 2],
        "spectrum" when _target is SpectrumDebugTarget { Joysticks: var count } => [.. Enumerable.Range(1, count)],
        "bbc" when _target is BbcDebugTarget { Machine.Bus.Analogue: not null } => [1, 2],
        _ => []
    };

    /// <summary>
    ///  Gets whether the machine has a light pen, which the pointer over the picture is.
    /// </summary>
    internal bool HasLightPen => _hardwareCache.LightPen;

    /// <summary>
    ///  Points the Atari's light pen at the picture, or lifts it, and presses or lets go of its button when given.
    /// </summary>
    /// <param name="place">How far across and down the picture it is, each 0 to 1, or null to lift it.</param>
    /// <param name="pressed">Its button, or null to leave it.</param>
    internal void PointPen((double Across, double Down)? place, bool? pressed = null)
    {
        using (Gate())
        {
            if (!_target.Devices.Requests.TryGetValue("atari/pen", out Func<JsonObject, JsonObject>? pen)) { return; }
            JsonObject args = place is { } at
                ? new() { ["x"] = at.Across, ["y"] = at.Down }
                : new() { ["lifted"] = true };

            if (pressed is { } button) { args["pressed"] = button; }
            pen(args);
        }
    }

    /// <summary>
    ///  Gets whether a KoalaPad is connected, whose stylus the pointer over the picture is.
    /// </summary>
    internal bool HasKoalaPad => _hardwareCache.KoalaPad;

    /// <summary>
    ///  Touches the KoalaPad with its stylus, or lifts it, and presses or lets go of one of its buttons when given.
    /// </summary>
    /// <param name="place">How far across and down the pad it is, each 0 to 1, or null to lift it.</param>
    /// <param name="left">The left button, or null to leave it.</param>
    /// <param name="right">The right button, or null to leave it.</param>
    internal void TouchPad((double Across, double Down)? place, bool? left = null, bool? right = null)
    {
        using (Gate())
        {
            if (!_target.Devices.Requests.TryGetValue(KoalaPad.RequestName, out Func<JsonObject, JsonObject>? pad))
            {
                return;
            }

            JsonObject args = place is { } at
                ? new() { ["x"] = at.Across, ["y"] = at.Down }
                : new() { ["lifted"] = true };

            if (left is { } first) { args["left"] = first; }
            if (right is { } second) { args["right"] = second; }
            pad(args);
        }
    }

    /// <summary>
    ///  Sets a port's joystick as the arrow keys and numeric keypad hold it; nothing on a machine without
    ///  <c>retro/joystick</c>. The TI-99/4A's two joysticks count as ports, and a Color Computer's right and left ones.
    /// </summary>
    /// <param name="port">The port, 1 or 2.</param>
    /// <param name="stick">The switches held.</param>
    internal void Joystick(int port, CommodoreJoystick stick)
    {
        using (Gate())
        {
            if (!_target.Devices.Requests.TryGetValue("retro/joystick", out Func<JsonObject, JsonObject>? joystick))
            {
                return;
            }

            joystick(new JsonObject
            {
                ["port"] = port,
                ["up"] = stick.HasFlag(CommodoreJoystick.Up),
                ["down"] = stick.HasFlag(CommodoreJoystick.Down),
                ["left"] = stick.HasFlag(CommodoreJoystick.Left),
                ["right"] = stick.HasFlag(CommodoreJoystick.Right),
                ["fire"] = stick.HasFlag(CommodoreJoystick.Fire)
            });
        }
    }

    /// <summary>
    ///  Sets a controller's buttons on the ColecoVision, as the keys hold them: the names <c>retro/joystick</c> takes,
    ///  such as <c>up</c>, <c>fire</c> and <c>fire2</c>; nothing on a machine without <c>retro/joystick</c>. The
    ///  screen calls it for the ColecoVision only.
    /// </summary>
    /// <param name="port">The controller, 1 or 2.</param>
    /// <param name="held">The buttons held.</param>
    internal void Controller(int port, IEnumerable<string> held)
    {
        using (Gate())
        {
            if (!_target.Devices.Requests.TryGetValue("retro/joystick", out Func<JsonObject, JsonObject>? joystick))
            {
                return;
            }

            JsonObject args = new() { ["port"] = port };
            foreach (string name in held) { args[name] = true; }
            joystick(args);
        }
    }

    /// <summary>
    ///  Puts the mouse card's mouse at a place within the bounds the program set, and sets its button when given.
    /// </summary>
    /// <param name="across">
    ///  How far across the bounds, 0 to 1, or null with <paramref name="down"/> to leave it.
    /// </param>
    /// <param name="down">How far down them, 0 to 1, or null with <paramref name="across"/> to leave it.</param>
    /// <param name="pressed">The button, or null to leave it.</param>
    /// <returns>Whether the program has the mouse on.</returns>
    internal bool PlaceMouse(double? across, double? down, bool? pressed = null)
    {
        using (Gate())
        {
            if (!_target.Devices.Requests.TryGetValue("apple2/mouse", out Func<JsonObject, JsonObject>? mouse))
            {
                return false;
            }

            JsonObject args = [];
            if (across is { } x && down is { } y)
            {
                args["x"] = x;
                args["y"] = y;
            }

            if (pressed is { } button) { args["pressed"] = button; }
            return mouse(args)["on"] is JsonValue on && on.TryGetValue(out bool isOn) && isOn;
        }
    }

    /// <summary>
    ///  Gets whether the machine has a mouse that moves by steps, as the Lisa's, the Alto's, the Macintosh's, the
    ///  Apple IIc's and IIgs's, the Atari ST's, the IBM PC's, the Tandy 1000's and Commodore's
    ///  1351 do, rather than a mouse card's.
    /// </summary>
    internal bool HasSteppingMouse => SteppingMouseButtons != 0;

    /// <summary>
    ///  Gets the buttons of the machine's mouse that moves by steps: the Lisa's, the Apple IIc's and IIgs's and the
    ///  Macintosh's one, the Atari ST's, the IBM PC's, the Tandy 1000's and the 1351's two, the Alto's
    ///  three (red, yellow and blue, left to right), or
    ///  0 for a machine without one.
    /// </summary>
    internal int SteppingMouseButtons => _hardwareCache.SteppingMouseButtons;

    /// <summary>
    ///  Gets whether the machine's mouse that moves by steps has a button, or the KoalaPad, whose two are the left and
    ///  right.
    /// </summary>
    /// <param name="button">The button: 0 the left, 1 the middle and 2 the right.</param>
    /// <returns><see langword="true"/> if it does.</returns>
    internal bool HasMouseButton(int button) => button switch
    {
        _ when HasKoalaPad => button is 0 or 2,
        0 => SteppingMouseButtons > 0,
        1 => SteppingMouseButtons > 2,
        2 => SteppingMouseButtons > 1,
        _ => false
    };

    /// <summary>
    ///  Moves the Lisa's, the Alto's, the Macintosh's, the Apple IIc's or IIgs's, the Atari ST's, the IBM PC's or
    ///  the Tandy 1000's mouse, or Commodore's 1351, by steps, and presses or lets go of a button when given.
    /// </summary>
    /// <param name="right">The steps to the right; negative to the left.</param>
    /// <param name="down">The steps down; negative up.</param>
    /// <param name="pressed">Whether the button is down, or null to leave it.</param>
    /// <param name="button">
    ///  The button, 0 the left (the Alto's red), 1 the middle (yellow) and 2 the right (blue); the Atari ST, the IBM PC,
    ///  the Tandy 1000 and the 1351 have 0 and 2, and the others only 0.
    /// </param>
    /// <param name="place">The pointer's place in the frame, to which the Atari ST's goes when it can.</param>
    internal void StepMouse(int right, int down, bool? pressed = null, int button = 0, (int X, int Y)? place = null)
    {
        using (Gate())
        {
            bool hasButtons = _target.Devices.Requests.TryGetValue(AltoMouseRequest, out Func<JsonObject, JsonObject>? mouse)
                || _target.Devices.Requests.TryGetValue(StMouseRequest, out mouse)
                || _target.Devices.Requests.TryGetValue(IbmPcMouseRequest, out mouse)
                || _target.Devices.Requests.TryGetValue(Tandy1000MouseRequest, out mouse)
                || _target.Devices.Requests.TryGetValue(Mouse1351.RequestName, out mouse);

            if (mouse is null
                && !_target.Devices.Requests.TryGetValue(LisaMouseRequest, out mouse)
                && !_target.Devices.Requests.TryGetValue(IigsMouseRequest, out mouse)
                && !_target.Devices.Requests.TryGetValue(IicMouseRequest, out mouse)
                && !_target.Devices.Requests.TryGetValue(MacMouseRequest, out mouse))
            {
                return;
            }

            JsonObject args = new() { ["dx"] = right, ["dy"] = down };
            if (pressed is { } isDown) { args["pressed"] = isDown; }
            if (hasButtons) { args["button"] = button; }
            if (place is { } at)
            {
                args["x"] = at.X;
                args["y"] = at.Y;
            }

            mouse(args);
        }
    }

    /// <summary>
    ///  Gets whether the machine's terminal has a clear screen key, as the Apple-1's, the Altair's and the IMSAI's do.
    /// </summary>
    internal bool CanClearScreen => ClearRequest() is not null;

    /// <summary>
    ///  Clears the screen, as the Apple-1's CLEAR SCREEN or the Altair terminal's CLEAR does.
    /// </summary>
    internal void ClearScreen()
    {
        using (Gate())
        {
            if (ClearRequest() is { } request) { _target.Devices.Requests[request]([]); }
        }

        _frameWanted = true;
    }

    /// <summary>
    ///  Gets where the lights and switches of the machine's front panel are, or null for a machine without one.
    /// </summary>
    internal PanelLayout? FrontPanel => _target.Devices.Panel?.Layout;

    /// <summary>
    ///  Gets the printers whose paper can be looked at.
    /// </summary>
    internal IReadOnlyList<OutputDevice> PagePrinters
    {
        get
        {
            using (Gate())
            {
                return [.. _target.Devices.Installed.OfType<OutputDevice>().Where(device => device.Job is PrinterJob)];
            }
        }
    }

    /// <summary>
    ///  Does something while the machine isn't running, such as reading what it changes.
    /// </summary>
    /// <param name="action">What to do.</param>
    internal void WhilePaused(Action action)
    {
        using (Gate()) { action(); }
    }

    /// <summary>
    ///  Puts a front panel switch up or down, or pushes a spring-return one that way. One of those does nothing on a
    ///  machine that is off.
    /// </summary>
    /// <param name="item">The switch.</param>
    /// <param name="up">Whether it goes up.</param>
    internal void PressPanel(PanelSwitch item, bool up)
    {
        using (Gate())
        {
            if (_target.Devices.Panel is not { } panel || (item.Bit is null && !_started)) { return; }
            panel.Press(item, up);
            _panelSwitches = panel.Switches;
            if (item.Action(up) == PanelSwitchAction.Reset) { WasReset(); }
        }
    }

    /// <summary>
    ///  Puts the front panel's switches that stay where they are put as another host's machine of the same kind has them.
    /// </summary>
    /// <param name="before">The other host.</param>
    internal void TakePanelSwitches(MachineHost before)
    {
        using (Gate())
        {
            if (_target.Devices.Panel is not { } panel || before.FrontPanel != panel.Layout) { return; }
            panel.Switches = before._panelSwitches;
            _panelSwitches = panel.Switches;
        }
    }

    /// <summary>
    ///  Copies how bright the front panel's lights are, as of the newest frame, and asks for another.
    /// </summary>
    /// <param name="levels">Each light's level, from 0 to 255, in the layout's order.</param>
    /// <returns>The switches that stay where they are put; a set bit is one up.</returns>
    internal int TakePanel(Span<byte> levels)
    {
        _panelWanted = true;
        _frameWanted = true;
        lock (_frameLock)
        {
            if (_started) { _panelLevels.CopyTo(levels); }
            else { levels.Clear(); }
        }

        return _panelSwitches;
    }

    private DeviceState StateOf(IDevice device) =>
        Running ? DeviceState.Of(device) : DeviceState.Of(device).WithPowerOff();

    /// <summary>
    ///  Gets each device as the Disks, Tapes and Cartridges section shows it.
    /// </summary>
    /// <returns>The devices, in the machine's order.</returns>
    internal IReadOnlyList<DeviceState> DeviceStates()
    {
        // How the journal keeps each changed disk, while the machine runs and checkpoints it.
        RecoveryJournal? checkpointed = _checkpoints?.Journal;
        using (Gate())
        {
            return [.. _target.Devices.Installed.Select(device => StateOf(device) with
            {
                Kept = device is IMediumSlot { Medium: { IsDirty: true } medium } && MediaActions.IsKept(medium),
                Recovery = checkpointed is null ? null : MediaActions.RecoveryOf(device, checkpointed, JournalCheckpoints.Interval),
            })];
        }
    }

    /// <summary>
    ///  Reads the disk in a drive as an image, with what the machine has written to it. The machine waits only while the
    ///  disk is copied, not while the image is made.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    /// <param name="on">Gives the machine that is on, which is another object each time it stops.</param>
    /// <param name="again">Reads the drive again, from the machine that is on then.</param>
    /// <returns>The image.</returns>
    /// <exception cref="InvalidDataException">The drive is empty, or no image format it has holds the disk.</exception>
    internal MediaImage DiskImage(string id, Func<MachineHost> on, Func<MediaImage> again)
    {
        string name = id;
        string label = "";
        bool isTape = false;
        Func<DriveImage?>? make;
        using (Gate())
        {
            IDevice? device = _target.Devices.Installed.FirstOrDefault(each => each.Id == id);
            name = device?.Info.Name ?? name;
            make = device is null ? null : MediaActions.ImageOf(device);
            label = device?.Media?.Label ?? label;
            isTape = device?.Kind == DeviceKind.TapeDrive;
        }

        if (make is null) { throw new InvalidDataException($"{name} is empty."); }
        if (make() is not { } image)
        {
            throw new InvalidDataException($"{name}'s {(isTape ? "tape" : "disk")} fits no image format that Retrocore can read.");
        }

        string full = $"{Name}: {name}";
        DriveDisk drive = new(Name, id, label, full, image.Extension, image.Stamp, WhyFixed, Write) { IsTape = isTape };
        return new(full, drive, image.Bytes, again);

        string? WhyFixed() => image.IsWhole
            ? on().WhyFixed(id)
            : $"The {(isTape ? "tape" : "disk")} in {name} has parts that no image format holds, so it is not changed here.";

        DriveWrite Write(byte[] changed, DiskStamp expected)
        {
            while (true)
            {
                MachineHost host = on();
                DriveWrite write = host.WriteDisk(id, changed, image.Extension, expected, label);

                // The machine may have stopped, and be another now, while its disk was changed.
                if (on() == host) { return write; }
            }
        }
    }

    // Why the disk in a drive cannot be changed now, or null when it can.
    private string? WhyFixed(string id)
    {
        using (Gate())
        {
            return _target.Devices.Installed.FirstOrDefault(each => each.Id == id) is { } device
                ? MediaActions.WhyNotRewritten(device)
                : null;
        }
    }

    /// <summary>
    ///  Gets which disk a drive has, and how it is, without reading it.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    /// <returns>The disk's stamp, or null for an empty drive or none.</returns>
    internal DiskStamp? StampOf(string id)
    {
        using (Gate()) { return StampOf(_target.Devices.Installed.FirstOrDefault(each => each.Id == id)); }
    }

    private static DiskStamp? StampOf(IDevice? device) =>
        device is IMediumSlot { Medium: { } medium } ? DiskStamp.Of(medium) : null;

    /// <summary>
    ///  Puts a changed disk in a drive in place of the one there, between two instructions of the machine.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    /// <param name="image">The changed disk as an image.</param>
    /// <param name="extension">The image's extension, without the dot.</param>
    /// <param name="expected">The disk to replace, as it was then.</param>
    /// <param name="label">That disk's label.</param>
    /// <returns>What came of it.</returns>
    /// <exception cref="ArgumentException">There is no such drive, or it does not take the image.</exception>
    /// <exception cref="InvalidDataException">
    ///  The image does not read as the kind of disk that the drive has.
    /// </exception>
    /// <exception cref="IOException">
    ///  The disk in the drive cannot be changed, or is another image's, or the image could not be written for the drive
    ///  to read.
    /// </exception>
    /// <exception cref="UnauthorizedAccessException">The image could not be written for the drive to read.</exception>
    private DriveWrite WriteDisk(string id, byte[] image, string extension, DiskStamp expected, string label)
    {
        using (Gate())
        {
            IDevice device = _target.Devices.Installed.FirstOrDefault(device => device.Id == id)
                ?? throw new ArgumentException($"There is no device '{id}'.");

            JsonObject answer;
            try
            {
                answer = MediaActions.Rewrite(device, image, extension, expected, label, Act);
                _checkpoints?.History.Look(_target.Devices.Installed);
            }
            finally
            {
                RefreshHardwareCache();
                CommitOff();
            }

            return new(answer.String("outcome") == "rewritten", StampOf(device) ?? expected, answer.String("undo"));

            void Act(string action, JsonObject args) => _target.Devices.DeviceAction(device, action, args);
        }
    }

    /// <summary>
    ///  Gets whether the machine keeps its changed disks and tapes past stopping and closing, in its recovery journal:
    ///  it has one, and the journal's last commit went through, so Stop, Restart and closing need not ask about them.
    /// </summary>
    internal bool KeepsChanges => _journal is { Failure: null };

    /// <summary>
    ///  Gets whether the host holds the machine's recovery journal, which no other host or session can take meanwhile.
    /// </summary>
    internal bool HasJournal => _journal is not null;

    /// <summary>
    ///  Gets whether the host held the journal and let go of it: as the machine started, not able to take it for the
    ///  machine's session, or as another machine was to replace it (<see cref="CloseJournal"/>). Its disks are still
    ///  this machine's, for another machine to empty; a journal another process had all along is not.
    /// </summary>
    internal bool LetGoOfJournal { get; private set; }

    /// <summary>
    ///  Gets the journal's revision as the host holds it, which changes whenever what it keeps changes, or null: what
    ///  a question about its kept disks names, so a disk kept since is not let go unasked. It is null with no journal, or
    ///  when the journal cannot be read now, and matches no question.
    /// </summary>
    internal string? JournalRevision
    {
        get
        {
            try
            {
                return _journal?.Revision();
            }
            catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
            {
                return null;
            }
        }
    }

    /// <summary>
    ///  Gets the devices whose media have changes that can be saved and are not.
    /// </summary>
    internal IReadOnlyList<DeviceState> Unsaved =>
        [.. DeviceStates().Where(device => device.Media?.Changed == true && device.Can(MediaOperations.Save))];

    /// <summary>
    ///  Gets whether any disk has changes not saved to its image, in a drive or ejected from one by the machine.
    /// </summary>
    internal bool HasUnsaved => Unsaved.Count != 0 || UnsavedEjected().Count != 0;

    /// <summary>
    ///  Gets whether setting the machine up again would lose a disk's or tape's changes: one the recovery journal cannot
    ///  keep, or any when it keeps none.
    /// </summary>
    internal bool HasUnsavedToLose => KeepsChanges
        ? Unsaved.Any(device => !Keeps(device.Id)) || UnsavedEjected(unkept: true).Count != 0
        : HasUnsaved;

    /// <summary>
    ///  Gets whether the recovery journal keeps the changed medium in a drive: one read from an image, in a drive the
    ///  machine can put it back in. A disk the machine ejected is kept when it was read from an image
    ///  (<see cref="UnsavedEjected"/>).
    /// </summary>
    /// <param name="id">The drive's id.</param>
    /// <returns>True when the journal keeps it.</returns>
    internal bool Keeps(string id) => KeepsChanges && FromImage(id);

    /// <summary>
    ///  Gets whether the medium in a drive was read from an image the drive can read again in its place, as Revert
    ///  does through the drive's insert.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    /// <returns>True when it was.</returns>
    internal bool FromImage(string id)
    {
        using (Gate())
        {
            return _target.Devices.Installed.FirstOrDefault(device => device.Id == id) is { } device
                && device is IMediumSlot { Medium: { } medium }
                && device.Info.Operations.HasFlag(MediaOperations.Insert)
                && MediaActions.Source(medium) is not null;
        }
    }

    /// <summary>
    ///  Gets what was wrong as the host was built: a recovery journal another session has, or one that could not be
    ///  read and was set aside, and a launch image or other start file that is gone.
    /// </summary>
    internal IReadOnlyList<string> BuildProblems { get; }

    /// <summary>
    ///  Puts the disks and tapes the recovery journal kept from the machine's last run back in their drives, or among
    ///  their ejected disks, changed against their images, once the saved machine has set it up.
    /// </summary>
    /// <returns>What could not be put back, which the journal keeps as it was.</returns>
    internal List<string> Recover()
    {
        if (_journal is not { } journal) { return []; }
        using (Gate()) { return MediaActions.Recover(_target.Devices.Installed, journal); }
    }

    /// <summary>
    ///  Boots an IMSAI 8080 whose disk went in after it was built, as a saved machine's and the journal's do,
    ///  unless it runs software of its own.
    /// </summary>
    internal void BootInserted()
    {
        if (_target is not ImsaiDebugTarget imsai) { return; }
        using (Gate()) { imsai.BootInserted(); }
    }

    /// <summary>
    ///  Takes what the recovery journal had to say since the last call: that it could not be written, or can be again.
    /// </summary>
    /// <returns>The notes, each to tell the person once.</returns>
    internal List<string> TakeJournalNotes()
    {
        List<string> notes = [];
        while (_journalNotes.TryDequeue(out string? note)) { notes.Add(note); }
        return notes;
    }

    /// <summary>
    ///  Takes successful output cleanup notices since the last refresh.
    /// </summary>
    /// <returns>The cleanup notices to show.</returns>
    internal List<string> TakeOutputNotices()
    {
        using (Gate()) { return MediaActions.TakeOutputNotices(_target.Devices.Installed); }
    }

    /// <summary>
    ///  Finalizes recording and output files before the window decides whether it can close. Failures leave their
    ///  state available for a retry and are returned for an authoritative close warning.
    /// </summary>
    /// <returns>The concrete write failures that require acknowledgement.</returns>
    internal List<string> PrepareClose()
    {
        using (Gate())
        {
            List<string> notes = [];
            if (Running && !_recordingsPreparedForClose && _target is IRecordingTarget recording)
            {
                try
                {
                    recording.SaveRecordings();
                    _recordingsPreparedForClose = true;
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    string failure = $"The machine's recording file could not be written before close: {recording.RecordingName}: {exception.Message}";
                    notes.Add(failure);
                }
            }

            notes.AddRange(MediaActions.PrepareCloseOutput(_target.Devices.Installed));
            return notes;
        }
    }

    /// <summary>
    ///  Gets whether close preflight successfully finalized the target's recording file.
    /// </summary>
    internal bool RecordingsPreparedForClose => _recordingsPreparedForClose;

    /// <summary>
    ///  Lets go of printer and serial bindings after close preflight has succeeded and final close work has begun.
    /// </summary>
    /// <returns>Any output that could not be finalized.</returns>
    internal List<string> CommitCloseOutput()
    {
        using (Gate()) { return MediaActions.CommitCloseOutput(_target.Devices.Installed); }
    }

    /// <summary>
    ///  Lets go of the recovery journal before another host takes it: a running machine's changed disks and tapes are
    ///  kept one last time and its session closed as cleanly ended; an off machine's journal, which every change to it
    ///  has committed, is let go as it is.
    /// </summary>
    /// <returns>
    ///  What went wrong, when the last commit could not be written and the journal keeps the disks as of its last
    ///  checkpoint; or null.
    /// </returns>
    internal string? CloseJournal()
    {
        JournalCheckpoints? checkpoints = _checkpoints;
        _checkpoints = null;
        if (_journal is not { } journal) { return null; }
        _journal = null;
        LetGoOfJournal = true;
        if (checkpoints is null)
        {
            journal.Release();
            return null;
        }

        string? failure = null;
        try
        {
            IReadOnlyList<IDevice> devices;
            using (Gate())
            {
                // The last checkpoint takes every changed disk whole: one still being written may drop a snapshot
                // this one would reuse.
                devices = _target.Devices.Installed;
                checkpoints.Dispose();
                journal.Commit(checkpoints.Last(devices), close: true);
            }
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            failure = $"The recovery journal could not be written as the machine stopped; it keeps the disks and tapes as of its last checkpoint: {exception.Message}";
        }
        finally
        {
            // The versions the run took are written before the next machine takes the history.
            checkpoints.History.Finish(JournalCheckpoints.FinishTimeout);
            _finalHistoryFailure = checkpoints.History.FinishOutcome?.Failure;
            if (_finalHistoryFailure is { } historyFailure)
            {
                _journalNotes.Enqueue($"The media history could not be written as the machine stopped: {historyFailure}");
            }
        }

        return failure;
    }

    /// <summary>
    ///  Gets the unresolved media-history failure captured by the final finish boundary, or null.
    /// </summary>
    internal string? FinalHistoryFailure => _finalHistoryFailure;

    /// <summary>
    ///  Keeps the running machine's changed disks and tapes in its journal now, as its next checkpoint would, and
    ///  returns once they are committed as of the call, after any checkpoint already running. The window closing asks
    ///  for one, holding the machine still first so a running checkpoint stops waiting for a drive, and a journal that
    ///  cannot be written is known before the app goes; the tests ask for one rather than wait 30 seconds.
    /// </summary>
    internal void CheckpointNow() => _checkpoints?.CheckpointAndWait();

    /// <summary>
    ///  Ends the host as the process ending would, for the tests of a crash: the run thread stops and the journal's lock
    ///  goes, with nothing written, so its session still says it has not ended.
    /// </summary>
    internal void Abandon()
    {
        _checkpoints?.Dispose();
        _checkpoints?.History.Dispose();
        _checkpoints = null;
        _stopping = true;
        _wakeRun.Set();
        if (_thread.IsAlive) { _thread.Join(); }
        _journal?.Release();
        _journal = null;
    }

    // Runs a checkpoint's look at the machine under the gate, while it still keeps the journal.
    private List<JournalDisk>? UnderMachine(Func<IReadOnlyList<IDevice>, bool, List<JournalDisk>> take)
    {
        using (Gate())
        {
            if (_checkpoints is null) { return null; }
            bool running = _stopped is null && _target.CycleCount < _holdAt;
            List<JournalDisk> disks = take(_target.Devices.Installed, running);

            // A checkpoint looks again while a drive is writing; the RAM is written with the look that ends it.
            if (!disks.Exists(disk => disk.Waiting)) { CheckpointRecordings(); }
            return disks;
        }
    }

    // Writes what the target keeps in a file of its own (such as the Model 100's RAM image) at a checkpoint, if it has
    // changed, saying when it cannot be written, and when it can again.
    private void CheckpointRecordings()
    {
        if (_target is not IRecordingTarget recording) { return; }
        string? note = null;
        try
        {
            recording.CheckpointRecordings();
            if (_recordingFailing) { note = $"{recording.RecordingName} can be written again."; }
            _recordingFailing = false;
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            if (!_recordingFailing)
            {
                note = $"{recording.RecordingName} could not be written at a checkpoint: {exception.Message}";
            }

            _recordingFailing = true;
        }

        if (note is not null) { _journalNotes.Enqueue(note); }
    }

    // After a commit, says when the journal cannot be written, and when it can again.
    private void Kept(RecoveryJournal journal)
    {
        string? failure = journal.Failure;
        lock (_journalNotes)
        {
            if ((failure is not null) == _journalFailing) { return; }
            _journalFailing = failure is not null;
        }

        _journalNotes.Enqueue(failure is null
            ? "The recovery journal can be written again."
            : $"The recovery journal could not be written, so changes since its last checkpoint would be lost if Retrocore stopped unexpectedly: {failure}");
    }

    private void HistoryStatus(string? failure)
    {
        string message;
        if (failure is null) { message = "The media history can be written again."; }
        else { message = $"The media history could not be written: {failure}"; }
        _journalNotes.Enqueue(message);
    }

    // An off machine's change, as a kept disk saved or let go, is committed to its journal at once, as the extension's
    // off machine commits each; a running machine's waits for its next checkpoint.
    private void CommitOff()
    {
        if (_checkpoints is not null || _journal is not { } journal) { return; }
        try
        {
            journal.Commit(MediaActions.Journal(_target.Devices.Installed, journal));
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            _journalNotes.Enqueue($"The recovery journal could not be written: {exception.Message}");
        }
    }

    /// <summary>
    ///  Lists a drive's disk's versions in the media history, or compares two, as <c>retro/mediaHistory</c> does.
    /// </summary>
    /// <param name="args">The request's arguments: the drive's <c>id</c>, and <c>compare</c> to compare.</param>
    /// <returns>The versions, or the comparison.</returns>
    /// <exception cref="ArgumentException">There is no such device.</exception>
    internal JsonObject History(JsonObject args)
    {
        return MediaActions.HistoryRequest(args, action =>
        {
            using (Gate()) { action(_target.Devices.Installed); }
        });
    }

    /// <summary>
    ///  Changes a device's media, as <c>retro/device</c> does: inserts, records, ejects, protects or saves.
    /// </summary>
    /// <param name="id">The device's id.</param>
    /// <param name="action">The action, such as <c>insert</c>.</param>
    /// <param name="args">Its arguments, such as the image's <c>path</c>.</param>
    /// <param name="keepBlank">Persists an off-machine blank attachment before the previous disk is let go.</param>
    /// <returns>
    ///  Media's answer, as the debug adapter gives it, such as <c>changed</c> for a changed disk that would leave its
    ///  drive; null when the machine simply acted.
    /// </returns>
    /// <exception cref="ArgumentException">
    ///  There is no such device, or the action or its arguments are wrong.
    /// </exception>
    internal JsonObject? DeviceAction(string id, string action, JsonObject args, Action<JsonObject>? keepBlank = null)
    {
        using (Gate())
        {
            IDevice device = _target.Devices.Installed.FirstOrDefault(device => device.Id == id)
                ?? throw new ArgumentException($"There is no device '{id}'.");

            if (!Running
                && action == "createBlank"
                && device.Info.Blanks.Any(blank => blank.Id == args.String("blank") && blank.Creation == BlankCreation.Record))
            {
                throw new InvalidOperationException($"A blank {device.Info.Name} tape can only be created while the machine runs.");
            }

            // The host saves disks and holds back a changed disk that would leave its drive, as the debug adapter does.
            JsonObject? answer;
            bool commit = action != "createBlank";
            try
            {
                MediaActions.UseCopy(device, action, args);
                answer = MediaActions.Device(device, action, args, Act, _target.Devices.Installed);
                if (answer is null) { _target.Devices.DeviceAction(device, action, args); }
                MediaActions.ForgetCopy(device, action, args, answer);
                commit |= answer?.String("outcome") != "changed";
                _checkpoints?.History.Look(_target.Devices.Installed);
            }
            finally
            {
                RefreshHardwareCache();
                if (commit) { CommitOff(); }
            }

            return answer;

            void Act(string what, JsonObject with)
            {
                if (keepBlank is null)
                {
                    _target.Devices.DeviceAction(device, what, with);
                    return;
                }

                IMediumSlot? slot = device as IMediumSlot;
                IMedium? previous = slot?.Medium;
                bool dirty = previous?.IsDirty == true;
                MediaState? state = device.Media;
                _target.Devices.DeviceAction(device, what, with);
                try
                {
                    JsonObject captured = MachineConfiguration.Capture(_target);
                    if (dirty && previous is not null && MediaActions.Source(previous) is { } source)
                    {
                        _journal?.NoteBlankReplacement(captured, id, source.Id);
                    }

                    keepBlank(captured);
                }
                catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
                {
                    if (previous is not null && state is { } media)
                    {
                        slot?.Mount(previous, media.Label, media.Format);
                        if (dirty && !previous.IsDirty) { previous.MarkChanged(); }
                    }
                    else
                    {
                        slot?.Unmount();
                    }

                    throw;
                }
            }
        }
    }

    /// <summary>
    ///  Gets the machine's own copy of an archive's image, which a drive takes in its place.
    /// </summary>
    /// <param name="path">The image's full path.</param>
    /// <returns>The copy's full path, or null when the machine has none.</returns>
    internal string? OwnCopyOf(string path)
    {
        using (Gate())
        {
            return _home?.CopyOf(path) is { } copy && MediaLibraries.ArchiveOf(path) is not null ? copy : null;
        }
    }

    /// <summary>
    ///  Gets what a file is the machine's own copy of.
    /// </summary>
    /// <param name="copy">The file's full path.</param>
    /// <returns>
    ///  The image, as <see cref="MachineHome.OriginalOf"/> gives it, or null for a file that is no such copy.
    /// </returns>
    internal JsonObject? OriginalOf(string copy)
    {
        using (Gate()) { return _home?.OriginalOf(copy); }
    }

    /// <summary>
    ///  Forgets that a file, just written with another disk, was the machine's own copy of an archive's image.
    /// </summary>
    /// <param name="path">The file's full path.</param>
    internal void ForgetCopy(string path)
    {
        using (Gate()) { _home?.Add(path, original: null, sha256: null); }
    }

    /// <summary>
    ///  Changes the installed hardware, as <c>retro/hardware</c> does: adds or removes a card, or sets a switch.
    /// </summary>
    /// <param name="id">The hardware row's id, such as <c>slot5</c>.</param>
    /// <param name="action">The action, such as <c>addDiskII</c>.</param>
    /// <param name="args">Its arguments.</param>
    /// <param name="notes">Takes what to tell the person of the output of a card removed, or null.</param>
    /// <returns>
    ///  Media's answer, such as <c>changed</c> for a card with a changed disk; null when the machine acted.
    /// </returns>
    /// <exception cref="ArgumentException">The action or its arguments are wrong.</exception>
    internal JsonObject? HardwareAction(string id, string action, JsonObject args, List<string>? notes = null)
    {
        using (Gate())
        {
            string[]? ids = _target.Devices.Hardware().FirstOrDefault(row => row.Id == id)?.Devices;
            try
            {
                if (MediaActions.Hardware(ids, _target.Devices.Installed, action, args) is { } held) { return held; }
                Action? removed = MediaActions.Removed(ids, _target.Devices.Installed, action, said => notes?.Add(said));
                _target.Devices.HardwareAction(id, action, args);
                removed?.Invoke();
                MediaActions.MachineOf(_target.Devices.Installed, _recoveryId);
                MediaActions.HomeOf(_target.Devices.Installed, _home);
                _checkpoints?.History.Look(_target.Devices.Installed);
            }
            finally
            {
                RefreshHardwareCache();
                CommitOff();
            }
        }

        _frameWanted = true;
        return null;
    }

    /// <summary>
    ///  Writes an Apple IIgs's battery RAM to its file, when a card that went in or came out of the machine while off
    ///  changed its slot's setting; a machine that runs writes it as it stops.
    /// </summary>
    /// <exception cref="IOException">The file could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal void SaveSlotSettings()
    {
        using (Gate())
        {
            if (!Running && _target is Apple2gsDebugTarget iigs) { iigs.SaveSlotSettings(); }
        }
    }

    /// <summary>
    ///  Gets what a drive called a disk the machine ejected from it, which the host keeps until it is saved or let go.
    /// </summary>
    /// <param name="id">The drive's id.</param>
    /// <param name="ejected">The ejected disk's id.</param>
    /// <returns>Its label, such as its image's path, or null when it is no longer kept.</returns>
    internal string? EjectedLabel(string id, string ejected)
    {
        using (Gate())
        {
            return _target.Devices.Installed.FirstOrDefault(device => device.Id == id) is { } device
                ? MediaActions.Ejected(device).FirstOrDefault(kept => kept.Id == ejected)?.Label
                : null;
        }
    }

    /// <summary>
    ///  Gets the changed disks the machine ejected from its drives, which the host keeps until they are saved or let go.
    /// </summary>
    /// <param name="unkept">
    ///  Whether only those the recovery journal does not keep: every one when it keeps none, or one with no image.
    /// </param>
    /// <returns>Each one's drive, its id among the drive's ejected disks, and its label.</returns>
    internal IReadOnlyList<(DeviceState Drive, string Ejected, string Label)> UnsavedEjected(bool unkept = false)
    {
        bool keeps = KeepsChanges;
        using (Gate())
        {
            return [.. _target.Devices.Installed.SelectMany(device => MediaActions.Ejected(device)
                .Where(kept => kept.Medium.IsDirty && !(unkept && keeps && MediaActions.Source(kept.Medium) is not null))
                .Select(kept => (StateOf(device), kept.Id, kept.Label)))];
        }
    }

    /// <summary>
    ///  Captures the machine's cards and media, as a saved machine keeps them.
    /// </summary>
    /// <returns>The saved machine.</returns>
    internal JsonObject Capture()
    {
        using (Gate()) { return MachineConfiguration.Capture(_target); }
    }

    /// <summary>
    ///  Restores cards and media a saved machine kept.
    /// </summary>
    /// <param name="saved">The saved machine.</param>
    /// <returns>What could not be restored.</returns>
    internal List<string> Restore(JsonObject saved)
    {
        using (Gate())
        {
            try
            {
                return MachineConfiguration.Restore(_target, saved);
            }
            finally
            {
                RefreshHardwareCache();
            }
        }
    }

    /// <summary>
    ///  Writes what the machine keeps between sessions to its own file, such as the Model 100's RAM image, as a debug
    ///  session does when it ends. A tape's recording is a changed tape, which the machine's Stop asks about as it does
    ///  a disk.
    /// </summary>
    /// <exception cref="IOException">The file could not be written.</exception>
    /// <exception cref="UnauthorizedAccessException">The file cannot be written.</exception>
    internal void SaveRecordings()
    {
        using (Gate()) { (_target as IRecordingTarget)?.SaveRecordings(); }
    }

    /// <summary>
    ///  Gets the BASIC program in the machine's memory, as the Built In section's BASIC program row summarises it.
    /// </summary>
    /// <returns>The dialect's name and the program's lines, or null for a machine with no BASIC.</returns>
    internal (string DisplayName, int Lines)? Basic()
    {
        using (Gate()) { return BasicCore(); }
    }

    /// <summary>
    ///  Captures everything the window and side pane display on their periodic refresh under one gate acquisition.
    /// </summary>
    /// <param name="includeBasic">Whether to read the BASIC line count when the machine is running.</param>
    /// <returns>The refresh snapshot.</returns>
    internal MachineHostSnapshot SnapshotRefresh(bool includeBasic)
    {
        RecoveryJournal? checkpointed = _checkpoints?.Journal;
        using (Gate())
        {
            IReadOnlyList<IDevice> installed = _target.Devices.Installed;
            IReadOnlyList<HardwareRow> hardware = HardwareNow();
            List<DeviceState> devices = [];
            HashSet<string> fromImageIds = [];
            List<(DeviceState Drive, string Ejected, string Label)> unsavedEjected = [];
            foreach (IDevice device in installed)
            {
                DeviceState state = StateOf(device);
                devices.Add(state with
                {
                    Kept = device is IMediumSlot { Medium: { IsDirty: true } dirty } && MediaActions.IsKept(dirty),
                    Recovery = checkpointed is null ? null : MediaActions.RecoveryOf(device, checkpointed, JournalCheckpoints.Interval),
                });

                if (device is IMediumSlot { Medium: { } medium }
                    && device.Info.Operations.HasFlag(MediaOperations.Insert)
                    && MediaActions.Source(medium) is not null)
                {
                    fromImageIds.Add(device.Id);
                }

                foreach (KeptDisk kept in MediaActions.Ejected(device))
                {
                    if (kept.Medium.IsDirty)
                    {
                        unsavedEjected.Add((state, kept.Id, kept.Label));
                    }
                }
            }

            (string DisplayName, int Lines)? basic = includeBasic && _started ? BasicCore() : null;
            List<string> outputNotices = MediaActions.TakeOutputNotices(installed);
            bool hostAllowsSkip = _typing.Count == 0;
            bool tapeFellBack = _mediaSpeed.FallBack(tape: true, hostAllowsSkip) is not null;
            bool tapeSkipped = IsRecent(_tapeSkippedAt);
            bool diskFellBack = _mediaSpeed.FallBack(tape: false, hostAllowsSkip) is not null;
            bool diskSkipped = IsRecent(_diskSkippedAt);

            return new(
                hardware,
                devices,
                fromImageIds,
                unsavedEjected,
                basic,
                outputNotices,
                tapeFellBack,
                tapeSkipped,
                diskFellBack,
                diskSkipped);
        }
    }

    // Whether a transfer skipped within the last two seconds, while the window says so.
    private static bool IsRecent(long skippedAt) =>
        skippedAt != 0 && Stopwatch.GetElapsedTime(skippedAt).TotalSeconds < 2;

    private (string DisplayName, int Lines)? BasicCore()
    {
        if (_target.Runtimes.OfType<IBasicRuntime>().FirstOrDefault() is not { Dialect: { } dialect } basic)
        {
            return null;
        }

        try
        {
            return (dialect.DisplayName, BasicProgram.Read(dialect, basic.Memory).Lines.Count);
        }
        catch (InvalidDataException)
        {
            return (dialect.DisplayName, 0);
        }
    }

    // Must be called in the constructor or under _gate.
    private void RefreshHardwareCache()
    {
        HardwareRow? model = _target.Devices.Hardware().FirstOrDefault(row => row.Id == "model");

        // Some machines' rows, such as the PET's and the Macintosh's, are named Model, and the catalog names those machines.
        string? named = model?.Name is { } label && label != "Model" ? label : null;
        string name = named ?? MachineCatalog.Find(Configuration)?.Label ?? Configuration["machine"]?.GetValue<string>() ?? "Machine";
        bool HasRequest(string request) => _target.Devices.Requests.ContainsKey(request);
        bool oneButton = HasRequest(LisaMouseRequest)
            || HasRequest(MacMouseRequest)
            || HasRequest(IigsMouseRequest)
            || HasRequest(IicMouseRequest);

        int steppingButtons = oneButton ? 1 : 0;
        bool twoButtons = HasRequest(StMouseRequest)
            || HasRequest(IbmPcMouseRequest)
            || HasRequest(Tandy1000MouseRequest)
            || HasRequest(Mouse1351.RequestName);

        if (twoButtons) { steppingButtons = 2; }
        else if (HasRequest(AltoMouseRequest)) { steppingButtons = 3; }

        JsonObject state = _target.Devices.State();
        int mouseSlot = state["mouse"] is JsonValue slot && slot.TryGetValue(out int number) ? number : 0;
        IReadOnlyList<string> soundModes = SoundRequest() is not null
            && state["mockingboard"] is JsonValue board
            && board.TryGetValue(out bool installed)
            && installed
                ? ["off", "speaker", "mockingboard"]
                : ["off", "speaker"];

        bool lightPen = state["lightPen"] is JsonValue pen && pen.TryGetValue(out bool there) && there;
        bool koalaPad = state["koalaPad"] is JsonValue pad && pad.TryGetValue(out bool connected) && connected;
        _hardwareCache = new(
            name,
            _target.MachineModel,
            mouseSlot,
            steppingButtons,
            lightPen,
            koalaPad,
            soundModes,
            _target.MainDisplay.Monitors,
            _mediaSpeed.HasTape,
            _mediaSpeed.HasDisk,
            _mediaSpeed.HasPrintOrSerial);
    }

    /// <summary>
    ///  Presses the machine's reset.
    /// </summary>
    internal void Reset() => Reset(shift: false);

    /// <summary>
    ///  Presses the machine's reset, or the BBC Micro's SHIFT-BREAK.
    /// </summary>
    /// <param name="shift">Whether SHIFT is held, which on the BBC Micro boots its disk or tape.</param>
    internal void Reset(bool shift)
    {
        using (Gate()) { ResetCore(shift); }
    }

    /// <summary>
    ///  Resets the machine for a cartridge mount under the same gate that checks its generation.
    /// </summary>
    /// <param name="id">The slot's id.</param>
    /// <param name="generation">The mount generation the action named.</param>
    /// <returns>Whether the reset went through.</returns>
    internal bool ResetCartridge(string id, int generation)
    {
        using (Gate())
        {
            if (!MediaActions.CartridgeAtGeneration(_target.Devices.Installed, id, generation, out _)) { return false; }
            ResetCore(shift: false);
            return true;
        }
    }

    private void ResetCore(bool shift)
    {
        // The BBC Micro's SHIFT-BREAK boots its disk or tape.
        if (shift && _target is BbcDebugTarget bbc) { bbc.ShiftReset(); }
        else { _target.Reset(); }
        WasReset();
    }

    private void ClearTyping()
    {
        _typing.Clear();
        _typingFast = false;
    }

    private void WasReset()
    {
        ClearTyping();
        _stopped = null;
        _paceAgain = true;
        _mediaSpeed.ClearPrintPacing();
    }

    /// <summary>
    ///  Gets why the machine's CPU stopped, such as on an opcode that jams it, or null while it runs. The machine
    ///  waits, with its picture as it was, until <see cref="Reset()"/>.
    /// </summary>
    internal string? Stopped => _stopped;

    /// <summary>
    ///  Gets the machine's installed hardware, in its documented order.
    /// </summary>
    /// <returns>The rows.</returns>
    internal IReadOnlyList<HardwareRow> Hardware()
    {
        using (Gate()) { return HardwareNow(); }
    }

    private IReadOnlyList<HardwareRow> HardwareNow() => _started
        ? _target.Devices.Hardware()
        : [.. OffMachine.Off(_target.Devices.Hardware(), Configuration)];

    /// <summary>
    ///  Gets the text on the machine's screen, as the display panel's text rows give it, or on a machine that has only a
    ///  bitmap, such as a Spectrum or a CPC, as it can be read from that.
    /// </summary>
    /// <returns>The rows, one a line.</returns>
    internal string ScreenText()
    {
        using (Gate())
        {
            return StartupRun.ScreenText(_target.Displays[_shown]);
        }
    }

    /// <summary>
    ///  Types what a startup script has to type now, if anything.
    /// </summary>
    /// <param name="startup">The script.</param>
    internal void Type(StartupRun startup)
    {
        string? text;
        using (Gate()) { text = startup.Next(_target, _target.Displays[_shown], typing: _typing.Count != 0); }
        if (text is not null) { Type(text); }
    }

    /// <summary>
    ///  Copies the newest frame when there is one the caller has not seen.
    /// </summary>
    /// <param name="seen">The number of the frame the caller has.</param>
    /// <param name="copy">Copies the pixels, given the RGBA bytes, width and height.</param>
    /// <returns>The number of the frame now copied, or <paramref name="seen"/> when there was none newer.</returns>
    internal long TakeFrame(long seen, Action<ReadOnlySpan<byte>, int, int> copy)
    {
        _frameWanted = true;
        lock (_frameLock)
        {
            if (_frameNumber == seen || _frame.Length == 0) { return seen; }
            if (Smoke is { } smoke && _framePublished != 0)
            {
                smoke.FrameAge.Add(Stopwatch.GetElapsedTime(_framePublished).TotalMilliseconds);
            }

            copy(_frame, _frameWidth, _frameHeight);
            return _frameNumber;
        }
    }

    /// <summary>
    ///  Has the run thread stop at a cycle, exactly, and wait there until held elsewhere, so a measurement starts and
    ///  ends at whole cycles of the machine's own rather than at the run thread's slices.
    /// </summary>
    /// <param name="cycle">The cycle to stop at, or <see cref="ulong.MaxValue"/> to run on.</param>
    internal void HoldAt(ulong cycle)
    {
        // Under the gate, which the run thread holds while it reads the limit and sets the event, so a slice under
        // the old limit cannot set the event after this reset.
        using (Gate())
        {
            _held.Reset();
            _holdAt = cycle;
            _wakeRun.Set();
        }
    }

    /// <summary>
    ///  Waits for the run thread to reach the cycle <see cref="HoldAt"/> set.
    /// </summary>
    internal void WaitHeld() => _held.Wait();

    // The Lisa's mouse, which moves by steps (LisaDebugTarget's lisa/mouse).
    private const string LisaMouseRequest = "lisa/mouse";

    // The Macintosh's, which does too (MacDebugTarget's mac/mouse).
    private const string MacMouseRequest = "mac/mouse";

    // The Alto's mouse, which moves by steps and has three buttons (AltoDebugTarget's alto/mouse).
    private const string AltoMouseRequest = "alto/mouse";

    // The Apple IIgs's mouse, which moves by steps, and its keys, held while they are down (Apple2gsDebugTarget).
    private const string IigsMouseRequest = "apple2gs/mouse";
    private const string IigsKeyRequest = "apple2gs/key";

    // The Apple IIc's mouse, which moves by steps (Apple2DebugTarget).
    private const string IicMouseRequest = "apple2c/mouse";

    // The Macintosh's keys, held as the Apple IIgs's are (MacDebugTarget's mac/key).
    private const string MacKeyRequest = "mac/key";

    // The Atari ST's mouse, which moves by steps and has two buttons, and its keys (StDebugTarget).
    private const string StMouseRequest = "atarist/mouse";
    private const string StKeyRequest = "atarist/key";

    // The IBM PC's mouse on its serial port, which has two buttons, and its keys, held too (PcFamilyDebugTarget).
    private const string IbmPcMouseRequest = "ibmpc/mouse";
    private const string IbmPcKeyRequest = "ibmpc/key";

    // The Tandy 1000's mouse and keys, as the PC's (Tandy1000DebugTarget).
    private const string Tandy1000MouseRequest = "tandy1000/mouse";
    private const string Tandy1000KeyRequest = "tandy1000/key";

    // The Alto's keyset, whose keys are held; its keyboard's are typed.
    private const string AltoKeysetRequest = "alto/keyset";

    // The CX5M's music keyboard, whose keys are held; its computer's are typed.
    private const string MsxMusicRequest = "msx/music";

    private static readonly string[] s_keyRequests =
        [IigsKeyRequest, MacKeyRequest, StKeyRequest, IbmPcKeyRequest, Tandy1000KeyRequest, AltoKeysetRequest, MsxMusicRequest];

    // The machine's request that holds a key down, or null for one without any.
    private string? KeyRequest() => s_keyRequests.FirstOrDefault(_target.Devices.Requests.ContainsKey);

    // The machine's own request that changes its sound, such as apple2/sound, or null.
    private string? SoundRequest() => _target.Devices.Requests.Keys.FirstOrDefault(key => key.EndsWith("/sound", StringComparison.Ordinal));

    // The machine's request for its Apple keys or game-port buttons, such as apple2/button, or null.
    private string? ButtonRequest() => _target.Devices.Requests.Keys.FirstOrDefault(key => key.EndsWith("/button", StringComparison.Ordinal));

    /// <summary>
    ///  Looks back along a Teletype's paper, when the machine has one.
    /// </summary>
    /// <param name="lines">The lines to go back, or less than zero to go forward.</param>
    /// <returns>Whether there is paper.</returns>
    internal bool LookBack(int lines)
    {
        using (Gate())
        {
            if (!_target.Devices.Requests.TryGetValue("retro/paper", out Func<JsonObject, JsonObject>? look))
            {
                return false;
            }

            look(new JsonObject { ["back"] = lines });
        }

        _frameWanted = true;
        return true;
    }

    // The machine's request that clears its terminal's screen, such as apple1/clearScreen, or null.
    private string? ClearRequest() => _target.Devices.Requests.Keys.FirstOrDefault(key => key.EndsWith("/clearScreen", StringComparison.Ordinal));

    // Types the next pasted key once its time has come, and sets the time of the one after: longer after a RETURN.
    private void TypeNext()
    {
        if (_target.MachineTicks < _typingDue) { return; }
        int next = _typing.Dequeue();
        if (_typing.Count == 0) { _typingFast = false; }
        _target.Input.Key(next);

        // Without a pace of its own, 30 keys a second and a quarter second for each line, which any of their
        // keyboard queues keeps up with.
        double clock = _target.MachineHertz;
        (ulong key, ulong line) = _target.Input.TypingPace is { } pace
            ? ((ulong)(pace.Key * clock / _target.ClockHertz), (ulong)(pace.Line * clock / _target.ClockHertz))
            : ((ulong)(clock / 30), (ulong)(clock / 4));

        _typingDue = _target.MachineTicks + (next == '\r' ? line : key);
    }

    // Takes the gate for the window, telling the run thread to let it in.
    private Lock.Scope Gate()
    {
        long requested = Smoke is null ? 0 : Stopwatch.GetTimestamp();
        Interlocked.Increment(ref _waiting);
        Lock.Scope scope = _gate.EnterScope();
        Interlocked.Decrement(ref _waiting);
        if (requested != 0)
        {
            Smoke?.GateWait.Add(Stopwatch.GetElapsedTime(requested).TotalMilliseconds);
        }

        return scope;
    }

    // Keep timer cleanup outside the hot loop's exception regions.
    private void RunThread()
    {
        using (_timer) { Run(); }
    }

    private void Run()
    {
        long paceTime = 0;
        ulong paceCycles = 0;
        double paceClock = 0;
        while (!_stopping)
        {
            Task? opening;
            bool ahead;
            lock (_gate)
            {
                IReadOnlyList<IAudioOutput> sources = _target.Audio;
                if (SoundOn
                    && _speed == 1
                    && _stopped is null
                    && _target.CycleCount < _holdAt
                    && sources[0].Format is { } format
                    && (opening = _audio.Prepare(format.Rate, format.Channels)) is not null)
                {
                    _paceAgain = true;
                    goto WaitForAudio;
                }

                if (_paceAgain)
                {
                    paceTime = Stopwatch.GetTimestamp();
                    paceCycles = _target.MachineTicks;
                    _paceAgain = false;
                }

                long slice = Stopwatch.GetTimestamp();
                double speed = _speed;

                // A machine that changes its own clock, as the Model 4 does between 2 and 4 MHz, is paced from the
                // change at its new clock: the old clock's time is not counted again at the new one.
                double clock = _target.MachineHertz;
                if (clock != paceClock)
                {
                    paceTime = slice;
                    paceCycles = _target.MachineTicks;
                    paceClock = clock;
                }

                // Fast operations unthrottle the machine. Pacing starts over once they finish.
                bool accelerated = speed != 0 && (_mediaSpeed.Accelerated
                    || ((_fastPaste || _typingFast) && _typing.Count != 0));

                if (accelerated)
                {
                    paceTime = slice;
                    paceCycles = _target.MachineTicks;
                }
                else if (_accelerated)
                {
                    // Pacing starts from here: the last fast slice ran the machine well ahead of its start.
                    paceTime = slice;
                    paceCycles = _target.MachineTicks;
                    _audio.Clear();
                }

                _accelerated = accelerated;
                // As fast as it can, the machine runs whole slices and never sleeps for pacing.
                ulong due = speed == 0 || accelerated
                    ? ulong.MaxValue
                    : paceCycles + (ulong)(Stopwatch.GetElapsedTime(paceTime).TotalSeconds * clock * speed);

                // Too far behind, as after the window was dragged, or too far ahead, as nothing else should leave it:
                // keep time from here rather than racing to catch up or waiting for the clock.
                ulong lag = (ulong)(clock * speed * MaximumLagSeconds);
                if (speed != 0 && !accelerated && (due > _target.MachineTicks + lag || due + lag < _target.MachineTicks))
                {
                    paceTime = slice;
                    paceCycles = _target.MachineTicks;
                    due = paceCycles;
                }

                ulong holdAt = _holdAt;

                // A picture that lingers is made of every frame, each taken once the beam has been all the way round
                // since the last. Sped up, there are more than are worth drawing, so it is made of those shown.
                bool everyFrame = _persistence != PicturePersistence.None && speed is > 0 and <= 1 && !accelerated;

                // With no debugger attached, the machine runs without the debugger's tracking, in batches between
                // looks at the clock. End the slice at a batch boundary if the window is waiting for the gate.
                try
                {
                    while (_stopped is null
                        && _target.MachineTicks < due
                        && _target.CycleCount < holdAt
                        && Volatile.Read(ref _waiting) == 0
                        && Stopwatch.GetElapsedTime(slice).TotalMilliseconds < SliceMilliseconds)
                    {
                        // Pasted keys go in as the machine reaches each one's time.
                        if (_typing.Count != 0) { TypeNext(); }
                        int maximum = (int)Math.Min((ulong)BatchCycles, holdAt - _target.CycleCount);
                        ulong until = everyFrame ? Math.Min(due, FrameDue()) : due;
                        // Stop at the next key's guest time even when a fast slice could run past it.
                        if (_typing.Count != 0) { until = Math.Min(until, _typingDue); }
                        if (_mediaSpeed.RunWithinMachineTicks(
                            until - _target.MachineTicks, maximum, allowSkip: _typing.Count == 0) is { } skipped)
                        {
                            if (skipped is ITapeDrive) { _tapeSkippedAt = Stopwatch.GetTimestamp(); }
                            else { _diskSkippedAt = Stopwatch.GetTimestamp(); }
                        }
                    }
                }
                catch (InvalidOperationException exception)
                {
                    // The CPU stopped, as a jammed 6502 does: the machine waits for a reset rather than ending the app.
                    _stopped = exception.Message;
                }

                ahead = _stopped is not null || _target.MachineTicks >= due || _target.CycleCount >= holdAt;
                if (_frameWanted)
                {
                    _frameWanted = false;
                    Publish(everyFrame && _stopped is null && _target.CycleCount < holdAt);

                    // Printers and serial ports write what they hold to their files as often as the screen is drawn.
                    MediaActions.FlushOutput(_target.Devices.Installed);
                }

                // Queued under the gate, so that a change of speed, which clears the sound under it, never finds a
                // batch from the old speed queued after its clear.
                // The main output plays; any others are not mixed in yet, so what they make is dropped.
                if (sources[0].Take(out PcmBlock audio) && SoundOn && speed == 1 && !accelerated && _stopped is null)
                {
                    _audio.Queue(audio, Smoke?.SoundQueue);
                }

                for (int index = 1; index < sources.Count; index++)
                {
                    sources[index].Take(out _);
                }

                Volatile.Write(ref _publishedCycles, _target.CycleCount);

                _timer.SetRunning(speed != 0 && _stopped is null && _target.CycleCount < holdAt);
                // Held once the count it stops at is published, so the waiter reads it.
                if (_target.CycleCount >= holdAt) { _held.Set(); }
                Measure();

                // A disk the machine ejected is kept in the journal as it goes, not at the next checkpoint.
                if (_checkpoints is { } checkpoints && JournalCheckpoints.HasEjected(_target.Devices.Installed))
                {
                    checkpoints.Soon();
                }
            }

            while (Volatile.Read(ref _waiting) != 0) { Thread.Yield(); }
            // A held machine has no fine timer request; releasing its hold must not wait for the coarse timer.
            if (ahead) { _wakeRun.WaitOne(1); }

            continue;

        WaitForAudio:
            // Leave the gate free, and recheck Stop or a change of sound settings without waiting for the driver.
            _timer.SetRunning(running: false);

            opening.Wait(millisecondsTimeout: 10);
        }
    }

    // The machine tick to take the next frame's picture at, a frame after the last, after taking the one that is due now.
    private ulong FrameDue()
    {
        ulong now = _target.MachineTicks;
        if (now >= _frameDue)
        {
            IDisplay display = _target.Displays[_shown];
            double hertz = display.FramesPerSecond;
            double ticks = _target.MachineHertz / (hertz > 0 ? hertz : UnknownFramesPerSecond);

            // One frame on from the last, unless there was none, or it was longer ago than that.
            bool next = now < _frameDue + ticks;
            Linger(display, next);
            _frameDue = (next ? _frameDue : now) + ticks;
        }

        return (ulong)Math.Ceiling(_frameDue);
    }

    // Gives the frame the display has now to the picture that lingers.
    private void Linger(IDisplay display, bool next)
    {
        if (_afterglowStale)
        {
            _afterglowStale = false;
            _afterglow.Clear();
        }

        ReadOnlySpan<byte> pixels = Picture(display, out int width, out int height, out int lines);
        if (pixels.IsEmpty) { return; }
        _afterglow.Take(MemoryMarshal.Cast<byte, uint>(pixels[..(width * height * 4)]), width, height, _persistence, Stopwatch.GetTimestamp(), next);
        _afterglowLines = lines;
    }

    // Renders the rows of a display that the window shows; empty when there is no picture.
    private ReadOnlySpan<byte> Picture(IDisplay display, out int width, out int height, out int lines)
    {
        ReadOnlySpan<byte> pixels = display.Render();
        (width, height) = display.Size;
        lines = display.ScanLines;
        if (width <= 0 || height <= 0 || pixels.Length < width * height * 4) { return []; }
        (int top, int rows) = PictureShape.Shown(KeyMapName, new PixelSize(width, height), lines);

        // Rows are left out only of a frame whose every row is a line.
        if (rows != height) { (height, lines) = (rows, rows); }
        return pixels.Slice(top * width * 4, width * height * 4);
    }

    // A display that doesn't say, as the 128's 80 columns, is taken to keep the time of the machine's first.
    private bool IsFifty(IDisplay display)
    {
        double hertz = display.FramesPerSecond;
        if (hertz == 0) { hertz = _target.MainDisplay.FramesPerSecond; }
        return hertz is > 48 and < 52;
    }

    // Renders the video into the frame the window takes. A picture that lingers is drawn from the frames taken one by one
    // as the machine drew them, or, where they are not taken so, from the one there is now.
    private void Publish(bool everyFrame)
    {
        if (_target.Devices.Panel is { } panel)
        {
            // The lights are averaged from one time the panel is drawn to the next, whatever frames the screen takes.
            if (_panelWanted)
            {
                _panelWanted = false;
                lock (_frameLock) { panel.Levels(running: _stopped is null).CopyTo(_panelLevels); }
            }

            _panelSwitches = panel.Switches;
        }

        IDisplay display = _target.Displays[_shown];
        if (_persistence != PicturePersistence.None)
        {
            if (!everyFrame || _afterglowStale || !_afterglow.HasPicture) { Linger(display, next: false); }
            if (!_afterglow.HasPicture) { return; }
            lock (_frameLock)
            {
                (_frameWidth, _frameHeight) = (_afterglow.Width, _afterglow.Height);
                _frameColor = IsColor(display.Monitor);
                _frameLines = _afterglowLines;
                _frameFiftyHertz = IsFifty(display);
                int length = _frameWidth * _frameHeight * 4;
                if (_frame.Length != length) { _frame = new byte[length]; }
                _afterglow.Show(MemoryMarshal.Cast<byte, uint>(_frame), Stopwatch.GetTimestamp());
                _frameNumber++;
                if (Smoke is not null) { _framePublished = Stopwatch.GetTimestamp(); }
            }

            return;
        }

        _afterglow.Clear();
        ReadOnlySpan<byte> pixels = Picture(display, out int width, out int height, out int lines);
        if (pixels.IsEmpty) { return; }

        lock (_frameLock)
        {
            if (_frame.Length != width * height * 4) { _frame = new byte[width * height * 4]; }
            pixels.CopyTo(_frame);
            _frameWidth = width;
            _frameHeight = height;
            _frameColor = IsColor(display.Monitor);
            _frameLines = lines;
            _frameFiftyHertz = IsFifty(display);
            _frameNumber++;
            if (Smoke is not null) { _framePublished = Stopwatch.GetTimestamp(); }
        }
    }

    private void Measure()
    {
        TimeSpan elapsed = Stopwatch.GetElapsedTime(_measureStart);
        if (elapsed.TotalSeconds < 1) { return; }
        MeasuredHertz = (_target.CycleCount - _measureCycles) / elapsed.TotalSeconds;
        _measureStart = Stopwatch.GetTimestamp();
        _measureCycles = _target.CycleCount;
    }

    /// <inheritdoc/>
    protected override void Dispose(bool disposing)
    {
        if (!disposing) { return; }
        _stopping = true;
        _wakeRun.Set();
        if (_thread.IsAlive) { _thread.Join(); }
        _audio.Dispose();
        _held.Dispose();
        _wakeRun.Dispose();

        // After the run thread has stopped, so nothing the machine sends can come after the files close, and the last
        // checkpoint keeps the machine as it stopped.
        List<string> notes = MediaActions.CloseOutput(_target.Devices.Installed);
        if (CloseJournal() is { } note) { notes.Add(note); }
        notes.AddRange(TakeJournalNotes());
        OutputNotes = notes;
        (_target as IDisposable)?.Dispose();
    }

    /// <summary>
    ///  Gets what closing the printers' and serial ports' files had to say once the host was disposed: a file that
    ///  could not take its bytes, and bytes that went to no file.
    /// </summary>
    internal IReadOnlyList<string> OutputNotes { get; private set; } = [];
}