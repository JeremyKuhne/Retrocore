// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.CompilerServices;

namespace Retrocore.Cpu.W65C816;

internal sealed partial class W65C816Processor<TBus>
{
    /// <summary>
    ///  The in-flight clock sequence, stored by value.
    /// </summary>
    [InlineArray(16)]
    private struct MicroProgram
    {
        private MicroStep _first;
    }
}
