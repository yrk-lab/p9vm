# p9vm in a container, for one system, sys (a file in lib): one
# instance, ci, of the root in /9, whose share is /share as it is.
# Mount a tree on /share/src (/n/src in the machine) and a
# directory for the output on /share/out.
#
# The root is mounted from the host (made there by bin/setup, which
# loop-mounts the ISO, as a container cannot), so the image is the
# tools alone and nothing is downloaded twice:
#
#	docker build --build-arg sys=$sys -t p9vm:$sys .
#	docker run --rm --device /dev/kvm -v $PWD/$sys:/9 \
#		-v $tree:/share/src -v $out:/share/out p9vm:$sys src/test.rc
#
# For CI, an image FROM this one can COPY a root to /9: each
# container then has a root of its own.  Without /dev/kvm QEMU
# emulates (TCG): it works, slowly.
#
# The build stage makes u9fs; the image, Alpine, keeps QEMU, bash
# and what the scripts call (129 MB).
FROM alpine:3.23 AS build
RUN apk add --no-cache bash git make gcc musl-dev
WORKDIR /p9vm
COPY bin/setup bin/
COPY lib/fns lib/
# musl has no ruserok, which only u9fs's rhosts authentication calls
RUN echo 'static int ruserok(const char *h, int s, const char *r, const char *l) { return -1; }' >/ruserok.h
ENV u9fsflags="-include /ruserok.h"
RUN bin/setup u9fs

FROM alpine:3.23
ARG sys
RUN test -n "$sys" \
	&& apk add --no-cache qemu-system-x86_64 bash util-linux-misc coreutils netcat-openbsd
WORKDIR /p9vm
COPY bin/ci bin/new bin/run bin/vmsh bin/
COPY lib/fns lib/ns lib/termrc lib/u9share lib/$sys lib/
COPY test test
COPY --from=build /p9vm/u9fs u9fs
RUN mkdir -p /9 /share/etc /share/out /share/src \
	&& echo 'root:x:0:0::/:/bin/false' >/share/etc/passwd \
	&& echo 'root:x:0:' >/share/etc/group
ENTRYPOINT ["bin/ci"]
