* The QL's BEEP, on the Mac's sound
*
* The QL's IPC makes a square wave, whose half period follows the pitch, and
* can sweep the pitch: every interval it adds the step, between pitch 1 and
* pitch 2, going round again from the other end as many times as wrap says
* (15 for ever). Randomness changes the pitch by a random amount at each
* step, fuzziness the half periods; each only when its top bit is set. Times
* are in units of 72 microseconds; a duration of 0 is for ever. The pitch
* gives about 11447/(10.6+pitch) Hz.
*
* The Mac plays a byte a line from its sound buffer, the high bytes of 370
* words, 22254.5 times a second. At each vertical blanking the next 370
* samples of the wave are written there. The arithmetic is in samples times
* 256: a 72 microsecond unit is 410 of those, and a half period is
* 249*pitch+2638.

        xdef    hal_snd,hal_sini,hal_sgo,hal_soff

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

snd.len  equ    370             samples in the buffer
snd.hi   equ    $c0             the wave's levels, $80 apart
snd.lo   equ    $40
snd.mid  equ    $80             silence
snd.vol  equ    6               the Mac's volume, 0 to 7
unit     equ    410             72 microseconds, in samples * 256
hp.mul   equ    249             half period per pitch, samples * 256
hp.add   equ    2638            and at pitch 0

* Turn the Mac's sound on, silent
hal_sini
        move.b  via_ora,d0
        and.b   #$f8,d0
        or.b    #snd.vol,d0
        move.b  d0,via_ora
        bclr    #via..snd,via_orb
        lea     hal_base,a0

* Stop the sound: silence in the buffer
* a0 -ip - hal_base
hal_soff
        clr.b   hv_sact(a0)
        lea     snd_main,a1
        move.w  #snd.len-1,d0
silence
        move.b  #snd.mid,(a1)
        addq.l  #2,a1
        dbra    d0,silence
        rts

* Start a sound from the 64 bits of parameters of the IPC's command
* a0 -ip - hal_base
* a1 -ip - the parameters: pitch 1, pitch 2, interval and duration (low
*          byte first), step and wrap, randomness and fuzziness
* d0-d2 destroyed
hal_sgo
        moveq   #0,d1
        move.b  (a1),d1         pitch 1
        bne.s   p1ok
        move.w  #256,d1
p1ok
        moveq   #0,d2
        move.b  1(a1),d2        pitch 2
        bne.s   p2ok
        move.w  #256,d2
p2ok
        move.w  d1,hv_spit(a0)
        cmp.w   d1,d2
        bcc.s   order
        exg     d1,d2
order
        move.w  d1,hv_slo(a0)
        move.w  d2,hv_shi(a0)
        move.b  6(a1),d0        step in the high nibble
        asr.b   #4,d0
        move.b  d0,hv_sstep(a0)
        moveq   #15,d0
        and.b   6(a1),d0
        move.b  d0,hv_swrap(a0)
        move.b  7(a1),d0        randomness and fuzziness, each kept as a byte
        and.b   #$f0,d0         with its flag in the top bit
        move.b  d0,hv_srnd(a0)
        move.b  7(a1),d0
        lsl.b   #4,d0
        move.b  d0,hv_sfuz(a0)
        moveq   #0,d0
        move.b  3(a1),d0        the interval
        lsl.w   #8,d0
        move.b  2(a1),d0
        tst.b   hv_sstep(a0)
        bne.s   steps
        moveq   #0,d0           no step, no sweep
steps
        mulu    #unit,d0
        move.l  d0,hv_sgx(a0)
        move.l  d0,hv_sgc(a0)
        moveq   #0,d0
        move.b  5(a1),d0        the duration
        lsl.w   #8,d0
        move.b  4(a1),d0
        mulu    #unit,d0
        lsr.l   #8,d0
        bne.s   durok
        tst.b   4(a1)
        bne.s   durone
        tst.b   5(a1)
        beq.s   durok           for ever
durone
        moveq   #1,d0
durok
        move.l  d0,hv_sdur(a0)
        bsr.s   half
        move.l  d2,hv_shalf(a0)
        move.l  d2,hv_sph(a0)
        move.b  #snd.hi,hv_sout(a0)
        st      hv_sact(a0)
        rts

* The half period of the pitch in hv_spit, into d2
half
        moveq   #0,d2
        move.w  hv_spit(a0),d2
        mulu    #hp.mul,d2
        add.l   #hp.add,d2
        rts

* A random word into d0
rand
        move.w  hv_rand(a0),d0
        mulu    #25173,d0
        add.w   #13849,d0
        move.w  d0,hv_rand(a0)
        rts

* At each vertical blanking: the next buffer of samples
* a0 -ip - hal_base
* d0-d7/a1 destroyed
hal_snd
        tst.b   hv_sact(a0)
        beq.s   sndrts
        lea     snd_main,a1
        move.w  #snd.len-1,d7
        move.l  hv_sph(a0),d1
        move.l  hv_shalf(a0),d2
        move.b  hv_sout(a0),d3
        move.l  hv_sgc(a0),d4
        move.l  hv_sgx(a0),d5
        move.l  hv_sdur(a0),d6
sample
        sub.l   #256,d1
        bgt.s   level
        add.l   d2,d1           the half period is over
        eor.b   #snd.hi-snd.lo,d3 from one level to the other
        tst.b   hv_sfuz(a0)
        bpl.s   level
        bsr.l   rand            fuzzy: up to 8 samples longer
        and.w   #$7ff,d0
        and.l   #$ffff,d0
        add.l   d0,d1
level
        move.b  d3,(a1)
        addq.l  #2,a1
        tst.l   d5
        beq.s   nostep
        sub.l   #256,d4
        bgt.s   nostep
        add.l   d5,d4           an interval is over
        bsr.s   step
nostep
        tst.l   d6
        beq.s   next            for ever
        subq.l  #1,d6
        beq.s   ended
next
        dbra    d7,sample
        move.l  d1,hv_sph(a0)
        move.l  d2,hv_shalf(a0)
        move.b  d3,hv_sout(a0)
        move.l  d4,hv_sgc(a0)
        move.l  d6,hv_sdur(a0)
sndrts
        rts

* The sound is over: the whole buffer silent, as the Mac plays it over and
* over
ended
        bra.l   hal_soff

* Step the pitch, and the half period in d2 with it
* d5 -i o- the interval, cleared when the sweep stops
step
        move.b  hv_sstep(a0),d0
        ext.w   d0
        add.w   hv_spit(a0),d0
        tst.b   hv_srnd(a0)
        bpl.s   norand
        move.w  d0,-(sp)
        bsr.l   rand
        and.w   #7,d0           random: up to 7 more
        add.w   (sp)+,d0
norand
        cmp.w   hv_shi(a0),d0
        bgt.s   over
        cmp.w   hv_slo(a0),d0
        bge.s   setp
        move.w  hv_shi(a0),d0   under: round to the top
        bra.s   wrap
over
        move.w  hv_slo(a0),d0   over: round to the bottom
wrap
        cmp.b   #15,hv_swrap(a0)
        beq.s   setp            for ever
        subq.b  #1,hv_swrap(a0)
        bcc.s   setp
        clr.b   hv_swrap(a0)    no more: the sweep stops
        moveq   #0,d5
        rts
setp
        move.w  d0,hv_spit(a0)
        bra.l   half

        end
