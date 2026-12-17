// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Trs80;

namespace Retrocore.Machines.Trs80;

/// <summary>
///  The cassette recorder on the cassette port.
/// </summary>
public sealed class Trs80CassetteDrive : ITapeDrive, IMediumSlot
{
    private readonly Trs80Cassette _cassette;
    private readonly bool _level1;
    private readonly string _rom;
    private readonly bool _romSwitches;
    private CassetteImage? _tape;
    private string _label = "";
    private CassetteContents _contents;

    /// <summary>
    ///  Creates the drive.
    /// </summary>
    /// <param name="cassette">The cassette interface.</param>
    /// <param name="baud">The ROM's rate: 500 for Level II, 250 for Level I.</param>
    /// <param name="motorPort">Where the motor relay is driven.</param>
    /// <param name="rom">The ROM, as a warning names it, such as <c>Level II</c> or <c>the Model 4's ROM</c>.</param>
    /// <param name="romSwitches">Whether the machine's launch can switch it to the other Level's ROM.</param>
    /// <param name="highSpeed">
    ///  Whether the ROM also plays and records 1500 baud tapes, as the Model III's and Model 4's do.
    /// </param>
    internal Trs80CassetteDrive(Trs80Cassette cassette, int baud, string motorPort, string rom, bool romSwitches, bool highSpeed = false)
    {
        _cassette = cassette;
        _level1 = baud == 250;
        _rom = rom;
        _romSwitches = romSwitches;
        Info = new()
        {
            Name = "Cassette",
            Description = highSpeed ? $"Cassette recorder, {baud} or 1500 baud" : $"Cassette recorder, {baud} baud",
            Controller = $"the cassette port, with the motor relay on port {motorPort}",
            Formats = ["cas"],
            SaveFormats = ["cas"],
            Blanks = [BlankMedium.RecordingTape("cas")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        };
    }

    /// <inheritdoc/>
    public string Id => "cassette";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the tape, or null.
    /// </summary>
    public CassetteImage? Tape => _cassette.Mode == TapeMode.Stopped ? null : _tape;

    /// <inheritdoc/>
    /// <remarks>
    ///  A tape that plays is protected; one that records has changed once the recorder hears a bit, until it is saved.
    /// </remarks>
    public MediaState? Media
    {
        get
        {
            if (Tape is not { } tape) { return null; }
            bool recording = _cassette.Mode == TapeMode.Recording;
            return new(_label, "CAS", WriteProtected: !recording, Changed: tape.IsDirty)
            {
                Contents = recording ? null : Describe(_contents),
                Warning = recording ? null : Warning(_contents)
            };
        }
    }

    /// <summary>
    ///  Gets what the tape in the deck holds, as its first recording says; unknown for a recording or no tape.
    /// </summary>
    public CassetteContents Contents => Tape is null || _cassette.Mode == TapeMode.Recording ? CassetteContents.Unknown : _contents;

    /// <inheritdoc/>
    public DeviceActivity Activity => !_cassette.MotorOn || _cassette.Mode == TapeMode.Stopped
        ? DeviceActivity.Idle
        : _cassette.Mode == TapeMode.Recording ? DeviceActivity.Writing : DeviceActivity.Reading;

    /// <inheritdoc/>
    public TapeTransport Transport => new(_cassette.MotorOn, _cassette.Mode, _cassette.Position, _cassette.Length);

    /// <summary>
    ///  Gets the T-states of one of a 500 or 250 baud tape's bit cells.
    /// </summary>
    internal int CellCycles => _cassette.CellCycles;

    /// <inheritdoc cref="Trs80Cassette.TrySkip(int, int)"/>
    internal bool TrySkip(int from, int to) => _cassette.TrySkip(from, to);

    /// <summary>
    ///  Loads a tape to play from the start.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    public void Play(CassetteImage tape, string label)
    {
        _cassette.Play(tape);
        _tape = tape;
        _label = label;
        _contents = CassetteFormat.Detect(tape.Bytes);
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Loads a tape to record onto, appending what the machine records.
    /// </summary>
    /// <param name="tape">The tape, which receives what the machine records.</param>
    /// <param name="label">What the host calls it, such as the path it will be saved to.</param>
    public void Record(CassetteImage tape, string label)
    {
        _cassette.Record(tape);
        _tape = tape;
        _label = label;
        _contents = CassetteContents.Unknown;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Stops the deck, finishing a recording, and ejects the tape.
    /// </summary>
    /// <returns>The tape, or null when the deck was empty.</returns>
    public CassetteImage? Eject()
    {
        CassetteImage? tape = Tape;
        _cassette.Stop();
        _tape = null;
        _label = "";
        MountGeneration = MountGenerations.Next();
        return tape;
    }

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (Tape is not { } tape) { throw new InvalidOperationException("There is no tape in the recorder."); }
        _label = label;
        if (whole) { tape.MarkSaved(); } else { tape.MarkChanged(); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays from its start, as a recording put back from the recovery journal or for Undo is there for
    ///   <c>CLOAD</c>; it keeps its changes until it is saved.
    ///  </para>
    /// </remarks>
    public void Mount(IMedium medium, string label, string format) =>
        Play(medium as CassetteImage ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)), label);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    private static string? Describe(CassetteContents contents) => contents switch
    {
        CassetteContents.Level1 => "Level I tape (250 baud)",
        CassetteContents.Level2Basic => "Level II BASIC program (500 baud)",
        CassetteContents.Level2System => "Level II SYSTEM tape (500 baud)",
        _ => null
    };

    // Neither Level's ROM reads the other's tapes: Level I's are 250 baud, Level II's 500.
    private string? Warning(CassetteContents contents) => (contents, _level1) switch
    {
        (CassetteContents.Level1, false) => $"This tape was recorded by Level I BASIC (250 baud); {_rom} can't read it. "
            + (_romSwitches ? "Switch the ROM to Level I." : "Play it on a Model I or Model III with the ROM set to Level I."),
        (CassetteContents.Level2Basic, true) => "This tape was recorded by Level II BASIC (500 baud); Level I can't read it. "
            + "Switch the ROM to Level II.",
        (CassetteContents.Level2System, true) => "This is a Level II SYSTEM tape (500 baud); Level I can't read it. "
            + "Switch the ROM to Level II.",
        _ => null
    };
}
