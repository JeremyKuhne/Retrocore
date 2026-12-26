// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Media.Sinclair;

namespace Retrocore.Machines.Cpc;

/// <summary>
///  The CPC's cassette recorder as a device: a <c>.cdt</c> tape played or recorded, or a <c>.wav</c> recording played.
/// </summary>
public sealed class CpcCassetteDrive : SpectrumTapeDrive
{
    /// <summary>
    ///  Builds the device over a cassette recorder.
    /// </summary>
    /// <param name="cassette">The recorder.</param>
    /// <param name="isBuiltIn">Whether it is a 464's own, not one at the other models' socket.</param>
    internal CpcCassetteDrive(CpcCassette cassette, bool isBuiltIn) : base(
        cassette,
        new()
        {
            Name = "Cassette",
            Description = isBuiltIn
                ? "The computer's cassette recorder, whose motor it runs"
                : "External cassette recorder, whose motor the computer runs",
            Controller = "the 8255: port C's bits 4 and 5 run and write the tape and port B's bit 7 reads it",
            Formats = ["cdt", "tzx", "wav"],
            SaveFormats = ["cdt", "tzx"],
            Blanks = [BlankMedium.RecordingTape("cdt", "tzx")],
            Operations = MediaOperations.Insert | MediaOperations.Eject | MediaOperations.Record | MediaOperations.Save
        },
        SpectrumTapeCodec.Cdt)
    {
    }
}
