# p9vm in a container, for CI: one instance, ci, whose share is
# /share as it is.  Mount a tree on /share/src (/n/src in the
# machine) and a directory for the output on /share/out:
#
#	docker build -t p9vm .		(--build-arg sys=9legacy)
#	docker run --rm --device /dev/kvm \
#		-v $PWD:/share/src -v $PWD/out:/share/out \
#		p9vm ci src/test.rc var=value
#
# Without /dev/kvm QEMU emulates (TCG): it works, slowly.  Each
# container has its own root and network, so containers run side
# by side; the root's changes go with the container.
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
ARG sys=9front
RUN bin/setup $sys && rm -rf dl \
	&& mkdir -p /share/etc /share/out /share/src \
	&& echo 'root:x:0:0::/:/bin/false' >/share/etc/passwd \
	&& echo 'root:x:0:' >/share/etc/group \
	&& bin/new -s $sys ci /share \
	&& echo 'bind /n/share/src /n/src' >>$sys/cfg/ci/ns
ENTRYPOINT ["bin/run"]
