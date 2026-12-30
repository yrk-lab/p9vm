# p9vm in a container, for one system, sys (a file in lib): the
# container is one machine, bin/run $(hostname), its root /9.  Each
# directory mounted on /vm/tag is /mnt/host/tag (and /n/tag) in it;
# /vm/out is its output.  Its rc is the container's port 17019;
# containers on one Docker network dial each other as name.network
# (test/compose.yml).
#
#	docker build --build-arg sys=$sys -t p9vm:$sys .
#	docker run --rm --device /dev/kvm --hostname t -v $PWD/$sys:/9 \
#		-v $tree:/vm/src -v $out:/vm/out p9vm:$sys src/test.rc
#
# The root is mounted from the host here (bin/setup makes it there:
# it loop-mounts the ISO, as a build cannot); the published images
# have theirs in (.github/workflows/ci.yml).  Without /dev/kvm QEMU
# emulates (TCG): it works, slowly.
#
# The image also has the host's side of Plan 9: factotum (plan9port
# with dp9ik), drawterm, vmsh, and bin/fact and bin/dt, run with
# --entrypoint (README).
#
# The build stages make u9fs, and plan9port and drawterm; the image,
# Alpine, keeps QEMU, bash, what the scripts call and those tools.
FROM alpine:3.23 AS build
RUN apk add --no-cache bash git make gcc musl-dev
WORKDIR /p9vm
COPY bin/setup bin/
COPY lib/fns lib/u9fs.h lib/
# musl has no ruserok, which only u9fs's rhosts authentication calls
RUN echo 'static int ruserok(const char *h, int s, const char *r, const char *l) { return -1; }' >/ruserok.h
# static, so that a WSL distro can use the image's (README, WHPX)
ENV u9fsflags="-include /ruserok.h" u9fsldflags=-static
RUN bin/setup u9fs

FROM alpine:3.23 AS tools
RUN apk add --no-cache bash git build-base linux-headers perl \
	libx11-dev libxt-dev libxext-dev fontconfig-dev freetype-dev
# plan9port with dp9ik, which 9front's auth servers speak
ARG p9p=https://github.com/yrk-lab/plan9port
ARG p9prev=a2aee158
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

FROM alpine:3.23
ARG sys
RUN test -n "$sys" \
	&& apk add --no-cache qemu-system-x86_64 bash util-linux-misc \
		coreutils netcat-openbsd libx11 libxt
WORKDIR /p9vm
COPY bin/boot bin/run bin/vmsh bin/fact bin/dt bin/
COPY lib/fns lib/ns lib/termrc lib/$sys lib/
COPY kern kern
COPY test test
COPY --from=build /p9vm/u9fs u9fs
COPY --from=tools /out/plan9 /usr/local/plan9
RUN mkdir -p /9 /vm/out
# bin/run: every directory in /vm is a host dir; the rc on 17019, for
# all to dial.  NAMESPACE: factotum's, a volume bin/fact shares
ENV sys=$sys root=/9 out=/vm/out voldir=/vm vmsh=17019 addr= \
	PLAN9=/usr/local/plan9 NAMESPACE=/ns
ENV PATH=$PATH:$PLAN9/bin:/p9vm/bin
LABEL org.opencontainers.image.source=https://github.com/yrk-lab/p9vm
ENTRYPOINT ["/bin/sh", "-c", "exec /p9vm/bin/run \"$(hostname)\" \"$@\"", "run"]
