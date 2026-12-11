#!/bin/bash
# Builds the Raspberry Pi test program from the MATLAB-generated C code.
# Run from inside the pi_package folder:   bash build.sh
cd "$(dirname "$0")" || exit 1
# Skip MATLAB-only files (interface/) and the generated example program (main.c, examples/)
SRC=$(find codegen -name '*.c' -not -path '*/interface/*' -not -path '*/examples/*' -not -name 'main.c')
INC=$(find codegen -name '*.h' -not -path '*/interface/*' -not -path '*/examples/*' -printf '-I%h\n' | sort -u)
echo "Files being compiled:"
echo "$SRC" | tr ' ' '\n'
echo
echo "Compiling..."
# The generated code uses OpenMP locks, so -fopenmp is required
if gcc -O3 -march=native -fopenmp -o tumble_cnn main.c $SRC $INC -lm; then
    echo "BUILD OK"
    ls -l tumble_cnn
else
    echo "BUILD FAILED - take a photo of the messages above and send it to Claude"
    exit 1
fi
