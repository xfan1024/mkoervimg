#!/usr/bin/env bash
set -e

usage() {
  cat <<EOF
Usage: $0 <command> [args...]

Commands:
  update-rootfs                 Build image from openeuler-docker/ and export rootfs to output/rootfs.tar
  list                          List valid boards under board/ (has mkimage.sh)
  mkimage [--debug] <boardname> Create image for specified board
EOF
  exit 1
}

# Build image in openeuler-docker/ and export filesystem to output/rootfs.tar
update_rootfs() {
  local img=xfan1024/openeuler-desktop:24.03-lts-riscv64
  mkdir -p "output"
  ( cd "openeuler-docker" && docker build . -t $img )
  container_id=$(docker create $img)
  docker export "$container_id" -o "output/rootfs.tar"
  docker rm -f "$container_id" >/dev/null
}

# List boards (directories under board/ that contain mkimage.sh)
list_boards() {
  for d in board/*; do
    if [ -f "$d/mkimage.sh" ]; then
      basename "$d"
    fi
  done
}

# Run or create mkimage container for a specific board
mkimage() {
  ROOT="$(pwd)"

  # parse args: allow --debug anywhere; exactly one boardname (non-option)
  debug=0
  boardname=""
  for arg in "$@"; do
    if [ "$arg" = "--debug" ]; then
      debug=1
      continue
    fi

    # unknown option (starts with - but not --debug)
    case "$arg" in
      -*) 
        echo "Error: unknown option '$arg'." >&2
        usage
        ;;
      *)
        if [ -z "$boardname" ]; then
          boardname="$arg"
        else
          echo "Error: multiple board names provided ('$boardname' and '$arg')." >&2
          usage
        fi
        ;;
    esac
  done

  if [ -z "$boardname" ]; then
    echo "Error: mkimage requires a board name." >&2
    usage
  fi


  board_dir="$ROOT/board/$boardname"
  if [ ! -d "$board_dir" ] || [ ! -f "$board_dir/mkimage.sh" ]; then
    echo "Error: board '$boardname' not found or missing $board_dir/mkimage.sh" >&2
    exit 1
  fi

  if [ ! -f "$ROOT/output/rootfs.tar" ]; then
    echo "output/rootfs.tar not found - please run '$0 update-rootfs' first." >&2
    exit 1
  fi

  mkdir -p "output/$boardname"
  echo "Preparing image generation for board '$boardname'..."

  container_name="mkimage-${boardname}"
  need_priv_file="$board_dir/need-privileged"
  privileged_opt=""
  if [ -f "$need_priv_file" ]; then
    privileged_opt="--privileged -v/dev:/dev"
    echo "Note: need-privileged found for board '$boardname' -> will use --privileged."
  fi

  # common volume/env args (kept as a here-doc like string for clarity)
  vols_and_env=(
    -v "$ROOT/output/rootfs.tar":/work/rootfs.tar:ro
    -v "$board_dir":/work/board:ro
    -v "$ROOT/output/$boardname":/work/output
    -w /work
    -e HOSTUID="$(id -u)"
    -e HOSTGID="$(id -g)"
  )

  if [ "$debug" -eq 1 ]; then
    echo "Debug mode: creating container named '$container_name' (container will NOT run mkimage.sh)."
    # create only, do not start; command is tail -f /dev/null so user can docker start/... later
    docker create \
      "${vols_and_env[@]}" \
      $privileged_opt \
      --name "$container_name" \
      xfan1024/genimage:v16 \
      tail -f /dev/null

    echo "Container '$container_name' created. To start it later run: docker start $container_name"
  else
    echo "Running image generation (container name: $container_name)..."
    docker run --rm -it \
      --name "$container_name" \
      "${vols_and_env[@]}" \
      $privileged_opt \
      xfan1024/genimage:v16 \
      bash board/mkimage.sh
  fi
}

# main
if [ $# -lt 1 ]; then
  usage
fi

cmd="$1"; shift
case "$cmd" in
  update-rootfs)
    update_rootfs
    ;;
  list)
    list_boards
    ;;
  mkimage)
    if [ $# -lt 1 ]; then
      echo "Error: mkimage needs a board name (or --debug <boardname>)."
      usage
    fi
    mkimage "$@"
    ;;
  *)
    echo "Unknown command: $cmd" >&2
    usage
    ;;
esac


