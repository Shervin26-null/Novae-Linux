/* Minimal PID 1 for the isolated QEMU kernel probe. Never packaged. */
#include <fcntl.h>
#include <stdio.h>
#include <sys/reboot.h>
#include <sys/stat.h>
#include <sys/sysmacros.h>
#include <sys/utsname.h>
#include <unistd.h>

int main(void)
{
    struct utsname kernel;
    if (getpid() != 1 || uname(&kernel) != 0)
        return 1;
    mkdir("/dev", 0755);
    mknod("/dev/console", S_IFCHR | 0600, makedev(5, 1));
    int console = open("/dev/console", O_WRONLY);
    if (console < 0)
        return 1;
    dprintf(console, "\nNOVAE_BOOT_OK %s\n", kernel.release);
    close(console);
    return reboot(RB_AUTOBOOT);
}
