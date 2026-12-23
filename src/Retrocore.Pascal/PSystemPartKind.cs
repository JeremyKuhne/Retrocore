// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Pascal;

/// <summary>
///  What a <see cref="PSystemPart"/> of a line of source is.
/// </summary>
internal enum PSystemPartKind
{
    /// <summary>
    ///  A heading or a section of declarations, or more of one.
    /// </summary>
    Declarations,

    /// <summary>
    ///  The <c>BEGIN</c> of a procedure's, unit's or program's code.
    /// </summary>
    Begin,

    /// <summary>
    ///  The <c>END</c> of such code, or of a unit without any.
    /// </summary>
    End
}
