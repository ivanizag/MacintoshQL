* The QL's microdrives, as images in RAM
*
* Each drive has a tape of 255 sectors, an image in the QLay format kept as it
* is in RAM, 686 bytes a sector in the order they pass the head:
*
*        0  header preamble, 10 zeros and 2 $ff
*       12  header: $ff, sector number, medium name (10), random (2)
*       26  its checksum
*       28  block preamble, 10 zeros and 2 $ff
*       40  block header: file number, block number
*       42  its checksum
*       44  data preamble, 6 zeros and 2 $ff
*       52  data, 512 bytes
*      564  its checksum
*      566  filler
*
* A slot whose header preamble does not end in $ff $ff has no sector. A
* checksum is $0f0f plus the bytes, low byte first. A tape with no sectors
* at all is a drive with no cartridge.
*
* Minerva's microdrive code stays, from the directory driver down to its
* server, which runs on the gap interrupt between sectors. Only the tape
* primitives are ours: our Minerva jumps to these entries in place of them,
* and they keep the arguments, returns and registers of the routines they
* replace (Minerva's md/read.asm, md/write.asm and md/formt.asm). The head of
* each drive is a slot number, and whether it is between that slot's header
* and its block. The drive is the one running, sv_mdrun; the gap interrupts
* come from VIA timer 2 (via.asm), a sector every 10ms. What is written goes
* to the SCSI disk at once (scsi.asm).

        xdef    hal_mdsec,hal_mdrd,hal_mdvr,hal_mdwr,hal_mdfmt
        xref    hal_mdslot

        include 'dev7_mql_inc_hal'

        section hal

so.hpre  equ    0               a sector's parts
so.hdr   equ    12
so.hcs   equ    26
so.bpre  equ    28
so.bhdr  equ    40
so.bhcs  equ    42
so.dpre  equ    44
so.data  equ    52
so.dcs   equ    564
md.slot  equ    686
md.slots equ    255

err.iu   equ    -9

* The drive running: its image in a4, its number less one in d6
* d0 -  o- 0 if there is one, negative if not
drive
        move.l  a0,-(sp)
        move.l  hal_base+hv_sv,a0
        moveq   #0,d6
        move.b  sv_mdrun(a0),d6
        move.l  (sp)+,a0
image
        subq.b  #1,d6
        cmp.b   #md.drivs,d6
        bcc.l   drvrts
        lea     md_base,a4
        move.w  d6,d0
        bra.l   imgin
imglp
        add.l   #md.len,a4
imgin
        dbra    d0,imglp
        moveq   #0,d0
        rts
drvrts
        moveq   #-1,d0
        rts

* The slot d0 of the image a4, into a2
* d0 destroyed
slot
        mulu    #md.slot,d0
        lea     0(a4,d0.l),a2
        rts

* Checksum of d0+1 bytes from a0 into d3, a0 updated
sum
        move.w  #$0f0f,d3
        moveq   #0,d4
sumlp
        move.b  (a0)+,d4
        add.w   d4,d3
        dbra    d0,sumlp
        rts

* Whether the checksum at a0 is d3: z set if so
cksum
        move.b  1(a0),d4
        lsl.w   #8,d4
        move.b  (a0),d4
        cmp.w   d4,d3
        rts

* Put the checksum d3 at a0, low byte first
putcs
        move.b  d3,(a0)+
        lsr.w   #8,d3
        move.b  d3,(a0)+
        rts

* Write a preamble of d0 zeros and two $ff at a0
pream
        clr.b   (a0)+
        subq.w  #1,d0
        bne.l   pream
        st      (a0)+
        st      (a0)+
        rts

* md_sectr: the next sector header
* a1 -i o- buffer for the 14 bytes of the header, updated past them
* d7 -  o- the sector number, rest zero (return+4 only)
* d0-d1/d3-d4/d6/a2/a4 destroyed
* return+0 no sector found, return+2 bad header, return+4 ok
hal_mdsec
        move.l  a0,-(sp)        kept, as Minerva's md_sectr keeps it
        clr.w   -(sp)           how far on to return
        bsr.l   drive
        bmi.l   secret
        lea     hal_base+hv_mdhd,a2
        moveq   #0,d1
        move.b  0(a2,d6.w),d1   the slot under the head
        lea     hal_base+hv_mdblk,a2
        tst.b   0(a2,d6.w)
        beq.l   seek
        sf      0(a2,d6.w)      its block passes by
        bsr.l   next
seek
        move.w  #md.slots-1,d4  once round the tape at most
seeklp
        move.w  d1,d0
        bsr.l   slot
        cmp.w   #$ffff,so.hdr-2(a2)
        beq.l   found
        bsr.l   next
        dbra    d4,seeklp
        bsr.l   sethead         no sectors: no cartridge
        bra.l   secret
found
        lea     hal_base+hv_mdblk,a0
        st      0(a0,d6.w)      the head is between the header and the block
        bsr.l   sethead
        addq.w  #2,(sp)
        lea     so.hdr(a2),a0
        moveq   #14-1,d0
hcopy
        move.b  (a0)+,(a1)+
        dbra    d0,hcopy
        lea     so.hdr(a2),a0
        moveq   #14-1,d0
        bsr.l   sum
        bsr.l   cksum
        bne.l   secret          bad checksum
        cmp.b   #$ff,so.hdr(a2)
        bne.l   secret          not a sector header
        moveq   #0,d7
        move.b  so.hdr+1(a2),d7
        addq.w  #2,(sp)
secret
        moveq   #0,d0
        move.w  (sp)+,d0
        move.l  (sp)+,a0
        add.l   d0,(sp)
        rts

* The slot after d1, round the tape
next
        addq.w  #1,d1
        cmp.w   #md.slots,d1
        bcs.l   nextok
        moveq   #0,d1
nextok
        rts

* The head of drive d6 to slot d1
sethead
        lea     hal_base+hv_mdhd,a0
        move.b  d1,0(a0,d6.w)
        rts

* The block after the header just read: its slot into a2, the head past it
* d0 -  o- 0 if there is one, negative if not
block
        bsr.l   drive
        bmi.l   blkrts
        lea     hal_base+hv_mdblk,a2
        tst.b   0(a2,d6.w)
        beq.l   blknone         no header read just before
        sf      0(a2,d6.w)
        lea     hal_base+hv_mdhd,a2
        moveq   #0,d0
        move.b  0(a2,d6.w),d0
        move.w  d0,d1
        bsr.l   next
        bsr.l   sethead
        bsr.l   slot
        moveq   #0,d0
blkrts
        rts
blknone
        moveq   #-1,d0
        rts

* md_read and md_verin: the block after the header just read
* a1 -i o- 512 bytes to read into or verify against, updated past them if ok
* d1 -  o- file number, rest zero
* d2 -  o- block number, rest zero
* d0/d3-d4/d6/a0/a2/a4 destroyed
* return+0 bad, return+2 ok
hal_mdrd
        moveq   #0,d2           read
        bra.l   rdvr
hal_mdvr
        moveq   #1,d2           verify
rdvr
        move.l  d2,-(sp)
        bsr.l   block
        bmi.l   rdbad
        cmp.w   #$ffff,so.bhdr-2(a2)
        bne.l   rdbad           no block recorded
        lea     so.bhdr(a2),a0
        moveq   #2-1,d0
        bsr.l   sum
        bsr.l   cksum
        bne.l   rdbad
        lea     so.data(a2),a0
        moveq   #0,d4
        move.w  #$0f0f,d3
        move.w  #512-1,d0
        tst.l   (sp)
        bne.l   verlp
readlp
        move.b  (a0),(a1)+
        move.b  (a0)+,d4
        add.w   d4,d3
        dbra    d0,readlp
        bra.l   rddcs
verlp
        move.b  (a0)+,d4
        add.w   d4,d3
        cmp.b   (a1)+,d4
        dbne    d0,verlp
        bne.l   rdbad           verify failed
rddcs
        bsr.l   cksum           a0 is at the data checksum
        bne.l   rdbad
        addq.l  #2,4(sp)        good return
        moveq   #0,d1
        move.b  so.bhdr(a2),d1
        moveq   #0,d2
        move.b  so.bhdr+1(a2),d2
        addq.l  #4,sp
        rts
rdbad
        moveq   #0,d1
        moveq   #0,d2
        addq.l  #4,sp
        rts

* md_write: write the block after the header just read
* a1 -i  - the 512 bytes
* 4(sp) -i - the block header, file number and block number
* d0-d1/d3-d6/a0/a2/a4 destroyed
hal_mdwr
        bsr.l   block
        bmi.l   wrrts
        lea     so.bpre(a2),a0
        moveq   #10,d0
        bsr.l   pream
        move.b  4(sp),(a0)+     file number
        move.b  5(sp),(a0)+     block number
        lea     so.bhdr(a2),a0
        moveq   #2-1,d0
        bsr.l   sum
        bsr.l   putcs
        moveq   #6,d0
        bsr.l   pream
        move.w  #$0f0f,d3
        moveq   #0,d4
        move.w  #512-1,d0
wrlp
        move.b  (a1),(a0)+
        move.b  (a1)+,d4
        add.w   d4,d3
        dbra    d0,wrlp
        bsr.l   putcs
        move.l  a2,d0           and to the disk: the slot
        sub.l   a4,d0
        divu    #md.slot,d0
        bra.l   hal_mdslot
wrrts
        rts

* md_formt: format the tape of a drive
* The tape gets sectors 0 to 253: sector 0 first, then 253 down to 1, as a
* tape is written, and the last slot left empty, the splice. Sector 0 is the
* map, the directory goes in sector 245, and the rest is free.
* d0 -  o- error code
* d1 -i o- drive number / sectors good
* d2 -  o- sectors in all
* a1 -i  - the medium name, mdvn_name, as a string
* d3-d7/a0-a5 destroyed
mf.dir   equ    245             the directory sector
mf.secs  equ    254             sectors on the tape

hal_mdfmt
        move.l  a0,-(sp)
        move.l  hal_base+hv_sv,a0
        tst.b   sv_mdrun(a0)
        move.l  (sp)+,a0
        bne.l   fmtiu           a drive is running
        move.w  d1,d6
        bsr.l   image
        bmi.l   fmtiu
        lea     hal_base+hv_mdhd,a0
        clr.b   0(a0,d6.w)      the head at the start
        lea     hal_base+hv_mdblk,a0
        sf      0(a0,d6.w)
        move.l  a4,a0           an empty tape
        move.l  #md.len/2-1,d0
fmclr
        clr.w   (a0)+
        subq.l  #1,d0
        bcc.l   fmclr
        move.w  (a1)+,d5        length of the name
        subq.w  #5,d5           without mdvn_
        addq.l  #5,a1
        moveq   #0,d7           the slot
fmslot
        move.w  d7,d0           its sector: slot 0 is 0, then 253 down
        beq.l   fmsec
        move.w  #mf.secs,d0
        sub.w   d7,d0
fmsec
        move.w  d0,d4           the sector, kept in d4
        move.w  d7,d0
        bsr.l   slot
        move.l  a2,a0           the header
        moveq   #10,d0
        bsr.l   pream
        st      (a0)+
        move.b  d4,(a0)+
        move.l  a1,a3           the name, padded with spaces
        moveq   #10-1,d0
        move.w  d5,d1
fmname
        moveq   #' ',d2
        subq.w  #1,d1
        blt.l   fmpad
        move.b  (a3)+,d2
fmpad
        move.b  d2,(a0)+
        dbra    d0,fmname
        move.l  a1,-(sp)
        move.l  hal_base+hv_sv,a1
        move.b  sv_rand(a1),(a0)+
        move.b  sv_rand+1(a1),(a0)+
        move.l  (sp)+,a1
        move.l  d4,-(sp)
        lea     so.hdr(a2),a0
        moveq   #14-1,d0
        bsr.l   sum
        bsr.l   putcs
        move.l  (sp)+,d4
        moveq   #10,d0          the block
        bsr.l   pream
        move.w  #$fd00,d1       free
        tst.w   d4
        bne.l   fmnmap
        move.w  #$f800,d1       the map
fmnmap
        cmp.w   #mf.dir,d4
        bne.l   fmndir
        moveq   #0,d1           the directory, file 0 block 0
fmndir
        move.w  d1,(a0)+
        move.l  d4,-(sp)
        lea     so.bhdr(a2),a0
        moveq   #2-1,d0
        bsr.l   sum
        bsr.l   putcs
        move.l  (sp)+,d4
        moveq   #6,d0
        bsr.l   pream
        tst.w   d4
        bne.l   fmnotm
        bsr.l   fmmap           the map in the data
        bra.l   fmdcs
fmnotm
        cmp.w   #mf.dir,d4
        bne.l   fmdcs
        move.l  #64,(a0)        the empty directory: just its own header
fmdcs
        lea     so.data(a2),a0
        move.w  #512-1,d0
        bsr.l   sum
        bsr.l   putcs
        addq.w  #1,d7
        cmp.w   #mf.secs,d7
        bcs.l   fmslot
        moveq   #-1,d0          the whole tape to the disk
        bsr.l   hal_mdslot
        moveq   #0,d0
        move.l  #mf.secs,d1     all good
        move.l  #mf.secs,d2
        rts

fmtiu
        moveq   #err.iu,d0
        rts

* The map, at a0: a word a sector, file and block
fmmap
        move.l  a0,a3
        move.w  #$f800,(a3)+    sector 0, the map
        move.w  #mf.secs-1-1,d0
fmfree
        move.w  #$fd00,(a3)+    free
        dbra    d0,fmfree
        move.w  #$ff00,(a3)+    sector 254, not on the tape
        move.w  #mf.dir*2,(a3)+ the last allocated, the directory
        clr.w   mf.dir*2(a0)    the directory
        rts

        end
