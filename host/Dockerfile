# p9vm and the host side tools that talk to Plan 9 machines: factotum
# (plan9port with dp9ik), drawterm and vmsh, a layer on a published
# image (host/README).  From the top of the tree:
#
#	podman build -f host/Dockerfile --build-arg sys=9front \
#		-t p9vm-host:9front .
#
# The base's entrypoint still boots the instance; the tools run with
# --entrypoint (host/bin/fact keeps a factotum, host/bin/dt runs
# drawterm).
ARG sys=9front
ARG base=ghcr.io/yrk-lab/p9vm:${sys}

FROM alpine:3.23 AS build
RUN apk add --no-cache bash git build-base linux-headers perl \
	libx11-dev libxt-dev libxext-dev fontconfig-dev freetype-dev
# plan9port with dp9ik, which 9front's auth servers speak
ARG p9p=https://github.com/yrk-lab/plan9port
ARG p9prev=5e9e3e54
RUN git clone -q $p9p /usr/local/plan9 && cd /usr/local/plan9 \
	&& git checkout -q $p9prev \
	&& ./INSTALL -r /usr/local/plan9 >/tmp/p9p.log 2>&1 \
	|| { tail -40 /tmp/p9p.log; exit 1; }
ARG dt=https://github.com/yrk-lab/drawterm9f
ARG dtrev=front
RUN git clone -q $dt /drawterm && cd /drawterm && git checkout -q $dtrev \
	&& CONF=unix make -j$(nproc) >/tmp/dt.log 2>&1 \
	|| { tail -40 /tmp/dt.log; exit 1; }
# only what drawterm and factotum need from plan9port
RUN mkdir -p /out/plan9/bin && cd /usr/local/plan9 \
	&& cp bin/factotum bin/9pserve bin/9p bin/namespace /out/plan9/bin \
	&& cp /drawterm/drawterm /out/plan9/bin

FROM $base
RUN apk add --no-cache libx11 libxt
COPY --from=build /out/plan9 /usr/local/plan9
COPY bin/vmsh /p9vm/bin/
COPY host/bin/fact host/bin/dt /usr/local/bin/
ENV PLAN9=/usr/local/plan9 NAMESPACE=/ns
ENV PATH=$PATH:$PLAN9/bin:/p9vm/bin
