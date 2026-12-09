* The SCSI driver of the MacintoshQL disk, as the Mac ROM boots from it
*
* A Macintosh Plus starts from a SCSI disk in two steps. The ROM reads block
* 0, the driver descriptor map, loads the driver it names (ddType 1) and
* calls its first byte; the driver installs itself as a device driver with a
* drive in the drive queue. The ROM then reads the boot blocks of that drive
* and runs them if they say so, as with a floppy.
*
* Its drive is the MQLBOOT partition: our boot blocks (src/loader), then the
* hardware layer and Minerva, which the boot blocks read through the driver
* the ROM booted with. The drive can only be read. Once the QL runs, the
* hardware layer drives the SCSI chip itself (src/hal/scsi.asm) and this
* driver is gone with the rest of the Mac's system.
*
* tools/mqlhd.py writes at offset $60 of block 0 'MQLBOOT!', then the first
* block and the size in blocks of the MQLBOOT partition. The driver takes the
* first disk (ID 0 to 6) that has them and has no driver yet in its unit (32
* plus the ID, refnum -33 less the ID, as Apple's driver uses).
*
* The code is position independent: install copies the driver to the system
* heap. It is cpm68mac's src/hdboot/hdboot.s, in QMAC.

        section hdboot

start
        bra.l   install

* The driver, as the Device Manager wants it, and its data: all of it from
* here to drvend is copied to the heap
drvr
        dc.w    $4d00           locked, status, control and read enabled
        dc.w    0,0,0           delay, event mask, menu
        dc.w    dopen-drvr
        dc.w    dprime-drvr
        dc.w    dctl-drvr
        dc.w    dstat-drvr
        dc.w    dclose-drvr
        dc.b    8,'.MQLBOOT'
        ds.w    0
scid    dc.w    0               the SCSI ID of our disk
bstart  dc.l    0               the MQLBOOT partition: first block
bsize   dc.l    0               and blocks
cdb     dcb.b   6,0             the READ(6) command
tib     dc.w    1               scInc: buffer, bytes
        dc.l    0,0
        dc.w    7               scStop
        dc.l    0,0
scstat  dc.w    0               what SCSIComplete gives back
scmsg   dc.w    0

* Open and Close: nothing to do
dopen
dclose
        moveq   #0,d0
        rts

dctl
        moveq   #-17,d0         controlErr: there is nothing to control
        bra.s   done
dstat
        moveq   #-18,d0         statusErr

* done: the end of a call, d0 the result. A queued call ends through IODone,
* an immediate one returns
done
        move.w  6(a0),d1        ioTrap
        btst    #9,d1           noQueue
        bne.s   dn1
        move.l  $8fc,-(a7)      JIODone
dn1
        rts

* Prime: a read, in whole blocks, from dCtlPosition or the position the call
* gives
dprime
        movem.l d2-d7/a2-a4,-(a7)
        move.l  a0,a3           the parameter block
        move.l  a1,a4           the DCE
        clr.l   40(a3)          ioActCount
        moveq   #-44,d0         wPrErr: the drive is locked
        cmp.b   #2,7(a3)        _Read
        bne.l   px
        move.l  16(a4),d3       dCtlPosition
        move.w  44(a3),d0       ioPosMode
        and.w   #3,d0
        beq.s   pp2             fsAtMark
        cmp.w   #2,d0
        beq.l   pbad            from the end: not here
        bgt.s   pp1             fsFromMark
        moveq   #0,d3           fsFromStart
pp1
        add.l   46(a3),d3       ioPosOffset
pp2
        move.l  36(a3),d4       ioReqCount
        move.l  d3,d0
        or.l    d4,d0
        and.l   #511,d0
        bne.l   pbad            only whole blocks
        moveq   #9,d0
        lsr.l   d0,d3           the first block
        lsr.l   d0,d4           how many
        move.l  d3,d0
        add.l   d4,d0
        lea     bsize(pc),a0
        cmp.l   (a0),d0
        bhi.l   peof
        move.l  32(a3),a2       ioBuffer
        lea     bstart(pc),a0
        move.l  (a0),d6
        add.l   d3,d6           the block on the disk
        lea     scid(pc),a0
        move.w  (a0),d5
pl1
        tst.l   d4
        beq.s   pok
        moveq   #64,d7          32K at a time
        cmp.l   d7,d4
        bhi.s   pl2
        move.l  d4,d7
pl2
        bsr.l   scread
        tst.w   d0
        bne.s   perr
        add.l   d7,d6
        sub.l   d7,d4
        move.l  d7,d0
        moveq   #9,d1
        lsl.l   d1,d0
        add.l   d0,a2
        bra.s   pl1
pok
        move.l  36(a3),d0
        move.l  d0,40(a3)       ioActCount: all of it
        lsl.l   #8,d3
        add.l   d3,d3           back to bytes
        add.l   d0,d3
        move.l  d3,16(a4)       dCtlPosition
        moveq   #0,d0
        bra.s   px
pbad
        moveq   #-50,d0         paramErr
        bra.s   px
peof
        moveq   #-39,d0         eofErr
        bra.s   px
perr
        moveq   #-36,d0         ioErr
px
        move.l  a3,a0
        move.l  a4,a1
        movem.l (a7)+,d2-d7/a2-a4
        bra.l   done

* scread: read d7 blocks (1 to 255) from block d6 of the disk at ID d5 to a2,
* with three tries. d0 = 0 when read. Keeps d1-d7/a1-a6.
scread
        movem.l d1-d7/a1-a6,-(a7)
        lea     cdb(pc),a0
        move.b  #8,(a0)         READ(6)
        move.l  d6,d0
        swap    d0
        and.b   #$1f,d0
        move.b  d0,1(a0)
        move.w  d6,d0
        lsr.w   #8,d0
        move.b  d0,2(a0)
        move.b  d6,3(a0)
        move.b  d7,4(a0)
        clr.b   5(a0)
        lea     tib(pc),a0
        move.l  a2,2(a0)
        moveq   #9,d0
        move.l  d7,d1
        lsl.l   d0,d1
        move.l  d1,6(a0)
        moveq   #2,d4           tries left after this one
sr1
        bsr.s   sccmd
        tst.w   d0
        beq.s   sr2
        dbra    d4,sr1
sr2
        movem.l (a7)+,d1-d7/a1-a6
        rts

* sccmd: the command in cdb to the disk at ID d5, then the transfer tib
* describes. d0 = 0 when it went well
sccmd
        clr.w   -(a7)
        move.w  #1,-(a7)        SCSIGet
        dc.w    $a815
        move.w  (a7)+,d3
        bne.l   sc8
        clr.w   -(a7)
        move.w  d5,-(a7)
        move.w  #2,-(a7)        SCSISelect
        dc.w    $a815
        move.w  (a7)+,d3
        bne.l   sc8
        clr.w   -(a7)
        pea     cdb(pc)
        move.w  #6,-(a7)
        move.w  #3,-(a7)        SCSICmd
        dc.w    $a815
        move.w  (a7)+,d3
        bne.s   sc5
        clr.w   -(a7)
        pea     tib(pc)
        move.w  #5,-(a7)        SCSIRead
        dc.w    $a815
        move.w  (a7)+,d3
sc5
        clr.w   -(a7)           SCSIComplete, always after a select
        pea     scstat(pc)
        pea     scmsg(pc)
        move.l  #300,-(a7)      five seconds at most
        move.w  #4,-(a7)
        dc.w    $a815
        move.w  (a7)+,d0
        or.w    d0,d3
        lea     scstat(pc),a0
        move.w  (a0),d0
        and.w   #$3e,d0         the status byte: 0 is good
        or.w    d0,d3
        beq.s   sc9
sc8
        moveq   #1,d3
sc9
        move.w  d3,d0
        rts
drvend

* install: called once by the ROM for each disk with this driver. Finds our
* disk, copies the driver to the system heap, installs it in the unit table,
* opened, and puts its drive in the drive queue.
install
        movem.l d1-d7/a1-a6,-(a7)
        sub.w   #512,a7         a block, on the stack
        move.l  a7,a2
        moveq   #0,d5           the SCSI ID
in1
        move.l  $11c,a0         UTableBase
        move.w  d5,d0
        add.w   #32,d0
        lsl.w   #2,d0
        tst.l   0(a0,d0.w)      a driver there already
        bne.s   in2
        moveq   #0,d6
        moveq   #1,d7
        bsr.l   scread          block 0
        tst.w   d0
        bne.s   in2
        cmp.l   #$4d514c42,$60(a2) 'MQLB'
        bne.s   in2
        cmp.l   #$4f4f5421,$64(a2) 'OOT!'
        beq.s   in3
in2
        addq.w  #1,d5
        cmp.w   #7,d5
        blt.s   in1
        bra.l   inx             not ours after all
in3
        move.l  $68(a2),d6      the MQLBOOT partition
        move.l  $6c(a2),d7
* the driver into the system heap
        move.l  #drvend-drvr,d0
        dc.w    $a51e           _NewPtr,SYS
        move.l  a0,d0
        beq.l   inx
        move.l  a0,a3
        lea     drvr(pc),a1
        move.w  #drvend-drvr-1,d0
in4
        move.b  (a1)+,(a0)+
        dbra    d0,in4
        move.w  d5,scid-drvr(a3)
        move.l  d6,bstart-drvr(a3)
        move.l  d7,bsize-drvr(a3)
* into the unit table: refnum -33 less the ID
        move.w  d5,d4
        add.w   #32,d4          the unit
        move.w  d4,d0
        not.w   d0              the refnum
        move.l  a3,a0
        dc.w    $a03d           _DrvrInstall
        tst.w   d0
        bne.l   inx
        move.l  $11c,a0
        move.w  d4,d0
        lsl.w   #2,d0
        move.l  0(a0,d0.w),a0   the DCE handle
        move.l  (a0),a0
        move.l  a3,(a0)         dCtlDriver: our copy
        move.w  (a3),d0
        and.w   #$ff00,d0
        or.w    #$0020,d0       dOpened
        move.w  d0,4(a0)        dCtlFlags
* the drive: one number past the highest in the queue
        moveq   #4,d3
        move.l  $30a,a0         DrvQHdr.qHead
in5
        move.l  a0,d0
        beq.s   in6
        cmp.w   6(a0),d3        dQDrive
        bgt.s   in7
        move.w  6(a0),d3
        addq.w  #1,d3
in7
        move.l  (a0),a0
        bra.s   in5
in6
        moveq   #20,d0          the flags, then the element
        dc.w    $a71e           _NewPtr,SYS,CLEAR
        move.l  a0,d0
        beq.s   inx
        move.b  #$80,(a0)       locked
        move.b  #8,1(a0)        a disk in place that cannot be ejected
        move.b  #1,2(a0)        installed
        addq.l  #4,a0
        move.w  d3,6(a0)        dQDrive
        move.w  d4,d0
        not.w   d0
        move.w  d0,8(a0)        dQRefNum
        move.w  d7,12(a0)       dQDrvSz: blocks
        swap    d3
        move.w  d0,d3
        move.l  d3,d0           drive number, refnum
        dc.w    $a04e           _AddDrive
inx
        add.w   #512,a7
        movem.l (a7)+,d1-d7/a1-a6
        moveq   #0,d0
        rts

        end
