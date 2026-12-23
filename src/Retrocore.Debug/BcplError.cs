// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Debug;

/// <summary>
///  An error in a BCPL program.
/// </summary>
/// <param name="File">The file's path on the host, or its name on the pack, or null for the whole program.</param>
/// <param name="Line">The line, from 1, or null when it isn't known.</param>
/// <param name="Message">What is wrong.</param>
internal sealed record BcplError(string? File, int? Line, string Message)
{
    /// <summary>
    ///  Gives the error as compilers print one, <c>file(line): error: message</c>.
    /// </summary>
    /// <returns>The error's line.</returns>
    public override string ToString()
    {
        string where = (File, Line) switch
        {
            (null, _) => "",
            (_, null) => $"{File}: ",
            _ => $"{File}({Line}): "
        };

        return $"{where}error: {Message}";
    }
}
