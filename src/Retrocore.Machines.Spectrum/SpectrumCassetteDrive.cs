// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Spectrum;

/// <summary>
///  The Spectrum's cassette recorder as a device: a <c>.tap</c> or <c>.tzx</c> tape played or recorded, or a
///  <c>.wav</c> recording played.
/// </summary>
public sealed class SpectrumCassetteDrive : SpectrumTapeDrive
{
    /// <summary>
    ///  Builds the device over a cassette recorder.
    /// </summary>
    /// <param name="cassette">The recorder.</param>
    internal SpectrumCassetteDrive(SpectrumCassette cassette) : base(
        cassette,
        new()
        {
            Name = "Cassette",
            Description = "Cassette recorder, which starts when a program listens",
            Controller = "the ULA: bit 3 of port $FE writes the tape and bit 6 reads it",
            Formats = ["tap", "tzx", "wav"],
            SaveFormats = ["tzx", "tap"],
            Blanks = [BlankMedium.RecordingTape("tzx", "tap")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        },
        SpectrumTapeCodec.Tzx)
    {
    }
}
