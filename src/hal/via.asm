* The VIA: the 50Hz tick, the vertical blanking and the one second interrupt
*
* QDOS runs on a 50Hz frame interrupt. VIA timer 1, free running, gives it:
* the E clock is 783360Hz, so a tick is 15667.2 E cycles. A free running
* 6522 counts latch+2 cycles a period, so four periods with the latch at
* 15665 and one at 15666 make 78336 cycles, five ticks to the cycle, and the
* tick never drifts from the machine's clock. The latch for the next period
* is written in each interrupt; writing the latch does not restart the count.
*
* While a microdrive runs, timer 2 gives Minerva its gap interrupts, one
* every 10ms. A real tape passes a sector every 28ms or so, and Minerva
* counts on the drive running for a while: it runs it down after 13 gaps with
* nothing to do, and its scatter load (dd/mdvsc.asm), which LOAD, LRESPR and
* EXEC use for files of more than 4K, only reads once a retry finds the drive
* still running. At one gap every 2ms the drive had stopped by the next
* scheduler tick, every time, and the load waited for ever.
*
* With Minerva running, each tick becomes its frame interrupt: the frame bit
* goes up in hal_intr, where our Minerva looks for it, and the interrupt goes
* on to Minerva's level 2 entry, with the frame the processor stacked, so Minerva's rte returns from it. The
* vertical blanking refreshes the Mac's screen from the QL's, and the one
* second interrupt moves the QL's clock on by the seconds the Mac's clock
* chip moved on since the last one: one, unless interrupts were masked for
* long enough to miss some, as Minerva does while it starts.

        xdef    hal_via,hal_l1,hal_poll
        xref    hal_scr,hal_rtc,hal_kbin,hal_kbsr,hal_kbtk,hal_snd,hal_sini
        xref    hal_msin,hal_msdo

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

t1.short equ    15665           latch for 15667 cycles
t1.long  equ    15666           latch for 15668 cycles, one tick in five
t2.gap   equ    7836            10ms from one microdrive sector to the next
pc..mskg equ    5               the gap interrupt is enabled
pc.intrf equ    1<<3            the frame interrupt, in hal_intr
pc.intrg equ    1<<0            the gap interrupt

hal_via
        move.b  #$7f,via_ier    no VIA interrupts while we set it
        move.b  #$7f,via_ifr    and none pending
        lea     scc_brd,a0      no SCC interrupts but the mouse's: a read
        tst.b   (a0)            resets the pointer, then WR9 = 0 turns the
        nop                     master interrupt enable off for both
        nop                     channels, till hal_msin turns it on. The SCC
        move.b  #9,scc_bwr      wants 2.2us between accesses on a Plus, and
        nop                     not clr, which reads first: a read at an odd
        nop                     address resets it
        move.b  #0,scc_bwr
        bsr     hal_msin
        move.b  via_acr,d0
        and.b   #255-via.acrt1,d0
        or.b    #via.t1fr,d0
        move.b  d0,via_acr      timer 1 free running
        clr.b   hal_base+hv_frac
        move.b  #t1.short&255,via_t1cl
        move.b  #t1.short>>8,via_t1ch   starts timer 1
        bsr     hal_kbin
        jsr     hal_sini
        sf      hal_base+hv_t2on
        move.b  #1<<via..set!1<<via..t1!1<<via..t2!1<<via..ca1!1<<via..ca2!1<<via..sr,via_ier
        rts

* Level 1 autovector: whatever the VIA has to say
hal_l1
        movem.l d0-d2/a0,-(sp)
        lea     hal_base,a0
        bsr.s   via_srv
        tst.b   d2
        beq.s   done
        move.l  hv_qli2(a0),d0
        beq.s   done            no Minerva: the tick is just counted
        btst    #3,d2           a frame: the mouse first
        beq.s   nomouse
        jsr     hal_msdo
nomouse
        or.b    d2,hal_intr     the interrupts for Minerva
        move.l  12(sp),a0       a0 as it was
        move.l  d0,12(sp)       Minerva's level 2 entry over it, for the rts
        movem.l (sp)+,d0-d2
        move.w  #$2200,sr       on as a level 2 interrupt
        rts                     with the processor's frame under it
done
        movem.l (sp)+,d0-d2/a0
        rte

* The VIA polled, for a program that runs with the interrupts masked and calls
* the IPC to read the keyboard. On a QL its screen shows all the same; here
* the screen, the sound and the Mac's keyboard come with the VIA's interrupts,
* so they are seen to now. What is for Minerva waits in hal_intr for the next
* time its interrupts are on.
hal_poll
        move    sr,-(sp)
        or.w    #$0700,sr
        movem.l d0-d2/a0,-(sp)
        lea     hal_base,a0
        bsr.s   via_srv
        tst.l   hv_qli2(a0)
        beq.s   pdone
        or.b    d2,hal_intr
pdone
        movem.l (sp)+,d0-d2/a0
        move    (sp)+,sr
        rts

* What the VIA has to say
* a0 -ip - hal_base
* d2 -  o- the interrupts for Minerva, as in hal_intr
* d0-d1 destroyed
via_srv
        moveq   #0,d2           no interrupts for Minerva yet
        move.b  via_ifr,d0
        and.b   via_ier,d0      only what we asked for
        btst    #via..t1,d0
        beq.s   not_t1
        move.b  #1<<via..t1,via_ifr
        addq.l  #1,hs_tick(a0)
        moveq   #pc.intrf,d2
        tst.b   hv_t2on(a0)
        bne.s   t2run
        tst.l   hv_qli2(a0)
        beq.s   t2run           no Minerva
        move.l  a1,-(sp)
        move.l  hv_sv(a0),a1    Minerva's system variables
        btst    #pc..mskg,sv_pcint(a1)
        move.l  (sp)+,a1
        beq.s   t2run
        st      hv_t2on(a0)     Minerva wants gaps: a drive is running
        move.b  #t2.gap&255,via_t2cl
        move.b  #t2.gap>>8,via_t2ch
t2run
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
        btst    #via..t2,d0
        beq.s   not_t2
        move.b  #1<<via..t2,via_ifr
        move.l  a1,-(sp)
        move.l  hv_sv(a0),a1    Minerva's system variables
        btst    #pc..mskg,sv_pcint(a1)
        move.l  (sp)+,a1
        bne.s   gap
        sf      hv_t2on(a0)     the drive has stopped
        bclr    #0,hal_intr
        bra.s   not_t2
gap
        or.b    #pc.intrg,d2    the gap before the next sector
        addq.l  #1,hs_gaps(a0)
        move.b  #t2.gap&255,via_t2cl
        move.b  #t2.gap>>8,via_t2ch
not_t2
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
        rts

        end
