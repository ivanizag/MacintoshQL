* The Mac's real time clock: its seconds, from 1904
*
* The clock chip is on three bits of the VIA's port B: data on 0, clock on 1
* and enable, active low, on 2. A transaction pulls enable low, sends a
* command byte, high bit first, with each bit taken on the rising edge of the
* clock, and the chip answers a read command with a byte, each bit on the
* data line as the clock falls. The four bytes of the seconds, low first, are
* read with the commands $81, $85, $89 and $8d (Inside Macintosh III-37).
* They are read until two readings agree, as the count may move on between
* the bytes.

        xdef    hal_rtc

        include 'dev7_mql_inc_mac'

        section hal

rtc..dat equ    0
rtc..clk equ    1
rtc..enb equ    2

* d0 -  o- the seconds
hal_rtc
        movem.l d1-d4/a0,-(sp)
        lea     via_orb,a0
        bsr.s   seconds
reread
        move.l  d0,d4
        bsr.s   seconds
        cmp.l   d0,d4
        bne.s   reread
        movem.l (sp)+,d1-d4/a0
        rts

* One reading of the four bytes
seconds
        moveq   #$8d-$81,d3     the command for the high byte
        moveq   #0,d0
byte
        lsl.l   #8,d0
        moveq   #$81-256,d1
        add.b   d3,d1           the command
        bclr    #rtc..enb,(a0)  enable
        bset    #rtc..dat,via_ddrb-via_orb(a0) we drive the data line
        moveq   #7,d2
send
        bclr    #rtc..clk,(a0)
        btst    d2,d1
        beq.s   send0
        bset    #rtc..dat,(a0)
        bra.s   sendclk
send0
        bclr    #rtc..dat,(a0)
sendclk
        bset    #rtc..clk,(a0)  the chip takes the bit
        dbra    d2,send
        bclr    #rtc..dat,via_ddrb-via_orb(a0) the chip drives it
        moveq   #7,d2
receive
        bclr    #rtc..clk,(a0)  the chip puts the bit out
        move.b  (a0),d1
        bset    #rtc..clk,(a0)
        lsr.b   #1,d1           the data bit to x
        addx.b  d0,d0
        dbra    d2,receive
        bset    #rtc..enb,(a0)  end of the transaction
        subq.b  #4,d3
        bcc.s   byte
        rts

        end
