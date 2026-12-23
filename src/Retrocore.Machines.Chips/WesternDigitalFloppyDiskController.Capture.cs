// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class WesternDigitalFloppyDiskController
{
    /// <summary>
    ///  Captures the controller's state: its registers, the command in progress, each drive's head and the motor and
    ///  rotation.
    /// </summary>
    /// <returns>The snapshot.</returns>
    /// <remarks>
    ///  <para>
    ///   The disks are the drives' media and are not captured. The snapshot holds the sector a command found and the
    ///   disk it found it on, which stay valid while the media are unchanged, as a machine's restore requires. A
    ///   disk ejected mid-command before the capture is in no drive for a mark to watch. A write never goes to it,
    ///   as the controller writes only to the disk under the head, but a read under way goes on from its sector, so
    ///   if that disk is written elsewhere before a restore, the read ends with the sector's new mark and CRC.
    ///  </para>
    /// </remarks>
    public Snapshot CaptureState()
    {
        Settle();
        State state = new()
        {
            ExternalIndex = _externalIndex,
            TrackZeroLine = TrackZeroLine,
            MotorHeld = _motorHeld,
            Selected = _selected,
            DoorsOpened = _doorsOpened,
            MotorCycles = _motorCycles,
            MotorPulses = _motorPulses,
            SpunUp = _spunUp,
            InterruptLatched = _interruptLatched,
            Rotation = _rotation,
            Status = _status,
            Command = _command,
            TypeOne = _typeOne,
            DoubleDensity = _doubleDensity,
            Request = _request,
            Phase = _phase,
            Wait = _wait,
            IndexPulses = _indexPulses,
            WasIndex = _wasIndex,
            Position = _position,
            Steps = _steps,
            Direction = _direction,
            Track = Track,
            Sector = Sector,
            Data = Data,
            InterruptRequest = InterruptRequest,
            Side = Side,
            Noise = _noise
        };

        _cylinders.CopyTo(state.Cylinders);
        return new(state, _sector, _sectorDisk, _buffer.ToArray(), _trackBytes?.ToArray());
    }

    /// <summary>
    ///  Restores a state from <see cref="CaptureState"/>.
    /// </summary>
    /// <param name="snapshot">The snapshot.</param>
    public void RestoreState(Snapshot snapshot)
    {
        // The state replaces everything the T-states not yet run would have changed.
        _idleTicks = 0;
        State state = snapshot.State;
        _externalIndex = state.ExternalIndex;
        TrackZeroLine = state.TrackZeroLine;
        _motorHeld = state.MotorHeld;
        _selected = state.Selected;
        _doorsOpened = state.DoorsOpened;
        _motorCycles = state.MotorCycles;
        _motorPulses = state.MotorPulses;
        _spunUp = state.SpunUp;
        _interruptLatched = state.InterruptLatched;
        _rotation = state.Rotation;
        _status = state.Status;
        _command = state.Command;
        _typeOne = state.TypeOne;
        _doubleDensity = state.DoubleDensity;
        _request = state.Request;
        _phase = state.Phase;
        _wait = state.Wait;
        _indexPulses = state.IndexPulses;
        _wasIndex = state.WasIndex;
        _position = state.Position;
        _steps = state.Steps;
        _direction = state.Direction;
        Track = state.Track;
        Sector = state.Sector;
        Data = state.Data;
        InterruptRequest = state.InterruptRequest;
        Side = state.Side;
        _noise = state.Noise;
        ((ReadOnlySpan<int>)state.Cylinders).CopyTo(_cylinders);
        _sector = snapshot.FoundSector;
        _sectorDisk = snapshot.FoundOn;
        _buffer = snapshot.Buffer.ToArray();
        _trackBytes = snapshot.TrackBytes is { } trackBytes ? [.. trackBytes] : null;
    }
}
