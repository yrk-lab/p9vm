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
FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
		qemu-system-x86 ca-certificates curl git make gcc libc6-dev \
		libarchive-tools bzip2 netcat-openbsd util-linux \
	&& rm -rf /var/lib/apt/lists/*
WORKDIR /p9vm
COPY README Dockerfile ./
COPY bin bin
COPY lib lib
COPY test test
ARG sys=
RUN mkdir -p /share/etc /share/out /share/src \
	&& echo 'root:x:0:0::/:/bin/false' >/share/etc/passwd \
	&& echo 'root:x:0:' >/share/etc/group \
	&& bin/setup u9fs \
	&& if [ -n "$sys" ]; then bin/setup $sys && rm -rf dl; fi
ENTRYPOINT ["bin/ci"]
