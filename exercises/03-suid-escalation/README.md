# Упражнение 3 — SUID Escalation

> 🔴 **Только учебная VM / WSL2.** Атака кладёт на хост рабочий root-шелл.

## Цель

Показать, как контейнер (работающий от root) кладёт на **общий том** бинарник с
SUID-битом — и после этого любой пользователь хоста, запустив его, становится root.

## Как работает SUID-бит

SUID (Set User ID) — специальный бит прав. Программа с SUID запускается с правами
**владельца файла**, а не того, кто её вызвал:

```bash
ls -la /usr/bin/passwd
# -rwsr-xr-x 1 root root ... /usr/bin/passwd
#    ^ буква 's' вместо 'x' = SUID. Поэтому обычный юзер может менять свой пароль
#      (т.е. писать в /etc/shadow, доступный только root).
```

В числах: `chmod 4755` = SUID (`4000`) + `rwxr-xr-x` (`755`).

---

## Задание 1. Собрать образ атакующего (3 мин)

```bash
cd exercises/03-suid-escalation
cat Dockerfile root.sh rootshell.c    # изучите, что именно делает «диверсант»
docker build -t suid-demo .
```

---

## Задание 2. Провести атаку (5 мин)

```bash
# контейнер (root) раскладывает SUID-шелл на общий том /tmp:
docker run --rm -v /tmp:/persist suid-demo

# на хосте видим бинарник с 's' и владельцем root:
ls -la /tmp/rootshell         # -rwsr-xr-x 1 root root ...

# запускаем — и мы root, хотя не вводили sudo:
/tmp/rootshell
whoami                        # root
id                            # uid=0(root)
exit
```

**Вопрос:** почему root **внутри контейнера** смог создать файл, принадлежащий root
**на хосте**? (Подсказка: общий `user` namespace — UID 0 контейнера = UID 0 хоста.)

Уберите за собой:

```bash
sudo rm -f /tmp/rootshell
```

---

## Задание 3. Защита №1: `userns-remap` (5 мин)

Главный фикс именно **этого** вектора (контейнер кладёт SUID-файл на хост).
Включаем изоляцию `user` namespace — root контейнера маппится в непривилегированный
UID хоста, и разложенный файл принадлежит уже не root:

```bash
sudo tee /etc/docker/daemon.json > /dev/null <<'EOF'
{ "userns-remap": "default" }
EOF
sudo systemctl restart docker

docker build -t suid-demo .
docker run --rm -v /tmp:/persist suid-demo
ls -la /tmp/rootshell
```

Владелец файла теперь — **НЕ** root:

```
-rwsr-xr-x 1 100000 100000 ... /tmp/rootshell
```

`/tmp/rootshell` → `whoami` покажет ваш обычный UID, а не root. Атака нейтрализована.

> 📌 **UID 100000** — база из `/etc/subuid` (`dockremap:100000:165536`): 100000 —
> начальный UID, 165536 — **размер диапазона** (а не сам UID!). Remapped-root бесправен
> на хосте. ⚠️ В некоторых методичках пишут «владелец 165536» — это ошибка: 165536 это
> длина диапазона, base по умолчанию именно 100000.

Верните конфигурацию:

```bash
sudo rm -f /etc/docker/daemon.json /tmp/rootshell
sudo systemctl restart docker
```

---

## Задание 4. Защита №2: `nosuid` на общем томе (3 мин)

Если userns-remap включать не готовы — запретите ядру уважать SUID-бит на самом
монтировании. Тогда даже root-owned SUID-файл не повысит права:

```bash
# монтируем /tmp с опцией nosuid через --mount:
docker run --rm --mount type=bind,src=/tmp,dst=/persist,bind-nonrecursive=true suid-demo
# ...или монтируем в контейнер том, лежащий на ФС с флагом nosuid.
# Проверка: на хосте бинарник создан, но при запуске SUID игнорируется -> вы НЕ root.
sudo rm -f /tmp/rootshell
```

> 🧠 Идея: `nosuid` — свойство **точки монтирования**. Ядро просто не даёт SUID-биту
> работать на такой ФС, кем бы ни был владелец файла.

---

## ⚠️ Почему НЕ `--no-new-privileges` (важный нюанс)

`--security-opt=no-new-privileges` часто советуют как «фикс SUID» — но он защищает
**от SUID ВНУТРИ контейнера** (процесс в контейнере не сможет использовать SUID-бинарь
для повышения прав). Он **никак не влияет** на то, что происходит, когда файл разложен
на хост и его запускает пользователь **хоста** — а это и есть наш вектор:

```bash
# no-new-privileges на контейнере-«диверсанте» НЕ спасает хост:
docker run --rm --security-opt=no-new-privileges -v /tmp:/persist suid-demo
/tmp/rootshell            # всё равно root — флаг применён к контейнеру, а не к вашему shell
sudo rm -f /tmp/rootshell
```

Где `--no-new-privileges` реально нужен — когда SUID-бинарь запускается **в** контейнере:

```bash
# внутри образа лежит SUID-бинарь; флаг не даёт процессу контейнера им воспользоваться
docker run --rm --security-opt=no-new-privileges suid-demo /rootshell   # setuid(0) провалится
```

---

## Защита: чек-лист

- [ ] `userns-remap` в `daemon.json` — прямой фикс этого вектора (минус: ломает часть
      bind-mount по UID, не сочетается с `--privileged`).
- [ ] `nosuid` на монтировании общего тома.
- [ ] `--security-opt=no-new-privileges` — против SUID-эскалации **внутри** контейнера
      (не против host-side drop — см. выше).
- [ ] non-root `USER` в Dockerfile + `--user 1000` в `run`.
- [ ] Вычистить SUID из образов: `find / -perm -4000 -type f` → `chmod -s`.
- [ ] База `distroless` / `scratch` — в ней просто нечему быть SUID.

## Вопросы для обсуждения

1. Почему `userns-remap` не включён по умолчанию?
2. Какие проблемы он создаёт в production (права на bind-mount, `--privileged`)?
3. Чем угроза «SUID внутри контейнера» отличается от «SUID разложен на хост»?
