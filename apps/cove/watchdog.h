#pragma once
// Files stays running for days. If its window ever stops answering, say where it was stuck
// (~/.local/state/macos/files-stuck.log) and start afresh, instead of a frozen window that eats memory.
// Never while files are being copied or moved.
#include <QCoreApplication>
#include <QDir>
#include <QTimer>
#include <atomic>
#include <csignal>
#include <cstdio>
#include <ctime>
#include <execinfo.h>
#include <fcntl.h>
#include <pthread.h>
#include <thread>
#include <unistd.h>

namespace Watchdog {
    inline std::atomic<int>    jobs{0};                             // copies, moves … under way
    inline std::atomic<qint64> beat{0};
    inline char                path[512], self[512];
    inline volatile sig_atomic_t done = 0;

    inline qint64 now() { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000LL + t.tv_nsec / 1000000; }      // stands still while the computer sleeps
    inline long   megabytes() { long a = 0, r = 0; if (FILE* f = fopen("/proc/self/statm", "r")) { if (fscanf(f, "%ld %ld", &a, &r) != 2) r = 0; fclose(f); } return r * (sysconf(_SC_PAGESIZE) / 1024) / 1024; }
    inline void   where(int) {
        void*     p[64];
        const int n = backtrace(p, 64), fd = open(path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0600);
        if (fd >= 0) { backtrace_symbols_fd(p, n, fd); close(fd); }
        done = 1;
    }
    inline void line(const char* what, qint64 ms) {
        if (FILE* f = fopen(path, "a")) { char t[32]; const time_t s = time(nullptr); strftime(t, sizeof t, "%F %T", localtime(&s)); fprintf(f, "\n== %s %s: no answer for %lld ms, %ld MB, %d jobs\n", t, what, (long long)ms, megabytes(), jobs.load()); fclose(f); }
    }
    inline void start(bool daemon) {
        QString d = qEnvironmentVariable("MACOS_STATE");
        if (d.isEmpty()) d = QDir::homePath() + "/.local/state/macos";
        qstrncpy(path, QFile::encodeName(d + "/files-stuck.log").constData(), sizeof path);
        qstrncpy(self, QFile::encodeName(QCoreApplication::applicationFilePath()).constData(), sizeof self);
        void* warm[2]; backtrace(warm, 2);                          // loads what it needs now, not in a signal handler
        signal(SIGUSR2, where);
        auto* t = new QTimer(qApp);
        QObject::connect(t, &QTimer::timeout, qApp, [] { beat = now(); });
        t->start(1000);
        beat = now();
        std::thread([main = pthread_self(), daemon] {
            bool told = false;
            for (;;) {
                usleep(1000000);
                const qint64 gone = now() - beat;
                if (gone < 5000) { told = false; continue; }
                if (!told) { told = true; line("stuck", gone); for (int i = 0; i < 3; i++) { done = 0; pthread_kill(main, SIGUSR2); for (int k = 0; k < 20 && !done; k++) usleep(20000); usleep(150000); } }
                if (jobs > 0 || (gone < 15000 && megabytes() < 2500)) continue;
                line("starting afresh", gone);
                if (fork() == 0) {
                    setsid();
                    for (int fd = 3; fd < 1024; fd++) close(fd);
                    if (fork() == 0) { execlp("notify-send", "notify-send", "-a", "Files", "Files stopped responding", "It was restarted. Nothing in your folders was changed.", nullptr); _exit(0); }
                    usleep(400000);
                    if (daemon) execl(self, self, "--daemon", nullptr);
                    _exit(0);
                }
                _exit(1);
            }
        }).detach();
    }
}
