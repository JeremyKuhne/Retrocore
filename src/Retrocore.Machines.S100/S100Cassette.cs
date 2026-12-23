// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Altair;

namespace Retrocore.Machines.S100;

/// <summary>
///  A cassette recorder on an S-100 cassette interface: a tape of the bytes that the interface sends and receives.
/// </summary>
/// <remarks>
///  <para>
///   The interfaces have no motor control, so what moves the tape is up to each. A tape image is its bytes in order, the
///   <c>.tap</c> files Altair emulators and the MITS tape archives use. A recording is a changed tape
///   (<see cref="AltairTape"/>), saved as a disk is.
///  </para>
/// </remarks>
public abstract class S100Cassette : ITapeDrive, IMediumSlot
{
    private AltairTape? _tape;
    private TapeMode _mode;
    private int _position;
    private string _label = "";

    /// <summary>
    ///  Creates an empty recorder.
    /// </summary>
    /// <param name="controller">What the recorder is on, and its ports.</param>
    protected S100Cassette(string controller) =>
        Info = new()
        {
            Name = "Cassette",
            Description = "Cassette recorder",
            Controller = controller,
            Formats = ["tap"],
            SaveFormats = ["tap"],
            Blanks = [BlankMedium.RecordingTape("tap")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        };

    /// <inheritdoc/>
    public string Id => "cassette";

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the tape in the recorder, or null.
    /// </summary>
    public AltairTape? Tape => _tape;

    /// <summary>
    ///  Gets whether a tape that plays has no bytes left.
    /// </summary>
    public bool AtEnd => _mode == TapeMode.Playing && _position >= (_tape?.Bytes.Count ?? 0);

    /// <inheritdoc/>
    /// <remarks>
    ///  A tape that plays is protected; one that records has changed once it holds a byte, until it is saved.
    /// </remarks>
    public MediaState? Media => _tape is not { } tape
        ? null
        : new(_label, "TAP", WriteProtected: _mode == TapeMode.Playing, Changed: tape.IsDirty);

    /// <inheritdoc/>
    public DeviceActivity Activity => !Turns ? DeviceActivity.Idle : _mode switch
    {
        TapeMode.Recording => DeviceActivity.Writing,
        TapeMode.Playing when !AtEnd => DeviceActivity.Reading,
        _ => DeviceActivity.Idle
    };

    /// <inheritdoc/>
    public TapeTransport Transport => new(_mode != TapeMode.Stopped && Turns, _mode, _position, _tape?.Bytes.Count ?? 0);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => _tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Loads a tape and plays it from the start.
    /// </summary>
    /// <param name="tape">The tape's bytes.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    public void Play(ReadOnlySpan<byte> tape, string label) => Play(new AltairTape(tape), label);

    /// <summary>
    ///  Loads a tape and plays it from the start.
    /// </summary>
    /// <param name="tape">The tape, which keeps any changes it has.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    public void Play(AltairTape tape, string label)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Load(tape, label, TapeMode.Playing);
    }

    /// <summary>
    ///  Loads a blank tape to record onto.
    /// </summary>
    /// <param name="label">What the host calls it, such as the path it will be saved to.</param>
    public void Record(string label) => Record(new AltairTape(), label);

    /// <summary>
    ///  Loads a tape to record onto, appending what the interface sends.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="label">What the host calls it, such as the path it will be saved to.</param>
    public void Record(AltairTape tape, string label)
    {
        ArgumentNullException.ThrowIfNull(tape);
        Load(tape, label, TapeMode.Recording);
        _position = tape.Bytes.Count;
    }

    /// <summary>
    ///  Stops the recorder and takes the tape out.
    /// </summary>
    /// <returns>The tape, or null when the recorder was empty.</returns>
    public AltairTape? Eject()
    {
        AltairTape? tape = _tape;
        Load(tape: null, "", TapeMode.Stopped);
        return tape;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (_tape is not { } tape) { throw new InvalidOperationException("There is no tape in the recorder."); }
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
        Play(medium as AltairTape ?? throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium)), label);

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Gets whether the tape in the recorder moves, which it does unless the interface stops it.
    /// </summary>
    protected virtual bool Turns => true;

    /// <summary>
    ///  Called as a tape goes in or comes out.
    /// </summary>
    protected virtual void Loaded()
    {
    }

    /// <summary>
    ///  Gets whether a tape records.
    /// </summary>
    protected bool Records => _mode == TapeMode.Recording;

    /// <summary>
    ///  Gets whether a tape plays and has bytes left.
    /// </summary>
    protected bool HasNext => _mode == TapeMode.Playing && !AtEnd;

    /// <summary>
    ///  Plays the tape's next byte, which there must be (<see cref="HasNext"/>).
    /// </summary>
    /// <returns>The byte.</returns>
    protected byte Next() =>
        _tape is { } tape ? tape.Bytes[_position++] : throw new InvalidOperationException("There is no tape in the recorder.");

    /// <summary>
    ///  Records a byte that the interface sent, on a tape that records.
    /// </summary>
    /// <param name="value">The byte.</param>
    protected void Append(byte value)
    {
        if (_mode != TapeMode.Recording || _tape is not { } tape) { return; }
        tape.Append(value);
        _position = tape.Bytes.Count;
    }

    private void Load(AltairTape? tape, string label, TapeMode mode)
    {
        _tape = tape;
        _mode = mode;
        _position = 0;
        _label = label;
        MountGeneration = MountGenerations.Next();
        Loaded();
    }
}
