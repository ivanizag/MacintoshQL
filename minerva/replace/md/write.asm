* MacintoshQL: microdrive write, on the hardware layer's images
*
* See md/read.asm. md_wblok went with Minerva's format.
        xdef    md_write

        include 'dev7_m_inc_vect4000'

        section md_write

hal     equ     $3c0000

* Write the block after the sector header just read, 4(sp) its file/block
md_write
        jmp     hal+$114

        vect4000 md_write

        end
