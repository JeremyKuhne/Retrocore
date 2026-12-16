// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Tpdd;

/// <summary>
///  What a TPDD serves in operation mode: its files, in one directory for each bank, which a disk
///  (<see cref="TpddDirectory"/>) or a folder on the host (<see cref="TpddFolder"/>) holds.
/// </summary>
/// <remarks>
///  <para>
///   The methods return the drive's error codes (<see cref="TpddError"/>), as the drive reports them. One file is
///   written at a time: <see cref="Create"/> or <see cref="BeginAppend"/>, then <see cref="Append"/>, then
///   <see cref="EndWrite"/>.
///  </para>
/// </remarks>
public abstract class TpddVolume
{
    /// <summary>
    ///  The files in a directory.
    /// </summary>
    public const int DirectorySize = 40;

    /// <summary>
    ///  Gets the drive the volume is for, which the Model 100's DOSes ask about.
    /// </summary>
    public abstract TpddModel Model { get; }

    /// <summary>
    ///  Gets the volume's banks: two on a TPDD-2 disk, one otherwise.
    /// </summary>
    public virtual int Banks => 1;

    /// <summary>
    ///  Gets or sets whether the volume takes no writes, as a disk's write-protect tab sets it.
    /// </summary>
    public abstract bool IsWriteProtected { get; set; }

    /// <summary>
    ///  Lists a bank's files in the directory's order.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <returns>The files.</returns>
    public abstract IReadOnlyList<TpddEntry> List(int bank);

    /// <summary>
    ///  Gets the sectors free for files, as the drive reports them with each directory entry.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <returns>The free sectors, of 1,280 bytes each.</returns>
    public abstract int FreeSectors(int bank);

    /// <summary>
    ///  Finds a file by name.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <param name="name">The name, 24 bytes padded.</param>
    /// <returns>The file, or null.</returns>
    public TpddEntry? Find(int bank, ReadOnlySpan<byte> name)
    {
        foreach (TpddEntry entry in List(bank))
        {
            if (TpddNames.Same(entry.Name, name)) { return entry; }
        }

        return null;
    }

    /// <summary>
    ///  Reads a file whole.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <param name="name">The name.</param>
    /// <param name="data">The file's bytes.</param>
    /// <returns>The error code.</returns>
    public abstract byte Read(int bank, ReadOnlySpan<byte> name, out byte[] data);

    /// <summary>
    ///  Creates an empty file to write.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <param name="name">The name.</param>
    /// <param name="attribute">The attribute byte.</param>
    /// <returns>The error code.</returns>
    public abstract byte Create(int bank, ReadOnlySpan<byte> name, byte attribute);

    /// <summary>
    ///  Opens an existing file to write at its end.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <param name="name">The name.</param>
    /// <returns>The error code.</returns>
    public abstract byte BeginAppend(int bank, ReadOnlySpan<byte> name);

    /// <summary>
    ///  Writes bytes at the end of the file being written.
    /// </summary>
    /// <param name="data">The bytes.</param>
    /// <returns>The error code.</returns>
    public abstract byte Append(ReadOnlySpan<byte> data);

    /// <summary>
    ///  Ends writing the file being written, if any.
    /// </summary>
    public virtual void EndWrite()
    {
    }

    /// <summary>
    ///  Deletes a file.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <param name="name">The name.</param>
    /// <returns>The error code.</returns>
    public abstract byte Delete(int bank, ReadOnlySpan<byte> name);

    /// <summary>
    ///  Renames a file.
    /// </summary>
    /// <param name="bank">The bank, 0 or 1.</param>
    /// <param name="name">The name.</param>
    /// <param name="newName">The new name.</param>
    /// <param name="attribute">The new attribute byte.</param>
    /// <returns>The error code.</returns>
    public abstract byte Rename(int bank, ReadOnlySpan<byte> name, ReadOnlySpan<byte> newName, byte attribute);

    /// <summary>
    ///  Throws for a bank the volume does not have.
    /// </summary>
    /// <param name="bank">The bank.</param>
    protected void CheckBank(int bank) => ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((uint)bank, (uint)Banks, nameof(bank));

    /// <summary>
    ///  Formats the volume, deleting every file.
    /// </summary>
    /// <returns>The error code.</returns>
    public abstract byte Format();
}
