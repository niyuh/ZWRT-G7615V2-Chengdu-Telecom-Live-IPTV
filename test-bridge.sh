# Exercise only the upstream bridge helpers, never a live UCI database.
set -eu
uci() {
    case "$2" in
        get) printf '%s' "$existing" ;;
        delete) : ;;
        add_list) printf '%s ' "${3#*=}" ;;
        *) exit 2 ;;
    esac
}
check() {
    existing=$1
    result=$(set_bridge_ports test "$2" "$3")
    [ "$result" = "$4 " ] || { echo "bridge mismatch: $result" >&2; exit 1; }
}
check 'lan1:u* lan2 lan3 pon.43:t pon.3990:t' 'lan1 lan3' '' 'lan1:u* lan3 pon.43:t pon.3990:t'
check 'lan1 pon:t usb0 wlan0' 'lan1 lan2' 'lan2:u*' 'lan1 lan2:u* pon:t usb0 wlan0'
check 'lan1 lan2' 'lan1 lan2' '' 'lan1 lan2'
echo 'Bridge membership checks passed'
