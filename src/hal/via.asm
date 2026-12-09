* The VIA: the 50Hz tick, the vertical blanking and the one second interrupt
*
* QDOS runs on a 50Hz frame interrupt. VIA timer 1, free running, gives it:
* the E clock is 783360Hz, so a tick is 15667.2 E cycles. A free running
* 6522 counts latch+2 cycles a period, so four periods with the latch at
* 15665 and one at 15666 make 78336 cycles, five ticks to the cycle, and the
* tick never drifts from the machine's clock. The latch for the next period
* is written in each interrupt; writing the latch does not restart the count.
*
* With Minerva running, each tick becomes its frame interrupt: the frame bit
* goes up in hal_intr, where our Minerva looks for it, and the interrupt goes
* on to Minerva's level 2 entry, with the frame the processor stacked, so Minerva's rte returns from it. The
* vertical blanking refreshes the Mac's screen from the QL's, and the one
* second interrupt moves the QL's clock on by the seconds the Mac's clock
* chip moved on since the last one: one, unless interrupts were masked for
* long enough to miss some, as Minerva does while it starts.

        xdef    hal_via,hal_l1
        xref    hal_scr,hal_rtc,hal_kbin,hal_kbsr,hal_kbtk,hal_snd,hal_sini

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

t1.short equ    15665           latch for 15667 cycles
t1.long  equ    15666           latch for 15668 cycles, one tick in five

hal_via
        move.b  #$7f,via_ier    no VIA interrupts while we set it
        move.b  #$7f,via_ifr    and none pending
        lea     scc_brd,a0      no SCC interrupts at all: the ROM had the
        tst.b   (a0)            mouse on them. A read resets the pointer,
        move.b  #9,scc_bwr      then WR9 = 0 turns the master interrupt
        clr.b   scc_bwr         enable off for both channels
        move.b  via_acr,d0
        and.b   #255-via.acrt1,d0
        or.b    #via.t1fr,d0
        move.b  d0,via_acr      timer 1 free running
        clr.b   hal_base+hv_frac
        move.b  #t1.short&255,via_t1cl
        move.b  #t1.short>>8,via_t1ch   starts timer 1
        bsr     hal_kbin
        jsr     hal_sini
        move.b  #1<<via..set!1<<via..t1!1<<via..ca1!1<<via..ca2!1<<via..sr,via_ier
        rts

* Level 1 autovector: whatever the VIA has to say
hal_l1
        movem.l d0-d2/a0,-(sp)
        lea     hal_base,a0
        moveq   #0,d2           no frame for Minerva yet
        move.b  via_ifr,d0
        and.b   via_ier,d0      only what we asked for
        btst    #via..t1,d0
        beq.s   not_t1
        move.b  #1<<via..t1,via_ifr
        addq.l  #1,hs_tick(a0)
        moveq   #1,d2
        movem.l d0-d1,-(sp)
        jsr     hal_kbtk        the keyboard's watchdog
        movem.l (sp)+,d0-d1
        addq.b  #1,hv_frac(a0)  the latch for the period after this one
        cmp.b   #4,hv_frac(a0)
        bne.s   short
        move.b  #t1.long&255,via_t1ll
        move.b  #t1.long>>8,via_t1lh
        bra.s   not_t1
short
        bcs.s   setshort
        clr.b   hv_frac(a0)
setshort
        move.b  #t1.short&255,via_t1ll
        move.b  #t1.short>>8,via_t1lh
not_t1
        btst    #via..sr,d0
        beq.s   not_sr
        movem.l d0-d1,-(sp)
        jsr     hal_kbsr        the keyboard
        movem.l (sp)+,d0-d1
not_sr
        btst    #via..ca2,d0
        beq.s   not_sec
        move.b  #1<<via..ca2,via_ifr
        addq.l  #1,hs_secs(a0)
        move.w  d0,-(sp)        the flags
        jsr     hal_rtc
        move.l  d0,d1
        move.w  (sp)+,d0
        sub.l   hv_rtc(a0),d1   seconds since the last time
        add.l   d1,hv_rtc(a0)
        add.l   d1,hal_clock    the QL's clock
not_sec
        btst    #via..ca1,d0
        beq.s   not_vbl
        move.b  #1<<via..ca1,via_ifr
        addq.l  #1,hs_vbl(a0)
        tst.l   hs_qllen(a0)
        beq.s   not_vbl
        movem.l d0-d7/a1-a6,-(sp)
        jsr     hal_scr         refresh some of the Mac's screen
        lea     hal_base,a0
        jsr     hal_snd         and the next buffer of sound
        movem.l (sp)+,d0-d7/a1-a6
not_vbl
        tst.b   d2
        beq.s   done
        move.l  hv_qli2(a0),d0
        beq.s   done            no Minerva: the tick is just counted
        bset    #3,hal_intr     a frame interrupt for Minerva
        move.l  12(sp),a0       a0 as it was
        move.l  d0,12(sp)       Minerva's level 2 entry over it, for the rts
        movem.l (sp)+,d0-d2
        move.w  #$2200,sr       on as a level 2 interrupt
        rts                     with the processor's frame under it
done
        movem.l (sp)+,d0-d2/a0
        rte

        end
