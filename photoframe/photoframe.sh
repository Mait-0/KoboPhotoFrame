# v0.21
#!/bin/sh
# ==============================================================================
# PHOTO FRAME PARA KOBO CLARA COLOUR (Kaleido 3 / SoC MediaTek)
# ==============================================================================
#
# REQUISITOS Y ESTRUCTURA DE ARCHIVOS (/mnt/onboard/.adds/photoframe/):
#   1. photoframe.sh : Este script (guardar con saltos de linea Unix LF).
#   2. fbink         : Binario ESTATICO compilado desde GitHub Actions de NiLuJe
#                      (con soporte de imagenes/color activo y chip MTK/393;
#                      no sirven versiones <= v1.25.0 ni el de KOReader).
#   3. config.txt    : Archivo de configuracion (time_seconds, random_order,
#                      brightness). Limpia automaticamente retornos CRLF (\r).
#   4. pictures/     : Carpeta con imagenes (.jpg, .jpeg, .png).
#
# FUNCIONALIDADES IMPLEMENTADAS:
#   - Bucle infinito : Muestra todas las fotos de pictures/ continuamente sin
#                      cerrarse por tiempo (barajadas si random_order=true).
#   - Iluminacion    : Apaga la luz calida (Natural Light = 0) para mantener los
#                      colores fieles y aplica el nivel de brillo de config.txt.
#   - Aislamiento UI : Pausa temporalmente Nickel (SIGSTOP) para evitar que el
#                      reloj o los menus de Kobo se superpongan a las fotos.
#   - Anti-reposo    : Mantiene el sistema activo mediante wake_lock y reinicio
#                      periodico de inactividad en Nickel (pwrResetIdleTimer).
#   - Menu reiniciar : Al tocar cualquier parte de la pantalla aparece "Reboot"
#                      en el centro con fuente spleen; tocarlo reinicia el Kobo.
#   - Salida segura  : Al pulsar 1 vez el boton fisico de encendido (KEY_POWER),
#                      libera recursos y reinicia el Kobo (reboot) para volver
#                      limpio a la interfaz principal sin bloquear la pantalla.
#
# LANZADOR EN NICKELMENU (/.adds/nm/config):
#   menu_item :main :PhotoFrame :cmd_spawn :quiet :/bin/sh -c "tr -d '\r' < /mnt/onboard/.adds/photoframe/photoframe.sh | /bin/sh"
#
# NOTA SOBRE LOS EJES DEL TACTIL (Modo Portrait / Vertical - 1072x1448):
# - Los ejes del digitalizador estan intercambiados 90 grados respecto a la pantalla:
# - TX controla el eje VERTICAL (Y): 0 abajo -> 1448 arriba (Arriba: TX >= 724).
# - TY controla el eje HORIZONTAL (X): 0 izquierda -> 1072 derecha (Izquierda: TY <= 536).
# - Esquina superior izquierda (boton Reboot): TX >= 724 y TY <= 536.
# ==============================================================================
# Registro
# ==============================================================================
# v0.21 Corregido pulsacion boton exit zona de la t no se detectaba bien, LOGs pausados (estan comentados)
# v0.20 Corregido otravez la pulsacion boton exit en la esquina correcta
# v0.19 eliminado qndb en bucle con nickel detenido y modo quiet en fbink
# v0.18 mejorado el tactil del boton exit
# v0.17 primera version funcional, eliminados botones start-pause y exit antiguo, reboot apasa a ser exit
# ==============================================================================

BASE_DIR="/mnt/onboard/.adds/photoframe"
IMG_DIR="$BASE_DIR/pictures"
RES_DIR="$BASE_DIR/resources"
REBOOT_IMG="$RES_DIR/Rebooting.jpg"
CONFIG_FILE="$BASE_DIR/config.txt"
# LOG_FILE="$BASE_DIR/log.txt"

# echo "=== INICIO PHOTOFRAME ===" > "$LOG_FILE"

# cp "$BASE_DIR/fbink" /tmp/fbink >> "$LOG_FILE" 2>&1
cp "$BASE_DIR/fbink" /tmp/fbink >/dev/null 2>&1
# chmod +x /tmp/fbink >> "$LOG_FILE" 2>&1
chmod +x /tmp/fbink >/dev/null 2>&1
FBINK="/tmp/fbink"

LIST_FILE="/tmp/photoframe_list.txt"
RUNNING_FILE="/tmp/photoframe_active"
MENU_FILE="/tmp/photoframe_menu"
CURRENT_IMG_FILE="/tmp/photoframe_current_img"
REBOOTING_FILE="/tmp/photoframe_rebooting"

# Dibuja un boton grande (-S 3) en coordenadas exactas (X, Y) en pixeles
draw_corner_btn() {
    local txt="$1"
    local x_px="$2"
    local y_px="$3"
    "$FBINK" -q -X "$x_px" -Y "$y_px" -F spleen -S 3 -B WHITE -C BLACK "$txt" >/dev/null 2>&1
}

# Unico boton en la esquina superior izquierda (Portrait)
draw_menu() {
    [ -f "$REBOOTING_FILE" ] && return
    draw_corner_btn "  Exit  " 20 30
}

# Funcion centralizada para reiniciar cargando la imagen de fondo y el texto encima
do_reboot() {
    # 1. Activamos el bloqueo de reinicio PRIMERO para impedir cualquier draw_slide
    touch "$REBOOTING_FILE"
    rm -f "$RUNNING_FILE" "$MENU_FILE" "$CURRENT_IMG_FILE"
    
    # 2. Cargamos la imagen de fondo desde resources (si existe)
    if [ -e "$REBOOT_IMG" ]; then
        "$FBINK" -q -c -g "file=$REBOOT_IMG,w=-1,h=-1,halign=CENTER,valign=CENTER" >/dev/null 2>&1
    else
        "$FBINK" -q -c >/dev/null 2>&1
    fi

    # 3. Pintamos "Rebooting..." y "(This takes a few seconds)" con separacion suficiente
    "$FBINK" -q -m -Y 650 -F spleen -S 3 -B WHITE -C BLACK " Rebooting... " >/dev/null 2>&1
    "$FBINK" -q -f -m -Y 745 -F spleen -S 2 -B WHITE -C BLACK " (This takes a few seconds) " >/dev/null 2>&1
    
    # 4. Liberamos el bloqueo de energia y ejecutamos el reinicio
    echo "photoframe_lock" > /sys/power/wake_unlock 2>/dev/null
    sync
    sleep 1
    /sbin/reboot -f
    reboot
    sleep 30
}

CLEAN_CFG=$(tr -d '\r' < "$CONFIG_FILE" 2>/dev/null)

DELAY=$(echo "$CLEAN_CFG" | grep -E '^time_seconds=' | cut -d'=' -f2 | tr -dc '0-9')
[ -z "$DELAY" ] && DELAY=60

RANDOM_ORDER=$(echo "$CLEAN_CFG" | grep -E '^random_order=' | cut -d'=' -f2 | tr -d ' ' | tr 'A-Z' 'a-z')
[ -z "$RANDOM_ORDER" ] && RANDOM_ORDER="false"

BRIGHTNESS=$(echo "$CLEAN_CFG" | grep -E '^brightness=' | cut -d'=' -f2 | tr -dc '0-9-')

# echo "Config -> Tiempo: ${DELAY}s | Aleatorio: $RANDOM_ORDER | Brillo: ${BRIGHTNESS:-actual} | Luz calida: 0" >> "$LOG_FILE"

qndb -m pwrSetNaturalLightLevel 0 2>/dev/null
for warm_bl in /sys/class/backlight/*warm*/brightness /sys/class/backlight/*amber*/brightness /sys/class/backlight/*tlc*/brightness /sys/class/backlight/*ledb*/brightness; do
    [ -w "$warm_bl" ] && echo "0" > "$warm_bl" 2>/dev/null
done

if [ -n "$BRIGHTNESS" ] && [ "$BRIGHTNESS" -ge 0 ] 2>/dev/null && [ "$BRIGHTNESS" -le 100 ] 2>/dev/null; then
    qndb -m pwrSetFrontlightLevel "$BRIGHTNESS" 2>/dev/null
    for bl in /sys/class/backlight/*/brightness; do
        case "$bl" in
            *warm*|*amber*|*tlc*|*ledb*) continue ;;
        esac
        [ -w "$bl" ] && echo "$BRIGHTNESS" > "$bl" 2>/dev/null
    done
fi

sleep 1
killall -STOP sickel 2>/dev/null
killall -STOP nickel 2>/dev/null

rm -f "$MENU_FILE" "$CURRENT_IMG_FILE" "$REBOOTING_FILE"
touch "$RUNNING_FILE"

draw_slide() {
    [ ! -e "$1" ] && return
    [ -f "$REBOOTING_FILE" ] && return
    if [ -f "$MENU_FILE" ]; then
        draw_menu
        return
    fi
    # "$FBINK" -q -c -f -g "file=$1,w=-1,h=-1,halign=CENTER,valign=CENTER" >> "$LOG_FILE" 2>&1
    "$FBINK" -q -c -f -g "file=$1,w=-1,h=-1,halign=CENTER,valign=CENTER" >/dev/null 2>&1
    [ -f "$REBOOTING_FILE" ] && return
    [ -f "$MENU_FILE" ] && draw_menu
}

echo "photoframe_lock" > /sys/power/wake_lock 2>/dev/null
(
    while [ -f "$RUNNING_FILE" ]; do
        echo "photoframe_lock" > /sys/power/wake_lock 2>/dev/null
        sleep 30
    done
) &
KEEPALIVE_PID=$!

(
    for dev in /dev/input/event*; do
        [ -c "$dev" ] || continue
        (
            while [ -f "$RUNNING_FILE" ]; do
                if dd if="$dev" bs=16 count=1 2>/dev/null | hexdump -v -e '16/1 "%02x "' | grep -q "01 00 74 00"; then
                    # echo "Boton encendido detectado en $dev. Reiniciando Kobo..." >> "$LOG_FILE"
                    do_reboot
                fi
            done
        ) &
    done
    wait
) &
WATCHER_PID=$!
# Deteccion tactil:
# 1er toque en CUALQUIER punto -> muestra boton Exit arriba a la izquierda
# 2do toque -> si es arriba a la izquierda ampliado (TX >= 500 y TY <= 650) reinicia; si es fuera, oculta el boton
(
    for dev in /dev/input/event*; do
        [ -c "$dev" ] || continue
        (
            TX=-1
            TY=-1
            hexdump -v -e '8/1 "%02x " "\n"' "$dev" 2>/dev/null | while read -r line; do
                [ ! -f "$RUNNING_FILE" ] && break
                case "$line" in
                    "03 00 35 00 "*)
                        B1=$(echo "$line" | cut -d' ' -f5)
                        B2=$(echo "$line" | cut -d' ' -f6)
                        TX=$((0x${B2}${B1}))
                        ;;
                    "03 00 36 00 "*)
                        B1=$(echo "$line" | cut -d' ' -f5)
                        B2=$(echo "$line" | cut -d' ' -f6)
                        TY=$((0x${B2}${B1}))
                        ;;
                    "01 00 4a 01 00 00 00 00"*)
                        if [ -f "$MENU_FILE" ]; then
                            # echo "Toque con menu abierto: TX=$TX, TY=$TY" >> "$LOG_FILE"
                            # Zona ampliada esquina superior izquierda: TX <= 450 (arriba) y TY >= 400 (izquierda)
							if [ "$TX" -ge 0 ] && [ "$TX" -le 450 ] && [ "$TY" -ge 400 ]; then
                                # echo "Reboot confirmado en ($TX, $TY)" >> "$LOG_FILE"
                                do_reboot
                            else
                                # echo "Ocultando boton ($TX, $TY)" >> "$LOG_FILE"
                                rm -f "$MENU_FILE"
                                [ -f "$CURRENT_IMG_FILE" ] && [ ! -f "$REBOOTING_FILE" ] && draw_slide "$(cat "$CURRENT_IMG_FILE")"
                            fi
                        else
                            # echo "Mostrando boton Exit ($TX, $TY)" >> "$LOG_FILE"
                            touch "$MENU_FILE"
                            draw_menu
                        fi
                        TX=-1
                        TY=-1
                        ;;
                esac
            done
        ) &
    done
    wait
) &
TOUCH_PID=$!

while [ -f "$RUNNING_FILE" ] && [ ! -f "$REBOOTING_FILE" ]; do
    if [ "$RANDOM_ORDER" = "true" ]; then
        # find "$IMG_DIR" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | awk 'BEGIN{srand()} {print rand() "\t" $0}' | sort -n | cut -f2- > "$LIST_FILE" 2>>"$LOG_FILE"
        find "$IMG_DIR" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | awk 'BEGIN{srand()} {print rand() "\t" $0}' | sort -n | cut -f2- > "$LIST_FILE" 2>/dev/null
    else
        # find "$IMG_DIR" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | sort > "$LIST_FILE" 2>>"$LOG_FILE"
        find "$IMG_DIR" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) | sort > "$LIST_FILE" 2>/dev/null
    fi
if [ ! -s "$LIST_FILE" ]; then
        # echo "Carpeta pictures vacia" >> "$LOG_FILE"
        sleep 2
        continue
    fi

    while IFS= read -r img; do
        [ ! -f "$RUNNING_FILE" ] || [ -f "$REBOOTING_FILE" ] && break
        [ ! -e "$img" ] && continue

        while [ -f "$MENU_FILE" ] && [ -f "$RUNNING_FILE" ] && [ ! -f "$REBOOTING_FILE" ]; do
            sleep 1
        done
        [ ! -f "$RUNNING_FILE" ] || [ -f "$REBOOTING_FILE" ] && break

        echo "$img" > "$CURRENT_IMG_FILE"
        # echo "Dibujando: $img" >> "$LOG_FILE"
        [ ! -f "$REBOOTING_FILE" ] && draw_slide "$img"

        COUNT=0
        while [ "$COUNT" -lt "$DELAY" ] && [ -f "$RUNNING_FILE" ] && [ ! -f "$REBOOTING_FILE" ]; do
            if [ -f "$MENU_FILE" ]; then
                MENU_WAIT=0
                while [ "$MENU_WAIT" -lt 8 ] && [ -f "$MENU_FILE" ] && [ -f "$RUNNING_FILE" ] && [ ! -f "$REBOOTING_FILE" ]; do
                    sleep 1
                    MENU_WAIT=$((MENU_WAIT + 1))
                done
                if [ -f "$MENU_FILE" ] && [ -f "$RUNNING_FILE" ] && [ ! -f "$REBOOTING_FILE" ]; then
                    rm -f "$MENU_FILE"
                    draw_slide "$img"
                fi
            fi

            sleep 1
            COUNT=$((COUNT + 1))
        done
    done < "$LIST_FILE"
done

# Si estamos reiniciando, detenemos el script aqui para no borrar "Rebooting..."
if [ -f "$REBOOTING_FILE" ]; then
    sleep 30
    exit 0
fi

# 1. Matar subprocesos de lectura de input
kill $KEEPALIVE_PID $WATCHER_PID $TOUCH_PID 2>/dev/null
pkill -9 -f "hexdump.*event" 2>/dev/null
pkill -9 -f "dd if=/dev/input" 2>/dev/null

# 2. Despertar Nickel y esperar a que recupere el control
killall -CONT nickel 2>/dev/null
sleep 1

# 3. Forzar repintado completo (cuerpo + barra inferior)
qndb -m pwrResetIdleTimer 2>/dev/null
qndb -m dlgSettings 2>/dev/null
sleep 0.5
qndb -m mwcHome 2>/dev/null
sleep 0.3
qndb -m mwcBooks 2>/dev/null

echo "photoframe_lock" > /sys/power/wake_unlock 2>/dev/null
rm -f "$LIST_FILE" "$MENU_FILE" "$CURRENT_IMG_FILE" "$REBOOTING_FILE" /tmp/fbink
# echo "=== FIN PHOTOFRAME ===" >> "$LOG_FILE"
