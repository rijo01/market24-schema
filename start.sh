#!/usr/bin/env bash
set -euo pipefail
umask 077
test "$GITHUB_REPOSITORY_ID" = 1500221217
test "$GITHUB_REF" = refs/heads/main
test "$GITHUB_ACTIONS" = true
if [ "$LAGE" = auto ]; then
  case "$(TZ=Europe/Stockholm date +%H)" in
    0[4-9]|1[0-4]) LAGE=morgon ;;
    *) LAGE=kvall ;;
  esac
fi
case "$LAGE" in start|kontroll|morgon|kvall) ;; *) exit 2 ;; esac
dir="$(mktemp -d "$RUNNER_TEMP/bygge.XXXXXXXX")"
trap 'rm -rf -- "$dir"' EXIT
printf '%s\n' "$M24_SSH" > "$dir/key"
unset M24_SSH
echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' > "$dir/hosts"
export GIT_SSH_COMMAND="ssh -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$dir/hosts -i $dir/key"
if ! git clone --quiet --single-branch --depth=1 --branch=main -- "$M24_KALLA" "$dir/projekt" >"$dir/bygg.log" 2>&1; then
  echo '::error::Kunde inte öppna byggprojektet.'
  exit 1
fi
unset M24_KALLA
cd "$dir/projekt"
test "$(git ls-tree HEAD lib scripts tests | sha256sum | cut -d' ' -f1)" = 'b0017b509b149862e3d013e871c6c54447bea0cbb0ce539fcd9704da6a90ba2b'
if ! bash scripts/kora.sh "$LAGE" >>"$dir/bygg.log" 2>&1; then
  steg="$(cat "$RUNNER_TEMP/steg" 2>/dev/null || true)"
  case "$steg" in
    tester|utgangslage|kallor|insamling|journal|sammanfattning|paket|publicering|webbkontroll|kvitto|slutkontroll) ;;
    webb-start) ;;
    webb-*) [[ "$steg" =~ ^webb-(idag|arkiv|trade|bet|forhand)-(version|http|text|nat)$ ]] || steg=webbkontroll ;;
    *) steg=start ;;
  esac
  echo "::error::Kontrollera steget $steg."
  exit 1
fi
echo "Körning $LAGE klar."
