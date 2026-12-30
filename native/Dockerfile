# p9vm's root as a Plan 9 image (plan9/amd64), for a container runner
# on 9front (https://github.com/yrk-lab/oci9): no QEMU, its programs
# are the machine's own processes, or in a vmx(1) guest.  native/run
# is its bin/run.
#
#	docker build --platform plan9/amd64 --build-arg sys=$sys \
#		-t p9vm:$sys-plan9 -f native/Dockerfile .
#
# from the root in $sys.  None of it runs here, but Docker must
# have its containerd image store to hold the result; without, a
# builder of buildx's own can push it (.github/workflows/ci.yml).
FROM --platform=$BUILDPLATFORM alpine:3.23 AS files
ARG sys
WORKDIR /9
COPY $sys .
# the container's user is none, and its files are its own copy: let it
# write them.  The other systems' files and the release's are not used
RUN rm -rf dist/9front bootdisk.img 9load \
	&& for i in 386 arm arm64; do \
		rm -rf $i/bin $i/lib $i/9* $i/s9* $i/init; \
	done \
	&& mkdir -p bin dev env fd mnt/host n net proc srv tmp usr/none/tmp vm \
	&& chmod -R a+rwX .
COPY native/run p9vm/run

FROM scratch
COPY --from=files /9 /
ENTRYPOINT ["/bin/rc", "/p9vm/run"]
