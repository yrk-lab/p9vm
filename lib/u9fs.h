/*
 * u9fs.h: included ahead of u9fs's source by bin/setup (-include).
 *
 * QEMU's slirp hands u9fs the guest's connection over a loopback TCP
 * socket.  slirp sends an 8 KB Twrite as 1460-byte segments, and its
 * Nagle holds the rest until u9fs acknowledges the first, which
 * Linux delays by 40 ms: every Twrite waited 40 ms (50 MB took 284 s
 * instead of 4.7 s).  Linux turns TCP_QUICKACK off again by itself,
 * so it is set before every read.  TCP_NODELAY speeds u9fs's own
 * replies.  On a descriptor that is not a TCP socket both fail,
 * harmlessly.
 */
#include <unistd.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/tcp.h>

static ssize_t
quickread(int fd, void *buf, size_t n)
{
	int on;

	on = 1;
	if(fd == 0)
		setsockopt(fd, IPPROTO_TCP, TCP_QUICKACK, &on, sizeof on);
	return read(fd, buf, n);
}
#define read quickread

__attribute__((constructor)) static void
nodelay(void)
{
	int on;

	on = 1;
	setsockopt(0, IPPROTO_TCP, TCP_NODELAY, &on, sizeof on);
	setsockopt(1, IPPROTO_TCP, TCP_NODELAY, &on, sizeof on);
}
