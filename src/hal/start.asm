* The hardware layer: its header, the move to where it runs, and the start
*
* The boot blocks load it to the stage and jump to its first word, with the
* interrupts masked. It copies itself to hal_base, where it is linked, and
* goes on there: keeps a pristine copy of Minerva, reads the microdrives from
* the SCSI disk, builds the screen conversion tables, sets the VIA and starts
* the QL. Without a Minerva on the disk it frames the screen, reads the
* microdrives all the same, and waits for interrupts instead.

        xdef    hal_head
        xref    hal_vecs,hal_via,hal_l1,hal_tabs,hal_ipcrw,hal_scrin,hal_rtc,hal_splash
        xref    hal_mdsec,hal_mdrd,hal_mdvr,hal_mdwr,hal_mdfmt,hal_mdload,hal_kbenc

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

* The status block: see inc/hal for its layout
hal_head
        bra.l   entry           hs_entry
        dc.l    hs.magic        hs_magic
        dc.l    0               hs_size, filled in by mqlhd
        dc.l    hs.vers         hs_vers
        dc.l    0               hs_qlrom, filled in by mqlhd
        dc.l    0               hs_qllen, filled in by mqlhd
        dcb.b   hs_scid-hs_tick,0 the counters
        dc.l    -1              hs_scid: no disk until it is found
        dcb.b   hs_end-hs_mdpar,0
        dcb.b   hj_clock-hs_end,0
        dcb.b   hj_intr-hj_clock,0 hj_clock
        dcb.b   hj_ipc-hj_intr,0 hj_intr
* The entries Minerva calls
        bra.l   hal_ipcrw       hj_ipc
        bra.l   reset           hj_reset
        bra.l   hal_mdsec       hj_mdsec
        bra.l   hal_mdrd        hj_mdrd
        bra.l   hal_mdvr        hj_mdvr
        bra.l   hal_mdwr        hj_mdwr
        bra.l   hal_mdfmt       hj_mdfmt
        bra.l   hal_kbenc       hj_kbenc

entry
        move.w  #$2700,sr
        lea     hal_head(pc),a0 where we are now, the stage
        lea     hal_base,a1     where we run
        move.l  a0,a2
        move.l  hs_size(a0),d0
        addq.l  #3,d0
        lsr.l   #2,d0           longs to copy
        bra.s   copyin
copy
        move.l  (a0)+,(a1)+
copyin
        subq.l  #1,d0
        bcc.s   copy
        lea     hal_base+hv.base,a1 clear the private variables
        move.w  #(hv_end-hv.base)/2-1,d0
clrvars
        clr.w   (a1)+
        dbra    d0,clrvars
        move.l  a2,hal_base+hv_stage
        lea     start(pc),a0    on to the copy: where start is in it
        lea     hal_head(pc),a1
        sub.l   a1,a0
        add.l   #hal_base,a0
        jmp     (a0)

start
        lea     hal_stak,sp
        lea     hal_base,a5
        jsr     hal_vecs        our exception vectors, for now
        bsr.l   clrscr
        jsr     hal_splash      what this is, while it loads
        lea     hal_base,a5
        move.l  hs_qllen(a5),d0
        beq.s   alone
        move.l  hv_stage(a5),a0 keep Minerva where nothing will touch it
        add.l   hs_qlrom(a5),a0
        lea     ql_rom,a1
        bsr.l   copylen
        jsr     hal_mdload      the microdrives, from the disk, before
        jsr     hal_tabs        the screen conversion tables
        jsr     hal_scrin       and the screen refresh
        bra.l   qlstart

* Without Minerva: count the interrupts and wait
alone
        jsr     hal_mdload
        jsr     hal_via
        move.w  #$2000,sr
idle
        stop    #$2000
        bra.s   idle

* Copy d0 bytes from a0 to a1, longs, rounded up
copylen
        addq.l  #3,d0
        lsr.l   #2,d0
        bra.s   cpin
cplp
        move.l  (a0)+,(a1)+
cpin
        subq.l  #1,d0
        bcc.s   cplp
        rts

* Start the QL, its clock set from the Mac's
qlstart
        jsr     hal_rtc
        move.l  d0,hv_rtc(a5)
        sub.l   #ql.epoch,d0
        move.l  d0,hal_clock
        clr.b   mc_stat
        move.l  #ql.reset,d1

* Reset the QL, as the reset instruction does on a QL, with the reset type in
* d1 (Minerva's ss/ramt.asm). A pristine Minerva goes to address zero, with
* the interrupt vectors of the Mac's chips pointing at us, and in at its reset
* entry with the magic that says d1 is meant.
reset
        move.w  #$2700,sr
        lea     hal_stak,sp
        lea     hal_base,a5
        move.l  d1,d6
        lea     ql_rom,a0
        sub.l   a1,a1
        move.l  hs_qllen(a5),d0
        bsr.s   copylen
        move.l  exv_l2,hv_qli2(a5) the frame interrupt goes on to Minerva
        lea     hal_l1(pc),a0
        move.l  a0,exv_l1
        lea     spur(pc),a0     nothing on level 2: the SCC is quiet
        move.l  a0,exv_l2
        clr.b   hal_intr
        jsr     hal_via
* Where Minerva will put its system variables: its supervisor stack, raised
* by bits 5 to 13 of d1, rounded down to 32K (ss/ramt.asm, ss/base.asm). They
* are at $30000 with two screens.
        move.l  d6,d0
        and.l   #$3fe0,d0
        lsl.l   #8,d0
        add.l   #i.sp,d0
        and.w   #$8000,d0
        move.l  d0,hv_sv(a5)
* Minerva's first trap reads them before it clears them. At $30000 that is in
* our old slave block table, $ffffffff pointers that end in an address error;
* a 128K QL has zeros there. Give Minerva zeros.
        move.l  d0,a0
        move.w  #sv.len/4-1,d0
svclr
        clr.l   (a0)+
        dbra    d0,svclr
        move.l  d6,d1
        move.l  ql_magic,a5     what Minerva's reset checks for
        move.l  4,a0            Minerva's reset entry
        jmp     (a0)

spur
        addq.l  #1,hal_base+hs_spur
        rte

* Clear the main screen to white and frame it, so a look shows we are here
clrscr
        lea     scr_main,a0
        move.w  #scr.llen*scr.ylen/4-1,d0
clrlp
        clr.l   (a0)+
        dbra    d0,clrlp
        lea     scr_main,a0
        lea     scr.llen*(scr.ylen-1)(a0),a1
        moveq   #scr.llen/4-1,d0
frame
        move.l  #-1,(a0)+       top line
        move.l  #-1,(a1)+       bottom line
        dbra    d0,frame
        lea     scr_main,a0
        move.w  #scr.ylen-1,d0
sides
        bset    #7,(a0)                 leftmost pixel
        bset    #0,scr.llen-1(a0)       rightmost pixel
        add.w   #scr.llen,a0
        dbra    d0,sides
        rts

        end
