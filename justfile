tw_version := "4.3.0"
tw_bin     := "./bin/tailwindcss"
style_src  := "./assets/style/global.css"
style_dist := "./assets/style/dist.css"

tw_platform := "linux-x64"

cfs_version  := "7.6.8"
cfs_lib      := "./bin/libcn-font-split.so"
cfs_platform := "x86_64-unknown-linux-gnu"

[private]
default:
    @just --list

# Download TailwindCSS binary, cn-font-split library and install other dependencies
install:
    @echo "Creating bin directory if it doesn't exist..."
    mkdir -p ./bin
    @echo "Downloading TailwindCSS binary..."
    curl -sLo {{ tw_bin }} https://github.com/tailwindlabs/tailwindcss/releases/download/v{{ tw_version }}/tailwindcss-{{ tw_platform }}
    @echo "Making TailwindCSS binary executable..."
    chmod +x {{ tw_bin }}
    @echo "TailwindCSS is ready in {{ tw_bin }}"
    @echo "Downloading cn-font-split library..."
    curl -sLo {{ cfs_lib }} https://github.com/KonghaYao/cn-font-split/releases/download/{{ cfs_version }}/libffi-{{ cfs_platform }}.so
    @echo "cn-font-split is ready in {{ cfs_lib }}"
    @echo "Installing qlot dependencies..."
    @qlot install
    @echo "Compiling cl-mcp..."
    @qlot exec sbcl --noinform --non-interactive --eval '(ql:quickload (list :cl-mcp :cl-mcp/worker) :silent t)'

# Run the tests in a new process
test:
    @qlot exec sbcl --noinform --non-interactive --eval '(ql:quickload :website-tests :silent t)' --eval '(uiop:quit (if (rove:run :website-tests :style :dot) 0 1))'

# Start TailwindCSS in watch mode for automatic rebuilds
watch:
    @{{ tw_bin }} -i {{ style_src }} -o {{ style_dist }} --watch=always

# Generate the final CSS output
build:
    @{{ tw_bin }} -i {{ style_src }} -o {{ style_dist }}

# Split the source fonts in ./fonts into unicode-range subsets under ./assets/fonts
fonts:
    @qlot exec sbcl --non-interactive --load ./fonts/split.lisp

# Build the CSS and start the server in development mode (Hunchentoot, localhost:3000)
dev: build
    #!/usr/bin/env bash
    set -euo pipefail
    mise run redis > /dev/null 2>&1 &
    REDIS_PID=$!
    trap "kill $REDIS_PID 2> /dev/null || true" SIGINT SIGTERM EXIT
    qlot exec sbcl --non-interactive --eval '(ql:quickload :website :silent t)' --eval '(website:start)' --eval '(handler-case (loop (sleep 3600)) (sb-sys:interactive-interrupt () (website:stop) (uiop:quit 0)))'

# Remove the bin directory and clean up generated files
clean:
    @echo "Removing ./bin..."
    rm -rf ./bin
    @echo "Removing qlot dependencies..."
    rm -rf ./.qlot/

# Open Lem with TailwindCSS server
lem:
    #!/usr/bin/env bash
    set -euo pipefail
    echo "Starting TailwindCSS server in background..."
    just watch > /dev/null 2>&1 &
    WATCH_PID=$!
    trap "kill $WATCH_PID" SIGINT SIGTERM EXIT
    lem
