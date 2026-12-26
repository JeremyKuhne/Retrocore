// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Acorn;

/// <summary>
///  The last four packed CRTC characters, held in the beam without a separate array.
/// </summary>
[InlineArray(4)]
internal struct BbcCharacterPipeline
{
    private uint _entry;
}
