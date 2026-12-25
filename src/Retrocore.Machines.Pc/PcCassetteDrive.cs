// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The IBM PC's cassette recorder as a device: a <c>.wav</c> recording played, or a tape recorded and saved as one.
/// </summary>
public sealed class PcCassetteDrive : ITapeDrive, IMediumSlot
{
    private string _label = "";

    /// <summary>
    ///  Builds the device over a recorder.
    /// </summary>
    /// <param name="cassette">The recorder.</param>
    internal PcCassetteDrive(PcCassette cassette) => Cassette = cassette;

    /// <inheritdoc/>
    public string Id => "cassette";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; } = new()
    {
        Name = "Cassette",
        Description = "Cassette recorder, 1000 to 2000 baud",
        Controller = "the 8255: port B runs the motor and port C reads the tape; the 8253's counter 2 writes it",
        Formats = ["wav"],
        SaveFormats = ["wav"],
        Blanks = [BlankMedium.RecordingTape("wav")],
        Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
    };

    /// <summary>
    ///  Gets the recorder.
    /// </summary>
    public PcCassette Cassette { get; }

    /// <inheritdoc/>
    public MediaState? Media => Cassette.Tape is { } tape
        ? new(_label, LevelTapeCodec.Name, WriteProtected: Cassette.Mode != TapeMode.Recording, Changed: tape.IsDirty)
        : null;

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            if (!Cassette.Motor || Cassette.AtEnd) { return DeviceActivity.Idle; }
            return Cassette.Mode switch
            {
                TapeMode.Playing => DeviceActivity.Reading,
                TapeMode.Recording => DeviceActivity.Writing,
                _ => DeviceActivity.Idle
            };
        }
    }

    /// <inheritdoc/>
    public TapeTransport Transport => new(Cassette.Motor, Cassette.Mode, Cassette.Position, Cassette.Length);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Cassette.Tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Puts a tape in and presses PLAY.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    public void Play(LevelTape tape, string label)
    {
        Cassette.Play(tape);
        _label = label;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Puts a tape in and presses RECORD.
    /// </summary>
    /// <param name="tape">The tape, which recording adds to.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    public void Record(LevelTape tape, string label)
    {
        Cassette.Record(tape);
        _label = label;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Takes the tape out.
    /// </summary>
    /// <returns>The tape, or null when the recorder was empty.</returns>
    public LevelTape? Eject()
    {
        LevelTape? tape = Cassette.Tape;
        Cassette.Stop();
        _label = "";
        MountGeneration = MountGenerations.Next();
        return tape;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (Cassette.Tape is not { } tape) { throw new InvalidOperationException("There is no tape in the recorder."); }
        _label = label;
        if (whole) { tape.MarkSaved(); } else { tape.MarkChanged(); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays from its start, as a recording put back from the recovery journal or for Undo is there to be
    ///   read; it keeps its changes until it is saved.
    ///  </para>
    /// </remarks>
    public void Mount(IMedium medium, string label, string format) =>
        Play(
            medium as LevelTape
                ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)),
            label);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();
}
