* The keycaps diagram: the Plus keyboard, drawn over the QL's screen with
* what each key does in MacintoshQL, the way the Mac's Key Caps shows it
*
* The keypad's 0 shows it and takes it away (kbd.asm). While it is shown the
* QL's screen is not converted, and only the modifiers count: Shift, Caps
* Lock, Option and Command show their layers, as they are held. What a key
* types with Option is drawn inverted; on the keys without it Option is ALT.
* A dead key's accent is underlined. The characters come from the keyboard
* layout chosen (layouts.asm), drawn in Minerva's own fonts.

        xdef    hal_kcdraw,kc_str,kc_text,kc_rect,kc_fill,kc_hline
        xref    hal_layout,kc_keys,kc_lbls

        include 'dev7_mql_inc_mac'
        include 'dev7_mql_inc_hal'

        section hal

kx0      equ    (512-kc.wide)/2 the keyboard's top left on the Mac's screen
ky0      equ    ql_ytop+60

* Draw the diagram, at a vertical blanking
* a0 -ip - hal_base
* d0-d7/a1-a6 destroyed
hal_kcdraw
        lea     scr_main,a6
        lea     ql_ytop*scr.llen(a6),a1 the QL's part of the screen, white
        move.w  #256*scr.llen/4-1,d0
kclr
        clr.l   (a1)+
        dbra    d0,kclr
        sub.l   a4,a4           Minerva's fonts, if it has got that far
        sub.l   a5,a5
        move.l  hal_base+hv_sv,a1
        move.l  sv_chtop(a1),d0
        btst    #0,d0
        bne.s   nofont
        cmp.l   a1,d0
        bcs.s   nofont
        cmp.l   #ql_top,d0
        bcc.s   nofont
        move.l  d0,a1
        move.l  sx_f0(a1),a4
        move.l  sx_f1(a1),a5
nofont
        bsr.l   hal_layout
        move.l  a1,a2

* the title, the layout and the modifiers held
        move.w  #kx0,d0
        move.w  #ky0-24,d1
        lea     title(pc),a1
        bsr.l   string
        lea     lay.name(a2),a1
        bsr.l   string
        lea     mods(pc),a3
        moveq   #3,d5
modlp
        move.b  (a3)+,d4
        move.l  a3,a1
        moveq   #0,d2
        move.b  (a1),d2
        add.w   d2,a3
        addq.l  #1,a3
        btst    d4,hv_kmod(a0)
        beq.s   modnx
        bsr.l   string
modnx
        dbra    d5,modlp

* the keys
        lea     kc_keys(pc),a3
keylp
        move.w  kc_x(a3),d0
        bmi.l   keysdn
        add.w   #kx0+1,d0
        move.w  kc_y(a3),d1
        add.w   #ky0+1,d1
        move.w  kc_w(a3),d2
        subq.w  #2,d2
        move.w  kc_h(a3),d3
        subq.w  #2,d3
        bsr.l   rect
        bsr.l   label
        tst.w   d2
        beq.s   keynx
        btst    #0,d4
        beq.s   keypos
        movem.l d0-d3,-(sp)
        addq.w  #1,d0
        addq.w  #1,d1
        move.w  kc_w(a3),d2
        subq.w  #4,d2
        move.w  kc_h(a3),d3
        subq.w  #4,d3
        bsr.l   fill            inverted
        movem.l (sp)+,d0-d3
keypos
        move.w  d2,d5           centred: 6 pixels a character, the last 5
        mulu    #6,d5
        subq.w  #1,d5
        move.w  kc_w(a3),d0
        sub.w   d5,d0
        asr.w   #1,d0
        add.w   kc_x(a3),d0
        add.w   #kx0,d0
        move.w  kc_h(a3),d1
        sub.w   #9,d1
        asr.w   #1,d1
        add.w   kc_y(a3),d1
        add.w   #ky0+1,d1
        bsr.l   text
        btst    #1,d4
        beq.s   keynx
        sub.w   #6,d0           a dead key: underlined
        add.w   #9,d1
        moveq   #5,d2
        bsr.l   hline
keynx
        lea     kc.len(a3),a3
        bra.l   keylp
keysdn

* how it works, under it
        move.w  #kx0,d0
        move.w  #ky0+kc.high+12,d1
        lea     hint1(pc),a1
        bsr.l   string
        move.w  #kx0,d0
        move.w  #ky0+kc.high+24,d1
        lea     hint2(pc),a1
        bsr.l   string
        rts

* What key a3 shows
* a1 -  o- the characters
* d2 -  o- how many, 0 for none
* d4 -  o- bit 0 inverted, bit 1 underlined
* d5-d7 destroyed
label
        moveq   #0,d4
        moveq   #0,d2
        moveq   #0,d5
        move.b  kc_show(a3),d5
        beq.s   lchar
        cmp.b   #$ff,d5
        beq.s   lrts            nothing
        cmp.b   #$80,d5
        beq.s   lfix
        lea     kc_lbls(pc),a1  a name
lname
        move.b  (a1)+,d2
        subq.b  #1,d5
        beq.s   lrts
        add.w   d2,a1
        bra.s   lname
lfix
        move.b  kc_ch(a3),d5    a character of ours
lone
        lea     hv_kbuf(a0),a1
        move.b  d5,(a1)
        moveq   #1,d2
lrts
        rts
lchar
        moveq   #0,d6           the layout's character
        move.b  kc_code(a3),d6
        move.b  hv_kmod(a0),d7
        btst    #1,d7
        beq.s   lbase
        moveq   #lay.opt,d5     Option
        btst    #2,d7
        beq.s   lopt
        addq.b  #lay.shf,d5
lopt
        bsr.s   lget
        beq.s   lbase           none: ALT and what the key types
        bset    #0,d4
        bra.s   lgot
lbase
        moveq   #0,d5
        btst    #2,d7
        beq.s   lnoshf
        moveq   #lay.shf,d5
lnoshf
        btst    #3,d7
        beq.s   lnocap
        addq.b  #lay.caps,d5
lnocap
        bsr.s   lget
        beq.s   lrts
lgot
        cmp.b   #5,d5
        bhi.s   lone
        bset    #1,d4           a dead key
        lea     lay.show-1(a2),a1
        move.b  0(a1,d5.w),d5
        bne.s   lone
        rts

* d5 -i o- the layer / the character of key d6 in it; flags set
lget
        lsl.w   #6,d5           *lay.keys
        add.w   d6,d5
        move.b  lay.tabs(a2,d5.w),d5
        and.w   #$ff,d5
        rts

* Draw the characters of the string at a1, length first
kc_str
string
        moveq   #0,d2
        move.b  (a1)+,d2

* Draw characters, flipping the pixels
* a1 -i  - the characters
* d0 -i o- x / after them
* d1 -i  - y, the top of them
* d2 -i  - how many
kc_text
text
        movem.l d1-d7/a1-a3,-(sp)
        bra.s   tin
tchr
        moveq   #0,d4
        move.b  (a1)+,d4
        cmp.b   #' ',d4         nothing to draw
        beq.s   tnext
        bsr.s   glyph
        move.l  a3,d3
        beq.s   tnext
        bsr.s   paddr
        lea     0(a6,d7.w),a2   where its top row goes
        moveq   #7,d6
        and.w   d0,d6           and how far into the byte
        moveq   #8,d4           nine rows
trow
        moveq   #0,d3
        move.b  (a3)+,d3
        and.b   #$fc,d3         six pixels, from bit 7
        lsl.w   #8,d3
        lsr.w   d6,d3
        move.w  d3,d5
        lsr.w   #8,d5
        eor.b   d5,(a2)
        eor.b   d3,1(a2)
        lea     scr.llen(a2),a2
        dbra    d4,trow
tnext
        addq.w  #6,d0
tin
        dbra    d2,tchr
        movem.l (sp)+,d1-d7/a1-a3
        rts

* Where the character d4 is in Minerva's fonts: a font is the first
* character, how many less one, then 9 bytes each
* a3 -  o- its rows, 0 if it has none
* d3 destroyed
glyph
        move.l  a4,a3
        cmp.b   #$80,d4
        bcs.s   gfont
        move.l  a5,a3
gfont
        move.l  a3,d3
        beq.s   grts
        moveq   #0,d3
        move.b  d4,d3
        sub.b   (a3),d3
        bcs.s   gnone
        cmp.b   1(a3),d3
        bhi.s   gnone
        mulu    #9,d3
        lea     2(a3,d3.w),a3
grts
        rts
gnone
        sub.l   a3,a3
        rts

* Where the pixel at x d0, y d1 is
* d7 -  o- its byte, from the start of the Mac's screen
* d6 -  o- its bit, 7 the leftmost
paddr
        move.w  d1,d7
        lsl.w   #6,d7           *scr.llen
        move.w  d0,d6
        lsr.w   #3,d6
        add.w   d6,d7
        move.w  d0,d6
        not.w   d6
        and.w   #7,d6
        rts

* A line of d2 pixels from x d0, y d1, across
* a6 -ip - the Mac's screen
* d6-d7 destroyed
kc_hline
hline
        movem.l d2/a1,-(sp)
        bsr.s   paddr
        lea     0(a6,d7.w),a1
        bra.s   hlin
hlp
        cmp.w   #7,d6           a whole byte from here: all at once
        bne.s   hbit
        cmp.w   #7,d2
        bcs.s   hbit
        st      (a1)+
        subq.w  #7,d2
        bra.s   hlin
hbit
        bset    d6,(a1)
        subq.b  #1,d6
        bpl.s   hlin
        moveq   #7,d6           on to the next byte
        addq.l  #1,a1
hlin
        dbra    d2,hlp
        movem.l (sp)+,d2/a1
        rts

* A line of d3 pixels from x d0, y d1, down
vline
        movem.l d3/a1,-(sp)
        bsr.s   paddr
        lea     0(a6,d7.w),a1
        bra.s   vlin
vlp
        bset    d6,(a1)
        lea     scr.llen(a1),a1
vlin
        dbra    d3,vlp
        movem.l (sp)+,d3/a1
        rts

* The outline of d2 by d3 pixels from x d0, y d1
kc_rect
rect
        bsr.s   hline
        bsr.s   vline
        movem.l d0-d1,-(sp)
        add.w   d3,d1
        subq.w  #1,d1
        bsr.s   hline
        move.l  (sp),d0
        add.w   d2,d0
        subq.w  #1,d0
        move.l  4(sp),d1
        bsr.s   vline
        movem.l (sp)+,d0-d1
        rts

* All of d2 by d3 pixels from x d0, y d1
kc_fill
fill
        movem.l d1/d3,-(sp)
        bra.s   flin
flp
        bsr.s   hline
        addq.w  #1,d1
flin
        dbra    d3,flp
        movem.l (sp)+,d1/d3
        rts

title
        dc.b    23,'MacintoshQL keyboard - '
mods
        dc.b    2,7,'  Shift'
        dc.b    3,11,'  Caps Lock'
        dc.b    1,8,'  Option'
        dc.b    0,24,'  Command, which is CTRL'
hint1
        dc.b    66,'Option types what is inverted, and is ALT on the others. '
        dc.b    'Accents, '
hint2
        dc.b    66,'underlined, go on the next letter. The keypad',$27,'s 0 '
        dc.b    'takes this away.'
        ds.w    0

        end
