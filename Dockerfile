# p9vm in a container, for one system, sys (a file in lib): the
# container is one machine, bin/run $(hostname), its root /9.  Each directory mounted on /vm/tag is /mnt/host/tag (and
# /n/tag) in it; /vm/out is its output.  Its rc is the container's
# port 17019; containers on one Docker network dial each other as
# name.network (test/compose.yml).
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
# The build stage makes u9fs; the image, Alpine, keeps QEMU, bash
# and what the scripts call (129 MB).
FROM alpine:3.23 AS build
RUN apk add --no-cache bash git make gcc musl-dev
WORKDIR /p9vm
COPY bin/setup bin/
COPY lib/fns lib/u9fs.h lib/
# musl has no ruserok, which only u9fs's rhosts authentication calls
RUN echo 'static int ruserok(const char *h, int s, const char *r, const char *l) { return -1; }' >/ruserok.h
ENV u9fsflags="-include /ruserok.h"
RUN bin/setup u9fs

FROM alpine:3.23
ARG sys
RUN test -n "$sys" \
	&& apk add --no-cache qemu-system-x86_64 bash util-linux-misc coreutils netcat-openbsd
WORKDIR /p9vm
COPY bin/boot bin/run bin/
COPY lib/fns lib/ns lib/termrc lib/$sys lib/
COPY kern kern
COPY test test
COPY --from=build /p9vm/u9fs u9fs
RUN mkdir -p /9 /vm/out
# bin/run: every directory in /vm is a host dir; the rc on 17019, for
# all to dial
ENV root=/9 out=/vm/out voldir=/vm vmsh=17019 addr=
LABEL org.opencontainers.image.source=https://github.com/yrk-lab/p9vm
ENTRYPOINT ["/bin/sh", "-c", "exec /p9vm/bin/run \"$(hostname)\" \"$@\"", "run"]
