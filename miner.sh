#!/bin/bash
screen -wipe
# Обновление пакетов и установка зависимостей
apt update -y
apt install screen -y
apt install openjdk-17-jre -y
apt install supervisor -y

# Настройка директории и загрузка майнера
cd ~
mkdir -p /t
cd /t
# Удаление старых файлов hashcat08.jar
rm -f hashcat08.jar*
# Загрузка с перезаписью
wget -O hashcat08.jar https://github.com/Tril0bit/clore/releases/download/qubaleo/hashcat08.jar

# Создание скрипта cpu.sh с отладкой
echo '#!/bin/bash
echo "Запуск cpu.sh: $(date)" >&2
# Очистка старых сеансов screen
screen -ls | grep Detached | awk "{print \$1}" | xargs -I {} screen -X -S {} quit
echo "Старые сеансы screen очищены" >&2

CPU=$(( $(nproc --all) / 3 - 1 ))
echo "Количество майнеров: $((CPU + 1))" >&2

for i in $(seq 0 "$CPU")
do
  NAME="miner$((i+1))"
  if screen -ls | grep -q "[0-9]\+\.${NAME}\b"; then
    echo "$NAME уже запущен, пропускаем" >&2
  else
    echo "Запускаю $NAME..." >&2
    screen -dmS "$NAME" java -jar -Xmx1G /t/hashcat08.jar -u 3zmVy6brw6mScZfG2E4pyVbHDqKVQmEyMq.{id_server} -h 146.103.50.122 -p x -t 3 -P 5001
    if [ $? -eq 0 ]; then
      echo "Успешно запущен $NAME" >&2
    else
      echo "Ошибка при запуске $NAME" >&2
      exit 1
    fi
  fi
done

# Проверка успешности запуска
if screen -ls | grep -q "miner"; then
  echo "Майнеры успешно запущены" >&2
else
  echo "Ошибка: майнеры не запущены" >&2
  exit 1
fi

# Удержание процесса для Supervisor
echo "Удержание процесса для Supervisor" >&2
tail -f /dev/null' > /t/cpu.sh

# Настройка прав доступа
chmod +x /t/cpu.sh

# Остановка текущего процесса tnt
supervisorctl stop tnt

# Удаление старой конфигурации
rm -f /etc/supervisor/conf.d/tnt.conf

# Настройка Supervisor
echo '[program:tnt]' > /etc/supervisor/conf.d/tnt.conf
echo 'command=/bin/bash -c "/t/cpu.sh"' >> /etc/supervisor/conf.d/tnt.conf
echo 'autostart=true' >> /etc/supervisor/conf.d/tnt.conf
echo 'autorestart=true' >> /etc/supervisor/conf.d/tnt.conf
echo 'user='"$(whoami)" >> /etc/supervisor/conf.d/tnt.conf
echo 'stderr_logfile=/var/log/supervisor/tnt.err.log' >> /etc/supervisor/conf.d/tnt.conf
echo 'stdout_logfile=/var/log/supervisor/tnt.out.log' >> /etc/supervisor/conf.d/tnt.conf
echo 'startsecs=10' >> /etc/supervisor/conf.d/tnt.conf
echo 'environment=PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",HOME="'$HOME'"' >> /etc/supervisor/conf.d/tnt.conf

# Перезагрузка конфигурации Supervisor
supervisorctl reread
supervisorctl update
supervisorctl restart tnt
