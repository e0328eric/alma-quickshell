// Lets old X11 programs, and Windows programs in Wine, put their icon in the bar.
//
// They only know the tray of the XEmbed days, where a program hands over a small window.
// This takes those windows, keeps them out of sight and prints what they look like, as
// fields with a tab in between:
//
//   icon  window  picture (a data URL)  name
//   gone  window
//   menu  open or closed
//
// The standard input tells it to click on them, or next to the menu that is open:
//
//   click window button x y
//   leave x y
//
// XTray.qml compiles and runs this.
#include <X11/Xatom.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>
#include <X11/extensions/Xcomposite.h>
#include <X11/extensions/Xdamage.h>
#include <X11/extensions/Xfixes.h>
#include <X11/extensions/shape.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

enum { MAX_SIZE = 48, DEFAULT_SIZE = 32 };
// How long after a click a menu may open, in milliseconds.
enum { MENU_DELAY = 3000 };

typedef struct Icon {
    struct Icon *next;
    Window window;
    Window holder; // the invisible window around it
    Damage damage;
    int width, height;
    int mapped, reported;
    int parks;            // how often the holder was sent out of sight
    int64_t added;        // 0 or a time in milliseconds, like the ones below
    int64_t captureAt;
    int64_t parkAt;
} Icon;

static Display *display;
static Window root, owner;
static XVisualInfo visual;
static Colormap colormap;
static int damageEvent;
static Icon *icons;
static int barGone;
static int64_t clickedAt;
// The menu that an icon opened, with its submenus.
static Window menus[8];
static int menuCount;

static Atom trayAtom, opcodeAtom, visualAtom, managerAtom, xembedAtom, infoAtom, nameAtom,
    typeAtom, utilityAtom;

static int64_t now(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

// Programs may quit at any time, so their windows can be gone in the middle of anything.
static int ignoreError(Display *d, XErrorEvent *e) {
    (void)d, (void)e;
    return 0;
}

static Icon *find(Window window) {
    for (Icon *i = icons; i; i = i->next)
        if (i->window == window || i->holder == window) return i;
    return NULL;
}

// Pictures

static void printBase64(const uint8_t *data, size_t size) {
    static const char digits[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    for (size_t i = 0; i < size; i += 3) {
        const int left = size - i;
        const uint32_t n = data[i] << 16 | (left > 1 ? data[i + 1] << 8 : 0) | (left > 2 ? data[i + 2] : 0);
        putchar(digits[n >> 18]);
        putchar(digits[n >> 12 & 63]);
        putchar(left > 1 ? digits[n >> 6 & 63] : '=');
        putchar(left > 2 ? digits[n & 63] : '=');
    }
}

static void put32(uint8_t *to, uint32_t n) {
    for (int i = 0; i < 4; i++) to[i] = n >> 8 * i;
}

// A bitmap file is the simplest picture with transparency that Qt can read.
static void printPicture(const uint32_t *pixels, int width, int height) {
    enum { HEADER = 14 + 108 };
    const size_t size = HEADER + (size_t)width * height * 4;
    uint8_t *file = calloc(1, size);
    if (!file) return;
    file[0] = 'B', file[1] = 'M';
    put32(file + 2, size);
    put32(file + 10, HEADER);
    put32(file + 14, 108);
    put32(file + 18, width);
    put32(file + 22, -height); // from top to bottom
    file[26] = 1, file[28] = 32;
    put32(file + 30, 3); // the masks below tell where the colours are
    put32(file + 34, size - HEADER);
    put32(file + 54, 0xff0000);
    put32(file + 58, 0xff00);
    put32(file + 62, 0xff);
    put32(file + 66, 0xff000000);
    for (int i = 0; i < width * height; i++) put32(file + HEADER + i * 4, pixels[i]);
    fputs("data:image/bmp;base64,", stdout);
    printBase64(file, size);
    free(file);
}

static void printName(Window window) {
    XTextProperty text;
    if (!XGetTextProperty(display, window, &text, nameAtom) || !text.value)
        if (!XGetWMName(display, window, &text) || !text.value) return;
    for (unsigned char *c = text.value; *c; c++) putchar(*c < ' ' ? ' ' : *c);
    XFree(text.value);
}

static int emptyEdge(const uint32_t *pixels, int width, int height, int edge) {
    for (int y = 0; y < height; y++)
        for (int x = 0; x < width; x++)
            if ((x < edge || y < edge || x >= width - edge || y >= height - edge)
                && pixels[y * width + x] >> 24) return 0;
    return 1;
}

static void capture(Icon *icon) {
    icon->captureAt = 0;
    if (!icon->mapped) return;
    XImage *image = XGetImage(display, icon->window, 0, 0, icon->width, icon->height, AllPlanes, ZPixmap);
    if (!image) return;

    uint32_t pixels[MAX_SIZE * MAX_SIZE];
    int empty = 1;
    for (int y = 0; y < icon->height; y++) {
        for (int x = 0; x < icon->width; x++) {
            const uint32_t p = XGetPixel(image, x, y);
            const uint32_t alpha = image->depth == 32 ? p >> 24 : 255;
            uint32_t color = alpha << 24;
            // X multiplies colours by their opacity, picture files don't.
            for (int shift = 0; alpha && shift < 24; shift += 8) {
                const uint32_t c = (p >> shift & 255) * 255 / alpha;
                color |= (c > 255 ? 255 : c) << shift;
            }
            pixels[y * icon->width + x] = color;
            if (alpha) empty = 0;
        }
    }
    XDestroyImage(image);

    // Some take a moment to draw the first time.
    if (empty && !icon->reported && now() - icon->added < 1000) {
        icon->captureAt = now() + 100;
        return;
    }

    // Wine leaves an edge of 2 pixels, which would make the icon smaller than the others.
    int edge = 2;
    while (edge > 0 && !emptyEdge(pixels, icon->width, icon->height, edge)) edge--;
    const int width = icon->width - 2 * edge, height = icon->height - 2 * edge;
    for (int y = 0; y < height; y++)
        memmove(pixels + y * width, pixels + (y + edge) * icon->width + edge, width * sizeof *pixels);

    printf("icon\t%lu\t", icon->window);
    if (!empty) printPicture(pixels, width, height);
    putchar('\t');
    printName(icon->window);
    putchar('\n');
    fflush(stdout);
    icon->reported = 1;
}

static void hide(Icon *icon) {
    if (icon->reported) printf("gone\t%lu\n", icon->window);
    fflush(stdout);
    icon->mapped = icon->reported = 0;
    icon->captureAt = 0;
}

// Windows

// A new window starts with what was on the screen behind it, even below the icon.
static void clear(Icon *icon) {
    GC gc = XCreateGC(display, icon->holder, GCSubwindowMode | GCForeground,
        &(XGCValues){ .subwindow_mode = IncludeInferiors, .foreground = 0 });
    XFillRectangle(display, icon->holder, gc, 0, 0, icon->width, icon->height);
    XFreeGC(display, gc);
}

// Programs only notice that the icon moved, and not the holder, when told.
static void tellPosition(Icon *icon, int x, int y) {
    XEvent e = { .xconfigure = { .type = ConfigureNotify, .event = icon->window, .window = icon->window,
        .x = x, .y = y, .width = icon->width, .height = icon->height } };
    XSendEvent(display, icon->window, False, StructureNotifyMask, &e);
}

// A window that covers part of a game slows the game down, even an invisible one.
static void park(Icon *icon) {
    icon->parkAt = 0;
    XMoveWindow(display, icon->holder, -10000, 0);
    // Wine shows notifications next to the icon, so claim that it is near the tray.
    tellPosition(icon, 40, DisplayHeight(display, DefaultScreen(display)) - 200);
}

// Programs show and hide their icon with a flag, and leave the rest to the tray.
static int wantsShown(Window window) {
    Atom type;
    int format, shown = 1;
    unsigned long count, rest;
    unsigned char *data = NULL;
    if (XGetWindowProperty(display, window, infoAtom, 0, 2, False, infoAtom, &type, &format, &count,
            &rest, &data) == Success && data && format == 32 && count >= 2)
        shown = ((unsigned long *)data)[1] & 1;
    if (data) XFree(data);
    return shown;
}

static void updateShown(Icon *icon) {
    const int shown = wantsShown(icon->window);
    if (shown == icon->mapped) return;
    if (shown) {
        XMapWindow(display, icon->window);
        icon->mapped = 1;
        icon->added = now();
        icon->captureAt = now() + 100;
    } else {
        XUnmapWindow(display, icon->window);
        hide(icon);
    }
}

static void sendMessage(Window to, long mask, Atom type, long a, long b, long c, long d) {
    XEvent e = { .xclient = { .type = ClientMessage, .window = to, .message_type = type, .format = 32,
        .data.l = { CurrentTime, a, b, c, d } } };
    XSendEvent(display, to, False, mask, &e);
}

static void add(Window window) {
    Icon *icon = find(window);
    // Wine asks again for an icon that was hidden before.
    if (icon) {
        updateShown(icon);
        return;
    }
    XWindowAttributes size;
    if (!XGetWindowAttributes(display, window, &size) || !(icon = calloc(1, sizeof *icon))) return;

    icon->window = window;
    icon->width = size.width, icon->height = size.height;
    if (size.width < 16 || size.height < 16 || size.width > MAX_SIZE || size.height > MAX_SIZE)
        icon->width = icon->height = DEFAULT_SIZE;

    XSetWindowAttributes look = { .override_redirect = True, .colormap = colormap,
        .event_mask = StructureNotifyMask };
    icon->holder = XCreateWindow(display, root, 0, 0, icon->width, icon->height, 0, visual.depth,
        InputOutput, visual.visual, CWOverrideRedirect | CWBackPixel | CWBorderPixel | CWColormap
        | CWEventMask, &look);
    // The mouse passes through it, and it never takes the keyboard.
    XShapeCombineRectangles(display, icon->holder, ShapeInput, 0, 0, NULL, 0, ShapeSet, Unsorted);
    XSetWMHints(display, icon->holder, &(XWMHints){ .flags = InputHint, .input = False });
    XChangeProperty(display, icon->holder, typeAtom, XA_ATOM, 32, PropModeReplace,
        (unsigned char *)&utilityAtom, 1);

    // Gives the icon back if this quits.
    XAddToSaveSet(display, window);
    XSelectInput(display, window, StructureNotifyMask | PropertyChangeMask);
    // Keeps what the icon draws out of the holder, so that the holder stays invisible.
    XCompositeRedirectSubwindows(display, icon->holder, CompositeRedirectManual);
    icon->damage = XDamageCreate(display, window, XDamageReportNonEmpty);
    XReparentWindow(display, window, icon->holder, 0, 0);
    XMoveResizeWindow(display, window, 0, 0, icon->width, icon->height);
    XMapWindow(display, icon->holder);
    icon->parkAt = now() + 300;
    sendMessage(window, NoEventMask, xembedAtom, 0, 0, icon->holder, 0);

    icon->next = icons;
    icons = icon;
    updateShown(icon);
}

static void removeIcon(Icon *icon) {
    hide(icon);
    for (Icon **i = &icons; *i; i = &(*i)->next) {
        if (*i != icon) continue;
        *i = icon->next;
        break;
    }
    XDamageDestroy(display, icon->damage);
    XDestroyWindow(display, icon->holder);
    free(icon);
}

static void pause_(int milliseconds) {
    XSync(display, False);
    usleep(milliseconds * 1000);
}

// Programs open their menu at the mouse, but X doesn't know where the mouse is while it is
// over the bar. Wine also checks that the icon really is below it.
static void click(Icon *icon, unsigned button, int x, int y) {
    const int insideX = icon->width / 2, insideY = icon->height / 2;
    clear(icon);
    XMoveWindow(display, icon->holder, x - insideX, y - insideY);
    XRaiseWindow(display, icon->holder);
    tellPosition(icon, x - insideX, y - insideY);
    XWarpPointer(display, None, root, 0, 0, 0, 0, x, y);
    pause_(40);

    XEvent e = { .xbutton = { .window = icon->window, .root = root, .x = insideX, .y = insideY,
        .x_root = x, .y_root = y, .same_screen = True, .time = CurrentTime } };
    e.type = MotionNotify;
    XSendEvent(display, icon->window, False, PointerMotionMask, &e);
    e.type = ButtonPress;
    e.xbutton.button = button;
    XSendEvent(display, icon->window, False, ButtonPressMask, &e);
    pause_(40);
    e.type = ButtonRelease;
    e.xbutton.state = Button1Mask << (button - 1);
    XSendEvent(display, icon->window, False, ButtonReleaseMask, &e);
    XFlush(display);
    clickedAt = now();
    // Before Wine shows its own tooltip, which takes half a second.
    icon->parkAt = now() + 300;
}

// Menus
//
// A menu closes when the mouse clicks elsewhere, but X programs only notice that inside X
// windows. The bar has to catch those clicks, so it needs to know when there is a menu.

static void menuOpened(const XMapEvent *e) {
    if (!e->override_redirect || find(e->window) || menuCount == sizeof menus / sizeof *menus) return;
    if (!menuCount && now() - clickedAt > MENU_DELAY) return;
    XWindowAttributes size;
    // Wine has tiny windows for other purposes.
    if (!XGetWindowAttributes(display, e->window, &size) || size.width < 16 || size.height < 16) return;
    menus[menuCount++] = e->window;
    if (menuCount == 1) puts("menu\topen");
    fflush(stdout);
}

static void menuClosed(Window window) {
    for (int i = 0; i < menuCount; i++) {
        if (menus[i] != window) continue;
        memmove(menus + i, menus + i + 1, (--menuCount - i) * sizeof *menus);
        if (!menuCount) puts("menu\tclosed");
        fflush(stdout);
        return;
    }
}

// X tells the program with the menu about clicks elsewhere as if they were in the menu, at
// a point outside of it.
static void leaveMenu(int x, int y) {
    if (!menuCount) return;
    const Window menu = menus[menuCount - 1];
    XWindowAttributes at;
    if (XGetWindowAttributes(display, menu, &at)) {
        XEvent e = { .xbutton = { .type = ButtonPress, .window = menu, .root = root, .x = x - at.x,
            .y = y - at.y, .x_root = x, .y_root = y, .same_screen = True, .time = CurrentTime,
            .button = Button1 } };
        XWarpPointer(display, None, root, 0, 0, 0, 0, x, y);
        XSendEvent(display, menu, False, ButtonPressMask, &e);
        pause_(40);
        e.type = ButtonRelease;
        e.xbutton.state = Button1Mask;
        XSendEvent(display, menu, False, ButtonReleaseMask, &e);
    }
    // Even if the menu stays, the bar must not catch clicks forever.
    menuCount = 0;
    puts("menu\tclosed");
    fflush(stdout);
}

static void handle(XEvent *e) {
    if (e->type == ClientMessage && e->xclient.message_type == opcodeAtom) {
        if (e->xclient.data.l[1] == 0) add(e->xclient.data.l[2]);
    } else if (e->type == SelectionClear && e->xselectionclear.selection == trayAtom) {
        exit(0); // another tray took over, or a new copy of this
    } else if (e->type == damageEvent) {
        Icon *icon = find(e->xany.window);
        if (!icon) return;
        XDamageSubtract(display, icon->damage, None, None);
        if (!icon->captureAt) icon->captureAt = now() + 50;
    } else if (e->type == PropertyNotify && e->xproperty.atom == infoAtom) {
        Icon *icon = find(e->xproperty.window);
        if (icon) updateShown(icon);
    } else if (e->type == ConfigureNotify) {
        Icon *icon = find(e->xconfigure.window);
        if (!icon) return;
        if (e->xconfigure.window == icon->holder) {
            // The compositor may pull it onto the screen when it appears, even after that.
            if (e->xconfigure.x > -10000 && !icon->parkAt && icon->parks++ < 10) park(icon);
        } else if (e->xconfigure.width != icon->width || e->xconfigure.height != icon->height) {
            XResizeWindow(display, icon->window, icon->width, icon->height);
        }
    } else if (e->type == MapNotify) {
        menuOpened(&e->xmap);
    } else if (e->type == UnmapNotify) {
        menuClosed(e->xunmap.window);
    } else if (e->type == DestroyNotify) {
        menuClosed(e->xdestroywindow.window);
        Icon *icon = find(e->xdestroywindow.window);
        if (icon && icon->window == e->xdestroywindow.window) removeIcon(icon);
    } else if (e->type == ReparentNotify) {
        Icon *icon = find(e->xreparent.window);
        if (icon && icon->window == e->xreparent.window && e->xreparent.parent != icon->holder)
            removeIcon(icon);
    }
}

static void readCommands(void) {
    static char line[128];
    static size_t length;
    const ssize_t got = read(STDIN_FILENO, line + length, sizeof line - 1 - length);
    if (got <= 0) {
        barGone = 1;
        return;
    }
    length += got;
    line[length] = '\0';
    for (char *end; (end = strchr(line, '\n'));) {
        unsigned long window;
        unsigned button;
        int x, y;
        if (sscanf(line, "click %lu %u %d %d", &window, &button, &x, &y) == 4 && button >= 1 && button <= 5) {
            Icon *icon = find(window);
            if (icon) click(icon, button, x, y);
        } else if (sscanf(line, "leave %d %d", &x, &y) == 2) {
            leaveMenu(x, y);
        }
        length -= end + 1 - line;
        memmove(line, end + 1, length + 1);
    }
    if (length == sizeof line - 1) length = 0;
}

// Quickshell kills this before it starts the next one, on every reload. But when there is no
// tray for a moment, Wine leaves an empty window behind and its icons ignore clicks from
// then on. So the work happens in a second process, which stays until the next one takes
// over or the last icon is gone.
static void outliveBar(void) {
    const pid_t worker = fork();
    if (worker == 0) {
        signal(SIGPIPE, SIG_IGN);
        return;
    }
    int status = 1;
    if (worker > 0) waitpid(worker, &status, 0);
    exit(worker > 0 && WIFEXITED(status) ? WEXITSTATUS(status) : 1);
}

int main(void) {
    outliveBar();
    if (!(display = XOpenDisplay(NULL))) {
        fputs("No X server\n", stderr);
        return 1;
    }
    XSetErrorHandler(ignoreError);
    const int screen = DefaultScreen(display);
    int damageError, major = 1, minor = 0;
    root = RootWindow(display, screen);
    if (!XMatchVisualInfo(display, screen, 32, TrueColor, &visual)
        || !XCompositeQueryExtension(display, &major, &minor)
        || !XDamageQueryExtension(display, &damageEvent, &damageError)) {
        fputs("The X server lacks transparency, Composite or Damage\n", stderr);
        return 2;
    }
    major = 1, minor = 1;
    XDamageQueryVersion(display, &major, &minor);
    damageEvent += XDamageNotify;
    colormap = XCreateColormap(display, root, visual.visual, AllocNone);

    char name[32];
    snprintf(name, sizeof name, "_NET_SYSTEM_TRAY_S%d", screen);
    trayAtom = XInternAtom(display, name, False);
    opcodeAtom = XInternAtom(display, "_NET_SYSTEM_TRAY_OPCODE", False);
    visualAtom = XInternAtom(display, "_NET_SYSTEM_TRAY_VISUAL", False);
    managerAtom = XInternAtom(display, "MANAGER", False);
    xembedAtom = XInternAtom(display, "_XEMBED", False);
    infoAtom = XInternAtom(display, "_XEMBED_INFO", False);
    nameAtom = XInternAtom(display, "_NET_WM_NAME", False);
    typeAtom = XInternAtom(display, "_NET_WM_WINDOW_TYPE", False);
    utilityAtom = XInternAtom(display, "_NET_WM_WINDOW_TYPE_UTILITY", False);

    XSelectInput(display, root, SubstructureNotifyMask);
    owner = XCreateSimpleWindow(display, root, -1, -1, 1, 1, 0, 0, 0);
    XChangeProperty(display, owner, visualAtom, XA_VISUALID, 32, PropModeReplace,
        (unsigned char *)&visual.visualid, 1);
    XSetSelectionOwner(display, trayAtom, owner, CurrentTime);
    if (XGetSelectionOwner(display, trayAtom) != owner) return 1;
    // Programs that are already running wait for this.
    sendMessage(root, StructureNotifyMask, managerAtom, trayAtom, owner, 0, 0);

    for (;;) {
        while (XPending(display)) {
            XEvent e;
            XNextEvent(display, &e);
            handle(&e);
        }
        if (barGone && !icons) return 0;
        int64_t next = INT64_MAX;
        for (Icon *i = icons; i; i = i->next) {
            if (i->captureAt && i->captureAt <= now()) capture(i);
            if (i->parkAt && i->parkAt <= now()) park(i);
            if (i->captureAt && i->captureAt < next) next = i->captureAt;
            if (i->parkAt && i->parkAt < next) next = i->parkAt;
        }
        XFlush(display);
        if (XEventsQueued(display, QueuedAlready)) continue;

        const int64_t wait = next == INT64_MAX ? -1 : next > now() ? next - now() : 0;
        struct pollfd files[] = { { ConnectionNumber(display), POLLIN, 0 },
            { barGone ? -1 : STDIN_FILENO, POLLIN, 0 } };
        if (poll(files, 2, wait) > 0 && files[1].revents) readCommands();
    }
}
