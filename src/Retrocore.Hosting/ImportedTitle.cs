// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A title in an <see cref="ImageImport"/>, with what someone chose for it.
/// </summary>
internal sealed class ImportedTitle
{
    /// <summary>
    ///  Takes a title.
    /// </summary>
    /// <param name="title">The title.</param>
    /// <param name="needsLook">Whether it is among those to look at, which it stays among as it is changed.</param>
    internal ImportedTitle(SortedTitle title, bool needsLook)
    {
        Title = title;
        NeedsLook = needsLook;
    }

    /// <summary>
    ///  Raised as any of it changes.
    /// </summary>
    internal event EventHandler? Changed;

    /// <summary>
    ///  Gets whether it is among those to look at.
    /// </summary>
    internal bool NeedsLook { get; }

    /// <summary>
    ///  Gets or sets the title.
    /// </summary>
    internal SortedTitle Title
    {
        get;
        set
        {
            field = value;
            Changed?.Invoke(this, EventArgs.Empty);
        }
    }

    /// <summary>
    ///  Gets or sets whether it is to be added.
    /// </summary>
    internal bool Included
    {
        get;
        set
        {
            if (field == value) { return; }
            field = value;
            Changed?.Invoke(this, EventArgs.Empty);
        }
    } = true;

    /// <summary>
    ///  Gets or sets why it could not be added, or null.
    /// </summary>
    internal string? Problem
    {
        get;
        set
        {
            field = value;
            Changed?.Invoke(this, EventArgs.Empty);
        }
    }

    /// <summary>
    ///  Gets why to look at it: that it could not be added, or what sorting found.
    /// </summary>
    internal string Why => Problem ?? string.Join(". ", Title.Look);
}
