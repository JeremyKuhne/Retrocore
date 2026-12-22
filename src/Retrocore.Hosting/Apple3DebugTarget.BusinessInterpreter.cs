// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

internal sealed partial class Apple3DebugTarget
{
    /// <summary>
    ///  A version of Business BASIC's interpreter, from the SDK's source.
    /// </summary>
    /// <param name="Rom">Its hooks.</param>
    /// <param name="Origin">Where its file starts, the header before its code.</param>
    /// <param name="End">The first address past its file.</param>
    /// <param name="Gone">The bytes at ExecuteStatement that say it is in memory.</param>
    /// <param name="Errors">Its error messages' table, ErrorMessages.</param>
    /// <param name="Bank">Where it keeps the bank register value it runs with, BasicBank.</param>
    /// <param name="EmptyStack">Where the stack pointer is with nothing on its stack.</param>
    /// <param name="GosubSize">The bytes a GOSUB leaves on the stack.</param>
    /// <param name="Modules">What finds its invokable modules.</param>
    private sealed record BusinessInterpreter(
        BasicRom Rom,
        int Origin,
        int End,
        byte[] Gone,
        int Errors,
        int Bank,
        byte EmptyStack,
        int GosubSize,
        BusinessModuleAddresses Modules)
    {
        /// <summary>
        ///  Gets or sets its source's module, whose condition needs the rest of this first.
        /// </summary>
        internal SourceMapModule? Module { get; set; }
    }
}
