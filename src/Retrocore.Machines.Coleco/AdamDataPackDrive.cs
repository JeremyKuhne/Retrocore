// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Media;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  A Digital Data Pack drive's transport and heads, as the drive's 6801 works them.
/// </summary>
/// <remarks>
///  <para>
///   The tape moves while STOP is low, BRAKE is low, and one of GO FWD and GO REV is low (Technical Reference Manual,
///   2.3.5), at 20 or 80 inches per second, until it reaches either end; MSENSE says whether it moves. The motor here
///   starts and stops at once. While WRENABLE is low and the tape moves forward, the write head records the WRT DATA
///   line's level, the flux the firmware's bi-phase mark makes.
///  </para>
///  <para>
///   MAME 0.289's <c>ddp.cpp</c> moves the tape whenever STOP is low, keeps the last direction when neither GO line is
///   low, ignores BRAKE, reports motion whenever a pack is in, and doesn't record; the firmware's stop routine (at
///   <c>$FC94</c>) brakes and waits for MSENSE to fall, which there takes its whole time-out.
///  </para>
///  <para>
///   A recording goes on the pack when it ends (when the tape stops, turns or changes track, or WRENABLE rises), so a
///   snapshot taken while the firmware writes a block holds the pack as it was before that block. The pack is changed
///   from the recording's start, so a host asks before a pack being written leaves its drive.
///  </para>
/// </remarks>
public sealed class AdamDataPackDrive : ITapeDrive, IMediumSlot
{
    private readonly List<int> _written = [];
    private string _label = "";
    private string _format = "";
    private bool _stop = true;
    private bool _brake;
    private bool _forward;
    private bool _reverse;
    private bool _fast;
    private bool _writeEnable;
    private bool _writeData;
    private int _track;
    private bool _recording;
    private int _recordStart;
    private bool _recordStartNegative;
    private int _recordTrack;

    /// <summary>
    ///  Creates an empty drive.
    /// </summary>
    /// <param name="number">The drive's number, 1 or 2.</param>
    internal AdamDataPackDrive(int number)
    {
        Id = $"dataPack{number}";
        Info = new()
        {
            Name = $"Data Pack drive {number}",
            ShortName = $"D{number}",
            Description = "Digital Data Pack drive, 256K on two tracks",
            Controller = "The Data Pack controller's 6801 on ADAMnet: port 1 runs the transport, port 2 writes, "
                + "port 4 reads",
            Formats = ["ddp"],
            SaveFormats = ["ddp"],
            Operations = MediaOperations.Insert
                | MediaOperations.Eject
                | MediaOperations.WriteProtect
                | MediaOperations.Save
        };
    }

    /// <inheritdoc/>
    public string Id { get; }

    /// <inheritdoc/>
    public DeviceKind Kind => DeviceKind.TapeDrive;

    /// <inheritdoc/>
    public DeviceInfo Info { get; }

    /// <inheritdoc/>
    public MediaState? Media => Pack is null ? null : new(_label, _format, Pack.IsWriteProtected, Pack.IsDirty);

    /// <inheritdoc/>
    public DeviceActivity Activity => _recording
        ? DeviceActivity.Writing
        : IsMoving ? DeviceActivity.Reading : DeviceActivity.Idle;

    /// <inheritdoc/>
    public TapeTransport Transport => new(
        IsMoving,
        _recording ? TapeMode.Recording : IsMoving ? TapeMode.Playing : TapeMode.Stopped,
        Position,
        AdamTapeTrack.Length);

    /// <inheritdoc/>
    IMedium? IMediumSlot.Medium => Pack;

    /// <inheritdoc/>
    public int MountGeneration { get; private set; } = MountGenerations.Next();

    /// <summary>
    ///  Gets the pack in the drive, or null.
    /// </summary>
    public AdamDataPack? Pack { get; private set; }

    /// <summary>
    ///  Gets the place on the tape under the heads, in tape units (see <see cref="AdamTapeTrack"/>).
    /// </summary>
    public int Position { get; private set; }

    /// <summary>
    ///  Gets whether the tape moves: MSENSE.
    /// </summary>
    public bool IsMoving
    {
        get
        {
            if (Pack is null || _stop || _brake || _forward == _reverse) { return false; }
            return _forward ? Position < AdamTapeTrack.Length : Position > 0;
        }
    }

    /// <summary>
    ///  Gets the read head's flux on the selected track while the tape moves: <see langword="true"/> where negative,
    ///  as the drive's DATA OUT line carries it to port 4 bit 7.
    /// </summary>
    internal bool ReadNegative
    {
        get
        {
            if (!IsMoving || Pack is null) { return false; }
            return _recording ? !_writeData : Pack.Track(_track).IsNegative(Position);
        }
    }

    /// <summary>
    ///  Puts a pack in the drive, wound to its start, in place of the one there, which keeps what was recorded on it.
    /// </summary>
    /// <param name="pack">The pack.</param>
    /// <param name="label">What the host calls it, such as its image's path.</param>
    /// <param name="format">Its image format.</param>
    public void Insert(AdamDataPack pack, string label = "", string format = AdamDataPackCodec.Name)
    {
        ArgumentNullException.ThrowIfNull(pack);
        EndRecording();
        Pack = pack;
        Position = 0;
        _label = label ?? "";
        _format = format ?? "";
        MountGeneration = MountGenerations.Next();
        UpdateRecording();
    }

    /// <summary>
    ///  Takes the pack out, with what was recorded on it.
    /// </summary>
    /// <returns>The pack, or null when the drive was empty.</returns>
    public AdamDataPack? Eject()
    {
        EndRecording();
        AdamDataPack? pack = Pack;
        if (pack is not null) { MountGeneration = MountGenerations.Next(); }
        Pack = null;
        Position = 0;
        _label = _format = "";
        return pack;
    }

    /// <summary>
    ///  Locks or unlocks the pack: the drive records nothing on a locked one.
    /// </summary>
    /// <param name="writeProtected">Whether the pack is locked.</param>
    /// <exception cref="InvalidOperationException">The drive is empty.</exception>
    public void SetWriteProtected(bool writeProtected)
    {
        if (Pack is null) { throw new InvalidOperationException($"{Info.Name} is empty."); }
        if (writeProtected) { EndRecording(); }
        Pack.IsWriteProtected = writeProtected;
        UpdateRecording();
    }

    /// <inheritdoc/>
    public void Saved(string label, string format, bool whole)
    {
        if (Pack is null) { throw new InvalidOperationException($"{Info.Name} is empty."); }
        // A block being recorded isn't in the save's snapshot, so the pack stays changed.
        if (whole && !_recording) { Pack.MarkSaved(); }
        else { Pack.MarkChanged(); }

        _label = label;
        _format = format;
    }

    /// <inheritdoc/>
    public void Mount(IMedium medium, string label, string format)
    {
        if (medium is not AdamDataPack pack)
        {
            throw new ArgumentException($"{Info.Name} does not take a {medium?.GetType().Name}.", nameof(medium));
        }

        Insert(pack, label, format);
    }

    /// <inheritdoc/>
    public IMedium? Unmount() => Eject();

    /// <summary>
    ///  Sets the transport's lines from port 1: the speed, this drive's STOP and WRENABLE, BRAKE and the directions.
    /// </summary>
    /// <param name="stop">STOP: high stops the tape.</param>
    /// <param name="brake">BRAKE: high brakes it.</param>
    /// <param name="goForward">GO FWD, active (low).</param>
    /// <param name="goReverse">GO REV, active (low).</param>
    /// <param name="fast">SPEED SELECT: high is 80 inches per second.</param>
    /// <param name="writeEnable">WRENABLE, active (low).</param>
    internal void SetTransport(bool stop, bool brake, bool goForward, bool goReverse, bool fast, bool writeEnable)
    {
        _stop = stop;
        _brake = brake;
        _forward = goForward;
        _reverse = goReverse;
        _fast = fast;
        _writeEnable = writeEnable;
        UpdateRecording();
    }

    /// <summary>
    ///  Sets the head's lines from port 2: the track and WRT DATA.
    /// </summary>
    /// <param name="track">The track: 0 is track A, 1 track B.</param>
    /// <param name="writeData">WRT DATA: high records positive flux, as MAME's <c>ddp.cpp</c> outputs it.</param>
    internal void SetHead(int track, bool writeData)
    {
        if (track != _track)
        {
            EndRecording();
            _track = track;
        }

        if (_recording && writeData != _writeData)
        {
            // A change where the recording starts sets the level it starts with.
            if (Position > _recordStart) { _written.Add(Position); }
            else { _recordStartNegative = !writeData; }
        }

        _writeData = writeData;
        UpdateRecording();
    }

    /// <summary>
    ///  Moves the tape for one E cycle.
    /// </summary>
    internal void Step()
    {
        if (!IsMoving) { return; }
        int distance = _fast ? 4 : 1;
        Position = _forward
            ? Math.Min(Position + distance, AdamTapeTrack.Length)
            : Math.Max(Position - distance, 0);

        if (_recording && !IsMoving) { EndRecording(); }
    }

    // Starts or ends recording as WRENABLE and the motion say.
    private void UpdateRecording()
    {
        bool record = _writeEnable && IsMoving && _forward && Pack?.IsWriteProtected == false;
        if (record == _recording) { return; }
        if (!record)
        {
            EndRecording();
            return;
        }

        _recording = true;
        Pack?.MarkChanged();
        _recordStart = Position;
        _recordStartNegative = !_writeData;
        _recordTrack = _track;
        _written.Clear();
    }

    // Puts what was recorded on the pack.
    private void EndRecording()
    {
        if (!_recording) { return; }
        _recording = false;
        if (Position > _recordStart)
        {
            Pack?.Write(_recordTrack, _recordStart, Position, _recordStartNegative, _written);
        }

        _written.Clear();
    }
}
