# The build container of MacintoshQL.
#
# Minerva is assembled with the tools it was written for: the Quanta QMAC
# assembler and QLINK linker, QDOS programs that run here in sQLux, a QL
# emulator, with no window (SDL's dummy video driver).  tools/qlmake.py
# drives them.  QMAC and QLINK are freeware for non-commercial use: they are
# downloaded when the image is built and are not part of this repository.

FROM debian:bookworm

ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential ca-certificates cmake curl git libsdl2-dev make \
        python3 unzip \
    && rm -rf /var/lib/apt/lists/*

# sQLux, at a fixed commit
ARG SQLUX_COMMIT=b49429f9652b92decc16160a1f63e4b59d028397
RUN git clone https://github.com/SinclairQL/sQLux.git /opt/sqlux-src \
    && cd /opt/sqlux-src && git checkout ${SQLUX_COMMIT} \
    && git submodule update --init --recursive \
    && cmake -B build -DCMAKE_BUILD_TYPE=Release \
    && cmake --build build -j"$(nproc)" \
    && mkdir -p /opt/sqlux \
    && cp build/sqlux /usr/local/bin/sqlux \
    && cp -r roms /opt/sqlux/roms \
    && rm -rf /opt/sqlux-src

# QMAC 1.06 and QLINK, the Quanta versions of the GST tools
ARG QMAC_URL=https://www.sinclairql.net/djw/asm/qmac106.zip
ARG QMAC_SHA256=471043c225a159b9eea78690631de5230d906b5c20efc4d30bc379af21cff770
COPY tools/qdoszip.py /opt/qmac/qdoszip.py
RUN curl -fsSL -o /tmp/qmac.zip "${QMAC_URL}" \
    && echo "${QMAC_SHA256}  /tmp/qmac.zip" | sha256sum -c - \
    && python3 /opt/qmac/qdoszip.py /tmp/qmac.zip /opt/qmac QMAC QLINK \
    && rm /tmp/qmac.zip

ENV SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy SDL_RENDER_DRIVER=software
WORKDIR /src
