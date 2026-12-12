* The SCSI disk: our own driver for the NCR 5380, and the microdrives on it
*
* Once the QL runs, the Mac's SCSI Manager is gone with the rest of its
* system, so the hardware layer drives the chip itself, polled. The bytes of
* the command, status and messages go by hand, with the request and
* acknowledge handshake; the data goes through the pseudo DMA addresses,
* which acknowledge by themselves, blind within each block once the chip
* asks for it, as the Mac's own SCSI Manager does on a Plus.
*
* The microdrives live in a partition of type MacintoshQL_MDV, the first in
* the Apple partition map of the first disk, ID 0 to 6, that has one. Its
* first block says which drives have a cartridge; then comes each drive's
* image, mp.slot blocks a drive, the QLay image in the first md.blks of them.
* At the start the cartridges are read into their places in RAM. Then every
* sector Minerva writes goes to the disk at once, the two or three blocks it
* lies on, and FORMAT writes the whole image. Nothing waits in RAM to be
* saved: a reset or switching off loses nothing written. The first write to
* a cartridge marks it as changed on the shelf, for tools/mqlhd.py to say
* which to take back.

        xdef    hal_mdload,hal_mdslot,hal_mdput,hal_mdmed

        include 'dev7_mql_inc_hal'

        section hal

* The 5380 of the Plus: a register every 16 bytes, read at the even address,
* written at the odd; the pseudo DMA ones $200 above
sc.base  equ    $580000
o_cdr    equ    $00             current data, read
o_odr    equ    $01             output data, written
o_icr    equ    $10             initiator command
o_icrw   equ    $11
o_mrw    equ    $21             mode
o_tcrw   equ    $31             target command: the phase we expect
o_csr    equ    $40             current bus status
o_serw   equ    $41             select enable
o_bsr    equ    $50             bus and status
o_dmasw  equ    $51             start DMA send
o_idmrw  equ    $71             start DMA initiator receive
o_dack   equ    $260            data in, with the handshake
o_dackw  equ    $201            data out, with the handshake

sc.myid  equ    7               the Mac is ID 7
md.slot  equ    686             a sector of a QLay image
* waits, in turns of a loop of about 44 cycles (5.6us)
sc.tarb  equ    10000           to win the bus
sc.tsel  equ    50000           for a target to answer, 280ms
sc.treq  equ    1000000         for the target to go on, 5.6s

mp.type1 equ    $4d616369       the partition type, 'MacintoshQL_MDV'
mp.type2 equ    $6e746f73
mp.type3 equ    $68514c5f
mp.type4 equ    $4d445600
mp.magc1 equ    $4d514c4d       the magic of its first block, 'MQLMDV02'
mp.magc2 equ    $44563032

* sccmd: the command at hv_cdb to the disk hv_scid, then d2 blocks to or
* from a1, written if d3 is not 0. Three tries, unless there is nobody there.
* d0 -  o- 0 done, -1 failed, -2 no disk at that ID
sccmd
        movem.l d1-d7/a0-a6,-(sp)
        moveq   #2,d7           tries left after this one
sctry
        movem.l d2-d3/d7/a1,-(sp)
        bsr.l   scone
        movem.l (sp)+,d2-d3/d7/a1
        tst.l   d0
        beq.l   scdone
        cmp.l   #-2,d0
        beq.l   scdone
        dbra    d7,sctry
        addq.l  #1,hal_base+hs_scerr
scdone
        movem.l (sp)+,d1-d7/a0-a6
        tst.l   d0
        rts

* One try: select, then follow the target through its phases
scone
        lea     sc.base,a3
        moveq   #0,d5
        move.b  hal_base+hv_scid,d5
        clr.b   o_mrw(a3)
        clr.b   o_icrw(a3)
        clr.b   o_tcrw(a3)
        clr.b   o_serw(a3)
        move.l  #sc.tsel,d4     the bus free first
scfree
        btst    #6,o_csr(a3)    busy
        beq.l   scarb
        subq.l  #1,d4
        bne.l   scfree
        bra.l   screset
scarb
        move.b  #1<<sc.myid,o_odr(a3) our ID, to arbitrate with
        move.b  #1,o_mrw(a3)    arbitrate
        move.l  #sc.tarb,d4
scaip
        btst    #6,o_icr(a3)    arbitration in progress
        bne.l   scwon
        subq.l  #1,d4
        bne.l   scaip
        bra.l   scfail
scwon
        nop                     the arbitration delay, 2.2us
        nop
        nop
        nop
        btst    #5,o_icr(a3)    lost it
        bne.l   scfail
        move.b  #$0c,o_icrw(a3) select and busy
        nop                     bus clear and settle
        nop
        moveq   #0,d0
        bset    d5,d0
        bset    #sc.myid,d0
        move.b  d0,o_odr(a3)    the target and us
        move.b  #$0d,o_icrw(a3) and on the data bus
        clr.b   o_mrw(a3)       done arbitrating
        move.b  #$05,o_icrw(a3) let go of busy: the target takes it
        move.l  #sc.tsel,d4
scsel
        btst    #6,o_csr(a3)
        bne.l   scseld
        subq.l  #1,d4
        bne.l   scsel
        clr.b   o_icrw(a3)
        moveq   #-2,d0          nobody there
        rts
scseld
        clr.b   o_icrw(a3)      let go of select and the data bus
        lea     hal_base+hv_cdb,a0
        moveq   #-1,d7          the status, none yet
* the phases, as the target asks for them
scph
        move.l  #sc.treq,d4
screq
        move.b  o_csr(a3),d0
        btst    #6,d0
        beq.l   scend           bus free: finished
        btst    #5,d0
        bne.l   scgot           a request
        subq.l  #1,d4
        bne.l   screq
        bra.l   screset
scgot
        lsr.b   #2,d0
        and.w   #7,d0           message, command/data, input/output
        move.b  d0,o_tcrw(a3)
        beq.l   scdout          0 data out
        cmp.b   #1,d0
        beq.l   scdin           1 data in
        cmp.b   #2,d0
        beq.l   sccom           2 command
        cmp.b   #3,d0
        beq.l   scstat          3 status
        cmp.b   #7,d0
        beq.l   scmsgi          7 message in
        moveq   #8,d0           message out, never asked for: a no operation
        bsr.l   sbout
        bra.l   scph
sccom
        move.b  (a0)+,d0
        bsr.l   sbout
        bra.l   scph
scstat
        bsr.l   sbin
        move.b  d0,d7
        bra.l   scph
scmsgi
        bsr.l   sbin            command complete, we hope
        bra.l   scph
* data in, a block at a time when the chip asks for it
scdin
        tst.l   d2
        beq.l   scdrain
        move.b  #2,o_mrw(a3)    DMA mode
        clr.b   o_idmrw(a3)
        lea     o_dack(a3),a2
scdib
        bsr.l   scdrq
        bne.l   scdmax
        move.w  #512/8-1,d0
scdil
        move.b  (a2),(a1)+
        move.b  (a2),(a1)+
        move.b  (a2),(a1)+
        move.b  (a2),(a1)+
        move.b  (a2),(a1)+
        move.b  (a2),(a1)+
        move.b  (a2),(a1)+
        move.b  (a2),(a1)+
        dbra    d0,scdil
        subq.l  #1,d2
        bne.l   scdib
        clr.b   o_mrw(a3)
        bra.l   scph
scdrain
        bsr.l   sbin            more than we asked for
        bra.l   scph
* data out, the same
scdout
        tst.l   d2
        beq.l   scdpad
        move.b  #2,o_mrw(a3)
        move.b  #1,o_icrw(a3)   on the data bus
        clr.b   o_dmasw(a3)
        lea     o_dackw(a3),a2
scdob
        bsr.l   scdrq
        bne.l   scdmax
        move.w  #512/8-1,d0
scdol
        move.b  (a1)+,(a2)
        move.b  (a1)+,(a2)
        move.b  (a1)+,(a2)
        move.b  (a1)+,(a2)
        move.b  (a1)+,(a2)
        move.b  (a1)+,(a2)
        move.b  (a1)+,(a2)
        move.b  (a1)+,(a2)
        dbra    d0,scdol
        subq.l  #1,d2
        bne.l   scdob
        move.l  #sc.treq,d4     until the target takes the last and moves on
scdoe
        btst    #3,o_bsr(a3)    phase match
        beq.l   scdod
        subq.l  #1,d4
        bne.l   scdoe
scdod
        clr.b   o_mrw(a3)
        clr.b   o_icrw(a3)
        bra.l   scph
scdpad
        moveq   #0,d0           more than we have
        bsr.l   sbout
        bra.l   scph
scdmax
        clr.b   o_mrw(a3)
        clr.b   o_icrw(a3)
        bra.l   screset
* the end: the status says how it went
scend
        clr.b   o_tcrw(a3)
        moveq   #0,d0
        and.b   #$3e,d7
        beq.l   scok
scfail
        clr.b   o_mrw(a3)
        clr.b   o_icrw(a3)
        moveq   #-1,d0
scok
        rts
* the target stopped answering: reset the bus
screset
        move.b  #$80,o_icrw(a3)
        move.w  #100,d0         at least 25us
scrst
        dbra    d0,scrst
        clr.b   o_icrw(a3)
        clr.b   o_mrw(a3)
        move.w  #-1,d0          and give the disks time to settle
scrsw
        nop
        dbra    d0,scrsw
        moveq   #-1,d0
        rts

* Wait for the chip to ask for the next byte of a DMA transfer
* d0 -  o- z set if it did, clear on giving up
scdrq
        move.l  #sc.treq,d4
scdqw
        btst    #6,o_bsr(a3)    DMA request
        bne.l   scdqok
        subq.l  #1,d4
        bne.l   scdqw
        moveq   #-1,d0
        rts
scdqok
        moveq   #0,d0
        rts

* A byte in, into d0, or the byte d0 out, by hand; the request is up
sbin
        moveq   #0,d0
        move.b  o_cdr(a3),d0
        move.b  #$10,o_icrw(a3) acknowledge
        bsr.l   reqlow
        clr.b   o_icrw(a3)
        rts
sbout
        move.b  d0,o_odr(a3)
        move.b  #$01,o_icrw(a3) on the data bus
        move.b  #$11,o_icrw(a3) and acknowledge
        bsr.l   reqlow
        clr.b   o_icrw(a3)
        rts
reqlow
        move.l  #sc.treq,d1
reqlw
        btst    #5,o_csr(a3)
        beq.l   reqlok
        subq.l  #1,d1
        bne.l   reqlw
reqlok
        rts

* Read or write d2 blocks from block d1 of the disk, to or from a1
* d3 -i  - 0 read, else write
* d0 -  o- 0, or negative if it failed
scrw
        lea     hal_base+hv_cdb,a0
        move.b  #$28,(a0)       READ(10)
        tst.l   d3
        beq.l   scrw1
        move.b  #$2a,(a0)       WRITE(10)
        add.l   d2,hal_base+hs_scblk
scrw1
        clr.b   1(a0)
        move.b  d1,5(a0)        the block, msb first, not aligned
        ror.l   #8,d1
        move.b  d1,4(a0)
        ror.l   #8,d1
        move.b  d1,3(a0)
        ror.l   #8,d1
        move.b  d1,2(a0)
        ror.l   #8,d1
        clr.b   6(a0)
        move.b  d2,8(a0)        how many
        ror.w   #8,d2
        move.b  d2,7(a0)
        ror.w   #8,d2
        clr.b   9(a0)
        bra.l   sccmd

* Find the disk with our partition: its ID in hv_scid, its first block in
* hv_mdpar; hv_scid negative if there is none
* d0 -  o- 0 if found
scfind
        lea     hal_base,a5
        clr.b   hv_scid(a5)
scfid
        moveq   #1,d1           the first entry of the partition map
        moveq   #1,d5           and how many there are, for now
scfent
        movem.l d1/d5,-(sp)
        moveq   #1,d2
        moveq   #0,d3
        lea     hv_scblk(a5),a1
        bsr.l   scrw
        movem.l (sp)+,d1/d5
        bne.l   scfnext         no disk, or it does not read
        lea     hv_scblk(a5),a1
        cmp.w   #$504d,(a1)    'PM'
        bne.l   scfnext
        move.l  4(a1),d5        the entries in the map
        cmp.l   #mp.type1,48(a1)
        bne.l   scfmore
        cmp.l   #mp.type2,52(a1)
        bne.l   scfmore
        cmp.l   #mp.type3,56(a1)
        bne.l   scfmore
        cmp.l   #mp.type4,60(a1)
        beq.l   scffnd
scfmore
        addq.l  #1,d1
        cmp.l   d5,d1
        bls.l   scfent
scfnext
        addq.b  #1,hv_scid(a5)
        cmp.b   #sc.myid,hv_scid(a5)
        bcs.l   scfid
        st      hv_scid(a5)
        moveq   #-1,d0
        rts
scffnd
        move.l  8(a1),hv_mdpar(a5)
        move.l  12(a1),hv_mdsiz(a5)
        moveq   #0,d0
        rts

* The microdrives from the disk, at the start: what is where, then the
* cartridge of each drive that has one read to its place, and the other
* drives empty. A partition with no magic has nothing on it yet: an empty
* shelf, as many places as fit.
hal_mdload
        bsr.l   scfind
        bne.l   mdlno
        move.l  hv_mdpar(a5),d1 the partition's first blocks
        moveq   #mp.head,d2
        moveq   #0,d3
        lea     sh_head,a1
        bsr.l   scrw
        bne.l   mdlno
        lea     sh_head,a1
        cmp.l   #mp.magc1,(a1)
        bne.l   mdlnew
        cmp.l   #mp.magc2,4(a1)
        beq.l   mdlrd
mdlnew
        lea     sh_head,a1      a shelf never used
        move.w  #mp.head*512/4-1,d0
mdlnc
        clr.l   (a1)+
        dbra    d0,mdlnc
        lea     sh_head,a1
        move.l  #mp.magc1,(a1)
        move.l  #mp.magc2,4(a1)
        move.l  hv_mdsiz(a5),d0
        sub.l   #mp.head,d0
        divu    #mp.slot,d0
        cmp.w   #sh.max,d0
        bls.s   mdlnn
        move.w  #sh.max,d0
mdlnn
        move.w  d0,sh.count(a1)
        moveq   #mp.head,d2
        bsr.l   mdhead
mdlrd
        moveq   #0,d6           drive 1 first
mdldrv
        bsr.l   mdimg
        lea     sh_head+sh.drvs,a0
        moveq   #0,d1
        move.b  0(a0,d6.w),d1
        subq.w  #1,d1
        bmi.s   mdlclr
        cmp.w   sh_head+sh.count,d1
        bcc.s   mdlbad
        bsr.l   mdread
        beq.s   mdlnxt
mdlbad
        lea     sh_head+sh.drvs,a0 it does not read: an empty drive
        sf      0(a0,d6.w)
mdlclr
        bsr.l   mdclr
mdlnxt
        addq.w  #1,d6
        cmp.w   #md.drivs,d6
        bcs.l   mdldrv
        move.b  hv_scid(a5),d0
        ext.w   d0
        ext.l   d0
        move.l  d0,hs_scid(a5)
        move.l  hv_mdpar(a5),hs_mdpar(a5)
        rts
mdlno
        st      hv_scid(a5)     no disk: all drives empty, nothing saved
        lea     sh_head,a1
        move.w  #mp.head*512/4-1,d0
mdlnf
        clr.l   (a1)+
        dbra    d0,mdlnf
        bra.l   mdlrd

* The image in RAM of drive d6+1, into a4
mdimg
        lea     md_base,a4
        move.w  d6,d0
        bra.s   mdimin
mdimlp
        add.l   #md.len,a4
mdimin
        dbra    d0,mdimlp
        rts

* Drive d6+1 empty in RAM: its image, a4, all zeroes
mdclr
        move.l  a4,a0
        move.l  #md.len/2-1,d0
mdclp
        clr.w   (a0)+
        subq.l  #1,d0
        bcc.l   mdclp
        rts

* The first block on the disk of the cartridge at place d1, into d1
mdplace
        mulu    #mp.slot,d1
        add.l   hv_mdpar(a5),d1
        add.l   #mp.head,d1
        rts

* The cartridge at place d1 into the image at a4: all its whole blocks, and
* of the last only what is the image's, so the next one is left alone
* d0 -  o- 0 if it was read
* d1-d3/a1 destroyed
md.whole equ    md.len/512
mdread
        bsr.s   mdplace
        move.l  d1,-(sp)
        move.l  #md.whole,d2
        moveq   #0,d3
        move.l  a4,a1
        bsr.l   scrw
        movem.l (sp)+,d1        (movem leaves the flags alone)
        bne.s   mdrrts
        add.l   #md.whole,d1
        moveq   #1,d2
        moveq   #0,d3
        lea     hv_scblk(a5),a1
        bsr.l   scrw
        bne.s   mdrrts
        lea     hv_scblk(a5),a0
        move.l  a4,a1
        add.l   #md.whole*512,a1
        move.w  #md.len-md.whole*512-1,d1
mdrlp
        move.b  (a0)+,(a1)+
        dbra    d1,mdrlp
        moveq   #0,d0
mdrrts
        rts

* Write the first d2 blocks of what is where to the disk: 1 for the drives,
* mp.head for all of it
mdhead
        move.l  hv_mdpar(a5),d1
        moveq   #1,d3
        lea     sh_head,a1
        bra.l   scrw

* The medium name of the image at a4, that of the first sector it has
* a0 -  o- the name, 10 spaces for a cartridge never formatted
* d0 -  o- 0, or -1 if it was never formatted (flags set)
* d3 destroyed
hal_mdmed
        move.l  a4,a0
        moveq   #0,d3
mdmfind
        cmp.w   #$ffff,10(a0)
        beq.s   mdmfnd
        lea     md.slot(a0),a0
        addq.w  #1,d3
        cmp.w   #255,d3
        bcs.s   mdmfind
        lea     blank(pc),a0
        moveq   #-1,d0
        rts
mdmfnd
        lea     14(a0),a0
        moveq   #0,d0
        rts

* The name of the place d1 on the shelf from the image at a4, its medium's:
* as a place with a cartridge, and to the disk
* d0-d3/a0-a1 destroyed
mdname
        move.w  d1,-(sp)
        bsr.s   hal_mdmed
        move.w  (sp)+,d0
        lsl.w   #4,d0           *sh.entry
        lea     sh_head+sh.names,a1
        add.w   d0,a1
        moveq   #sh.nlen-1,d2
mdncp
        move.b  (a0)+,(a1)+
        dbra    d2,mdncp
        st      (a1)

* The block of what is where that has the entry d0 of the shelf, to the disk
* d0-d3/a1 destroyed
mdnblk
        lsr.w   #4,d0           the block the entry is in
        lsr.w   #5,d0
        addq.w  #1,d0
        move.l  hv_mdpar(a5),d1
        ext.l   d0
        add.l   d0,d1
        lsl.w   #8,d0
        add.w   d0,d0           *512
        lea     sh_head,a1
        add.w   d0,a1
        moveq   #1,d2
        moveq   #1,d3
        bra.l   scrw

* The cartridge at place d1 marked as changed by the QL, and on the disk the
* first time
* all registers kept
mdmark
        movem.l d0-d7/a0-a3,-(sp)
        move.w  d1,d0
        lsl.w   #4,d0           *sh.entry
        lea     sh_head+sh.names+sh.chgd,a1
        tst.b   0(a1,d0.w)
        bne.s   mdmkd
        st      0(a1,d0.w)
        bsr.s   mdnblk
mdmkd
        movem.l (sp)+,d0-d7/a0-a3
        rts

blank
        dc.b    '          '
        ds.w    0

* A sector written to the image of a drive, now to the disk too: the blocks
* it lies on. After FORMAT, slot -1: the whole image, the cartridge's new
* name, and for a drive that had none a place of the shelf, if one is free.
* d0 -i  - the slot
* d6 -i  - the drive less one
* a4 -i  - its image
* all registers kept
hal_mdslot
        movem.l d0-d7/a0-a6,-(sp)
        lea     hal_base,a5
        tst.b   hv_scid(a5)
        bmi.l   mdsrts          no disk to save to
        lea     sh_head+sh.drvs,a0
        moveq   #0,d1
        move.b  0(a0,d6.w),d1
        tst.w   d0
        bmi.l   mdsall
        subq.w  #1,d1
        bmi.l   mdsrts          no place for it
        bsr.s   mdmark
        mulu    #md.slot,d0     the slot's first byte
        move.l  d0,d2
        add.l   #md.slot-1,d2   and its last
        moveq   #9,d4
        lsr.l   d4,d0           their blocks
        lsr.l   d4,d2
        sub.l   d0,d2
        addq.l  #1,d2           how many
        bra.l   mdswr
mdsall
        subq.w  #1,d1
        bpl.s   mdsimg
        bsr.l   mdfree          a cartridge put in an empty drive
        bmi.l   mdsrts          the shelf is full: it stays in RAM
        lea     sh_head+sh.drvs,a0
        move.b  d1,0(a0,d6.w)
        addq.b  #1,0(a0,d6.w)
        move.w  d1,-(sp)
        moveq   #1,d2
        bsr.l   mdhead
        move.w  (sp)+,d1
mdsimg
        move.w  d1,d0
        lsl.w   #4,d0           *sh.entry: changed, which mdname saves
        lea     sh_head+sh.names+sh.chgd,a0
        st      0(a0,d0.w)
        move.w  d1,-(sp)
        bsr.l   mdname
        move.w  (sp)+,d1
        moveq   #0,d0
        move.l  #md.blks,d2
mdswr
        move.l  d0,d3
        moveq   #9,d4
        lsl.l   d4,d3
        lea     0(a4,d3.l),a1   where they are in the image
        bsr.l   mdplace
        add.l   d0,d1
        moveq   #1,d3
        bsr.l   scrw
mdsrts
        movem.l (sp)+,d0-d7/a0-a6
        rts

* The first place on the shelf with no cartridge
* d1 -  o- it, negative and n set if there is none
mdfree
        lea     sh_head+sh.names+sh.nlen,a0
        moveq   #0,d1
mdflp
        cmp.w   sh_head+sh.count,d1
        bcc.s   mdfnone
        tst.b   (a0)
        beq.s   mdfgot
        lea     sh.entry(a0),a0
        addq.w  #1,d1
        bra.s   mdflp
mdfnone
        moveq   #-1,d1
        rts
mdfgot
        tst.w   d1
        rts

* Put the cartridge at place d1 into drive d6+1, or with d1 negative take
* the drive's cartridge out. A cartridge in another drive comes out of that
* one first. A place with no cartridge gives a blank one, unformatted.
* d0 -  o- 0, or negative if it could not be read: the drive is left empty
* all other registers kept
hal_mdput
        movem.l d1-d7/a0-a6,-(sp)
        lea     hal_base,a5
        lea     sh_head+sh.drvs,a2
        tst.w   d1
        bmi.s   mdpout
        moveq   #md.drivs-1,d5  out of any other drive
mdpo
        move.b  0(a2,d5.w),d0
        subq.b  #1,d0
        cmp.b   d1,d0
        bne.s   mdpon
        sf      0(a2,d5.w)
        move.w  d6,-(sp)
        move.w  d5,d6
        bsr.l   mdimg
        bsr.l   mdclr
        move.w  (sp)+,d6
mdpon
        dbra    d5,mdpo
        move.b  d1,0(a2,d6.w)
        addq.b  #1,0(a2,d6.w)
        bsr.l   mdimg
        move.w  d1,d0
        lsl.w   #4,d0
        lea     sh_head+sh.names+sh.nlen,a0
        tst.b   0(a0,d0.w)
        beq.s   mdpnew
        move.w  d1,-(sp)
        bsr.l   mdread
        movem.w (sp)+,d1        (movem leaves the flags alone)
        beq.s   mdpsave
        sf      0(a2,d6.w)      it does not read
        bsr.l   mdclr
        moveq   #-1,d7
        bra.s   mdphead
mdpnew
        bsr.l   mdclr           a blank cartridge: the place is taken
        move.w  d1,-(sp)
        bsr.l   mdname
        move.w  (sp)+,d1
        bra.s   mdpsave
mdpout
        sf      0(a2,d6.w)
        bsr.l   mdimg
        bsr.l   mdclr
mdpsave
        moveq   #0,d7
mdphead
        tst.b   hv_scid(a5)
        bmi.s   mdprts
        moveq   #1,d2
        bsr.l   mdhead
mdprts
        move.l  d7,d0
        movem.l (sp)+,d1-d7/a0-a6
        rts

        end
