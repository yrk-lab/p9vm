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
 *
 * u9fs looks its user (-u) up after it has chrooted to the tree.  A
 * root has an etc/passwd (bin/setup), any other tree need not: there,
 * every name is the user u9fs runs as, and every id has a name
 * (u9fs's create does not expect a group without one).
 */
#include <pwd.h>
#include <grp.h>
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

static int
nousers(void)
{
	return access("/etc/passwd", F_OK) != 0;
}

static struct passwd*
treepwnam(const char *name)
{
	static struct passwd p;

	if(!nousers())
		return getpwnam(name);
	p.pw_name = (char*)name;
	p.pw_uid = getuid();
	p.pw_gid = getgid();
	return &p;
}

static struct passwd*
treepwuid(uid_t id)
{
	static struct passwd p;

	if(!nousers())
		return getpwuid(id);
	p.pw_name = "none";
	p.pw_uid = id;
	p.pw_gid = id;
	return &p;
}

static struct group*
treegrgid(gid_t id)
{
	static char *nomem[1];
	static struct group g;

	if(!nousers())
		return getgrgid(id);
	g.gr_name = "none";
	g.gr_gid = id;
	g.gr_mem = nomem;
	return &g;
}
#define getpwnam treepwnam
#define getpwuid treepwuid
#define getgrgid treegrgid

__attribute__((constructor)) static void
nodelay(void)
{
	int on;

	on = 1;
	setsockopt(0, IPPROTO_TCP, TCP_NODELAY, &on, sizeof on);
	setsockopt(1, IPPROTO_TCP, TCP_NODELAY, &on, sizeof on);
}
