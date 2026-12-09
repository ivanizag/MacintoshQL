* MacintoshQL: microdrive read and verify, on the hardware layer's images
*
* The microdrives are images in RAM, and their tape primitives are the
* hardware layer's (src/hal/mdv.asm), with the arguments, returns and
* registers of the routines here before: see Minerva's original md/read.asm.
* md_fsect and md_veril went with Minerva's format, which is also ours now.
        xdef    md_read,md_sectr,md_verin

        include 'dev7_m_inc_vect4000'

        section md_read

hal     equ     $3c0000

* Read next sector header: return+0 no sector, +2 bad sector, +4 ok
md_sectr
        jmp     hal+$108

* Read a block: return+0 bad, +2 ok
md_read
        jmp     hal+$10c

* Verify a block: return+0 bad, +2 ok
md_verin
        jmp     hal+$110

        vect4000 md_read,md_sectr,md_verin

        end
