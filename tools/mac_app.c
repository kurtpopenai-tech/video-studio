/* The Video Studio icon on a Mac (built by make-mac-app.command). It runs Python inside itself: macOS gives access to
   Downloads, Documents and Desktop per program, and a launcher that hands over to python is a different program, refused.
   Resources/folder.txt: the app's folder. Resources/python.txt: the Python library. */
#include <dlfcn.h>
#include <fcntl.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#ifdef __APPLE__
#include <mach-o/dyld.h>
#endif

static int line(const char *dir, const char *name, char *out, size_t size) {
    char path[PATH_MAX * 2];
    snprintf(path, sizeof path, "%s/%s", dir, name);
    FILE *f = fopen(path, "r");
    if (!f) return 0;
    int ok = fgets(out, (int)size, f) != NULL;
    fclose(f);
    if (ok) out[strcspn(out, "\n")] = 0;
    return ok && out[0];
}

static int fail(const char *text) {  /* fixed texts only: they go into an AppleScript line */
    fprintf(stderr, "Video Studio: %s\n", text);
    if (!getenv("VS_QUIET")) execlp("osascript", "osascript", "-e", text, (char *)NULL);
    return 1;
}
#define ALERT(t) "display alert \"Video Studio\" message \"" t "\""

int main(void) {
    char self[PATH_MAX], real[PATH_MAX], res[PATH_MAX + 32], folder[PATH_MAX], lib[PATH_MAX], python[PATH_MAX + 32], path[8192];
#ifdef __APPLE__
    uint32_t n = sizeof self;
    if (_NSGetExecutablePath(self, &n)) return 1;
#else
    ssize_t n = readlink("/proc/self/exe", self, sizeof self - 1);
    if (n < 0) return 1;
    self[n] = 0;
#endif
    if (!realpath(self, real)) return 1;
    for (int i = 0; i < 2; i++) { char *s = strrchr(real, '/'); if (!s) return 1; *s = 0; }  /* .../Contents */
    snprintf(res, sizeof res, "%s/Resources", real);
    if (!line(res, "folder.txt", folder, sizeof folder) || !line(res, "python.txt", lib, sizeof lib) || chdir(folder) || access("app.py", R_OK))
        return fail(ALERT("Its folder was moved, or macOS did not allow it. Open that folder and double-click make-mac-app.command."));

    int in = open("/dev/null", O_RDONLY), out = open("logs/mac-app.log", O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (in >= 0) dup2(in, 0);
    if (out >= 0) { dup2(out, 1); dup2(out, 2); }
    const char *home = getenv("HOME"), *old = getenv("PATH");
    snprintf(path, sizeof path, "/opt/homebrew/bin:/usr/local/bin:%s/.local/bin:%s", home ? home : "", old ? old : "/usr/bin:/bin:/usr/sbin:/sbin");
    setenv("PATH", path, 1);
    setenv("LANG", "en_US.UTF-8", 0);
    unsetenv("PYTHONHOME"); unsetenv("PYTHONPATH"); unsetenv("__PYVENV_LAUNCHER__");

    void *py = dlopen(lib, RTLD_NOW | RTLD_GLOBAL);
    int (*run)(int, char **) = py ? (int (*)(int, char **))dlsym(py, "Py_BytesMain") : NULL;
    if (!run) {
        fprintf(stderr, "%s\n", dlerror());
        return fail(ALERT("Python changed on this Mac. Open the app folder and double-click make-mac-app.command."));
    }
    snprintf(python, sizeof python, "%s/.venv/bin/python", folder);  /* this path makes Python use the app's own packages */
    char script[] = "app.py", *args[] = {python, script, NULL};
    return run(2, args);
}
