// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Ti99;

/// <summary>
///  One of the TI-99/4A's cassette recorders, CS1 or CS2, as a device: a <c>.wav</c> recording played, or a tape
///  recorded and saved as one.
/// </summary>
public sealed class Ti99CassetteDrive : ITapeDrive, IMediumSlot
{
    private readonly Ti99Cassette _cassette;
    private readonly Ti99TapeDeck _deck;
    private readonly bool _second;
    private string _label = "";

    /// <summary>
    ///  Builds the device over one of the cassette interface's decks.
    /// </summary>
    /// <param name="cassette">The cassette interface, whose 9901 ports run the motors.</param>
    /// <param name="second">Whether it is CS2's deck, rather than CS1's.</param>
    internal Ti99CassetteDrive(Ti99Cassette cassette, bool second)
    {
        _cassette = cassette;
        _second = second;
        _deck = second ? cassette.Cs2 : cassette.Cs1;
        string name = second ? "CS2" : "CS1";
        int motor = second ? Ti99Cassette.Cs2MotorPort : Ti99Cassette.Cs1MotorPort;
        Id = second ? "cs2" : "cs1";
        Info = new()
        {
            Name = name,
            ShortName = name,
            Description = "Cassette recorder",
            Controller = $"the TMS 9901: P{motor} runs the motor, P{Ti99Cassette.OutputPort} records and "
                + $"P{Ti99Cassette.InputPort} plays",
            Formats = ["wav"],
            SaveFormats = ["wav"],
            Blanks = [BlankMedium.RecordingTape("wav")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        };
    }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <summary>
    ///  Gets the deck.
    /// </summary>
    public Ti99TapeDeck Deck => _deck;

    /// <summary>
    ///  Gets the tape, or null.
    /// </summary>
    public LevelTape? Tape => _deck.Tape;

    /// <inheritdoc/>
    /// <remarks>A tape that plays is protected; one that records has changed once it holds a sample.</remarks>
    public MediaState? Media => Tape is { } tape
        ? new(_label, LevelTapeCodec.Name, WriteProtected: _deck.Mode != TapeMode.Recording, Changed: tape.IsDirty)
        : null;

    /// <inheritdoc/>
    public DeviceActivity Activity
    {
        get
        {
            if (!Motor || _deck.Mode == TapeMode.Stopped) { return DeviceActivity.Idle; }
            if (_deck.Mode == TapeMode.Recording) { return DeviceActivity.Writing; }
            return _deck.PlayDown && !_deck.AtEnd ? DeviceActivity.Reading : DeviceActivity.Idle;
        }
    }

    /// <inheritdoc/>
    public TapeTransport Transport => new(Motor, _deck.Mode, _deck.Position, _deck.Length);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Tape;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    // Whether the console runs this deck's motor.
    private bool Motor => _second ? _cassette.Cs2Motor : _cassette.Cs1Motor;

    /// <summary>
    ///  Puts a tape in to play, with PLAY up until the console first reads the tape input with the motor running.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <param name="label">What the host calls it, such as its file's path.</param>
    public void Play(LevelTape tape, string label)
    {
        _deck.Play(tape);
        _label = label;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Puts a tape in to record onto, which starts when the console runs the motor.
    /// </summary>
    /// <param name="tape">The tape, which receives what the console records.</param>
    /// <param name="label">What the host calls it, such as the path it will be saved to.</param>
    public void Record(LevelTape tape, string label)
    {
        _deck.Record(tape);
        _label = label;
        MountGeneration = MountGenerations.Next();
    }

    /// <summary>
    ///  Stops the deck and takes the tape out.
    /// </summary>
    /// <returns>The tape, or null when the deck was empty.</returns>
    public LevelTape? Eject()
    {
        LevelTape? tape = Tape;
        _deck.Stop();
        _label = "";
        MountGeneration = MountGenerations.Next();
        return tape;
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (Tape is not { } tape) { throw new InvalidOperationException($"There is no tape in {Info.Name}."); }
        _label = label;
        if (whole) { tape.MarkSaved(); } else { tape.MarkChanged(); }
    }

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The tape plays from its start, with PLAY up, as a recording put back from the recovery journal or for Undo is
    ///   there to be read; it keeps its changes until it is saved.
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
