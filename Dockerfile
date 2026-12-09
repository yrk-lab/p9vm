# p9vm in a container: one instance, ci, whose share is /share as
# it is.  Mount a tree on /share/src (/n/src in the machine) and a
# directory for the output on /share/out.
#
# The root is mounted from the host (made there by bin/setup), so
# the image is the tools alone and nothing is downloaded twice:
#
#	docker build -t p9vm .
#	docker run --rm --device /dev/kvm -v $PWD/9front:/p9vm/9front \
#		-v $tree:/share/src -v $out:/share/out p9vm ci src/test.rc
#
# For CI, bake the root in (--build-arg sys=9front or 9legacy): each
# container then has a root of its own, and its changes go with it.
# Without /dev/kvm QEMU emulates (TCG): it works, slowly.
#
# The build stage makes u9fs (and the root); the image, Alpine, keeps
# QEMU, bash and what the scripts call (129 MB).
FROM alpine:3.23 AS build
RUN apk add --no-cache bash curl git make gcc musl-dev libarchive-tools bzip2
WORKDIR /p9vm
COPY bin bin
ARG sys=
# musl has no ruserok, which only u9fs's rhosts authentication calls
RUN echo 'static int ruserok(const char *h, int s, const char *r, const char *l) { return -1; }' >/ruserok.h
ENV u9fsflags="-include /ruserok.h"
RUN bin/setup u9fs && mkdir -p 9front 9legacy \
	&& if [ -n "$sys" ]; then bin/setup $sys && rm -rf dl; fi

FROM alpine:3.23
RUN apk add --no-cache qemu-system-x86_64 bash util-linux-misc coreutils netcat-openbsd
WORKDIR /p9vm
COPY README Dockerfile ./
COPY bin bin
COPY lib lib
COPY test test
COPY --from=build /p9vm/u9fs /p9vm/u9fs
COPY --from=build /p9vm/9front 9front
COPY --from=build /p9vm/9legacy 9legacy
RUN mkdir -p /share/etc /share/out /share/src \
	&& echo 'root:x:0:0::/:/bin/false' >/share/etc/passwd \
	&& echo 'root:x:0:' >/share/etc/group
ENTRYPOINT ["bin/ci"]
