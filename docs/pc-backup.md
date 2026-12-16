# Внешняя staging-копия на Windows ПК

Пользователь выбрал папку «Проекты». Проверен существующий путь
`C:\Users\Egor\Projects`; создан отдельный каталог
`C:\Users\Egor\Projects\BuyModern-backups`. Другие проекты не изменялись.

## Фактический статус на 2026-10-16

- [x] Путь выбран и папка создана.
- [x] Доступны Windows OpenSSH client и PowerShell 7.6.5 через bundled runtime Codex
  (команда `pwsh` в системном PATH не найдена).
- [x] Выполнен read-only SSH preflight с BatchMode и StrictHostKeyChecking.
- [x] Выбранная папка закрыта ACL для текущего Windows-пользователя и SYSTEM.
- [x] Создан отдельный Ed25519 ключ в `access/staging_readonly_ed25519`.
- [x] Установлен portable Restic 0.19.1 в `tools/restic-0.19.1/restic.exe`.
- [x] Подготовлены ограниченный серверный exporter и Windows pull-клиент.
- [x] ПК авторизован на сервере для чтения backup directory; ограничение проверено.
- [x] Создан локальный зашифрованный Restic repository; recovery password введён
  локально и подтверждён, в чат не передавался.
- [x] Пользователь подтвердил независимое сохранение recovery password вне этого ПК;
  сам пароль не передавался.
- [x] Пройден ручной цикл скачать → проверить SHA-256 → зашифровать → расшифровать
  и повторно проверить SHA-256: три дампа, три проверенных snapshot.
- [x] Восстановить PC-копию в изолированный PostgreSQL: SHA-256 совпал,
  `database_restored=true`, schema `0018_reconcile_model_schema`.
- [ ] Настроено повторение при включённом ПК и обработка пропущенных запусков.

Первоначальный preflight `ssh root@78.46.186.197 true` без отдельной identity
вернул `Permission denied (publickey,password)`. После установки ограниченного
ключа `list` через эту identity выдал три проверенные пары от 15 октября:
`104128`, `112125`, `125133`; команда `true` отклонена серверным exporter
с сообщением `Only list or get BASENAME is allowed` (exit 1). Проверка host key
не отключалась; пароли и приватные ключи не запрашивались.
Системный PATH не менялся: используется отдельный portable Restic в backup folder.
Первый реальный pull завершился 2026-10-15 13:14:06 UTC со статусом `success`:
`available=3`, `encrypted=3`, `skipped=0`, `round_trip_verified=3`.
Дампы не сохраняются в открытом виде после нормального завершения клиента.
До первого pull фактические дампы в новую папку не загружались.

Официальный release — [Restic v0.19.1](https://github.com/restic/restic/releases/tag/v0.19.1).
Проверены GitHub asset digests и запись в `SHA256SUMS`:

- Windows AMD64 zip: `da948ad707ed690426473aaba2046cd61f8f90f6f0e7dab6be0d5796531de67d`.
- SHA256SUMS manifest: `fb520966ee01d2a3d4219c66762c66efa56300833b6f639f36082b7462f91cb8`.

На VPS передаётся только public key. Private key остаётся в закрытой папке ПК;
он предназначен для forced-command `list/get`, а не произвольных root-команд.

## Реализация и ограничения доступа

`scripts/export_staging_backup.sh` — forced command для отдельного ключа:
принимает только `list` или `get BASENAME`. Каталог фиксирован в исходнике:
`/var/backups/buy-staging`. Перед выдачей проверяется завершённая пара
dump/checksum; путь из checksum не исполняется. Shell-команды, SCP/SFTP,
произвольные пути, symlinks, partial/пустые/повреждённые копии не выдаются.
Сервис не получает Docker socket и не изменяет БД или её резервные копии.

`scripts/authorize_pc_backup.sh` запускается оператором от root один раз.
Он скачивает exporter из полного pinned commit и проверяет SHA-256, сохраняет
прежний `authorized_keys` в root-only rollback-каталоге и добавляет ровно один
ключ с `restrict,command="/bin/sh .../export_staging_backup.sh"`. Другие ключи
сохраняются, дубли того же ключа с другими опциями отклоняются. `sshd_config`
не меняется, перезапуск SSH не требуется. Ключ всё ещё относится к root:
ограничение обеспечивается OpenSSH forced command и проверенным exporter,
а не отдельным непривилегированным Linux-пользователем.

Для установки оператор получает полный SHA commit и SHA-256 helper. На VPS
задаются `PC_BACKUP_TOOLING_REF` и `PC_BACKUP_PUBLIC_KEY` (содержимое файла
`access/staging_readonly_ed25519.pub`, не private key), после чего выполняется:

~~~bash
(
set -eu
: "${PC_BACKUP_TOOLING_REF:?Укажите полный tooling commit SHA из handoff}"
: "${PC_BACKUP_PUBLIC_KEY:?Укажите отдельный публичный ключ ПК}"
PC_BACKUP_INSTALLER="$(mktemp /tmp/buy-pc-key.XXXXXX)"
curl --fail --show-error --silent --location "https://raw.githubusercontent.com/EgorArutiunean/faethon-system/$PC_BACKUP_TOOLING_REF/scripts/authorize_pc_backup.sh" --output "$PC_BACKUP_INSTALLER"
printf '%s  %s\n' 'cf7c65e815b4065911bd387d9c975ff7d65a9801ab34a7624c1bde25eb4a72b1' "$PC_BACKUP_INSTALLER" | sha256sum -c -
PC_BACKUP_TOOLING_REF="$PC_BACKUP_TOOLING_REF" PC_BACKUP_PUBLIC_KEY="$PC_BACKUP_PUBLIC_KEY" sh "$PC_BACKUP_INSTALLER"
)
~~~

`scripts/pull_staging_backup.ps1` требует Windows/PowerShell 7. ПК инициирует
исходящее SSH-соединение: входящие Windows-порты и пароль PostgreSQL не нужны.
Проверка host key обязательна; автоматическое доверие неизвестному ключу
не включается. Client использует отдельную identity, не читает пользовательский
SSH config и не разрешает forwarding или интерактивный пароль.

Дампы передаются как бинарные байты через pipe, не через текстовый PowerShell
redirect. Имена и размеры проверяются; SHA-256 сверяется до шифрования.
Локальный Restic repository — `BuyModern-backups/repository`. Скачиваются все
доступные ещё не сохранённые пары, а не только последняя. Snapshot tags содержат
источник и basename. Удаления на сервере не зеркалируются на ПК; `forget/prune`
клиент не вызывает.

Plaintext существует только в собственном GUID-каталоге `.incoming` с закрытым
ACL, затем удаляется, включая обычные ошибки. Удаление файлов не равно
криптографическому стиранию SSD; внезапное выключение может оставить временные
файлы. Для защиты диска ПК дополнительно подходит полнодисковое шифрование.
Пересекающиеся запуски блокируются; reparse points/junctions отклоняются.

## Подключение и первый ручной цикл

1. [x] Отдельный ключ для чтения staging backups установлен оператором на VPS;
   прежний `authorized_keys` сохранён в root-only rollback-каталоге.
2. [x] `list` с отдельной identity успешен, `true` отклонён. Host key checking
   включён; если ключ VPS изменится, сверить fingerprint с доверенным терминалом.
3. Для хранения использовать Restic с переносимым recovery password. Пароль
   не короче 16 символов вводится локально и повторно подтверждается;
   независимая копия ключа хранится отдельно в password manager/recovery storage.
   DPAPI-only шифрование нельзя считать переносимым recovery после переустановки ПК.
4. Первый запуск из локальной PowerShell 7 (не в терминале VPS) выполнен. На ПК
   PowerShell 7.6.5 обнаружена по пути
   `C:\Users\Egor\.cache\codex-runtimes\codex-primary-runtime\dependencies\native\powershell\pwsh.exe`;
   это временный путь для ручного запуска, не для постоянного расписания.

~~~powershell
& 'C:\Users\Egor\Buy\buy-modern\scripts\pull_staging_backup.ps1' `
  -SshTarget 'root@78.46.186.197' `
  -IdentityFile 'C:\Users\Egor\Projects\BuyModern-backups\access\staging_readonly_ed25519' `
  -ResticExe 'C:\Users\Egor\Projects\BuyModern-backups\tools\restic-0.19.1\restic.exe' `
  -InitializeRepository -VerifyRoundTrip
~~~

Пароль вводится в скрытом локальном prompt, не в командной строке и не в чате.
Независимая recovery-копия подтверждена пользователем. Для существующего repository
`-InitializeRepository` убрать: скрипт не перезаписывает существующий каталог,
даже если предыдущая инициализация была прервана. `-VerifyRoundTrip` расшифровывает
dump обратно во временный файл и сверяет SHA-256, включая уже сохранённые
снимки, которые ещё доступны на сервере. Повторная проверка не создаёт дубль.
Это проверка транспортировки и шифрования, а не восстановления PostgreSQL.

5. После encrypted pull отдельно восстановить расшифрованный dump в изолированный
   PostgreSQL без сети и общего staging volume; сверить schema revision, counts
   и контрольные суммы. Ранее выполненный серверный restore drill не доказывает
   восстановимость новой зашифрованной копии на ПК.

   `scripts/drill_pc_backup_restore.ps1` выполняет этот цикл на ПК: скрыто
   запрашивает пароль, восстанавливает выбранный Restic snapshot в закрытый
   временный каталог, сверяет SHA-256, создаёт одноразовый PostgreSQL 16 без сети
   и с tmpfs, применяет существующий проверенный restore script, проверяет
   ревизию и основные counts, останавливает контейнер и удаляет plaintext.
   На ПК Docker Engine и pinned образ `postgres:16@sha256:71e27b...` проверены;
   preflight одноразового контейнера прошёл. Реальный restore snapshot
   `33f1634580bc35a538f1baa0ec9ff8643f658a3b7dee4b3e362f2a1d35745bcd`
   выполнен 16 октября: `users=1`, `products=5`, `documents=0`, `payments=0`,
   `stock_balances=0`, `cash_operations=2`. После завершения контейнер не найден,
   временный каталог `.drill` пуст.
   Для последнего snapshot (команда в локальной Windows PowerShell):

~~~powershell
& 'C:\Users\Egor\.cache\codex-runtimes\codex-primary-runtime\dependencies\native\powershell\pwsh.exe' -NoProfile -File 'C:\Users\Egor\Buy\buy-modern\scripts\drill_pc_backup_restore.ps1' -SnapshotId '33f1634580bc35a538f1baa0ec9ff8643f658a3b7dee4b3e362f2a1d35745bcd' -BackupName 'buy_modern_20261015-125133.dump' -ResticExe 'C:\Users\Egor\Projects\BuyModern-backups\tools\restic-0.19.1\restic.exe'
~~~

   Пароль вводится только в локальном скрытом prompt; скрипт не выводит дамп
   или пароль. При сбое проверить предупреждение об очистке `.drill` и вручную
   осмотреть только этот каталог. Для постоянного расписания bundled путь не
   использовать.
6. Только после ручного полного цикла настроить Windows Task Scheduler:
   ежедневная попытка при доступном ПК и catch-up после входа/пропущенного запуска.
   Серверные удаления не зеркалировать автоматически на ПК.

## Проверки реализации

На синтетических данных, без чтения рабочих dump/private key:

- Linux exporter: 48 тестов пройдены; Ruff lint/format и shell syntax — PASS.
- Helper авторизации проверен в одноразовом Linux-контейнере: сохранение старого
  ключа без завершающего LF, точное ограничение нового, повторный запуск,
  отказы при дубликатах/некорректных ключах/неизвестном exporter.
- Полный последовательный Windows-прогон: `20 tests ... OK`, 95.9 секунды;
  включает настоящий Restic 0.19.1 encryption/decryption round trip, повторную
  проверку существующего снимка и retry после повреждённого round-trip.
- Два ранних полных прогона упирались в 60-second timeout первого синтетического
  случая. Целевые повторы (4–9 секунд) и финальный полный прогон прошли; причину
  задержки не установили, timeout не увеличивали. Повторение на Windows CI
  остаётся независимой проверкой, а не предполагаемым успехом.
- Совместная Linux-регрессия exporter + backup scripts: `81 passed`.
  Добавлен Windows CI job `pc-backup-client` с проверенным pinned Restic;
  удалённый CI ещё не подтверждён. Actionlint — PASS.

Помимо синтетических тестов, первый реальный encrypted pull и Restic round-trip
трёх staging-дампов подтверждены выводом Windows-клиента. Один из этих snapshot
также восстановлен в изолированный PostgreSQL с проверкой схемы и counts.

## Границы надёжности

VPS независимо создаёт ежедневный backup и хранит 7 дней. Выключенный ПК не
получает новые копии: возраст внешней копии равен времени после последней успешной
синхронизации. Если ПК отсутствует дольше server retention, часть истории не
попадёт на него. Для staging это согласованный практический вариант; production
требует отдельно согласованного постоянно доступного offsite-хранилища.

Бинарные dumps, repository, SSH private key и recovery password не коммитить
в Git. Исходный `BUY.GDB` сохранять отдельной неизменяемой копией.
