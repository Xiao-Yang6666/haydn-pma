#!/bin/bash
# Run things on the phone over USB networking from WSL, password auth.
#   phone.sh run <script>      run a local shell script on the phone as root
#   phone.sh put <file> <dst>  copy a file to the phone
set -e
A=/tmp/phone-askpass
printf '#!/bin/sh\necho "${PHONE_PASS:?set PHONE_PASS}"\n' > $A; chmod 700 $A
export SSH_ASKPASS=$A SSH_ASKPASS_REQUIRE=force DISPLAY=:0
O=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o PubkeyAuthentication=no -o ServerAliveInterval=15)
case $1 in
  run) b=$(base64 -w0 "$2")
       setsid -w ssh "${O[@]}" user@172.16.42.1 "echo $b | base64 -d > /tmp/_ph.sh && echo "${PHONE_PASS:?set PHONE_PASS}" | sudo -S -p '' sh /tmp/_ph.sh" </dev/null ;;
  put) setsid -w scp -q "${O[@]}" "$2" "user@172.16.42.1:$3" </dev/null ;;
  get) setsid -w scp -q "${O[@]}" "user@172.16.42.1:$2" "$3" </dev/null ;;
  *) echo "usage: $0 run <script> | put <file> <dst> | get <src> <file>"; exit 2 ;;
esac
