; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the trees of the extents' and the catalog's files ($4066DC-$407699 and $4081A6-$4091ED)
;;
;; The two files are B*-trees: records in the order of their keys. The file is in nodes of <Tree::NODE_BYTES>, which are
;; numbered from its start. The leaves, at level 1, have the records, and each node of the levels above has the first
;; keys of the nodes under it with their numbers. Node 0 has the tree's <TreeHeader> and the start of a map with a bit
;; for each node, set for one in use; more of the map is in nodes linked from it.
;;
;; A node starts with a <TreeNode>, and its records follow. At its end, from the last word down, are the offsets of its
;; records and of the free space after them. A record is a key, with its length in the first byte, rounded up to a word,
;; and the data.
;;
;; A tree that is open has a <Tree> in the system heap, at <OpenFileEntry::TREE>. A routine that goes through the levels
;; keeps its path on the second stack, the File Manager's own at A6: the room at <Tree::WORK> has eight <TreePath>
;; entries, from the root's on, and then a key.
;;
;; *Inside Macintosh*, Volume IV (INSIDEMAC4), has the nodes. The names of the header's members are this source's own.

;; What node 0 has after its <TreeNode>, as offsets.
.enum TreeHeader
    ;; How many levels there are: a word, 0 for an empty tree.
    DEPTH = 0
    ;; The root's number.
    ROOT = 2
    ;; How many records the leaves have.
    RECORDS = 6
    ;; The first leaf's number.
    FIRST_LEAF = 10
    ;; The last leaf's number.
    LAST_LEAF = 14
    ;; The bytes of a node: a word.
    NODE_BYTES = 18
    ;; The greatest length of a key: a word.
    KEY_LENGTH = 20
    ;; How many nodes the file has room for.
    NODES = 22
    ;; How many of them aren't in use.
    FREE_NODES = 26
.endenum

;; The bytes of a <TreeHeader>.
TREE_HEADER_BYTES = 30

;; What the ROM keeps for an open tree, as offsets.
.enum Tree
    ;; A byte of bits: <HEADER_CHANGED_BIT>, <FIRST_KEY_BIT>, <NODE_ADDED_BIT> and <NODE_REMOVED_BIT>.
    FLAGS = 0
    ;; Its file's place in the open files' table: a word.
    FILE = 2
    ;; The routine that compares two keys: <CompareExtentKeys> or <CompareCatalogKeys>.
    COMPARE = 4
    ;; The cache for its nodes.
    CACHE = 8
    ;; The room on the second stack while a routine runs.
    WORK = 12
    ;; How many levels the path has: a word.
    LEVEL = 16
    ;; The node of the record that was looked for last, or of the place where it would be added, or 0.
    CURRENT_NODE = 18
    ;; Which of that node's records it is: a word.
    CURRENT_RECORD = 22
    ;; From here on, the tree's <TreeHeader>.
    DEPTH = 24
    ;; The root's number.
    ROOT = 26
    ;; How many records the leaves have.
    RECORDS = 30
    ;; The first leaf's number.
    FIRST_LEAF = 34
    ;; The last leaf's number.
    LAST_LEAF = 38
    ;; The bytes of a node: a word.
    NODE_BYTES = 42
    ;; The greatest length of a key: a word.
    KEY_LENGTH = 44
    ;; How many nodes the file has room for.
    NODES = 46
    ;; How many of them aren't in use.
    FREE_NODES = 50
.endenum

;; The bytes of a <Tree>.
TREE_BYTES = 54

;; Of <Tree::FLAGS>, set when the header has changed.
HEADER_CHANGED_BIT = 7

;; Of <Tree::FLAGS>, set when a node's first key has changed, so that the node above has to change too.
FIRST_KEY_BIT = 6

;; Of <Tree::FLAGS>, set when a node was added, so that the level above needs a record for it.
NODE_ADDED_BIT = 5

;; Of <Tree::FLAGS>, set when a node was removed, so that the level above has a record too many.
NODE_REMOVED_BIT = 4

;; How many blocks a disk with one side has.
ONE_SIDE_BLOCKS = 800

;; What a node starts with, as offsets.
.enum TreeNode
    ;; The number of the next node of its level, or 0.
    ;; Also: ndFLink (INSIDEMAC4)
    NEXT = 0
    ;; The number of the one before, or 0.
    ;; Also: ndBLink (INSIDEMAC4)
    PREVIOUS = 4
    ;; What it is, a byte: <LEAF_NODE>, 0 for one above the leaves, 1 for node 0, or <MAP_NODE>.
    ;; Also: ndType (INSIDEMAC4)
    KIND = 8
    ;; Its level, a byte: 1 for a leaf.
    ;; Also: ndLevel (INSIDEMAC4)
    LEVEL = 9
    ;; How many records it has: a word.
    ;; Also: ndNRecs (INSIDEMAC4)
    RECORDS = 10
    ;; Its first record.
    DATA = 14
.endenum

;; Of <TreeNode::KIND>, a leaf.
LEAF_NODE = $FF

;; Of <TreeNode::KIND>, node 0.
HEADER_NODE = 1

;; Of <TreeNode::KIND>, a node with more of the map.
MAP_NODE = 2

;; Which of node 0's records is the map's start.
HEADER_MAP = 2

;; What a routine keeps for each level of its path, as offsets.
.enum TreePath
    ;; The node's number.
    NODE = 0
    ;; Which of its records leads on: a word.
    RECORD = 4
.endenum

;; The bytes of a <TreePath>.
TREE_PATH_BYTES = 6

;; The most levels that a path has room for.
TREE_LEVELS = 8

;; In the room at <Tree::WORK>, where a key or a record for a node above the leaves goes.
WORK_KEY = TREE_LEVELS * TREE_PATH_BYTES

;; The bytes of a node's number, the data of a record above the leaves.
NODE_NUMBER_BYTES = 4

;; What is added to a length for its byte and to round it up, before the lowest bit is cleared.
LENGTH_ROUNDING = 2

;; The result when all nodes are in use: the File Manager's own.
ERROR_NO_NODE = 34

;; The result when a node couldn't be split: the File Manager's own.
ERROR_NO_SPLIT = 35

;; The result when what is in a node can't be right: the File Manager's own.
ERROR_BAD_NODE = 36

;; The result when a tree's header can't be right: the File Manager's own.
ERROR_BAD_TREE = 37

;; The system error when records that were counted to fit in a node don't.
TREE_FAILURE = 64

;; Closes a tree: has <FlushCache> write what has changed and forget the nodes, which it may leave in the cache, and
;; forgets the tree.
;; In: d0 = its file's place in the open files' table, a word, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc CloseTree
    move.l [CloseTreeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d4/a0-a4,-[a6]
    move.w d0,d3
    move.w d3,d0
    jsr [GetTree,pc]
    jsr [FlushTree,pc]
    bne Return
    move.w d3,d0
    moveq #FLUSH_FORGET,d1
    movea.l [Tree::CACHE,a4],a1
    jsr [FlushCache,pc]
    bne Return
    movea.l a4,a0
    Trap DisposPtr
    movea.l [FCBSPtr].w,a4
    clr.l [OpenFileEntry::TREE,a4,d3.w]
    clr.w d0
    Return:
    movem.l [a6]+,d1-d4/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Removes a record from a tree.
;; In: d0 = the file's place in the open files' table, a word, d3 = 0 in the high word, by a mistake: otherwise the
;;   root's node isn't the one that is freed when the tree loses a level, a0 = the record's key, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NO_RECORD> or another error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc RemoveTreeRecord
    move.l [RemoveTreeRecordVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d5/a0-a4,-[a6]
    bsr.w StartTreeWork
    clr.l [Tree::CURRENT_NODE,a4]
    suba.l a2,a2
    suba.l a3,a3
    jsr [SearchTree,pc]

    ; By a mistake this also releases A1 when a node can't be got, which isn't a node that is held then.
    movea.l a1,a3
    bne.w Return
    move.w d1,d5

    ; Takes record D5 out of the node at A3.
    Remove:
    movea.l a3,a1
    move.w d5,d1
    jsr [RemoveRecord,pc]
    movea.l a3,a0
    jsr [MarkCacheBlockChanged,pc]
    tst.w d5
    .if SE_ROM
    bne FirstKnown
    .else
    bne.w FirstKnown
    .endif
    bset #FIRST_KEY_BIT,[a4]
    FirstKnown:
    cmpi.b #LEAF_NODE,[TreeNode::KIND,a3]
    bne CheckEmpty
    subq.l #1,[Tree::RECORDS,a4]
    CheckEmpty:
    tst.w [TreeNode::RECORDS,a3]
    .if SE_ROM
    bgt GoUp
    .else
    bgt.w GoUp
    .endif

    ; The node is empty: takes it out of its level, clears it and frees it.
    movea.l a3,a0
    jsr [GetNodeBefore,pc]
    bne.w Return
    tst.l d1
    beq NextNode
    move.l [a3],[a1]
    moveq #CACHE_CHANGED,d1
    movea.l a1,a0
    jsr [ReleaseTreeNode,pc]
    NextNode:
    movea.l a3,a0
    jsr [GetNodeAfter,pc]
    bne.w Return
    tst.l d1
    beq CheckLeaf
    move.l [TreeNode::PREVIOUS,a3],[TreeNode::PREVIOUS,a1]
    moveq #CACHE_CHANGED,d1
    movea.l a1,a0
    jsr [ReleaseTreeNode,pc]
    CheckLeaf:
    cmpi.b #LEAF_NODE,[TreeNode::KIND,a3]
    bne FreeNode
    tst.l [TreeNode::PREVIOUS,a3]
    bne CheckLast
    move.l [a3],[Tree::FIRST_LEAF,a4]
    CheckLast:
    tst.l [a3]
    bne FreeNode
    move.l [TreeNode::PREVIOUS,a3],[Tree::LAST_LEAF,a4]
    FreeNode:
    movea.l a3,a0
    jsr [ClearNode,pc]
    moveq #CACHE_CHANGED,d1
    jsr [ReleaseTreeNode,pc]
    suba.l a3,a3
    move.w [Tree::LEVEL,a4],d0
    jsr [GetPathEntry,pc]
    move.l [a0],d1
    move.w [Tree::FILE,a4],d0
    jsr [FreeTreeNode,pc]
    bset #NODE_REMOVED_BIT,[a4]
    bclr #FIRST_KEY_BIT,[a4]

    ; Goes up as long as there is something to change.
    GoUp:
    subq.w #1,[Tree::LEVEL,a4]
    .if SE_ROM
    beq AtRoot
    .else
    beq.w AtRoot
    .endif
    btst #FIRST_KEY_BIT,[a4]
    bne GetParent
    btst #NODE_REMOVED_BIT,[a4]
    beq.w Done
    GetParent:
    move.w [Tree::LEVEL,a4],d0
    jsr [GetPathEntry,pc]
    move.w [TreePath::RECORD,a0],d5
    move.l [a0],d2
    moveq #0,d1
    jsr [GetTreeNode,pc]
    .if SE_ROM
    bne.w Return
    .endif
    movea.l a0,a2
    btst #FIRST_KEY_BIT,[a4]
    beq ToParent
    move.w d5,d0
    movea.l a2,a1
    jsr [GetNodeRecord,pc]
    move.l a0,-[a7]
    movea.l a3,a1
    clr.w d0
    jsr [GetNodeRecord,pc]
    movea.l [a7]+,a1
    jsr [CopyIndexKey,pc]
    movea.l a2,a0
    jsr [MarkCacheBlockChanged,pc]
    tst.w d5
    beq ToParent
    bclr #FIRST_KEY_BIT,[a4]
    ToParent:
    moveq #0,d1
    movea.l a3,a0
    jsr [ReleaseTreeNode,pc]
    movea.l a2,a3
    move.w d2,d3
    bclr #NODE_REMOVED_BIT,[a4]
    beq CheckKey
    bra.w Remove
    CheckKey:
    btst #FIRST_KEY_BIT,[a4]
    bne GoUp
    bra Done

    ; An empty root leaves an empty tree. One with a single record gives way to the node under it.
    AtRoot:
    move.l a3,d0
    bne CheckRoot
    clr.w [Tree::DEPTH,a4]
    clr.l [Tree::ROOT,a4]
    bra Done
    CheckRoot:
    cmpi.w #1,[TreeNode::RECORDS,a3]
    .if SE_ROM
    bgt Done
    .else
    bgt.w Done
    .endif
    tst.b [TreeNode::KIND,a3]
    .if SE_ROM
    bne Done
    .else
    bne.w Done
    .endif
    subq.w #1,[Tree::DEPTH,a4]
    moveq #0,d1
    movea.l a3,a1
    jsr [GetRecordData,pc]
    move.l [a1],[Tree::ROOT,a4]
    movea.l a3,a0
    jsr [ClearNode,pc]
    moveq #CACHE_CHANGED,d1
    jsr [ReleaseTreeNode,pc]
    suba.l a3,a3
    move.l d3,d1
    move.w [Tree::FILE,a4],d0
    jsr [FreeTreeNode,pc]
    .if SE_ROM
    move.l [Tree::ROOT,a4],d3
    move.l d3,d2
    moveq #0,d1
    jsr [GetTreeNode,pc]
    bne Return
    movea.l a0,a3
    bra CheckRoot
    .endif
    Done:
    bset #HEADER_CHANGED_BIT,[a4]
    clr.w d0
    Return:
    move.w d0,-[a6]
    movea.l a3,a0
    moveq #0,d1
    jsr [ReleaseTreeNode,pc]
    move.w [a6]+,d0
    bsr.w EndTreeWork
    movem.l [a6]+,d1-d5/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Has <FlushCache> write a tree's header and nodes that have changed, which it may leave in the cache. When the
;; volume's disk isn't in a drive it writes nothing, and the result is D0 as it came, which isn't 0.
;; In: d0 = its file's place in the open files' table, a word, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc FlushTree
    move.l [FlushTreeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d4/a0-a4,-[a6]
    move.w d0,d3
    movea.l [FCBSPtr].w,a1
    movea.l [OpenFileEntry::VOLUME,a1,d3.w],a2
    tst.w [MountedVolume::DRIVE,a2]
    beq Return
    jsr [GetTree,pc]
    bclr #HEADER_CHANGED_BIT,[a4]
    beq FlushNodes
    moveq #0,d1
    moveq #0,d2
    jsr [GetTreeNode,pc]
    bne Return
    movea.l a0,a3
    move.w #TREE_HEADER_BYTES - 1,d0
    lea [Tree::DEPTH,a4],a0
    lea [TreeNode::DATA,a3],a1
    CopyHeader:
    move.b [a0]+,[a1]+
    dbf d0,CopyHeader
    moveq #CACHE_CHANGED,d1
    movea.l a3,a0
    jsr [ReleaseTreeNode,pc]
    bne Return
    FlushNodes:
    move.w d3,d0
    moveq #0,d1
    movea.l [Tree::CACHE,a4],a1
    jsr [FlushCache,pc]
    .if SE_ROM = 0
    nop
    .endif
    Return:
    movem.l [a6]+,d1-d4/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Gets the record that is some places after the one that was found last, or before it.
;; In: d0 = the file's place in the open files' table, a word, d1 = how many places, a word, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NO_RECORD> or another error, zero = set when there is none, d1 = the record's bytes without
;;   the key, a word, d2 = the node that it is in, a0 = its key, a1 = the record
;; Keeps: d3-d7, a2-a7
.proc GetTreeRecord
    move.l [GetTreeRecordVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d3-d5/a2-a4,-[a6]
    bsr.w StartTreeWork
    move.w d1,d5
    suba.l a3,a3
    move.w [Tree::CURRENT_RECORD,a4],d4
    move.l [Tree::CURRENT_NODE,a4],d3
    bne Start
    moveq #ERROR_NO_RECORD,d0
    bra Return
    Start:
    add.w d5,d4
    GetNode:
    .if SE_ROM
    bsr ChangeNode
    .else
    bsr.w ChangeNode
    .endif
    bne Return
    CheckNode:
    tst.w d4
    blt GoBack
    move.w [TreeNode::RECORDS,a3],d1
    cmp.w d1,d4
    blt Found
    move.l [a3],d0
    beq AtEnd
    move.l d0,d3
    sub.w d1,d4
    bra GetNode
    AtEnd:
    move.w d1,d4
    subq.w #1,d4
    bra NotFound
    GoBack:
    move.l [TreeNode::PREVIOUS,a3],d0
    beq AtStart
    move.l d0,d3
    .if SE_ROM
    bsr ChangeNode
    .else
    bsr.w ChangeNode
    .endif
    bne Return
    add.w [TreeNode::RECORDS,a3],d4
    bra CheckNode
    AtStart:
    moveq #0,d4
    NotFound:
    move.l d3,[Tree::CURRENT_NODE,a4]
    move.w d4,[Tree::CURRENT_RECORD,a4]
    moveq #ERROR_NO_RECORD,d0
    .if SE_ROM
    bra Return
    .else
    bra.w Return
    .endif
    Found:
    move.w d4,d1
    movea.l a3,a1
    jsr [GetRecordData,pc]
    move.l d3,[Tree::CURRENT_NODE,a4]
    move.w d4,[Tree::CURRENT_RECORD,a4]
    clr.w d0
    Return:
    movem.l d0-d1/a0-a1,-[a6]
    .if SE_ROM
    bsr DropNode
    .else
    bsr.w DropNode
    .endif
    movem.l [a6]+,d0-d1/a0-a1
    move.l d3,d2
    bsr.w EndTreeWork
    movem.l [a6]+,d3-d5/a2-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; For <GetTreeRecord>, releases the node that it has, and gets another one.
;; In: d3 = the node's number, a3 = the node before, or 0, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a3 = the node, or 0
;; Keeps: d4-d7, a2, a4-a7
.proc ChangeNode
    move.l [a7]+,-[a6]
    .if SE_ROM
    bsr DropNode
    .else
    bsr.w DropNode
    .endif
    moveq #0,d1
    move.l d3,d2
    jsr [GetTreeNode,pc]
    bne Return
    movea.l a0,a3
    Return:
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; For <GetTreeRecord>, releases the node that it has.
;; In: a3 = the node, or 0, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a3 = 0
;; Keeps: d2-d7, a1, a2, a4-a7
.proc DropNode
    move.l [a7]+,-[a6]
    moveq #0,d1
    movea.l a3,a0
    jsr [ReleaseTreeNode,pc]
    suba.l a3,a3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Adds a record to a tree, whose file grows when it may need more nodes than are free.
;; In: d0 = the file's place in the open files' table, a word, d1 = the record's bytes without the key, a word, a0 = its
;;   key, a1 = the record, or 0 for zeros, a6 = the second stack
;; Out: d0 = 0, or <ERROR_SAME_RECORD> or another error, zero = set when there is none, d2 = the node that it is in
;; Keeps: d3-d7, a0-a7
.proc AddTreeRecord
    move.l [AddTreeRecordVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1/d3-d7/a0-a4,-[a6]
    jsr [GetTree,pc]
    move.l a1,d7
    move.w d1,d6
    move.l a0,d5

    ; Each level may need a node, and there may be one more.
    moveq #1,d3
    add.w [Tree::DEPTH,a4],d3
    cmp.l [Tree::FREE_NODES,a4],d3
    ble Enough
    Extend:
    jsr [ExtendTree,pc]
    bne.w Return
    cmp.l [Tree::FREE_NODES,a4],d3
    bgt Extend

    ; Puts the key in the room at <Tree::WORK>. D7 becomes its address and D6 the bytes that the whole record needs.
    Enough:
    move.w [Tree::FILE,a4],d0
    bsr.w StartTreeWork
    movem.l d6-d7,-[a6]
    moveq #0,d4
    suba.l a2,a2
    suba.l a3,a3
    clr.l [Tree::CURRENT_NODE,a4]
    movea.l [Tree::WORK,a4],a1
    lea [WORK_KEY,a1],a1
    movea.l d5,a0
    moveq #0,d0
    move.b [a0],d0
    addq.l #LENGTH_ROUNDING,d0
    lsr.l #1,d0
    lsl.l #1,d0
    add.w d0,d6
    Trap BlockMove
    addq.w #1,d6
    lsr.w #1,d6
    lsl.w #1,d6
    move.l a1,d7
    jsr [SearchTree,pc]
    movea.l a1,a3
    bne NotSame
    moveq #ERROR_SAME_RECORD,d0
    bra.w Undo
    NotSame:
    cmpi.w #ERROR_NO_RECORD,d0
    bne.w Undo
    move.l d2,d3
    move.w d1,d5
    tst.w [Tree::LEVEL,a4]
    .if SE_ROM
    bgt Insert
    .else
    bgt.w Insert
    .endif

    ; The tree is empty: starts it with a leaf.
    move.w [Tree::FILE,a4],d0
    jsr [AllocateTreeNode,pc]
    bne.w Undo
    move.l d1,d3
    jsr [MakeNode,pc]
    .if SE_ROM
    bne.w Undo
    .endif
    movea.l a0,a3
    move.b #LEAF_NODE,[TreeNode::KIND,a3]
    moveq #1,d0
    move.b d0,[TreeNode::LEVEL,a3]
    move.w d0,[Tree::DEPTH,a4]
    move.l d3,[Tree::ROOT,a4]
    move.l d3,[Tree::FIRST_LEAF,a4]
    move.l d3,[Tree::LAST_LEAF,a4]
    move.w #1,[Tree::LEVEL,a4]

    ; Puts the record at D7 in the node at A3 as its record D5. A2 is for a node before it.
    Insert:
    movea.l d7,a0
    move.w d6,d0
    movea.l a3,a1
    move.w d5,d1
    jsr [InsertRecord,pc]
    bne IsFull
    tst.w d5
    bne Inserted
    bset #FIRST_KEY_BIT,[a4]
    bra Inserted

    ; There is no room. Shares the records with the node before, or else splits the node.
    IsFull:
    movea.l a3,a0
    jsr [GetNodeBefore,pc]
    bne.w Undo
    tst.l d1
    beq Split
    move.l d1,d2
    movea.l a1,a2
    movea.l d7,a0
    move.w d6,d0
    move.w d5,d1
    jsr [ShareRecords,pc]
    bne Split
    bra Moved
    Split:
    movea.l d7,a0
    move.w d6,d0
    move.w d5,d1
    jsr [SplitNode,pc]
    beq SplitDone
    moveq #ERROR_NO_SPLIT,d0
    bra.w Undo
    SplitDone:
    bset #NODE_ADDED_BIT,[a4]
    Moved:
    bset #FIRST_KEY_BIT,[a4]
    move.w d1,d5
    movea.l a2,a0
    jsr [MarkCacheBlockChanged,pc]
    Inserted:
    movea.l a3,a0
    jsr [MarkCacheBlockChanged,pc]
    cmpi.b #LEAF_NODE,[TreeNode::KIND,a1]
    bne CheckLevel
    movem.l [a6],d0/a0
    jsr [StoreRecordData,pc]
    addq.l #1,[Tree::RECORDS,a4]
    move.w d5,[Tree::CURRENT_RECORD,a4]
    move.l d3,d0
    cmpa.l a3,a1
    beq SetCurrent
    move.l d2,d0
    SetCurrent:
    move.l d0,[Tree::CURRENT_NODE,a4]
    CheckLevel:
    btst #FIRST_KEY_BIT,[a4]
    bne GoUp
    btst #NODE_ADDED_BIT,[a4]
    beq.w Done

    ; Goes up as long as there is something to change. By a mistake, an error of <GetTreeNode> leaves D2 on the second
    ; stack, so that this routine doesn't come back to its caller.
    GoUp:
    subq.w #1,[Tree::LEVEL,a4]
    beq.w AtRoot
    move.w [Tree::LEVEL,a4],d0
    jsr [GetPathEntry,pc]
    move.w [TreePath::RECORD,a0],d5
    move.l [a0],d3
    move.l d2,-[a6]
    moveq #0,d1
    move.l d3,d2
    jsr [GetTreeNode,pc]
    bne.w Undo
    move.l a0,d4
    move.l [a6]+,d2
    btst #FIRST_KEY_BIT,[a4]
    beq ToParent
    move.w d5,d0
    movea.l d4,a1
    jsr [GetNodeRecord,pc]
    move.l a0,-[a7]
    movea.l a3,a1
    clr.w d0
    jsr [GetNodeRecord,pc]
    movea.l [a7]+,a1
    jsr [CopyIndexKey,pc]
    movea.l d4,a0
    jsr [MarkCacheBlockChanged,pc]
    tst.w d5
    beq ToParent
    bclr #FIRST_KEY_BIT,[a4]
    ToParent:
    moveq #0,d1
    movea.l a3,a0
    jsr [ReleaseTreeNode,pc]
    movea.l d4,a3
    moveq #0,d4
    btst #NODE_ADDED_BIT,[a4]
    beq DropAdded
    movea.l a2,a1
    move.l d2,d0
    jsr [MakeIndexRecord,pc]
    DropAdded:
    moveq #0,d1
    movea.l a2,a0
    jsr [ReleaseTreeNode,pc]
    suba.l a2,a2
    btst #NODE_ADDED_BIT,[a4]
    beq.w CheckLevel
    movea.l [Tree::WORK,a4],a0
    lea [WORK_KEY,a0],a0
    move.l a0,d7
    jsr [GetKeyBytes,pc]
    addq.w #NODE_NUMBER_BYTES,d0
    move.w d0,d6
    bclr #NODE_ADDED_BIT,[a4]
    bra.w Insert

    ; The root was split: a new one gets the two nodes.
    AtRoot:
    btst #NODE_ADDED_BIT,[a4]
    .if SE_ROM
    beq Done
    .else
    beq.w Done
    .endif
    move.w [Tree::FILE,a4],d0
    jsr [AllocateTreeNode,pc]
    .if SE_ROM
    bne Undo
    .else
    bne.w Undo
    .endif
    move.l d1,d3
    move.l d3,d1
    jsr [MakeNode,pc]
    .if SE_ROM
    bne Undo
    .endif
    move.l a0,d4
    clr.b [TreeNode::KIND,a0]
    moveq #1,d0
    add.w [Tree::DEPTH,a4],d0
    move.b d0,[TreeNode::LEVEL,a0]
    movea.l a2,a1
    move.l d2,d0
    jsr [MakeIndexRecord,pc]
    jsr [GetKeyBytes,pc]
    addq.w #NODE_NUMBER_BYTES,d0
    movea.l [Tree::WORK,a4],a0
    lea [WORK_KEY,a0],a0
    movea.l d4,a1
    clr.w d1
    jsr [InsertRecord,pc]
    move.w #1,d0
    jsr [GetPathEntry,pc]
    move.l [a0],d0
    movea.l a3,a1
    jsr [MakeIndexRecord,pc]
    jsr [GetKeyBytes,pc]
    addq.w #NODE_NUMBER_BYTES,d0
    movea.l [Tree::WORK,a4],a0
    lea [WORK_KEY,a0],a0
    movea.l d4,a1
    move.w #1,d1
    jsr [InsertRecord,pc]
    movea.l d4,a0
    jsr [MarkCacheBlockChanged,pc]
    addq.w #1,[Tree::DEPTH,a4]
    move.l d3,[Tree::ROOT,a4]
    Done:
    bset #HEADER_CHANGED_BIT,[a4]
    clr.w d0
    Undo:
    move.w d0,-[a6]
    movea.l a2,a0
    moveq #0,d1
    jsr [ReleaseTreeNode,pc]
    movea.l a3,a0
    jsr [ReleaseTreeNode,pc]
    movea.l d4,a0
    jsr [ReleaseTreeNode,pc]
    move.w [a6]+,d0
    move.l [Tree::CURRENT_NODE,a4],d2
    clr.l [Tree::CURRENT_NODE,a4]
    bsr.w EndTreeWork
    addq.l #8,a6
    Return:
    movem.l [a6]+,d1/d3-d7/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Opens a tree. With an error it leaves the <Tree> that it has made.
;; In: d0 = its file's place in the open files' table, a word, a0 = the routine that compares keys, a1 = the cache for
;;   its nodes, a6 = the second stack
;; Out: d0 = 0, or <ERROR_BAD_TREE> or another error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc OpenTree
    move.l [OpenTreeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1-d5/a0-a4,-[a6]
    move.w d0,d3
    move.l a0,d4
    move.l a1,d5
    moveq #TREE_BYTES,d0
    Trap NewPtr, IN_SYSTEM | CLEAR
    bne.w Return
    movea.l a0,a4
    movea.l [FCBSPtr].w,a3
    move.l a4,[OpenFileEntry::TREE,a3,d3.w]
    move.w d3,[Tree::FILE,a4]
    move.l d4,[Tree::COMPARE,a4]
    move.l d5,[Tree::CACHE,a4]
    move.w d3,d0
    movea.l d5,a1
    moveq #0,d1
    moveq #0,d2
    jsr [GetCacheBlock,pc]
    bne Return
    movea.l a0,a2

    ; Can the header be right? Of the number of levels, this only looks at the high byte.
    lea [TreeNode::DATA,a2],a0
    move.w [TreeHeader::NODE_BYTES,a0],d0
    beq IsBad
    move.w d0,d1
    andi.w #DISK_BLOCK_BYTES - 1,d1
    bne IsBad
    move.l [OpenFileEntry::SPACE,a3,d3.w],d2
    divu d0,d2
    swap d2
    clr.w d2
    swap d2
    cmp.l [TreeHeader::NODES,a0],d2
    bne IsBad
    cmp.l [TreeHeader::FREE_NODES,a0],d2
    .if SE_ROM
    bcs IsBad
    .else
    bcs.w IsBad
    .endif
    subq.l #1,d2
    cmpi.b #TREE_LEVELS,[a0]
    bhi IsBad
    cmp.l [TreeHeader::ROOT,a0],d2
    .if SE_ROM
    bcs IsBad
    .else
    bcs.w IsBad
    .endif
    cmp.l [TreeHeader::FIRST_LEAF,a0],d2
    .if SE_ROM
    bcs IsBad
    .else
    bcs.w IsBad
    .endif
    cmp.l [TreeHeader::LAST_LEAF,a0],d2
    .if SE_ROM
    bcc IsGood
    .else
    bcc.w IsGood
    .endif
    IsBad:
    moveq #ERROR_BAD_TREE,d0
    bra Release
    IsGood:
    move.w #TREE_HEADER_BYTES - 1,d0
    lea [TreeNode::DATA,a2],a0
    lea [Tree::DEPTH,a4],a1
    CopyHeader:
    move.b [a0]+,[a1]+
    dbf d0,CopyHeader
    clr.w d0
    Release:
    move.w d0,-[a6]
    movea.l d5,a1
    moveq #0,d1
    movea.l a2,a0
    jsr [ReleaseCacheBlock,pc]
    beq Released
    move.w d0,[a6]
    Released:
    move.w [a6]+,d0
    Return:
    movem.l [a6]+,d1-d5/a0-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds a record of a tree by its key.
;; In: d0 = the file's place in the open files' table, a word, d2 = the node where it was the last time, or 0, a0 = the
;;   key, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NO_RECORD> or another error, zero = set when there is none, d1 = the record's bytes without
;;   the key, a word, d2 = the node that it is in, a0 = its key, a1 = the record
;; Keeps: d3-d7, a2-a7
.proc FindTreeRecord
    move.l [FindTreeRecordVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d3-d7/a2-a4,-[a6]
    bsr.w StartTreeWork
    movea.l a0,a3
    suba.l a2,a2

    ; Looks where it was first. By a mistake, an error there goes to a place that takes a word from the second stack
    ; which isn't on it yet, so that this routine doesn't come back to its caller.
    tst.l d2
    beq Search
    moveq #0,d1
    jsr [GetTreeNode,pc]
    bne Release
    movea.l a0,a2
    cmpi.b #LEAF_NODE,[TreeNode::KIND,a0]
    bne NotHere
    tst.w [TreeNode::RECORDS,a0]
    ble NotHere
    movea.l a3,a0
    movea.l a2,a1
    jsr [SearchNode,pc]
    beq Searched
    NotHere:
    movea.l a2,a0
    moveq #0,d1
    jsr [ReleaseTreeNode,pc]
    bne Release
    Search:
    movea.l a3,a0
    jsr [SearchTree,pc]
    movea.l a1,a2
    beq Searched
    cmpi.w #ERROR_NO_RECORD,d0
    bne Return
    Searched:
    move.w d1,d5
    move.w d0,-[a6]
    move.l d2,[Tree::CURRENT_NODE,a4]
    move.w d5,[Tree::CURRENT_RECORD,a4]
    tst.w [a6]
    bne Release
    move.w d5,d0
    movea.l a2,a1
    jsr [GetRecordData,pc]
    Release:
    movem.l d1-d2/a0-a1,-[a6]
    movea.l a2,a0
    moveq #0,d1
    jsr [ReleaseTreeNode,pc]
    movem.l [a6]+,d1-d2/a0-a1
    move.w [a6]+,d0
    Return:
    .if SE_ROM
    bsr EndTreeWork
    .else
    bsr.w EndTreeWork
    .endif
    movem.l [a6]+,d3-d7/a2-a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Notes that a node has changed, after its caller has changed a record in it. It has to be in the cache still, where
;; <FlushTree> finds it.
;; In: d0 = the file's place in the open files' table, a word, d2 = the node, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NOT_CACHED> or another error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc UpdateTreeRecord
    move.l [UpdateTreeRecordVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1/a0-a1/a4,-[a6]
    jsr [GetTree,pc]
    moveq #1 << CACHE_ONLY_BIT,d1
    jsr [GetTreeNode,pc]
    bne Return
    moveq #CACHE_CHANGED,d1
    jsr [ReleaseTreeNode,pc]
    bne Return
    clr.w d0
    Return:
    movem.l [a6]+,d1/a0-a1/a4
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Gives back the room that <StartTreeWork> took.
;; In: a4 = the tree, a6 = the second stack
;; Out: a6 = the same without the room
;; Keeps: d0-d7, a0-a5
.proc EndTreeWork
    move.l d0,-[a7]
    bsr GetTreeWorkBytes
    adda.l d0,a6
    clr.l [Tree::WORK,a4]
    move.l [a7]+,d0
    rts
.endproc

;; Finds a tree, and takes room for a path and a key on the second stack.
;; In: d0 = the tree's file's place in the open files' table, a word, a6 = the second stack
;; Out: a4 = the tree, with its last three flags clear, a6 = the second stack with the room
;; Keeps: d0-d7, a0-a3, a5
.proc StartTreeWork
    move.l d0,-[a7]
    jsr [GetTree,pc]
    bsr GetTreeWorkBytes
    suba.l d0,a6
    move.l a6,[Tree::WORK,a4]
    bclr #NODE_ADDED_BIT,[a4]
    bclr #NODE_REMOVED_BIT,[a4]
    bclr #FIRST_KEY_BIT,[a4]
    move.l [a7]+,d0
    rts
.endproc

;; Tells how much room <StartTreeWork> takes.
;; In: a4 = the tree
;; Out: d0 = the bytes
;; Keeps: d1-d7, a0-a7
.proc GetTreeWorkBytes
    jsr [GetKeyBytes,pc]
    .if SE_ROM
    addi.w #WORK_KEY + 4,d0
    .else
    addi.w #WORK_KEY,d0
    .endif
    rts
.endproc

;; Takes a free node of a tree's file, and marks it in the map.
;; In: a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NO_NODE> or another error, zero = set when there is none, d1 = the node's number
;; Keeps: d2-d7, a2-a7
.proc AllocateTreeNode
    move.l [AllocateTreeNodeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d2-d4/a2-a3,-[a6]
    moveq #0,d4
    suba.l a2,a2
    NextNode:
    bsr.w GetNextMap
    beq Search
    cmpi.w #ERROR_NO_RECORD,d0
    bne Return
    moveq #ERROR_NO_NODE,d0
    bra Return
    Search:
    move.w d1,d2
    lsr.w #2,d2
    subq.w #1,d2
    movea.l a1,a0
    NextLong:
    move.l [a0]+,d0
    cmpi.l #$FFFFFFFF,d0
    bne FindBit
    dbf d2,NextLong
    ext.l d1
    lsl.l #3,d1
    add.l d1,d4
    bra NextNode
    FindBit:
    move.w #LONG_BITS - 1,d2
    NextBit:
    btst d2,d0
    beq FoundBit
    dbf d2,NextBit
    FoundBit:
    bset d2,d0
    move.l d0,d3
    lea [-4,a0],a0
    movea.l a0,a3
    suba.l a1,a0
    move.l a0,d1
    lsl.l #3,d1
    addi.l #LONG_BITS - 1,d1
    ext.l d2
    sub.l d2,d1
    add.l d4,d1
    move.l [Tree::NODES,a4],d0
    cmp.l d1,d0
    bgt Take
    bsr.w DropMap
    moveq #ERROR_NO_NODE,d0
    bra Return
    Take:
    move.l d3,[a3]
    movea.l a2,a0
    jsr [MarkCacheBlockChanged,pc]
    subq.l #1,[Tree::FREE_NODES,a4]
    bset #HEADER_CHANGED_BIT,[a4]
    clr.w d0
    bsr.w DropMap
    Return:
    movem.l [a6]+,d2-d4/a2-a3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Makes a tree's file longer by its clump, or by what there is, and adds the nodes to the map. When the map has no room
;; for all of them, the first new node becomes the map's next.
;; In: a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d2-d7, a2-a7
.proc ExtendTree
    move.l [ExtendTreeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d2-d6/a2,-[a6]
    move.w [Tree::FILE,a4],d1
    movea.l [FCBSPtr].w,a1
    movea.l [OpenFileEntry::VOLUME,a1,d1.w],a2
    moveq #0,d3
    move.l [OpenFileEntry::CLUMP_BYTES,a1,d1.w],d4
    jsr [AddExtents,pc]
    beq Extended
    cmpi.w #ERROR_DISK_FULL,d0
    bne.w Return
    tst.l d6
    beq.w Return

    ; D4 becomes the first new node, D6 the last one, and D3 and D5 where the two are in what is left of the map.
    Extended:
    move.l [Tree::NODES,a4],d3
    move.l d3,d4
    move.l [OpenFileEntry::SPACE,a1,d1.w],d5
    divu [Tree::NODE_BYTES,a4],d5
    swap d5
    clr.w d5
    swap d5
    move.l d5,[Tree::NODES,a4]
    subq.l #1,d5
    move.l d5,d6
    suba.l a2,a2
    NextMap:
    bsr.w GetNextMap
    bne.w Return
    ext.l d1
    lsl.l #3,d1
    sub.l d1,d3
    sub.l d1,d5
    bge CheckLink
    subq.l #1,d4
    .if SE_ROM
    bra Count
    .else
    bra.w Count
    .endif
    CheckLink:
    tst.l [a2]
    bne NextMap
    move.l d4,[a2]
    tst.l d3
    bge LinkDone
    add.l d1,d3
    divu #8,d3
    move.w d3,d0
    clr.w d3
    swap d3
    moveq #7,d1
    sub.l d3,d1
    bset d1,[0,a1,d0.w]
    moveq #-1,d3
    LinkDone:
    movea.l a2,a0
    jsr [MarkCacheBlockChanged,pc]
    bsr.w DropMap
    bne Return
    move.l d4,d1
    jsr [MakeNode,pc]
    .if SE_ROM
    bne Return
    .endif
    movea.l a0,a2
    move.b #MAP_NODE,[TreeNode::KIND,a2]
    move.w #1,[TreeNode::RECORDS,a2]
    move.w [Tree::NODE_BYTES,a4],d1
    moveq #-(TreeNode::DATA + 4),d0
    add.w d1,d0
    lsr.w #2,d0
    lsl.w #2,d0
    addi.w #TreeNode::DATA,d0
    move.w d0,[-4,a2,d1.w]
    tst.l d3
    blt MapDone

    ; The new node has the bit for itself.
    move.b #$80,[TreeNode::DATA,a2]
    MapDone:
    movea.l a2,a0
    jsr [MarkCacheBlockChanged,pc]
    Count:
    sub.l d4,d6
    add.l d6,[Tree::FREE_NODES,a4]
    bset #HEADER_CHANGED_BIT,[a4]
    clr.b d0
    bsr.w DropMap
    .if SE_ROM
    st [CacheChecksOff].w
    bsr.w WriteTreeExtents
    .endif
    Return:
    movem.l [a6]+,d2-d6/a2
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Frees a node of a tree's file in the map.
;; In: d1 = its number, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d2-d7, a2-a7
.proc FreeTreeNode
    move.l [FreeTreeNodeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d2-d3/a2,-[a6]
    move.l d1,d3
    suba.l a2,a2
    NextMap:
    .if SE_ROM
    bsr GetNextMap
    .else
    bsr.w GetNextMap
    .endif
    bne Return
    ext.l d1
    lsl.l #3,d1
    sub.l d1,d3
    bge NextMap
    add.l d1,d3
    divu #8,d3
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    move.w d3,d0
    clr.w d3
    swap d3
    moveq #7,d1
    sub.l d3,d1
    bclr d1,[0,a1,d0.w]
    movea.l a2,a0
    jsr [MarkCacheBlockChanged,pc]
    addq.l #1,[Tree::FREE_NODES,a4]
    bset #HEADER_CHANGED_BIT,[a4]
    clr.b d0
    .if SE_ROM
    bsr DropMap
    .else
    bsr.w DropMap
    .endif
    Return:
    movem.l [a6]+,d2-d3/a2
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Gets the next node with a part of a tree's map, and releases the one before.
;; In: a2 = the one before, or 0 for node 0, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NO_RECORD> after the last one or another error, zero = set when there is none, d1 = the bytes
;;   of the map in it, a word, d2 = its number, a1 = its part of the map, a2 = the node, or 0 when there is none
;; Keeps: d3-d7, a3-a7
.proc GetNextMap
    move.l [a7]+,-[a6]
    moveq #0,d2
    move.l a2,d0
    beq GetNode
    move.l [a2],d2
    .if SE_ROM
    bsr DropMap
    .else
    bsr.w DropMap
    .endif
    bne Return
    tst.l d2
    bne GetNode
    moveq #ERROR_NO_RECORD,d0
    bra Return
    GetNode:
    moveq #0,d1
    jsr [GetTreeNode,pc]
    bne Return
    movea.l a0,a2
    moveq #0,d0
    cmpi.b #HEADER_NODE,[TreeNode::KIND,a2]
    bne GetMap
    moveq #HEADER_MAP,d0
    GetMap:
    movea.l a2,a1
    jsr [GetNodeRecord,pc]
    move.l a0,d1
    move.w [TreeNode::RECORDS,a2],d0
    jsr [GetNodeRecord,pc]
    movea.l d1,a1
    suba.l a1,a0
    move.w a0,d1
    clr.w d0
    Return:
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Releases the node that <GetNextMap> got.
;; In: a2 = the node, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a2 = 0
;; Keeps: d1-d7, a0, a1, a3-a7
.proc DropMap
    move.l [a7]+,-[a6]
    movem.l d1/a0-a1,-[a6]
    moveq #0,d1
    movea.l a2,a0
    jsr [ReleaseTreeNode,pc]
    suba.l a2,a2
    movem.l [a6]+,d1/a0-a1
    .if SE_ROM
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Writes where a tree's file is, after it has grown, into the spare copy of the volume's information, which is in the
;; disk's last block but one.
;; In: a4 = the tree, a6 = the second stack
;; Out: zero = set if D0 is 0, a word
;; Keeps: d0-d7, a0-a7
.proc WriteTreeExtents
    move.l [a7]+,-[a6]
    movem.l d0-d2/a0-a3/a5,-[a6]
    move.w [Tree::FILE,a4],d1
    movea.l [FCBSPtr].w,a5
    lea [0,a5,d1.w],a5
    movea.l [OpenFileEntry::VOLUME,a5],a2
    move.w [MountedVolume::DRIVE,a2],d2
    jsr [FindDrive,pc]
    bne Done

    ; How many blocks the disk has. For the disk drives 1 and 2 it is by the disk's sides. In the Macintosh SE the third
    ; one is by a mistake taken for a hard disk.
    moveq #0,d2
    move.w [Drive::BLOCKS,a3],d2
    cmpi.w #2,[Drive::NUMBER,a3]
    bgt GetSize
    move.w #ONE_SIDE_BLOCKS,d2
    tst.b [Drive::BLOCKS,a3]
    beq GetSize
    asl.l #1,d2
    GetSize:
    tst.w [Drive::KIND,a3]
    beq SizeKnown
    move.l [Drive::BLOCKS,a3],d2 ; the low word first
    swap d2
    SizeKnown:
    subq.w #2,d2
    move.w [MountedVolume::NUMBER,a2],d0
    moveq #CACHE_AGAIN,d1
    movea.l [Tree::CACHE,a4],a1
    jsr [GetCacheBlock,pc]
    bne Done
    moveq #CACHE_FORGET,d1
    cmpi.w #HIERARCHICAL_VOLUME,[a0]
    bne Release
    lea [VolumeInformation::CATALOG_BYTES,a0],a3
    moveq #CATALOG_FILE_NUMBER,d0
    cmp.l [a5],d0
    beq Copy
    moveq #EXTENTS_FILE_NUMBER,d0
    cmp.l [a5],d0
    bne Release
    lea [VolumeInformation::EXTENTS_BYTES,a0],a3
    Copy:
    move.l [OpenFileEntry::SPACE,a5],[a3]+
    moveq #EXTENTS_BYTES / 4 - 1,d0
    lea [OpenFileEntry::EXTENTS,a5],a1
    NextLong:
    move.l [a1]+,[a3]+
    dbf d0,NextLong
    move.l [Time].w,[VolumeInformation::CHANGED,a0]
    moveq #CACHE_WRITE,d1
    Release:
    jsr [ReleaseCacheBlock,pc]
    Done:
    movem.l [a6]+,d0-d2/a0-a3/a5
    .endif
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Moves records from a node to the one before it and adds one, so that the two have about as much each.
;; In: d0 = the new record's bytes, a word, d1 = which of the second node's records it becomes, a word, a0 = the record,
;;   a2 = the first node, a3 = the second node, a4 = the tree
;; Out: d0 = 0, or -1 when they don't fit, zero = set when they do, a1 = the node that has the new record, d1 = which of
;;   its records it is, a word
;; Keeps: d2-d7, a2-a7
.proc ShareRecords
    ; D6 becomes half of what the two nodes have to have, D2 what the first one has with the records up to D3, and D4
    ; the new record's place when both nodes' are counted. D7 becomes the last record to move: the low word is the
    ; choice so far, and the high one the one before that.
    movem.l d2-d7/a2-a5,-[a7]
    movea.l a0,a5
    move.w d0,d5
    movea.l a2,a1
    jsr [GetUsedBytes,pc]
    move.w d0,d2
    movea.l a3,a1
    jsr [GetUsedBytes,pc]
    add.w d2,d0
    add.w d5,d0
    addq.w #2,d0
    lsr.w #1,d0
    move.w d0,d6
    move.w [TreeNode::RECORDS,a2],d3
    move.w d1,d4
    add.w d3,d4
    moveq #-1,d7
    NextRecord:
    cmp.w d3,d4
    bne IsOld
    add.w d5,d2
    bra AddOffset
    IsOld:
    move.w d3,d0
    sub.w [TreeNode::RECORDS,a2],d0
    cmp.w d4,d3
    ble GetBytes
    subq.w #1,d0
    GetBytes:
    jsr [GetNodeRecord,pc]
    add.w d0,d2
    AddOffset:
    addq.w #2,d2
    move.w [Tree::NODE_BYTES,a4],d1
    subi.w #TreeNode::DATA + 2,d1
    cmp.w d1,d2
    ble CheckSecond
    swap d7
    tst.w d7
    bge Move
    moveq #-1,d0
    bra.w Return
    CheckSecond:
    move.w d6,d0
    lsl.w #1,d0
    sub.w d2,d0
    cmp.w d1,d0
    bgt CompareHalf
    move.w d3,d7
    CompareHalf:
    cmp.w d6,d2
    blt TryNext
    beq CheckChoice
    swap d7
    CheckChoice:
    tst.w d7
    bge Move
    swap d7
    tst.w d7
    bge Move
    TryNext:
    swap d7
    move.w #$FFFF,d7
    addq.w #1,d3
    move.w [TreeNode::RECORDS,a2],d1
    add.w [TreeNode::RECORDS,a3],d1
    cmp.w d1,d3
    ble NextRecord
    moveq #-1,d0
    bra Return
    Move:
    move.w [TreeNode::RECORDS,a2],d3
    MoveNext:
    cmp.w d3,d4
    bne MoveOld
    movea.l a2,a1
    movea.l a5,a0
    move.w d5,d0
    move.w [TreeNode::RECORDS,a1],d1
    jsr [InsertRecord,pc]
    bne Failed
    movea.l a1,a5
    move.w d1,d5
    bra CheckLast
    MoveOld:
    movea.l a2,a0
    movea.l a3,a1
    bsr.w MoveFirstRecord
    bne Failed
    CheckLast:
    cmp.w d7,d3
    beq MovesDone
    addq.w #1,d3
    bra MoveNext
    MovesDone:
    cmp.w d7,d4
    ble InFirst
    movea.l a3,a1
    movea.l a5,a0
    move.w d5,d0
    move.w d4,d1
    sub.w d7,d1
    subq.w #1,d1
    jsr [InsertRecord,pc]
    bne Failed
    clr.w d0
    bra Return
    Failed:
    moveq #TREE_FAILURE,d0
    Trap SysError
    InFirst:
    clr.w d0
    movea.l a5,a1
    move.w d5,d1
    Return:
    movem.l [a7]+,d2-d7/a2-a5
    tst.w d0
    rts
.endproc

;; Adds a node before one that is full, and shares its records and a new one between the two.
;; In: d0 = the new record's bytes, a word, d1 = which of the node's records it becomes, a word, a0 = the record,
;;   a2 = the node before in its level, or 0, which this releases, a3 = the node, a4 = the tree, with the path to it,
;;   a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d2 = the added node's number, a2 = the added node, a1 = the
;;   node that has the new record, d1 = which of its records it is, a word
;; Keeps: d3-d7, a3-a7
.proc SplitNode
    move.l [a7]+,-[a6]
    movem.l d3-d7/a3,-[a6]
    move.l a0,d7
    move.w d0,d6
    move.w d1,d5
    move.w [Tree::LEVEL,a4],d0
    jsr [GetPathEntry,pc]
    move.l [a0],d4
    move.w [Tree::FILE,a4],d0
    jsr [AllocateTreeNode,pc]
    bne Return
    move.l d1,d3
    move.l a2,d0
    beq AddNode
    move.l d3,[a2]
    moveq #CACHE_CHANGED,d1
    movea.l a2,a0
    jsr [ReleaseTreeNode,pc]
    bne Return
    AddNode:
    move.l d3,d1
    jsr [MakeNode,pc]
    .if SE_ROM
    bne Return
    .endif
    movea.l a0,a2
    move.b [TreeNode::KIND,a3],[TreeNode::KIND,a2]
    move.l [TreeNode::PREVIOUS,a3],[TreeNode::PREVIOUS,a2]
    move.l d4,[a2]
    move.l d3,[TreeNode::PREVIOUS,a3]
    moveq #1,d0
    add.w [Tree::DEPTH,a4],d0
    sub.w [Tree::LEVEL,a4],d0
    move.b d0,[TreeNode::LEVEL,a2]
    cmpi.b #LEAF_NODE,[TreeNode::KIND,a2]
    bne Share
    tst.l [TreeNode::PREVIOUS,a2]
    bne Share
    move.l d3,[Tree::FIRST_LEAF,a4]
    Share:
    movea.l d7,a0
    move.w d6,d0
    move.w d5,d1
    jsr [ShareRecords,pc]
    beq Good
    bra Return
    Good:
    clr.w d0
    move.l d3,d2
    Return:
    movem.l [a6]+,d3-d7/a3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds a record in a tree's leaves, and notes the path to it.
;; In: a0 = its key, a4 = the tree, with its room at <Tree::WORK>, a6 = the second stack
;; Out: d0 = 0, or <ERROR_NO_RECORD> or another error, zero = set when there is none, a1 = the leaf, or 0 for an empty
;;   tree, and with another error no node that is held, d1 = which of its records it is, a word, or where it would have
;;   to be added, d2 = the leaf's number
;; Keeps: d3-d7, a2-a7
.proc SearchTree
    .if SE_ROM
    move.l [SearchTreeVector].w,-[a7]
    rts
    Routine:
    .endif
    move.l [a7]+,-[a6]
    movem.l d3-d7/a2-a3,-[a6]
    move.l a0,d7
    tst.w [Tree::DEPTH,a4]
    bgt FromRoot
    moveq #ERROR_NO_RECORD,d0
    suba.l a1,a1
    .if SE_ROM
    moveq #0,d1
    moveq #0,d2
    .else
    clr.l d1
    clr.l d2
    .endif
    clr.w [Tree::LEVEL,a4]
    .if SE_ROM
    bra Return
    .else
    bra.w Return
    .endif
    FromRoot:
    moveq #1,d6
    move.l [Tree::ROOT,a4],d3
    NextLevel:
    moveq #0,d1
    move.l d3,d2
    jsr [GetTreeNode,pc]
    .if SE_ROM
    bne Return
    .else
    bne.w Return
    .endif
    movea.l a0,a1
    movea.l d7,a0
    jsr [SearchNode,pc]
    move.w d0,d5
    move.w d1,d4
    move.w d6,d0
    jsr [GetPathEntry,pc]
    movea.l a0,a3
    move.l d3,[a3]
    move.w d4,d2
    tst.w d5
    beq SetRecord
    subq.w #1,d2
    bge SetRecord
    move.w d4,d2
    SetRecord:
    move.w d2,[TreePath::RECORD,a3]
    cmp.w [Tree::DEPTH,a4],d6
    beq AtLeaf
    move.w d2,d1
    move.l a1,-[a7]
    jsr [GetRecordData,pc]
    move.l [a1],d3
    movea.l [a7]+,a1
    moveq #0,d1
    movea.l a1,a0
    jsr [ReleaseTreeNode,pc]
    addq.w #1,d6
    bra NextLevel
    AtLeaf:
    move.w d6,[Tree::LEVEL,a4]
    move.w d4,d1
    move.w d5,d0
    move.l d3,d2
    Return:
    movem.l [a6]+,d3-d7/a2-a3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Moves a node's first record to the end of the node before it.
;; In: a0 = the node before, a1 = the node, a4 = the tree
;; Out: d0 = 0, or -1 when there is no room, zero = set when there was
;; Keeps: d2-d7, a2-a7
.proc MoveFirstRecord
    movem.l a2-a3,-[a7]
    movea.l a0,a2
    movea.l a1,a3
    moveq #0,d0
    jsr [GetNodeRecord,pc]
    lea [TreeNode::DATA,a1],a0
    movea.l a2,a1
    move.w [TreeNode::RECORDS,a1],d1
    jsr [InsertRecord,pc]
    movea.l a3,a1
    beq Remove
    moveq #-1,d0
    bra Return
    Remove:
    clr.w d1
    jsr [RemoveRecord,pc]
    clr.w d0
    Return:
    tst.w d0
    movem.l [a7]+,a2-a3
    rts
.endproc

;; Makes the record that the level above has for a node, in the room at <Tree::WORK>: the node's first key and its
;; number.
;; In: d0 = the node's number, a1 = the node, a4 = the tree
;; Keeps: d1-d7, a2-a7
.proc MakeIndexRecord
    move.l d2,-[a7]
    move.l d0,d2
    clr.w d0
    bsr.w GetNodeRecord
    movea.l [Tree::WORK,a4],a1
    lea [WORK_KEY,a1],a1
    jsr [CopyIndexKey,pc]
    bsr.w GetKeyBytes

    ; By a mistake the room ends before this, so that it goes over what the second stack has there: D1, which
    ; <AddTreeRecord> saved.
    move.l d2,[0,a1,d0.w]
    move.l [a7]+,d2
    rts
.endproc

;; Checks whether what is in a node can be right: the links, the kind, the level, and the records' number and offsets.
;; In: a1 = the node, a4 = the tree
;; Out: d0 = 0, or <ERROR_BAD_NODE>, zero = set when it can
;; Keeps: d1-d7, a0-a7
.proc CheckNode
    movem.l d1-d2/a0-a2,-[a7]
    move.w [Tree::FILE,a4],d1
    movea.l [FCBSPtr].w,a2
    move.l [OpenFileEntry::SPACE,a2,d1.w],d0
    divu [Tree::NODE_BYTES,a4],d0
    moveq #0,d1
    move.w d0,d1
    cmp.l [a1],d1
    bls IsBad
    cmp.l [TreeNode::PREVIOUS,a1],d1
    .if SE_ROM
    bls IsBad
    .else
    bls.w IsBad
    .endif
    move.b [TreeNode::KIND,a1],d0
    addq.b #1,d0
    cmpi.b #MAP_NODE + 1,d0
    bhi IsBad
    move.b [TreeNode::LEVEL,a1],d0
    cmp.b [Tree::DEPTH + 1,a4],d0
    bhi IsBad
    moveq #0,d1
    move.w [Tree::NODE_BYTES,a4],d1
    moveq #-TreeNode::DATA,d0
    add.l d1,d0
    divu #6,d0 ; no record of the ROM's trees takes less, with its offset
    cmp.w [TreeNode::RECORDS,a1],d0
    .if SE_ROM
    bcs IsBad
    .else
    bcs.w IsBad
    .endif
    move.w [TreeNode::RECORDS,a1],d1
    move.w d1,d0
    bsr.w GetRecordOffset
    moveq #2,d2
    add.l a0,d2
    sub.l a1,d2
    CheckOffset:
    move.w [a0]+,d0
    btst #0,d0
    bne IsBad
    cmpi.w #TreeNode::DATA,d0
    .if SE_ROM
    bcs IsBad
    .else
    bcs.w IsBad
    .endif
    cmp.w d2,d0
    .if SE_ROM
    bcc IsBad
    .else
    bcc.w IsBad
    .endif
    move.w d0,d2
    dbf d1,CheckOffset
    bra IsGood
    IsBad:
    moveq #ERROR_BAD_NODE,d0
    bra Return
    IsGood:
    clr.w d0
    Return:
    movem.l [a7]+,d1-d2/a0-a2
    tst.w d0
    rts
.endproc

;; Clears a node.
;; In: a0 = the node, a4 = the tree
;; Keeps: d0-d7, a0-a7
.proc ClearNode
    movem.l d0-d1/a0,-[a7]
    moveq #3,d1
    add.w [Tree::NODE_BYTES,a4],d1
    lsr.w #2,d1
    subq.w #1,d1
    moveq #0,d0
    Clear:
    move.l d0,[a0]+
    dbf d1,Clear
    movem.l [a7]+,d0-d1/a0
    rts
.endproc

;; Takes a record out of a node, and moves those after it down.
;; In: d1 = which one, a word, a1 = the node, a4 = the tree
;; Keeps: d2-d7, a2-a7
.proc RemoveRecord
    movem.l d2-d6/a2-a5,-[a7]
    move.w d1,d5
    move.w d1,d0
    jsr [GetRecordOffset,pc]
    move.l a0,d6
    move.w d0,d4
    lea [-2,a0],a3
    move.w [a3],d3
    move.w [TreeNode::RECORDS,a1],d0
    jsr [GetRecordOffset,pc]
    movea.l a0,a2
    move.w d0,d2
    movea.l a1,a5
    lea [0,a5,d3.w],a0
    lea [0,a5,d4.w],a1
    move.w d2,d0
    sub.w d3,d0
    jsr [CopyRecord,pc]
    subq.w #1,[TreeNode::RECORDS,a5]
    movea.l a3,a0
    movea.l d6,a1
    move.w [TreeNode::RECORDS,a5],d0
    sub.w d5,d0
    move.w d4,d1
    sub.w d3,d1
    jsr [RaiseOffsets,pc]
    movem.l [a7]+,d2-d6/a2-a5
    rts
.endproc

;; Gets the node before one in its level.
;; In: a0 = the node, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d1 = the number of the one before, or 0 when there is none,
;;   a1 = the one before
;; Keeps: d2-d7, a2-a7
.proc GetNodeBefore
    move.l [a7]+,-[a6]
    movem.l d2-d3,-[a6]
    clr.b d3
    bra GetNodeAfter::Choose
.endproc

;; Gets the node after one in its level.
;; In: a0 = the node, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, d1 = the number of the one after, or 0 when there is none,
;;   a1 = the one after
;; Keeps: d2-d7, a2-a7
.proc GetNodeAfter
    move.l [a7]+,-[a6]
    movem.l d2-d3,-[a6]
    moveq #1,d3
    Choose:
    tst.b d3
    bne After
    move.l [TreeNode::PREVIOUS,a0],d2
    bra Chosen
    After:
    move.l [a0],d2
    Chosen:
    bne GetNode
    .if SE_ROM
    moveq #0,d1
    .else
    clr.l d1
    .endif
    bra Good
    GetNode:
    moveq #0,d1
    .if SE_ROM
    bsr GetTreeNode
    .else
    bsr.w GetTreeNode
    .endif
    bne Return
    move.l d2,d1
    movea.l a0,a1
    Good:
    clr.w d0
    Return:
    movem.l [a6]+,d2-d3
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Tells how many bytes a key takes in a tree's nodes above the leaves, where all have the greatest length.
;; In: a4 = the tree
;; Out: d0 = the bytes with the length's, an even number for an odd length, as both trees have
;; Keeps: d1-d7, a0-a7
.proc GetKeyBytes
    moveq #1,d0
    add.w [Tree::KEY_LENGTH,a4],d0
    lsr.w #1,d0
    lsl.w #1,d0
    rts
.endproc

;; Gets a tree's node from the disk or its cache, checks it, and holds it until <ReleaseTreeNode>.
;; In: d1 = how, as for <GetCacheBlock>, d2 = the node's number, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or <ERROR_BAD_NODE> or another error, zero = set when there is none, a0 = the node
;; Keeps: d1-d7, a1-a7
.proc GetTreeNode
    move.l [GetTreeNodeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    movem.l d1/a1,-[a6]
    move.w [Tree::FILE,a4],d0
    movea.l [Tree::CACHE,a4],a1
    jsr [GetCacheBlock,pc]
    bne Return
    movea.l a0,a1
    bsr.w CheckNode
    beq Return
    move.w d0,-[a6]
    moveq #CACHE_FORGET,d1
    movea.l [Tree::CACHE,a4],a1
    jsr [ReleaseCacheBlock,pc]
    move.w [a6]+,d0
    Return:
    movem.l [a6]+,d1/a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Tells how much of a node its records and their offsets take.
;; In: a1 = the node, a4 = the tree
;; Out: d0 = the bytes, a word
;; Keeps: d1-d7, a1-a7
.proc GetUsedBytes
    move.l d1,-[a7]
    move.w [TreeNode::RECORDS,a1],d1
    move.w d1,d0
    jsr [GetRecordOffset,pc]
    subi.w #TreeNode::DATA,d0
    lsl.w #1,d1
    add.w d1,d0
    move.l [a7]+,d1
    rts
.endproc

;; Tells where a record starts in its node. The one after the last is the free space.
;; In: d0 = which one, a word, a1 = the node, a4 = the tree
;; Out: d0 = the offset, a word, a0 = where the node has it
;; Keeps: d1-d7, a1-a7
.proc GetRecordOffset
    .if SE_ROM
    bsr GetOffsetPlace
    .else
    bsr.w GetOffsetPlace
    .endif
    move.w [a0],d0
    rts
.endproc

;; Tells where a node has the offset of a record.
;; In: d0 = which one, a word, a1 = the node, a4 = the tree
;; Out: a0 = the place
;; Keeps: d1-d7, a1-a7
.proc GetOffsetPlace
    suba.l a0,a0
    movea.w [Tree::NODE_BYTES,a4],a0
    adda.l a1,a0
    lsl.w #1,d0
    neg.w d0
    lea [-2,a0,d0.w],a0
    rts
.endproc

;; Finds a node's record.
;; In: d0 = which one, a word, a1 = the node, a4 = the tree
;; Out: d0 = its bytes, a word, a0 = the record, which starts with its key
;; Keeps: d1-d7, a1-a7
.proc GetNodeRecord
    movem.l d1-d2,-[a7]
    move.w d0,d1
    bsr GetRecordOffset
    move.w d0,d2
    move.w d1,d0
    addq.w #1,d0
    bsr GetRecordOffset
    sub.w d2,d0
    lea [0,a1,d2.w],a0
    movem.l [a7]+,d1-d2
    rts
.endproc

;; Gets a buffer for a node that was free, and clears it.
;; In: d1 = its number, a4 = the tree, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none, a0 = the node, without records
;; Keeps: d1-d7, a1-a7
.proc MakeNode
    move.l [a7]+,-[a6]
    movem.l d1-d2/a1,-[a6]
    move.l d1,d2
    move.w [Tree::FILE,a4],d0
    moveq #CACHE_NEW,d1
    movea.l [Tree::CACHE,a4],a1
    jsr [GetCacheBlock,pc]
    bne Return
    bsr.w ClearNode
    move.w [Tree::NODE_BYTES,a4],d2
    move.w #TreeNode::DATA,[-2,a0,d2.w]
    clr.w d0
    Return:
    movem.l [a6]+,d1-d2/a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Puts a record in a node, and moves those after it up.
;; In: d0 = the record's bytes, a word, d1 = which one it becomes, a word, a0 = the record, a1 = the node, a4 = the tree
;; Out: d0 = 0, or -1 when there is no room, zero = set when there was
;; Keeps: d1-d7, a1-a7
.proc InsertRecord
    movem.l d1-d7/a1-a5,-[a7]
    move.w d0,d7
    move.w d1,d6
    move.l a0,d5
    move.w d1,d0
    jsr [GetRecordOffset,pc]
    move.w d0,d4
    move.w [TreeNode::RECORDS,a1],d0
    jsr [GetRecordOffset,pc]
    movea.l a0,a3
    move.w d0,d3
    move.l a3,d1
    .if SE_ROM
    moveq #0,d0
    .else
    clr.l d0
    .endif
    move.w d3,d0
    add.l a1,d0
    sub.l d0,d1
    moveq #2,d0
    add.w d7,d0
    cmp.w d0,d1
    bge HasRoom
    moveq #-1,d0
    bra Return
    HasRoom:
    movea.l a1,a5
    lea [0,a5,d4.w],a0
    lea [0,a0,d7.w],a1
    move.w d3,d0
    sub.w d4,d0
    jsr [CopyRecordUp,pc]
    movea.l a3,a0
    lea [-2,a0],a1
    move.w [TreeNode::RECORDS,a5],d0
    sub.w d6,d0
    move.w d7,d1
    jsr [LowerOffsets,pc]
    movea.l d5,a0
    lea [0,a5,d4.w],a1
    move.w d7,d0
    jsr [CopyRecord,pc]
    addq.w #1,[TreeNode::RECORDS,a5]
    clr.w d0
    Return:
    movem.l [a7]+,d1-d7/a1-a5
    tst.w d0
    rts
.endproc

;; Finds an open file's tree.
;; In: d0 = the file's place in the open files' table, a word
;; Out: a4 = the tree
;; Keeps: d0-d7, a0-a3, a5-a7
.proc GetTree
    movea.l [FCBSPtr].w,a4
    movea.l [OpenFileEntry::TREE,a4,d0.w],a4
    rts
.endproc

;; Finds a node's record, and what it has after the key.
;; In: d1 = which one, a word, a1 = the node, a4 = the tree
;; Out: d1 = the bytes after the key, a0 = the record, which starts with its key, a1 = what is after the key
;; Keeps: d0, d2-d7, a2-a7
.proc GetRecordData
    movem.l d0/d2-d3,-[a7]
    move.w d1,d3
    move.w d3,d0
    jsr [GetNodeRecord,pc]
    move.l a0,d2
    move.w d3,d0
    addq.w #1,d0
    jsr [GetNodeRecord,pc]
    move.l a0,d1
    movea.l d2,a0
    moveq #0,d0
    move.b [a0],d0
    addq.l #LENGTH_ROUNDING,d0
    lsr.l #1,d0
    lsl.l #1,d0
    sub.l d2,d1
    sub.l d0,d1
    movea.l a0,a1
    adda.l d0,a1
    movem.l [a7]+,d0/d2-d3
    rts
.endproc

;; Finds what the path has for a level.
;; In: d0 = the level, from 1 for the root on, a word, a4 = the tree
;; Out: a0 = the <TreePath>
;; Keeps: d1-d7, a1-a7
.proc GetPathEntry
    subq.w #1,d0
    mulu #TREE_PATH_BYTES,d0
    movea.l [Tree::WORK,a4],a0
    lea [0,a0,d0.l],a0
    rts
.endproc

;; Copies offsets of a node one place down, for a record that is added, and adds its bytes to each.
;; In: d0 = how many more than one, a word, d1 = the bytes, a word, a0 = where they are, a1 = where they go
;; Keeps: d0-d7, a0-a7
.proc LowerOffsets
    movem.l d0-d2/a0-a1,-[a7]
    Copy:
    move.w [a0]+,d2
    add.w d1,d2
    move.w d2,[a1]+
    dbf d0,Copy
    bra RaiseOffsets::Return
.endproc

;; Copies offsets of a node one place up, for a record that was removed, and adds to each.
;; In: d0 = how many more than one, a word, d1 = what to add, below 0, a word, a0 = where the lowest is, a1 = where it
;;   goes
;; Keeps: d0-d7, a0-a7
.proc RaiseOffsets
    movem.l d0-d2/a0-a1,-[a7]
    cmpm.w [a0]+,[a1]+ ; goes to the end of both
    Copy:
    move.w -[a0],d2
    add.w d1,d2
    move.w d2,-[a1]
    dbf d0,Copy
    Return:
    movem.l [a7]+,d0-d2/a0-a1
    rts
.endproc

;; Copies bytes, from the first on.
;; In: d0 = how many, a word, a0 = where they are, a1 = where they go
;; Keeps: d0-d7, a0-a7
.proc CopyRecord
    movem.l d0-d1/a0-a1,-[a7]
    tst.w d0
    ble Return
    subq.w #1,d0
    Copy:
    move.b [a0]+,[a1]+
    dbf d0,Copy
    Return:
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc

;; Copies bytes from the last on, for a copy that is higher in memory and overlaps them.
;; In: d0 = how many, a word, a0 = where they are, a1 = where they go
;; Keeps: d0-d7, a0-a7
.proc CopyRecordUp
    movem.l d0-d1/a0-a1,-[a7]
    tst.w d0
    ble Return
    adda.w d0,a0
    adda.w d0,a1
    subq.w #1,d0
    Copy:
    move.b -[a0],-[a1]
    dbf d0,Copy
    Return:
    movem.l [a7]+,d0-d1/a0-a1
    rts
.endproc

;; Ends the use of a tree's node.
;; In: d1 = how, as for <ReleaseCacheBlock>, a0 = the node, or 0 for none, a6 = the second stack
;; Out: d0 = 0, or an error, zero = set when there is none
;; Keeps: d1-d7, a0-a7
.proc ReleaseTreeNode
    move.l [ReleaseTreeNodeVector].w,-[a7]
    rts
    Routine:
    move.l [a7]+,-[a6]
    move.l a1,-[a6]
    move.l a0,d0
    beq Return
    jsr [ReleaseCacheBlock,pc]
    Return:
    movea.l [a6]+,a1
    move.l [a6]+,-[a7]
    tst.w d0
    rts
.endproc

;; Finds a record in a node by its key: each step leaves half of the records.
;; In: a0 = the key, a1 = the node, a4 = the tree
;; Out: d0 = 0, or <ERROR_NO_RECORD>, zero = set when it is there, d1 = which one it is, a word, or which one comes
;;   after it
;; Keeps: d2-d7, a1-a7
.proc SearchNode
    movem.l d2-d5/a1-a3,-[a7]
    movea.l a0,a3
    movea.l a1,a2
    move.l [Tree::COMPARE,a4],d5
    clr.w d2
    move.w [TreeNode::RECORDS,a2],d3
    subq.w #1,d3
    cmp.w d3,d2
    bgt NotFound
    Next:
    move.w d2,d4
    add.w d3,d4
    lsr.w #1,d4
    move.w d4,d0
    movea.l a2,a1
    jsr [GetNodeRecord,pc]
    movea.l a0,a1
    movea.l a3,a0
    move.l a4,-[a7]
    movea.l d5,a4
    jsr [a4]
    movea.l [a7]+,a4
    tst.w d0
    beq Found
    bgt IsAfter
    move.w d4,d3
    subq.w #1,d3
    cmp.w d3,d2
    ble Next
    bra NotFound
    Found:
    clr.w d0
    bra Return
    IsAfter:
    move.w d4,d2
    addq.w #1,d2
    cmp.w d3,d2
    ble Next
    NotFound:
    move.w d2,d4
    moveq #ERROR_NO_RECORD,d0
    Return:
    move.w d4,d1
    movem.l [a7]+,d2-d5/a1-a3
    tst.w d0
    rts
.endproc

;; Puts what a record has after its key in a node.
;; In: d0 = its bytes, a word, d1 = which record it is, a word, a0 = where the bytes are, or 0 for zeros, a1 = the node,
;;   a4 = the tree
;; Keeps: d0-d7, a0-a7
.proc StoreRecordData
    movem.l d0-d1/a0-a2,-[a7]
    movea.l a0,a2
    jsr [GetRecordData,pc]
    move.l a2,d1
    beq ClearNext
    movea.l d1,a0
    ext.l d0
    Trap BlockMove
    bra Return
    Clear:
    clr.b [a1]+
    ClearNext:
    dbf d0,Clear
    Return:
    movem.l [a7]+,d0-d1/a0-a2
    rts
.endproc

;; Copies a key for a node above the leaves, with the greatest length and zeros after its end.
;; In: a0 = the key, a1 = where the copy goes, a4 = the tree
;; Keeps: d0-d7, a0-a7
.proc CopyIndexKey
    movem.l d0-d1/a0-a2,-[a7]
    movea.l a0,a2
    move.w [Tree::KEY_LENGTH,a4],d1
    move.b d1,[a1]+
    movea.l a2,a0
    move.b [a0]+,d0
    ext.w d0
    sub.w d0,d1
    bge CopyNext
    add.w d1,d0
    bra CopyNext
    Copy:
    move.b [a0]+,[a1]+
    CopyNext:
    dbf d0,Copy
    tst.w d1
    ble Return
    bra ClearNext
    Clear:
    clr.b [a1]+
    ClearNext:
    dbf d1,Clear
    Return:
    movem.l [a7]+,d0-d1/a0-a2
    rts
.endproc
