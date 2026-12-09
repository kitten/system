# Nono already supplies Seatbelt; applying a second profile fails on macOS.
profiles=0
while getopts ':f:n:p:D:' option; do
  case "$option" in
    f|n|p) profiles=$((profiles + 1)) ;;
    D) ;;
    *)
      echo 'sandbox-exec: expected -f, -n, -p or -D with an argument' >&2
      exit 64
      ;;
  esac
done
shift "$((OPTIND - 1))"

if [ "$profiles" -ne 1 ] || [ "$#" -eq 0 ]; then
  echo 'Usage: sandbox-exec (-f file | -n name | -p profile) [-D key=value] command [args]' >&2
  exit 64
fi

exec "$@"
