// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;

namespace Retrocore.Hosting;

internal sealed partial class Apple3DebugTarget
{
    // Where SYSGLOB has SOS's version, such as "SOS 1.3   01-NOV-82", in 1.3 and 1.1.
    private const ushort SosVersionAddress = 0x1990;

    // The modules of SOS 1.3's kernel and 1.1's, in the order the session has them: 1.1's is first while it is in
    // memory, and 1.3's otherwise.
    private (int Version, SourceMapModule Module)[] _sosKernels = [];

    /// <summary>
    ///  Gets the release of SOS in memory the SDK's source builds, 130 or 110, or 0 for neither.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   SOS 1.1 is the kernel of early 1982, whose two dates share their code. The one of September 1981 calls itself
    ///   1.1 too, and has much of its code and its tables elsewhere.
    ///  </para>
    /// </remarks>
    internal int SosInMemory
    {
        get
        {
            if (!Reads(0, "SOS 1."u8)) { return 0; }
            return Reads(6, "3"u8) ? 130 : Reads(6, "1"u8) && Reads(17, "82"u8) ? 110 : 0;

            bool Reads(int offset, ReadOnlySpan<byte> text)
            {
                for (int index = 0; index < text.Length; index++)
                {
                    if (Peek((ushort)(SosVersionAddress + offset + index)) != text[index]) { return false; }
                }

                return true;
            }
        }
    }

    // Adds both releases' kernels. They share most of their code, from the same source files, but part of the file
    // manager's is a few bytes apart. So each applies only while its release is in memory, and 1.3 also before either is
    // and with any other SOS.
    private void AddSosKernels(DebugInfo debug, AssemblyResult usual, AssemblyResult first)
    {
        SourceMapModule last = new(usual, area: null, condition: (_, _) => SosInMemory != 110);
        SourceMapModule early = new(first, area: null, condition: (_, _) => SosInMemory == 110);
        debug.Add(last);
        debug.Add(early);
        _sosKernels = [(130, last), (110, early)];
    }

    // Puts the release that applies first, so a name both define is its own; returns whether the other was first.
    private bool PreferActiveSos(DebugInfo debug)
    {
        int version = SosInMemory == 110 ? 110 : 130;
        if (_sosKernels.Length == 0 || _sosKernels[0].Version == version) { return false; }
        debug.Swap(_sosKernels[0].Module, _sosKernels[1].Module);
        _sosKernels = [_sosKernels[1], _sosKernels[0]];
        return true;
    }
}
